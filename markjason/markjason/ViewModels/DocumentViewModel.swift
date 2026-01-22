import SwiftUI
import Combine

@Observable
class DocumentViewModel {
    var document: MarkjasonDocument
    var isPreviewMode: Bool = false

    let autoSaveService = AutoSaveService()

    private var documentBinding: Binding<MarkjasonDocument>?

    init(document: MarkjasonDocument = MarkjasonDocument()) {
        self.document = document
    }

    func bind(to documentBinding: Binding<MarkjasonDocument>) {
        self.documentBinding = documentBinding
        self.document = documentBinding.wrappedValue
    }

    var text: String {
        get { document.text }
        set {
            document.text = newValue
            documentBinding?.wrappedValue.text = newValue
            triggerAutoSave()
        }
    }

    var documentType: DocumentType {
        document.documentType
    }

    var isMarkdown: Bool {
        documentType == .markdown
    }

    var isJSON: Bool {
        documentType == .json
    }

    var canTogglePreview: Bool {
        isMarkdown
    }

    func togglePreviewMode() {
        guard canTogglePreview else { return }
        withAnimation(Theme.defaultAnimation) {
            isPreviewMode.toggle()
        }
    }

    private func triggerAutoSave() {
        autoSaveService.documentDidChange { [weak self] in
            // The document is automatically saved by SwiftUI's DocumentGroup
            // This callback is for any additional save logic if needed
            self?.documentBinding?.wrappedValue = self?.document ?? MarkjasonDocument()
        }
    }
}
