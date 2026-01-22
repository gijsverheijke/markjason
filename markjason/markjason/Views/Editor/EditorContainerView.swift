import SwiftUI

struct EditorContainerView: View {
    @Binding var document: MarkjasonDocument
    @State private var isRenderMode: Bool = false
    @State private var autoSaveService = AutoSaveService()
    @State private var jsonValidationViewModel = JSONValidationViewModel()

    var body: some View {
        @Bindable var bindableAutoSave = autoSaveService

        VStack(spacing: 0) {
            // Toolbar
            ToolbarView(
                documentType: document.documentType,
                isRenderMode: $isRenderMode,
                autoSaveState: autoSaveService.state,
                autoSaveEnabled: $bindableAutoSave.isEnabled,
                validationResult: document.documentType == .json ? jsonValidationViewModel.validationResult : nil
            )

            Divider()
                .background(Theme.dividerColor)

            // Editor content
            if document.text.isEmpty && !isRenderMode {
                EmptyStateView(documentType: document.documentType)
            } else {
                editorContent
            }
        }
        .background(Theme.editorBackgroundColor)
        .onChange(of: document.text) { _, newValue in
            handleTextChange(newValue)
        }
        .onAppear {
            if document.documentType == .json {
                jsonValidationViewModel.validateImmediately(document.text)
            }
        }
    }

    @ViewBuilder
    private var editorContent: some View {
        switch document.documentType {
        case .markdown:
            if isRenderMode {
                // Split view: Editor on left, Rendered preview on right
                HSplitView {
                    MarkdownEditorView(text: $document.text)
                        .frame(minWidth: 200)

                    Divider()

                    MarkdownPreviewView(text: document.text)
                        .frame(minWidth: 200)
                }
            } else {
                // Just the editor
                MarkdownEditorView(text: $document.text)
            }
        case .json:
            JSONEditorView(
                text: $document.text,
                validationResult: jsonValidationViewModel.validationResult
            )
        }
    }

    private func handleTextChange(_ newText: String) {
        // Trigger auto-save
        autoSaveService.documentDidChange { }

        // Validate JSON
        if document.documentType == .json {
            jsonValidationViewModel.validate(newText)
        }
    }
}

#Preview {
    EditorContainerView(document: .constant(MarkjasonDocument(text: "# Hello World\n\nThis is a **test** with *italic* text.", documentType: .markdown)))
        .frame(width: 800, height: 400)
}
