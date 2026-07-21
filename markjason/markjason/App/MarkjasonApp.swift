import SwiftUI
import Sparkle
import os.log

private let appLogger = Logger(subsystem: "sh.markjason", category: "MarkjasonApp")

@main
struct MarkjasonApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @State private var documentManager = DocumentManager.shared
    @State private var appSettings = AppSettings.shared

    // Sparkle updater for auto-updates
    private let updaterController = UpdaterController()

    var body: some Scene {
        Window("markjason", id: "main") {
            ContentView()
                .environment(documentManager)
                .frame(minWidth: 800, minHeight: 500)
                .preferredColorScheme(.dark)
                .onOpenURL { url in
                    appLogger.info("📂 onOpenURL received: \(url.path)")
                    NotificationCenter.default.post(name: .openDocument, object: url)
                }
        }
        .defaultSize(width: 1200, height: 800)
        .handlesExternalEvents(matching: ["file"])
        .commands {
            // ⚠️ CRITICAL: Do not remove this! It disables the default Format menu.
            // Without this, macOS intercepts Cmd+B/I/K for text formatting before our
            // SyntaxTextView.performKeyEquivalent can handle them for markdown syntax.
            // Our custom shortcuts are in SyntaxHighlightingTextView.performKeyEquivalent()
            // See git commit 1f88d63 for when this was added.
            CommandGroup(replacing: .textFormatting) { }
            
            CommandGroup(replacing: .newItem) {
                Button("New File") {
                    documentManager.newDocument()
                }
                .keyboardShortcut("n", modifiers: .command)

                Button("New from Clipboard") {
                    documentManager.newDocumentFromClipboard()
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])

                Button("Open…") {
                    documentManager.openDocumentPicker()
                }
                .keyboardShortcut("o", modifiers: .command)

                Divider()

                Button("New Folder") {
                    NotificationCenter.default.post(name: .beginFolderCreation, object: nil)
                }
            }

            CommandGroup(replacing: .saveItem) {
                Button("Save") {
                    if let doc = documentManager.selectedDocument {
                        documentManager.saveDocument(id: doc.id)
                    }
                }
                .keyboardShortcut("s", modifiers: .command)

                Button("Save As...") {
                    if let doc = documentManager.selectedDocument {
                        documentManager.saveDocumentAs(id: doc.id)
                    }
                }
                .keyboardShortcut("s", modifiers: [.command, .shift])

                Divider()

                Button("Export as PDF...") {
                    if let doc = documentManager.selectedDocument,
                       doc.documentType == .markdown {
                        NotificationCenter.default.post(name: .sharePreviewAsPDF, object: doc.id)
                    }
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])
                .disabled({
                    guard let doc = documentManager.selectedDocument else { return true }
                    return doc.documentType != .markdown
                }())
            }

            CommandGroup(after: .sidebar) {
                // View
                Button("Toggle Sidebar") {
                    NotificationCenter.default.post(name: .toggleSidebar, object: nil)
                }
                .keyboardShortcut("s", modifiers: [.command, .control])

                Divider()

                Button("Bigger") {
                    appSettings.increaseEditorFontSize()
                }
                .keyboardShortcut("+", modifiers: .command)
                .disabled(!appSettings.canIncreaseEditorFontSize)

                Button("Smaller") {
                    appSettings.decreaseEditorFontSize()
                }
                .keyboardShortcut("-", modifiers: .command)
                .disabled(!appSettings.canDecreaseEditorFontSize)

                Button("Actual Size") {
                    appSettings.resetEditorFontSize()
                }
                .keyboardShortcut("0", modifiers: .command)
                .disabled(appSettings.editorFontSize == AppSettings.defaultEditorFontSize)

                Divider()

                Button("Toggle Read Mode") {
                    if let doc = documentManager.selectedDocument {
                        if doc.documentType == .markdown {
                            withAnimation(Theme.quickAnimation) {
                                doc.toggleRenderMode()
                            }
                        } else if doc.documentType.isJSONLike {
                            NotificationCenter.default.post(name: .toggleJSONReadMode, object: doc.id)
                        } else if doc.documentType == .env {
                            NotificationCenter.default.post(name: .toggleEnvReadMode, object: doc.id)
                        }
                    }
                }
                .keyboardShortcut("e", modifiers: .command)
                .disabled(documentManager.selectedDocument == nil)

                Button("Document Outline") {
                    NotificationCenter.default.post(name: .toggleOutline, object: nil)
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])

                Divider()

                // Document
                Button("Find...") {
                    if let doc = documentManager.selectedDocument {
                        NotificationCenter.default.post(name: .showFind, object: doc.id)
                    }
                }
                .keyboardShortcut("f", modifiers: .command)
                .disabled(documentManager.selectedDocument == nil)

                Button("Quick Open...") {
                    NotificationCenter.default.post(name: .toggleSearchOverlay, object: nil)
                }
                .keyboardShortcut("k", modifiers: .command)

                Button("Rename...") {
                    if let doc = documentManager.selectedDocument, doc.url != nil {
                        documentManager.startRename(document: doc)
                    }
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])
                .disabled(documentManager.selectedDocument?.url == nil)

                Button("Copy Filename") {
                    if let doc = documentManager.selectedDocument {
                        NotificationCenter.default.post(name: .copyFilename, object: doc.id)
                    }
                }
                .keyboardShortcut("c", modifiers: [.command, .control])
                .disabled(documentManager.selectedDocument?.url == nil)

                Button("Show File Info") {
                    if let doc = documentManager.selectedDocument, doc.url != nil {
                        NotificationCenter.default.post(name: .toggleFileInfo, object: doc.id)
                    }
                }
                .keyboardShortcut("i", modifiers: [.command, .shift])
                .disabled(documentManager.selectedDocument?.url == nil)

                Button("Toggle Pin") {
                    if let doc = documentManager.selectedDocument, let url = doc.url {
                        SidebarStore.shared.togglePin(url: url, isDirectory: false)
                    }
                }
                .keyboardShortcut("d", modifiers: .command)
                .disabled(documentManager.selectedDocument?.url == nil)

                Button("Accept External Change") {
                    NotificationCenter.default.post(name: .acceptExternalChange, object: nil)
                }
                .keyboardShortcut(.return, modifiers: .command)
                .disabled({
                    guard let doc = documentManager.selectedDocument else { return true }
                    return ExternalChangeReviewService.shared.visibleReview(for: doc) == nil
                }())

                Button("Keep Local Version") {
                    NotificationCenter.default.post(name: .keepLocalExternalChange, object: nil)
                }
                .disabled({
                    guard let doc = documentManager.selectedDocument else { return true }
                    return ExternalChangeReviewService.shared.visibleReview(for: doc) == nil
                }())

                Button("Dismiss External Change Notice") {
                    NotificationCenter.default.post(name: .dismissExternalChangeNotice, object: nil)
                }
                .keyboardShortcut(.escape, modifiers: [])
                .disabled({
                    guard let doc = documentManager.selectedDocument else { return true }
                    return ExternalChangeReviewService.shared.visibleReview(for: doc) == nil
                }())

                Divider()

                // Tab navigation
                Button("Close Tab") {
                    if let doc = documentManager.selectedDocument {
                        documentManager.closeDocument(id: doc.id)
                    }
                }
                .keyboardShortcut("w", modifiers: .command)

                Button("Next Tab") {
                    documentManager.selectNextTab()
                }
                .keyboardShortcut("]", modifiers: [.command, .shift])

                Button("Previous Tab") {
                    documentManager.selectPreviousTab()
                }
                .keyboardShortcut("[", modifiers: [.command, .shift])

                Divider()

                // Tab 1-9 shortcuts
                ForEach(1...9, id: \.self) { index in
                    Button("Show Tab \(index)") {
                        documentManager.selectTab(at: index - 1)
                    }
                    .keyboardShortcut(KeyEquivalent(Character("\(index)")), modifiers: .command)
                }

                Divider()

                // JSON-specific
                Button("Jump to JSON Error") {
                    if let doc = documentManager.selectedDocument,
                       doc.documentType.isJSONLike {
                        NotificationCenter.default.post(name: .jumpToJSONError, object: doc.id)
                    }
                }
                .keyboardShortcut("j", modifiers: [.command, .option])
                .disabled(documentManager.selectedDocument?.documentType.isJSONLike == false)

                Button("Sort JSON Keys") {
                    if let doc = documentManager.selectedDocument,
                       doc.documentType.isJSONLike {
                        NotificationCenter.default.post(name: .sortJSONKeys, object: doc.id)
                    }
                }
                .keyboardShortcut("k", modifiers: [.command, .shift])
                .disabled(documentManager.selectedDocument?.documentType.isJSONLike == false)
            }

            CommandGroup(replacing: .help) {
                Button("Document Outline") {
                    NotificationCenter.default.post(name: .toggleOutline, object: nil)
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])

                Divider()

                Button("Markdown Syntax Guide") {
                    NotificationCenter.default.post(name: .toggleMarkdownGuide, object: nil)
                }
                .keyboardShortcut("m", modifiers: [.command, .shift])

                Button("Keyboard Shortcuts") {
                    NotificationCenter.default.post(name: .toggleKeyboardShortcutsGuide, object: nil)
                }
                .keyboardShortcut("/", modifiers: .command)
                
                Divider()
                
                Button("Send Feedback...") {
                    if let url = URL(string: "https://github.com/gijsverheijke/markjason-landing/issues") {
                        NSWorkspace.shared.open(url)
                    }
                }
                
                Button("Visit Website") {
                    if let url = URL(string: "https://markjason.sh") {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
            
            // Check for Updates menu item (appears in app menu)
            CommandGroup(after: .appInfo) {
                CheckForUpdatesView(updater: updaterController.updater)
            }
        }

        Settings {
            SettingsView(updater: updaterController.updater)
        }
    }
}

