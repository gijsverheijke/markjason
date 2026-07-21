import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// Coordinates reads through File Provider before touching the file contents. Providers such
/// as pCloud may need to hydrate an item while the coordination is in progress.
final class CoordinatedFileReadOperation: Operation, @unchecked Sendable {
    struct Output {
        let data: Data
        let securityScopedAccess: Bool
        let bookmarkData: Data?
        let modificationDate: Date?
        let fileSize: Int?
        let fileDescriptor: Int32
    }

    private let url: URL
    private let coordinator = NSFileCoordinator(filePresenter: nil)
    private let beforeReading: (() -> Void)?
    private let completion: (Result<Output, Error>?) -> Void

    init(
        url: URL,
        beforeReading: (() -> Void)? = nil,
        completion: @escaping (Result<Output, Error>?) -> Void
    ) {
        self.url = url
        self.beforeReading = beforeReading
        self.completion = completion
    }

    override func cancel() {
        coordinator.cancel()
        super.cancel()
    }

    override func main() {
        guard !isCancelled else { completion(nil); return }
        let didStartAccessing = url.startAccessingSecurityScopedResource()
        var coordinationError: NSError?
        var result: Result<Output, Error>?

        coordinator.coordinate(readingItemAt: url, options: [], error: &coordinationError) { coordinatedURL in
            guard !self.isCancelled else { return }
            self.beforeReading?()
            guard !self.isCancelled else { return }
            do {
                let data = try Data(contentsOf: coordinatedURL, options: [.mappedIfSafe])
                let bookmarkData = try? coordinatedURL.bookmarkData(
                    options: .withSecurityScope,
                    includingResourceValuesForKeys: nil,
                    relativeTo: nil
                )
                let attributes = try? FileManager.default.attributesOfItem(atPath: coordinatedURL.path)
                result = .success(Output(
                    data: data,
                    securityScopedAccess: didStartAccessing,
                    bookmarkData: bookmarkData,
                    modificationDate: attributes?[.modificationDate] as? Date,
                    fileSize: attributes?[.size] as? Int,
                    fileDescriptor: open(coordinatedURL.path, O_EVTONLY)
                ))
            } catch {
                result = .failure(error)
            }
        }

        if result == nil, let coordinationError {
            result = .failure(coordinationError)
        }
        if isCancelled {
            if case .success(let output) = result, output.fileDescriptor >= 0 {
                close(output.fileDescriptor)
            }
            result = nil
        }
        if didStartAccessing, result?.isSuccess != true {
            url.stopAccessingSecurityScopedResource()
        }
        completion(result)
    }
}

private extension Result {
    var isSuccess: Bool {
        if case .success = self { return true }
        return false
    }
}

/// Manages multiple open documents as tabs
@Observable
class DocumentManager {
    static let shared = DocumentManager()

    var openDocuments: [OpenDocument] = [] {
        didSet {
            rebuildDocumentIndex()
        }
    }
    var selectedDocumentId: UUID?
    var fileNamingState = FileNamingDialogState()
    var unsavedChangesState = UnsavedChangesDialogState()

    /// O(1) lookup index for documents by ID
    private var documentsById: [UUID: OpenDocument] = [:]
    private let fileReadQueue: OperationQueue = {
        let queue = OperationQueue()
        queue.name = "com.markjason.cloud-file-reads"
        queue.qualityOfService = .userInitiated
        return queue
    }()
    private var fileReadOperations: [UUID: CoordinatedFileReadOperation] = [:]
    var fileAttributesProvider: (URL) -> (Date?, Int?)? = DocumentManager.readFileAttributes

    var selectedDocument: OpenDocument? {
        guard let id = selectedDocumentId else { return nil }
        return documentsById[id]
    }

    /// Get a document by ID with O(1) lookup
    func document(byId id: UUID) -> OpenDocument? {
        documentsById[id]
    }

    private func rebuildDocumentIndex() {
        documentsById = Dictionary(uniqueKeysWithValues: openDocuments.map { ($0.id, $0) })
    }

