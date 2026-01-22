import SwiftUI
import AppKit

/// Manages multiple open documents as tabs
@Observable
class DocumentManager {
    static let shared = DocumentManager()

    var openDocuments: [OpenDocument] = []
    var selectedDocumentId: UUID?

    var selectedDocument: OpenDocument? {
        guard let id = selectedDocumentId else { return nil }
        return openDocuments.first { $0.id == id }
    }

    private init() {}

    /// Open a document from URL
    func openDocument(at url: URL) {
        // Check if already open
        if let existing = openDocuments.first(where: { $0.url == url }) {
            selectedDocumentId = existing.id
            return
        }

        // Try to read the file
        guard let data = try? Data(contentsOf: url),
              let text = String(data: data, encoding: .utf8) else {
            print("Failed to read file: \(url)")
            return
        }

        let documentType = DocumentType.from(url: url)
        let document = OpenDocument(
            url: url,
            text: text,
            documentType: documentType
        )

        openDocuments.append(document)
        selectedDocumentId = document.id
    }

    /// Create a new untitled document
    func newDocument(type: DocumentType = .markdown) {
        let document = OpenDocument(
            url: nil,
            text: "",
            documentType: type
        )
        openDocuments.append(document)
        selectedDocumentId = document.id
    }

    /// Close a document
    func closeDocument(id: UUID) {
        guard let index = openDocuments.firstIndex(where: { $0.id == id }) else { return }

        // Check if document has unsaved changes
        let document = openDocuments[index]
        if document.hasUnsavedChanges {
            // For now, just close - could prompt to save
        }

        openDocuments.remove(at: index)

        // Select another document if we closed the selected one
        if selectedDocumentId == id {
            if !openDocuments.isEmpty {
                // Select the document at the same index, or the last one
                let newIndex = min(index, openDocuments.count - 1)
                selectedDocumentId = openDocuments[newIndex].id
            } else {
                selectedDocumentId = nil
            }
        }
    }

    /// Save the specified document
    func saveDocument(id: UUID) {
        guard let document = openDocuments.first(where: { $0.id == id }) else { return }

        if let url = document.url {
            // Save to existing URL
            try? document.text.write(to: url, atomically: true, encoding: .utf8)
            document.hasUnsavedChanges = false
            document.originalText = document.text
        } else {
            // Prompt for save location
            saveDocumentAs(id: id)
        }
    }

    /// Save the document with a new name
    func saveDocumentAs(id: UUID) {
        guard let document = openDocuments.first(where: { $0.id == id }) else { return }

        let panel = NSSavePanel()
        panel.allowedContentTypes = document.documentType == .markdown
            ? [.init(filenameExtension: "md")!]
            : [.json]
        panel.nameFieldStringValue = document.displayName

        panel.begin { response in
            if response == .OK, let url = panel.url {
                try? document.text.write(to: url, atomically: true, encoding: .utf8)
                document.url = url
                document.hasUnsavedChanges = false
                document.originalText = document.text
            }
        }
    }
}

/// Represents an open document
class OpenDocument: Identifiable, ObservableObject {
    let id: UUID
    @Published var url: URL?
    @Published var text: String
    @Published var documentType: DocumentType
    @Published var hasUnsavedChanges: Bool = false
    @Published var originalText: String
    @Published var isRenderMode: Bool = AppSettings.shared.markdownPreviewMode

    var displayName: String {
        if let url = url {
            return url.lastPathComponent
        } else {
            return "Untitled.\(documentType == .markdown ? "md" : "json")"
        }
    }

    init(url: URL?, text: String, documentType: DocumentType) {
        self.id = UUID()
        self.url = url
        self.text = text
        self.documentType = documentType
        self.originalText = text
    }

    func updateText(_ newText: String) {
        text = newText
        hasUnsavedChanges = text != originalText
    }
}
