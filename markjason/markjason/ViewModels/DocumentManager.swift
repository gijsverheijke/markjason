import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// Manages multiple open documents as tabs
@Observable
class DocumentManager {
    static let shared = DocumentManager()

    var openDocuments: [OpenDocument] = []
    var selectedDocumentId: UUID?
    var fileNamingState = FileNamingDialogState()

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

    /// Show dialog to create a new document
    func newDocument(type: DocumentType = .markdown) {
        startFileCreation(type: type)
    }

    /// Start file creation flow - shows the naming dialog
    func startFileCreation(type: DocumentType, folderURL: URL? = nil) {
        let folder = folderURL ?? FileBrowserViewModel.shared?.currentFolderURL ?? defaultDocumentsURL()
        fileNamingState.mode = .create(type: type)
        fileNamingState.filename = "Untitled"
        fileNamingState.folderURL = folder
        fileNamingState.errorMessage = nil
        fileNamingState.isPresented = true
    }

    /// Start rename flow - shows the naming dialog for an existing document
    func startRename(document: OpenDocument) {
        guard let url = document.url else { return }
        let nameWithoutExtension = url.deletingPathExtension().lastPathComponent
        fileNamingState.mode = .rename(documentId: document.id, currentName: url.lastPathComponent)
        fileNamingState.filename = nameWithoutExtension
        fileNamingState.folderURL = url.deletingLastPathComponent()
        fileNamingState.errorMessage = nil
        fileNamingState.isPresented = true
    }

    /// Confirm file creation - validates and creates the file on disk
    func confirmFileCreation(filename: String) {
        guard case .create(let type) = fileNamingState.mode else { return }

        // Validate filename
        if let error = validateFilename(filename) {
            fileNamingState.errorMessage = error
            return
        }

        let folder = fileNamingState.folderURL ?? defaultDocumentsURL()
        let ext = type == .markdown ? "md" : "json"
        let fullFilename = "\(filename).\(ext)"
        let fileURL = folder.appendingPathComponent(fullFilename)

        // Check if file exists
        if FileManager.default.fileExists(atPath: fileURL.path) {
            fileNamingState.errorMessage = "A file with this name already exists"
            return
        }

        // Create the file with initial content
        let initialContent = type == .markdown ? "# " : ""
        do {
            try initialContent.write(to: fileURL, atomically: true, encoding: .utf8)
        } catch {
            fileNamingState.errorMessage = "Failed to create file: \(error.localizedDescription)"
            return
        }

        // Create and open the document
        let document = OpenDocument(
            url: fileURL,
            text: initialContent,
            documentType: type
        )
        document.isRenderMode = false // Force RAW mode for new files
        document.hasUnsavedChanges = false
        document.originalText = initialContent

        openDocuments.append(document)
        selectedDocumentId = document.id

        // Close the dialog
        fileNamingState.reset()

        // Post notification for post-creation automation
        if type == .markdown {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                NotificationCenter.default.post(name: .newMarkdownCreated, object: document.id)
            }
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                NotificationCenter.default.post(name: .focusEditor, object: document.id)
            }
        }

        // Notify file browser to refresh
        NotificationCenter.default.post(name: .fileBrowserShouldRefresh, object: nil)
    }

    /// Confirm rename - validates and renames the file on disk
    func confirmRename(newFilename: String) {
        guard case .rename(let documentId, let currentName) = fileNamingState.mode,
              let document = openDocuments.first(where: { $0.id == documentId }),
              let oldURL = document.url else { return }

        // Validate filename
        if let error = validateFilename(newFilename) {
            fileNamingState.errorMessage = error
            return
        }

        let folder = oldURL.deletingLastPathComponent()
        let ext = oldURL.pathExtension
        let fullFilename = "\(newFilename).\(ext)"
        let newURL = folder.appendingPathComponent(fullFilename)

        // Check if we're renaming to the same name
        if newURL.lastPathComponent == currentName {
            fileNamingState.reset()
            return
        }

        // Check if file exists
        if FileManager.default.fileExists(atPath: newURL.path) {
            fileNamingState.errorMessage = "A file with this name already exists"
            return
        }

        // Rename the file
        do {
            try FileManager.default.moveItem(at: oldURL, to: newURL)
        } catch {
            fileNamingState.errorMessage = "Failed to rename file: \(error.localizedDescription)"
            return
        }

        // Update the document
        document.url = newURL

        // Close the dialog
        fileNamingState.reset()

        // Notify file browser to refresh
        NotificationCenter.default.post(name: .fileBrowserShouldRefresh, object: nil)
    }

    /// Cancel the file naming dialog
    func cancelFileNaming() {
        fileNamingState.reset()
    }

    private func validateFilename(_ filename: String) -> String? {
        if filename.isEmpty {
            return "Filename cannot be empty"
        }

        let invalidChars = CharacterSet(charactersIn: "/\\:*?\"<>|")
        if filename.unicodeScalars.contains(where: { invalidChars.contains($0) }) {
            return "Filename contains invalid characters"
        }

        if filename.hasPrefix(".") {
            return "Filename cannot start with a dot"
        }

        return nil
    }

    private func defaultDocumentsURL() -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Documents")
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

    /// Close all open documents
    func closeAllDocuments() {
        openDocuments.removeAll()
        selectedDocumentId = nil
    }

    /// Close only documents without unsaved changes
    func closeSavedDocuments() {
        let savedDocIds = openDocuments.filter { !$0.hasUnsavedChanges }.map { $0.id }
        for id in savedDocIds {
            closeDocument(id: id)
        }
    }

    /// Check if there are any saved (closeable) documents
    var hasSavedDocuments: Bool {
        openDocuments.contains { !$0.hasUnsavedChanges }
    }

    /// Select the next tab
    func selectNextTab() {
        guard !openDocuments.isEmpty else { return }
        guard let currentId = selectedDocumentId,
              let currentIndex = openDocuments.firstIndex(where: { $0.id == currentId }) else {
            // Select first if none selected
            selectedDocumentId = openDocuments.first?.id
            return
        }
        
        let nextIndex = (currentIndex + 1) % openDocuments.count
        selectedDocumentId = openDocuments[nextIndex].id
    }

    /// Select the previous tab
    func selectPreviousTab() {
        guard !openDocuments.isEmpty else { return }
        guard let currentId = selectedDocumentId,
              let currentIndex = openDocuments.firstIndex(where: { $0.id == currentId }) else {
            // Select last if none selected
            selectedDocumentId = openDocuments.last?.id
            return
        }
        
        let previousIndex = currentIndex == 0 ? openDocuments.count - 1 : currentIndex - 1
        selectedDocumentId = openDocuments[previousIndex].id
    }

    /// Select tab at specific index (0-based)
    func selectTab(at index: Int) {
        guard index >= 0 && index < openDocuments.count else { return }
        selectedDocumentId = openDocuments[index].id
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
        if document.documentType == .markdown {
            if let mdType = UTType(filenameExtension: "md") {
                panel.allowedContentTypes = [mdType]
            }
        } else {
            panel.allowedContentTypes = [.json]
        }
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
    @Published var scrollSourceLine: Int = 0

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
