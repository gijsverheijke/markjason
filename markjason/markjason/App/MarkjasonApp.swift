import SwiftUI

@main
struct MarkjasonApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 800, minHeight: 500)
                .preferredColorScheme(.dark)
        }
        .defaultSize(width: 1200, height: 800)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Markdown File") {
                    DocumentManager.shared.newDocument(type: .markdown)
                }
                .keyboardShortcut("n", modifiers: .command)

                Button("New JSON File") {
                    DocumentManager.shared.newDocument(type: .json)
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])
            }

            CommandGroup(replacing: .saveItem) {
                Button("Save") {
                    if let doc = DocumentManager.shared.selectedDocument {
                        DocumentManager.shared.saveDocument(id: doc.id)
                    }
                }
                .keyboardShortcut("s", modifiers: .command)

                Button("Save As...") {
                    if let doc = DocumentManager.shared.selectedDocument {
                        DocumentManager.shared.saveDocumentAs(id: doc.id)
                    }
                }
                .keyboardShortcut("s", modifiers: [.command, .shift])
            }

            CommandGroup(after: .sidebar) {
                Button("Toggle Sidebar") {
                    NotificationCenter.default.post(name: .toggleSidebar, object: nil)
                }
                .keyboardShortcut("0", modifiers: .command)

                Divider()

                Button("Close Tab") {
                    if let doc = DocumentManager.shared.selectedDocument {
                        DocumentManager.shared.closeDocument(id: doc.id)
                    }
                }
                .keyboardShortcut("w", modifiers: .command)

                Button("Rename...") {
                    if let doc = DocumentManager.shared.selectedDocument, doc.url != nil {
                        DocumentManager.shared.startRename(document: doc)
                    }
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])
                .disabled(DocumentManager.shared.selectedDocument?.url == nil)

                Divider()

                Button("Toggle Read Mode") {
                    if let doc = DocumentManager.shared.selectedDocument {
                        if doc.documentType == .markdown {
                            withAnimation(Theme.defaultAnimation) {
                                doc.isRenderMode.toggle()
                                AppSettings.shared.markdownPreviewMode = doc.isRenderMode
                            }
                            if !doc.isRenderMode {
                                NotificationCenter.default.post(name: .focusEditor, object: doc.id)
                            }
                        } else if doc.documentType == .json {
                            NotificationCenter.default.post(name: .toggleJSONReadMode, object: doc.id)
                        }
                    }
                }
                .keyboardShortcut("e", modifiers: .command)
                .disabled(DocumentManager.shared.selectedDocument == nil)

                Button("Jump to JSON Error") {
                    if let doc = DocumentManager.shared.selectedDocument,
                       doc.documentType == .json {
                        NotificationCenter.default.post(name: .jumpToJSONError, object: doc.id)
                    }
                }
                .keyboardShortcut("j", modifiers: [.command, .shift])
                .disabled(DocumentManager.shared.selectedDocument?.documentType != .json)

                Button("Find...") {
                    // Trigger native find bar via first responder
                    if let window = NSApp.keyWindow,
                       let textView = window.firstResponder as? NSTextView {
                        textView.performFindPanelAction(nil)
                    } else {
                        // Try to find and focus the text view
                        NSApp.sendAction(#selector(NSTextView.performFindPanelAction(_:)), to: nil, from: nil)
                    }
                }
                .keyboardShortcut("f", modifiers: .command)
                .disabled(DocumentManager.shared.selectedDocument == nil)

                Divider()

                Button("Next Tab") {
                    DocumentManager.shared.selectNextTab()
                }
                .keyboardShortcut("]", modifiers: [.command, .shift])

                Button("Previous Tab") {
                    DocumentManager.shared.selectPreviousTab()
                }
                .keyboardShortcut("[", modifiers: [.command, .shift])

                Divider()

                // Tab 1-9 shortcuts
                ForEach(1...9, id: \.self) { index in
                    Button("Show Tab \(index)") {
                        DocumentManager.shared.selectTab(at: index - 1)
                    }
                    .keyboardShortcut(KeyEquivalent(Character("\(index)")), modifiers: .command)
                }
            }

            CommandGroup(replacing: .help) {
                Button("Markdown Syntax Guide") {
                    NotificationCenter.default.post(name: .toggleMarkdownGuide, object: nil)
                }
                .keyboardShortcut("m", modifiers: [.command, .shift])
                
                Button("Keyboard Shortcuts") {
                    NotificationCenter.default.post(name: .toggleKeyboardShortcutsGuide, object: nil)
                }
                .keyboardShortcut("/", modifiers: .command)
            }
        }

        Settings {
            SettingsView()
        }
    }
}

struct SettingsView: View {
    @AppStorage("autoSaveEnabled") private var autoSaveEnabled = true

    var body: some View {
        Form {
            Toggle("Auto-save documents", isOn: $autoSaveEnabled)
        }
        .padding()
        .frame(width: 350)
    }
}
