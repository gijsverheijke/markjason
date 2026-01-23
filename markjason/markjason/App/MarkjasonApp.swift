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
                    NSApp.keyWindow?.firstResponder?.tryToPerform(
                        #selector(NSSplitViewController.toggleSidebar(_:)),
                        with: nil
                    )
                }
                .keyboardShortcut("s", modifiers: [.command, .control])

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

                Button("Toggle Preview Mode") {
                    if let doc = DocumentManager.shared.selectedDocument,
                       doc.documentType == .markdown {
                        withAnimation(Theme.defaultAnimation) {
                            doc.isRenderMode.toggle()
                            AppSettings.shared.markdownPreviewMode = doc.isRenderMode
                        }
                        if !doc.isRenderMode {
                            NotificationCenter.default.post(name: .focusEditor, object: doc.id)
                        }
                    }
                }
                .keyboardShortcut("e", modifiers: .command)
                .disabled(DocumentManager.shared.selectedDocument?.documentType != .markdown)
            }

            CommandGroup(replacing: .help) {
                Button("Markdown Syntax Guide") {
                    NotificationCenter.default.post(name: .toggleMarkdownGuide, object: nil)
                }
                .keyboardShortcut("m", modifiers: [.command, .shift])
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