struct SettingsView: View {
    @AppStorage("autoSaveEnabled") private var autoSaveEnabled = true
    
    private let updater: SPUUpdater
    @State private var automaticallyChecksForUpdates: Bool
    @State private var automaticallyDownloadsUpdates: Bool
    
    init(updater: SPUUpdater) {
        self.updater = updater
        // Initialize state from updater's current values
        self._automaticallyChecksForUpdates = State(initialValue: updater.automaticallyChecksForUpdates)
        self._automaticallyDownloadsUpdates = State(initialValue: updater.automaticallyDownloadsUpdates)
    }

    var body: some View {
        Form {
            Section("General") {
                Toggle("Auto-save documents", isOn: $autoSaveEnabled)
            }
            
            Section("Updates") {
                Toggle("Automatically check for updates", isOn: $automaticallyChecksForUpdates)
                    .onChange(of: automaticallyChecksForUpdates) { _, newValue in
                        updater.automaticallyChecksForUpdates = newValue
                    }
                
                Toggle("Automatically download updates", isOn: $automaticallyDownloadsUpdates)
                    .disabled(!automaticallyChecksForUpdates)
                    .onChange(of: automaticallyDownloadsUpdates) { _, newValue in
                        updater.automaticallyDownloadsUpdates = newValue
                    }
            }
        }
        .formStyle(.grouped)
        .padding()
        .frame(width: 460, height: 390)
    }
}