    private init() {}

    /// Presents the standard File > Open panel and routes every selection through
    /// the same coordinated, security-scoped loading pipeline as all other opens.
    func openDocumentPicker() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.treatsFilePackagesAsDirectories = false
        panel.allowedContentTypes = [.data]
        panel.message = "Choose a JSON or text file"
        panel.prompt = "Open"

        panel.begin { [weak self] response in
            guard response == .OK else { return }
            for url in panel.urls {
                self?.openDocument(at: url)
            }
        }
    }

    /// Open a document from URL
    func openDocument(at url: URL) {
        // Check if already open
        if let existing = openDocuments.first(where: { $0.url == url }) {
            selectedDocumentId = existing.id
            return
        }

        // Create placeholder document immediately for responsive UI
        let documentType = DocumentType.openableType(for: url) ?? .text
        let document = OpenDocument(
            url: url,
            text: "",
            documentType: documentType
        )
        document.isLoading = true
        document.loadToken = UUID()
        let loadToken = document.loadToken
        
        openDocuments.append(document)
        selectedDocumentId = document.id

        let operation = CoordinatedFileReadOperation(url: url) { [weak self, weak document] result in
            DispatchQueue.main.async {
                guard let self, let document else {
                    if case .success(let output) = result {
                        if output.securityScopedAccess { url.stopAccessingSecurityScopedResource() }
                        if output.fileDescriptor >= 0 { close(output.fileDescriptor) }
                    }
                    return
                }
                self.fileReadOperations[document.id] = nil
                guard document.loadToken == loadToken,
                      self.openDocuments.contains(where: { $0.id == document.id }) else {
                    if case .success(let output) = result, output.securityScopedAccess {
                        url.stopAccessingSecurityScopedResource()
                    }
                    if case .success(let output) = result, output.fileDescriptor >= 0 {
                        close(output.fileDescriptor)
                    }
                    return
                }

                guard case .success(let output) = result else {
                    document.isLoading = false
                    if result != nil {
                        document.loadError = "This file could not be downloaded or read. Check that it is available offline, then try again."
                    }
                    return
                }
                guard let text = DocumentType.decodeOpenedText(from: output.data) else {
                    if output.securityScopedAccess { url.stopAccessingSecurityScopedResource() }
                    if output.fileDescriptor >= 0 { close(output.fileDescriptor) }
                    document.isLoading = false
                    document.loadError = "This file isn’t valid UTF-8 text."
                    return
                }

                if output.securityScopedAccess {
                    document.securityScopedURL = url
                }
                SidebarStore.shared.addRecent(
                    url: url,
                    isDirectory: false,
                    preparedBookmarkData: output.bookmarkData
                )
                if document.isLoading && !document.hasUnsavedChanges {
                    document.text = text
                    document.documentType = DocumentType.typeForOpenedContent(at: url, text: text)
                    document.originalHash = text.hashValue
                }
                document.isLoading = false

                // Set initial file tracking values for external change detection
                document.lastKnownModificationDate = output.modificationDate
                document.lastKnownFileSize = output.fileSize
                ExternalChangeReviewService.shared.prime(
                    document: document,
                    force: true,
                    modificationDate: output.modificationDate,
                    size: output.fileSize
                )

                // Start file watcher if this is the selected document
                if self.selectedDocumentId == document.id {
                    FileWatcherService.shared.startWatching(
                        document: document,
                        preparedFileDescriptor: output.fileDescriptor
                    )
                } else if output.fileDescriptor >= 0 {
                    close(output.fileDescriptor)
                }

            }
        }
        fileReadOperations[document.id] = operation
        fileReadQueue.addOperation(operation)
    }

    func retryOpenDocument(id: UUID) {
        guard let document = document(byId: id), let url = document.url else { return }
        forceCloseDocument(id: id)
        openDocument(at: url)
    }

    func checkFileChanged(document: OpenDocument, completion: @escaping (Bool) -> Void) {
        guard let url = document.url else { completion(false); return }
        let requestToken = UUID()
        document.fileChangeCheckToken = requestToken
        let knownDate = document.lastKnownModificationDate
        let knownSize = document.lastKnownFileSize
        DispatchQueue.global(qos: .utility).async {
            let attributes = self.getFileAttributes(url: url)
            let changed: Bool
            if let (date, size) = attributes {
                let dateChanged = if let knownDate, let date { date > knownDate } else { false }
                let sizeChanged = if let knownSize, let size { size != knownSize } else { false }
                changed = dateChanged || sizeChanged
            } else {
                changed = false
            }
            DispatchQueue.main.async {
                guard document.fileChangeCheckToken == requestToken,
                      document.url?.standardizedFileURL == url.standardizedFileURL,
                      !FileWatcherService.shared.isInternalSaveInProgress(documentId: document.id) else {
                    completion(false)
                    return
                }
                if knownDate == nil, knownSize == nil, let (date, size) = attributes {
                    document.lastKnownModificationDate = date
                    document.lastKnownFileSize = size
                    completion(false)
                } else {
                    completion(changed)
                }
            }
        }
    }

    /// Show dialog to create a new document
    func newDocument(type: DocumentType = .markdown) {
        startFileCreation(type: type)
    }

    /// Start file creation flow - shows the naming dialog
    /// Priority: explicit folderURL → sidebar folder → last-used folder → ~/Documents
    func startFileCreation(type: DocumentType, folderURL: URL? = nil) {
        let folder: URL
        if let explicitFolder = folderURL {
            folder = explicitFolder
        } else if let sidebarFolder = FileTreeController.shared.targetFolderForNewFile {
            folder = sidebarFolder
        } else if let lastUsedFolder = AppSettings.shared.lastCreatedFolderURL {
            folder = lastUsedFolder
        } else {
            folder = defaultDocumentsURL()
        }
        
        fileNamingState.mode = .create(type: type)
        fileNamingState.filename = type.defaultNamingInput
        fileNamingState.folderURL = folder
        fileNamingState.targetFolderURL = folder  // Initialize target to allow changing location
        fileNamingState.errorMessage = nil
        fileNamingState.selectedType = type
        fileNamingState.isPresented = true
    }

    /// Start rename flow - shows the naming dialog for an existing document
    func startRename(document: OpenDocument) {
        guard let url = document.url else { return }
        fileNamingState.mode = .rename(documentId: document.id, currentName: url.lastPathComponent)
        fileNamingState.filename = document.documentType.editableFilename(for: url)
        fileNamingState.folderURL = url.deletingLastPathComponent()
        fileNamingState.selectedType = document.documentType
        fileNamingState.errorMessage = nil
        fileNamingState.isPresented = true
    }

    /// Confirm file creation - validates and creates the file on disk
    func confirmFileCreation(filename: String) {
        guard case .create(let type) = fileNamingState.mode else { return }
        let normalizedFilename = filename.trimmingCharacters(in: .whitespacesAndNewlines)

        // Validate filename
        if let error = validateFilename(normalizedFilename, for: type) {
            fileNamingState.errorMessage = error
            return
        }

        // Use targetFolderURL (which user can change), fallback to folderURL, then default
        let folder = fileNamingState.targetFolderURL ?? fileNamingState.folderURL ?? defaultDocumentsURL()
        let fullFilename = type.resolvedFilename(from: normalizedFilename)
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

        // Persist this folder as "last-used" for future file creation
        AppSettings.shared.saveLastCreatedFolder(folder)

        // Create and open the document
        let document = OpenDocument(
            url: fileURL,
            text: initialContent,
            documentType: type
        )
        document.isRenderMode = false // Force RAW mode for new files
        document.hasUnsavedChanges = false
        document.originalHash = initialContent.hashValue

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

    /// Confirm rename - validates and renames/moves the file on disk
    func confirmRename(newFilename: String) {
        guard case .rename(let documentId, _) = fileNamingState.mode,
              let document = document(byId: documentId),
              let oldURL = document.url else { return }
        let newType = fileNamingState.selectedType ?? document.documentType
        let normalizedFilename = newFilename.trimmingCharacters(in: .whitespacesAndNewlines)

        // Validate filename
        if let error = validateFilename(normalizedFilename, for: newType) {
            fileNamingState.errorMessage = error
            return
        }

        // Determine target folder (original or new location)
        let originalFolder = oldURL.deletingLastPathComponent()
        let targetFolder = fileNamingState.targetFolderURL ?? originalFolder
        
        // Use selected type from dialog if available, otherwise preserve original extension
        let fullFilename = newType.resolvedFilename(from: normalizedFilename)
        let newURL = targetFolder.appendingPathComponent(fullFilename)

        // Check if we're renaming to the same path (no changes)
        if newURL == oldURL {
            fileNamingState.reset()
            return
        }

        // Check if file exists at target
        if FileManager.default.fileExists(atPath: newURL.path) {
            fileNamingState.errorMessage = "A file with this name already exists at the target location"
            return
        }

        // Rename/move the file
        do {
            try FileManager.default.moveItem(at: oldURL, to: newURL)
        } catch {
            fileNamingState.errorMessage = "Failed to rename/move file: \(error.localizedDescription)"
            return
        }

        // Update the document
        document.url = newURL
        document.documentType = newType
        document.needsRenamePrompt = false
        
        // Clear ENV suggestion if renamed to .env
        if newType == .env {
            document.suggestEnvExtension = false
        }

        // Close the dialog
        fileNamingState.reset()

        // Notify file browser to refresh
        NotificationCenter.default.post(name: .fileBrowserShouldRefresh, object: nil)
    }

    /// Cancel the file naming dialog
    func cancelFileNaming() {
        fileNamingState.reset()
    }

    private func validateFilename(_ filename: String, for type: DocumentType) -> String? {
        type.validateNamingInput(filename)
    }

    private func defaultDocumentsURL() -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Documents")
    }

    // MARK: - Scratchpad / Quick Paste

    private func scratchpadFolderURL() -> URL? {
        guard let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            return nil
        }
        return documentsURL.appendingPathComponent("markjason")
    }

    private func ensureScratchpadFolder() -> URL? {
        guard let folder = scratchpadFolderURL() else { return nil }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            return folder
        } catch {
            print("Failed to create scratchpad folder: \(error)")
            return nil
        }
    }

    /// Create a new document from clipboard content (Cmd+Shift+N)
    func newDocumentFromClipboard() {
        // 1. Get clipboard content
        guard let clipboardString = NSPasteboard.general.string(forType: .string) else {
            showClipboardError()
            return
        }

        // 2. Detect format
        let documentType = DocumentType.from(content: clipboardString)

        // 2b. Smart-format JSON content (auto-format or repair)
        var contentToUse = clipboardString
        var smartPasteAction: String? = nil
        var smartPasteChanges: [String]? = nil
        if documentType.isJSONLike {
            if let result = JSONPasteHelper.detectAndFormatJSON(text: clipboardString), result.wasModified {
                contentToUse = result.formatted
                smartPasteAction = "formatted"
            } else if let result = JSONPasteHelper.attemptRepairJSON(text: clipboardString) {
                contentToUse = result.repaired
                smartPasteAction = "repaired"
                smartPasteChanges = result.changes
            }
        }

        // 3. Check auto-save setting
        let autoSaveEnabled = AppSettings.shared.autoSaveEnabled

        var fileURL: URL? = nil

        if autoSaveEnabled {
            // Generate filename with seconds for uniqueness
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd-HHmmss"
            let timestamp = formatter.string(from: Date())
            let filename = "scratch-\(timestamp).\(documentType.fileExtension)"

            // Ensure scratchpad folder exists
            guard let folder = ensureScratchpadFolder() else {
                showFolderError()
                return
            }

            // Save file
            fileURL = folder.appendingPathComponent(filename)
            do {
                try contentToUse.write(to: fileURL!, atomically: true, encoding: .utf8)
            } catch {
                showSaveError(error)
                return
            }
        }

        // Create and open document (with or without file URL)
        let document = OpenDocument(
            url: fileURL,
            text: contentToUse,
            documentType: documentType
        )
        document.hasUnsavedChanges = !autoSaveEnabled  // Unsaved if no file
        document.originalHash = contentToUse.hashValue
        document.needsRenamePrompt = autoSaveEnabled  // Only show badge if saved to disk

        // Carry smart paste info for banner display
        document.smartPasteAction = smartPasteAction
        document.smartPasteChanges = smartPasteChanges

        // Check if markdown content looks like ENV (suggest but don't auto-apply)
        if documentType == .markdown && DocumentType.looksLikeEnv(content: contentToUse) {
            document.suggestEnvExtension = true
        }

        openDocuments.append(document)
        selectedDocumentId = document.id

        // Refresh file browser if we created a file
        if autoSaveEnabled {
            NotificationCenter.default.post(name: .fileBrowserShouldRefresh, object: nil)
        }
    }

    private func showClipboardError() {
        let alert = NSAlert()
        alert.messageText = "No Text Content"
        alert.informativeText = "The clipboard doesn't contain any text content to paste."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    private func showFolderError() {
        let alert = NSAlert()
        alert.messageText = "Couldn't Create Scratchpad Folder"
        alert.informativeText = "Unable to create the scratchpad folder in your Documents directory. Please check your permissions."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    private func showSaveError(_ error: Error) {
        let alert = NSAlert()
        alert.messageText = "Couldn't Save File"
        alert.informativeText = "Failed to save the file: \(error.localizedDescription)"
        alert.alertStyle = .warning
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    private func showSaveError(_ error: Error, for url: URL) {
        let alert = NSAlert()
        alert.messageText = "Couldn't Save File"
        alert.informativeText = "Failed to save '\(url.lastPathComponent)': \(error.localizedDescription)"
        alert.alertStyle = .warning
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    /// Close a document - ALWAYS checks document.hasUnsavedChanges as single source of truth
    func closeDocument(id: UUID) {
        guard let document = document(byId: id) else { return }

        if document.hasUnsavedChanges {
            // Try immediate save if auto-save is on and document has a file path
            if AppSettings.shared.autoSaveEnabled && document.url != nil {
                saveDocument(id: id)
            }
            
            // Re-check after save attempt - document.hasUnsavedChanges is the single source of truth
            if document.hasUnsavedChanges {
                // Show warning dialog - save failed or auto-save is off
                unsavedChangesState.documentId = id
                unsavedChangesState.documentName = document.displayName
                unsavedChangesState.isPresented = true
                return
            }
        }

        // Safe to close - no unsaved changes
        forceCloseDocument(id: id)
    }
    
    /// Force close a document without checking for unsaved changes
    /// Used after user confirms in the unsaved changes dialog
    func forceCloseDocument(id: UUID) {
        guard let index = openDocuments.firstIndex(where: { $0.id == id }) else { return }

        fileReadOperations.removeValue(forKey: id)?.cancel()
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
    
    /// Handle "Save" action from unsaved changes dialog
    func handleUnsavedChangesSave() {
        guard let docId = unsavedChangesState.documentId else { return }
        unsavedChangesState.reset()

        guard let document = document(byId: docId), document.url != nil else {
            // No URL (unsaved scratchpad) — just close
            forceCloseDocument(id: docId)
            return
        }

        writeDocument(id: docId, closeAfter: true)
    }
    
    /// Handle "Don't Save" action from unsaved changes dialog
    func handleUnsavedChangesDontSave() {
        guard let docId = unsavedChangesState.documentId else { return }
        
        // Close without saving
        forceCloseDocument(id: docId)
        
        // Reset dialog state
        unsavedChangesState.reset()
    }
    
    /// Handle "Cancel" action from unsaved changes dialog
    func handleUnsavedChangesCancel() {
        unsavedChangesState.reset()
    }


    /// Close all open documents
    func closeAllDocuments() {
        fileReadOperations.values.forEach { $0.cancel() }
        fileReadOperations.removeAll()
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

    /// The single centralized method for writing document content to disk.
    /// The write is synchronous; watcher suppression remains active until a background
    /// post-write metadata snapshot establishes both tracking baselines on the main thread.
    @discardableResult
    func writeDocument(id: UUID, to url: URL? = nil, closeAfter: Bool = false, allowExternalOverwrite: Bool = false, completion: ((Bool) -> Void)? = nil) -> Bool {
        guard let document = document(byId: id) else {
            completion?(false)
            return false
        }
        guard let targetURL = url ?? document.url else {
            saveDocumentAs(id: id)
            completion?(false)
            return false
        }

        let textToSave = document.text
        FileWatcherService.shared.beginInternalSave(documentId: id)

        do {
            try textToSave.write(to: targetURL, atomically: true, encoding: .utf8)

            if url != nil {
                document.url = targetURL
                FileWatcherService.shared.startWatching(document: document)
            }
            document.hasUnsavedChanges = false
            if document.text == textToSave {
                document.originalHash = textToSave.hashValue
            }
            let baselineToken = UUID()
            document.saveBaselineRequestToken = baselineToken
            DispatchQueue.global(qos: .utility).async { [weak self, weak document] in
                let attributes = self?.getFileAttributes(url: targetURL)
                DispatchQueue.main.async {
                    defer { FileWatcherService.shared.endInternalSave(documentId: id) }
                    guard let document,
                          document.saveBaselineRequestToken == baselineToken,
                          document.url?.standardizedFileURL == targetURL.standardizedFileURL else { return }
                    let modDate = attributes?.0
                    let size = attributes?.1
                    document.lastKnownModificationDate = modDate
                    document.lastKnownFileSize = size
                    ExternalChangeReviewService.shared.noteHumanSaved(
                        document: document,
                        modificationDate: modDate,
                        size: size
                    )
                }
            }

            if closeAfter { forceCloseDocument(id: id) }
            completion?(true)
            return true
        } catch {
            document.hasUnsavedChanges = true
            FileWatcherService.shared.endInternalSave(documentId: id)
            if !closeAfter {
                showSaveError(error, for: targetURL)
            }
            if closeAfter { forceCloseDocument(id: id) }
            completion?(false)
            return false
        }
    }

    /// Save the specified document
    func saveDocument(id: UUID) {
        guard let document = document(byId: id) else { return }
        guard document.url != nil else {
            saveDocumentAs(id: id)
            return
        }
        writeDocument(id: id)
    }

    /// Save the document with a new name
    func saveDocumentAs(id: UUID) {
        guard let document = document(byId: id) else { return }

        let panel = NSSavePanel()
        switch document.documentType {
        case .markdown:
            if let mdType = UTType(filenameExtension: "md") {
                panel.allowedContentTypes = [mdType]
            }
        case .json, .jsonc:
            if let jsoncType = UTType(filenameExtension: "jsonc") {
                panel.allowedContentTypes = [.json, jsoncType]
            } else {
                panel.allowedContentTypes = [.json]
            }
        case .env:
            if let envType = UTType(filenameExtension: "env") {
                panel.allowedContentTypes = [envType, .plainText]
            } else {
                panel.allowedContentTypes = [.plainText]
            }
        case .text:
            // Allow saving with the original extension (if any) or any plain-text type.
            var types: [UTType] = []
            if let url = document.url,
               let existing = UTType(filenameExtension: url.pathExtension),
               existing != .data {
                types.append(existing)
            }
            types.append(.plainText)
            types.append(.sourceCode)
            panel.allowedContentTypes = types
        }
        panel.nameFieldStringValue = document.displayName

        panel.begin { [weak self] response in
            if response == .OK, let newURL = panel.url {
                self?.writeDocument(id: id, to: newURL)
            }
        }
    }

    // MARK: - External File Change Detection

    /// Get file attributes (modification date and size) for a URL
    func getFileAttributes(url: URL) -> (Date?, Int?)? {
        fileAttributesProvider(url)
    }

    private static func readFileAttributes(url: URL) -> (Date?, Int?)? {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path) else {
            return nil
        }
        let modDate = attrs[.modificationDate] as? Date
        let size = attrs[.size] as? Int
        return (modDate, size)
    }

    /// Check if a document's file has changed externally
    func checkFileChanged(document: OpenDocument) -> Bool {
        guard let url = document.url,
              let (modDate, size) = getFileAttributes(url: url) else {
            return false
        }

        if let lastMod = document.lastKnownModificationDate,
           let currentMod = modDate,
           currentMod > lastMod {
            return true
        }

        if let lastSize = document.lastKnownFileSize,
           let currentSize = size,
           currentSize != lastSize {
            return true
        }

        return false
    }

    /// Reload a document from disk, optionally preserving scroll position.
    /// Returns true if reload was successful.
    @discardableResult
    func reloadDocumentFromDisk(id: UUID, preserveScroll: Bool = true) -> Bool {
        guard let document = document(byId: id),
              let url = document.url else { return false }

        // Save scroll position if needed
        let savedScrollAnchor = preserveScroll ? document.scrollAnchor : nil
        let requestToken = UUID()
        document.reloadRequestToken = requestToken

        // Read file on background queue, update on main
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let data = try? Data(contentsOf: url),
                  let text = String(data: data, encoding: .utf8) else { return }
            let attributes = self?.getFileAttributes(url: url)

            DispatchQueue.main.async {
                guard document.reloadRequestToken == requestToken,
                      document.url?.standardizedFileURL == url.standardizedFileURL else { return }

                // Mark as reloading to suppress auto-save
                NotificationCenter.default.post(name: .documentWillReload, object: id)

                document.text = text
                document.originalHash = text.hashValue
                document.hasUnsavedChanges = false
                document.reloadToken = UUID()

                // Update file tracking
                if let (modDate, size) = attributes {
                    document.lastKnownModificationDate = modDate
                    document.lastKnownFileSize = size
                }

                // Restore scroll if requested
                if let anchor = savedScrollAnchor {
                    document.scrollAnchor = anchor
                }

                NotificationCenter.default.post(name: .documentDidReload, object: id)
            }
        }

        return true
    }

    /// Update file tracking attributes for a document (call after save or reload)
    func updateFileTracking(for document: OpenDocument) {
        guard let url = document.url else { return }
        let requestToken = UUID()
        document.fileTrackingRequestToken = requestToken
        DispatchQueue.global(qos: .utility).async { [weak self, weak document] in
            let attributes = self?.getFileAttributes(url: url)
            DispatchQueue.main.async {
                guard let document,
                      document.fileTrackingRequestToken == requestToken,
                      document.url?.standardizedFileURL == url.standardizedFileURL,
                      let (modDate, size) = attributes else { return }
                document.lastKnownModificationDate = modDate
                document.lastKnownFileSize = size
            }
        }
    }
}

/// Represents an open document
@Observable
class OpenDocument: Identifiable {
    let id: UUID
    var url: URL?
    var text: String
    var documentType: DocumentType
    var hasUnsavedChanges: Bool = false
    var originalHash: Int
    var isLoading: Bool = false
    var loadError: String?
    var loadToken: UUID = UUID()
    var isRenderMode: Bool = AppSettings.shared.markdownPreviewMode

    /// Track file modification date for external change detection
    var lastKnownModificationDate: Date?
    /// Track file size for external change detection
    var lastKnownFileSize: Int?
    var scrollSourceLine: Int = 0
    /// Sub-line precision scroll anchor: (sourceLine, offsetWithinLine)
    /// offsetWithinLine is 0.0 at top of line, 1.0 at bottom
    var scrollAnchor: (sourceLine: Int, offsetWithinLine: CGFloat) = (1, 0)
    /// Fallback scroll percentage (0.0 = top, 1.0 = bottom) used when line-based capture fails
    var scrollPercentage: CGFloat = 0
    /// Changes whenever the document is reloaded from disk to force editor refreshes.
    var reloadToken: UUID = UUID()
    /// Tracks the latest reload request to prevent stale reloads from overwriting newer content.
    var reloadRequestToken: UUID = UUID()
    var fileTrackingRequestToken: UUID = UUID()
    var fileChangeCheckToken: UUID = UUID()
    var saveBaselineRequestToken: UUID = UUID()
    var needsRenamePrompt: Bool = false
    var suggestEnvExtension: Bool = false
    
    /// Smart paste info for clipboard-created documents (shown as banner on first appear)
    var smartPasteAction: String? = nil
    var smartPasteChanges: [String]? = nil
    
    /// Track security-scoped resource access for files opened from bookmarks
    var securityScopedURL: URL?

    var displayName: String {
        if let url = url {
            return url.lastPathComponent
        }
        return "Untitled.\(documentType.fileExtension)"
    }

    // MARK: - Outline State

    /// Cached headings extracted from the document text
    var headings: [HeadingItem] = []
    /// Whether the outline panel is visible for this document
    var outlineVisible: Bool = false
    /// Whether the user explicitly closed the outline (prevents auto-open)
    var outlineManuallyDismissed: Bool = false

    private var _headingsTextHash: Int?

    /// Recompute headings if the text has changed (hash-guarded)
    func updateHeadings() {
        let currentHash = text.hashValue
        guard _headingsTextHash != currentHash else { return }
        _headingsTextHash = currentHash
        headings = HeadingExtractor.extractHeadings(from: text)
    }

    // Memoized token estimation - invalidated on text change
    private var _cachedTokenCount: Int?
    private var _tokenCountTextHash: Int?

    var estimatedTokenCount: Int {
        let currentHash = text.hashValue
        if let cached = _cachedTokenCount, _tokenCountTextHash == currentHash {
            return cached
        }
        let count = TokenEstimator.estimate(text)
        _cachedTokenCount = count
        _tokenCountTextHash = currentHash
        return count
    }

    init(url: URL?, text: String, documentType: DocumentType) {
        let id = UUID()
        self.id = id
        self.url = url
        self.text = text
        self.documentType = documentType
        self.originalHash = text.hashValue
    }
    
    deinit {
        // Release security-scoped resource access when document is closed
        if let securityURL = securityScopedURL {
            securityURL.stopAccessingSecurityScopedResource()
        }
    }

    /// Unified toggle for Read/Raw mode with proper scroll preservation
    func toggleRenderMode() {
        guard documentType == .markdown else { return }

        // 1. Capture from current view (scoped by mode)
        NotificationCenter.default.post(
            name: .captureScrollPosition,
            object: id,
            userInfo: ["captureMode": isRenderMode ? "read" : "raw"]
        )

        // Store anchor before toggle (capture is synchronous)
        let capturedAnchor = scrollAnchor
        let capturedPercentage = scrollPercentage

        // 2. Toggle immediately (notifications are synchronous)
        isRenderMode.toggle()
        AppSettings.shared.markdownPreviewMode = isRenderMode

        // 3. Focus editor if switching to Raw - pass scroll anchor for sub-line precision
        // Delay to allow SyntaxTextView to mount and lay out content
        if !isRenderMode {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
                guard let self = self else { return }
                NotificationCenter.default.post(
                    name: .focusEditor,
                    object: self.id,
                    userInfo: [
                        "sourceLine": capturedAnchor.sourceLine,
                        "offsetWithinLine": capturedAnchor.offsetWithinLine,
                        "scrollPercentage": capturedPercentage
                    ]
                )

                // Reset scroll anchor after mode switch completes (allow time for fade-in)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                    self?.scrollAnchor = (sourceLine: 1, offsetWithinLine: 0)
                }
            }
        }
    }

    func updateText(_ newText: String) {
        if isLoading {
            isLoading = false
        }
        text = newText
        hasUnsavedChanges = text.hashValue != originalHash
    }
}
