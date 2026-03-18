import SwiftUI
import AppKit
import UniformTypeIdentifiers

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

    /// Strip quarantine xattr from downloaded files to avoid Gatekeeper warnings
    private func stripQuarantine(from url: URL) {
        try? (url as NSURL).setResourceValue(nil, forKey: URLResourceKey(rawValue: "NSURLQuarantinePropertiesKey"))
    }

    /// Open a document from URL
    func openDocument(at url: URL) {
        // Check if already open
        if let existing = openDocuments.first(where: { $0.url == url }) {
            selectedDocumentId = existing.id
            return
        }

        SidebarStore.shared.addRecent(url: url, isDirectory: false)
        let didStartAccessing = url.startAccessingSecurityScopedResource()

        // Create placeholder document immediately for responsive UI
        let documentType = DocumentType.from(url: url)
        let document = OpenDocument(
            url: url,
            text: "",
            documentType: documentType
        )
        document.isLoading = true
        document.loadToken = UUID()
        let loadToken = document.loadToken
        
        // Keep security-scoped access for the lifetime of the document (needed for saving)
        if didStartAccessing {
            document.securityScopedURL = url
        }

        openDocuments.append(document)
        selectedDocumentId = document.id

        // Strip quarantine attribute from downloaded files (only on initial open, not reload)
        stripQuarantine(from: url)

        // Read file content on background queue
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let data = try? Data(contentsOf: url),
                  let text = String(data: data, encoding: .utf8) else {
                DispatchQueue.main.async {
                    print("Failed to read file: \(url)")
                    document.isLoading = false
                    // Only release if we failed - otherwise keep for saving
                    if didStartAccessing {
                        document.securityScopedURL = nil
                        url.stopAccessingSecurityScopedResource()
                    }
                }
                return
            }

            DispatchQueue.main.async { [weak self] in
                guard document.loadToken == loadToken else { return }
                if document.isLoading && !document.hasUnsavedChanges {
                    document.text = text
                    document.originalHash = text.hashValue
                }
                document.isLoading = false

                // Set initial file tracking values for external change detection
                self?.updateFileTracking(for: document)

                // Start file watcher if this is the selected document
                if self?.selectedDocumentId == document.id {
                    FileWatcherService.shared.startWatching(document: document)
                }

                // DON'T release security access here - we need it for saving!
                // It will be released in OpenDocument.deinit when the tab is closed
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
        fileNamingState.filename = "Untitled"
        fileNamingState.folderURL = folder
        fileNamingState.targetFolderURL = folder  // Initialize target to allow changing location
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
        fileNamingState.selectedType = document.documentType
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

        // Use targetFolderURL (which user can change), fallback to folderURL, then default
        let folder = fileNamingState.targetFolderURL ?? fileNamingState.folderURL ?? defaultDocumentsURL()
        let ext = type.fileExtension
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

        // Validate filename
        if let error = validateFilename(newFilename) {
            fileNamingState.errorMessage = error
            return
        }

        // Determine target folder (original or new location)
        let originalFolder = oldURL.deletingLastPathComponent()
        let targetFolder = fileNamingState.targetFolderURL ?? originalFolder
        
        // Use selected type from dialog if available, otherwise preserve original extension
        let newType = fileNamingState.selectedType ?? document.documentType
        let ext = newType.fileExtension
        let fullFilename = "\(newFilename).\(ext)"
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
        if documentType == .json {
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

        guard let document = document(byId: docId), let url = document.url else {
            // No URL (unsaved scratchpad) — just close
            forceCloseDocument(id: docId)
            return
        }

        let textToSave = document.text
        document.saveVersion += 1
        let capturedVersion = document.saveVersion
        FileWatcherService.shared.beginInternalSave(documentId: docId)

        // Capture document strongly so it stays alive until the write completes,
        // even after forceCloseDocument removes it from openDocuments.
        document.saveQueue.async { [weak self] in
            do {
                try textToSave.write(to: url, atomically: true, encoding: .utf8)
                DispatchQueue.main.async {
                    guard document.saveVersion == capturedVersion else {
                        FileWatcherService.shared.endInternalSave(documentId: docId)
                        self?.forceCloseDocument(id: docId)
                        return
                    }
                    document.hasUnsavedChanges = false
                    document.originalHash = textToSave.hashValue
                    self?.updateFileTracking(for: document)
                    FileWatcherService.shared.endInternalSave(documentId: docId)
                    self?.forceCloseDocument(id: docId)
                }
            } catch {
                DispatchQueue.main.async {
                    // Save failed — close anyway since user explicitly chose save+close
                    FileWatcherService.shared.endInternalSave(documentId: docId)
                    self?.forceCloseDocument(id: docId)
                }
            }
        }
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
        guard let document = document(byId: id) else { return }

        guard let url = document.url else {
            saveDocumentAs(id: id)
            return
        }

        let textToSave = document.text
        document.saveVersion += 1
        let capturedVersion = document.saveVersion
        FileWatcherService.shared.beginInternalSave(documentId: id)

        document.saveQueue.async { [weak self] in
            do {
                try textToSave.write(to: url, atomically: true, encoding: .utf8)
                DispatchQueue.main.async {
                    guard document.saveVersion == capturedVersion else {
                        FileWatcherService.shared.endInternalSave(documentId: id)
                        return
                    }
                    document.hasUnsavedChanges = false
                    if document.text == textToSave {
                        document.originalHash = textToSave.hashValue
                    }
                    self?.updateFileTracking(for: document)
                    FileWatcherService.shared.endInternalSave(documentId: id)
                }
            } catch {
                DispatchQueue.main.async {
                    document.hasUnsavedChanges = true
                    self?.showSaveError(error, for: url)
                    FileWatcherService.shared.endInternalSave(documentId: id)
                }
            }
        }
    }

    /// Save the document with a new name
    func saveDocumentAs(id: UUID) {
        guard let document = document(byId: id) else { return }

        let panel = NSSavePanel()
        if document.documentType == .markdown {
            if let mdType = UTType(filenameExtension: "md") {
                panel.allowedContentTypes = [mdType]
            }
        } else {
            panel.allowedContentTypes = [.json]
        }
        panel.nameFieldStringValue = document.displayName

        panel.begin { [weak self] response in
            if response == .OK, let newURL = panel.url {
                let textToSave = document.text
                // Do NOT update document.url until write succeeds — avoids pointing to a non-existent file on failure
                document.saveVersion += 1
                let capturedVersion = document.saveVersion
                FileWatcherService.shared.beginInternalSave(documentId: id)

                document.saveQueue.async { [weak self] in
                    do {
                        try textToSave.write(to: newURL, atomically: true, encoding: .utf8)
                        DispatchQueue.main.async {
                            guard document.saveVersion == capturedVersion else {
                                FileWatcherService.shared.endInternalSave(documentId: id)
                                return
                            }
                            // Only update URL and state after successful write
                            document.url = newURL
                            document.hasUnsavedChanges = false
                            if document.text == textToSave {
                                document.originalHash = textToSave.hashValue
                            }
                            self?.updateFileTracking(for: document)
                            FileWatcherService.shared.endInternalSave(documentId: id)
                        }
                    } catch {
                        DispatchQueue.main.async {
                            document.hasUnsavedChanges = true
                            self?.showSaveError(error, for: newURL)
                            FileWatcherService.shared.endInternalSave(documentId: id)
                        }
                    }
                }
            }
        }
    }

    // MARK: - External File Change Detection

    /// Get file attributes (modification date and size) for a URL
    func getFileAttributes(url: URL) -> (Date?, Int?)? {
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

            DispatchQueue.main.async {
                guard document.reloadRequestToken == requestToken else { return }

                // Mark as reloading to suppress auto-save
                NotificationCenter.default.post(name: .documentWillReload, object: id)

                document.text = text
                document.originalHash = text.hashValue
                document.hasUnsavedChanges = false
                document.reloadToken = UUID()

                // Update file tracking
                if let (modDate, size) = self?.getFileAttributes(url: url) {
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
        guard let url = document.url,
              let (modDate, size) = getFileAttributes(url: url) else { return }
        document.lastKnownModificationDate = modDate
        document.lastKnownFileSize = size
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
        } else {
            return "Untitled.\(documentType == .markdown ? "md" : "json")"
        }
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

    /// Serial queue for serialized background writes — prevents stale saves from overwriting newer content
    @ObservationIgnored let saveQueue: DispatchQueue
    /// Monotonically-increasing version incremented before every save; checked after write to skip stale state updates
    @ObservationIgnored var saveVersion: Int = 0

    init(url: URL?, text: String, documentType: DocumentType) {
        let id = UUID()
        self.id = id
        self.saveQueue = DispatchQueue(label: "com.markjason.save.\(id.uuidString)", qos: .userInitiated)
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
