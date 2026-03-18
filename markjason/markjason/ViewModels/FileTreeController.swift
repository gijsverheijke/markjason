import SwiftUI
import AppKit
import os.log

private let ftcLogger = Logger(subsystem: "com.markjason", category: "FileTreeController")

/// Manages file tree state and operations for the sidebar browser
@Observable
class FileTreeController {
    /// Reference to the active controller for DocumentManager to access
    static var shared: FileTreeController?

    // MARK: - Tree State
    var rootNode: FileTreeNode?
    private(set) var currentFolderURL: URL?

    /// Get the target folder for new file creation (current folder)
    var targetFolderForNewFile: URL? {
        currentFolderURL
    }

    // MARK: - Loading State
    var isLoading: Bool = false
    /// Pending refresh requested while a load was already in flight
    private var needsRefreshAfterLoad: Bool = false

    // MARK: - Delete Confirmation
    var showDeleteConfirmation: Bool = false
    var nodeToDelete: FileTreeNode?

    // MARK: - Folder Creation State
    var isCreatingFolder: Bool = false
    var pendingFolderName: String = ""
    var folderCreationError: String?

    // MARK: - Private State
    private var securityScopedAccess: Bool = false
    private var securityScopedURL: URL?
    private var refreshObserver: NSObjectProtocol?
    private var folderLoadToken: UUID = UUID()

    init() {
        let ptr = String(describing: Unmanaged.passUnretained(self).toOpaque())
        ftcLogger.info("FileTreeController.init() — \(ptr, privacy: .public)")
        FileTreeController.shared = self
        setupRefreshObserver()
        setupFolderWatcher()
    }

    private func setupRefreshObserver() {
        refreshObserver = NotificationCenter.default.addObserver(
            forName: .fileBrowserShouldRefresh,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refresh()
        }
    }

    private func setupFolderWatcher() {
        FolderWatcherService.shared.onDirectoryChanged = { [weak self] in
            let alive = self != nil
            ftcLogger.info("onDirectoryChanged fired, self alive=\(alive)")
            self?.refresh()
        }
        FolderWatcherService.shared.onDirectoryGone = { [weak self] in
            let alive = self != nil
            ftcLogger.info("onDirectoryGone fired, self alive=\(alive)")
            self?.closeFolder()
        }
    }

    deinit {
        let ptr = String(describing: Unmanaged.passUnretained(self).toOpaque())
        ftcLogger.info("FileTreeController.deinit() — \(ptr, privacy: .public)")
        if let observer = refreshObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        stopAccessingSecurityScopedResource()
    }

    // MARK: - Folder Operations

    func openFolderPicker() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.message = "Select a folder to browse"
        panel.prompt = "Open"
        panel.directoryURL = currentFolderURL ?? FileManager.default.homeDirectoryForCurrentUser

        panel.begin { [weak self] response in
            if response == .OK, let url = panel.url {
                self?.openFolder(url)
            }
        }
    }

    /// Open folder picker from home view, then start folder creation
    func openFolderPickerThenCreateFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.message = "Select a folder where you want to create a new folder"
        panel.prompt = "Select"
        panel.directoryURL = FileManager.default.homeDirectoryForCurrentUser

        panel.begin { [weak self] response in
            if response == .OK, let url = panel.url {
                self?.openFolder(url)
                // After opening the folder, begin inline folder creation
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    self?.beginFolderCreation()
                }
            }
        }
    }

    func openFolder(_ url: URL) {
        if let scopedURL = securityScopedURL, url.path.hasPrefix(scopedURL.path) {
            // Keep existing security scope for subfolders
        } else {
            stopAccessingSecurityScopedResource()
            securityScopedAccess = url.startAccessingSecurityScopedResource()
            securityScopedURL = securityScopedAccess ? url : nil
        }

        currentFolderURL = url
        folderLoadToken = UUID()

        SidebarStore.shared.addRecent(url: url, isDirectory: true)

        // Save bookmark for future access
        try? FolderBookmarkStore.shared.addBookmark(for: url)

        loadFolder(url)
        FolderWatcherService.shared.startWatching(url: url)
        // Re-wire callbacks in case stopWatching cleared them (e.g. folder-gone event)
        setupFolderWatcher()

        // Notify that a folder was opened (so sidebar auto-opens)
        NotificationCenter.default.post(name: .folderOpened, object: url)
    }

    func closeFolder() {
        FolderWatcherService.shared.stopWatching(clearCallbacks: true)
        stopAccessingSecurityScopedResource()
        rootNode = nil
        currentFolderURL = nil
    }

    /// Called when a file is opened externally - navigates to show that file
    func refresh() {
        ftcLogger.info("refresh() called, currentFolderURL=\(self.currentFolderURL?.path ?? "nil", privacy: .public), isLoading=\(self.isLoading)")
        guard let url = currentFolderURL else {
            ftcLogger.info("refresh() bailed: currentFolderURL is nil")
            return
        }
        // Coalesce: if a load is already in flight, mark pending instead of starting another
        if isLoading {
            ftcLogger.info("refresh() deferred: isLoading=true, setting needsRefreshAfterLoad")
            needsRefreshAfterLoad = true
            return
        }
        loadFolder(url)
    }

    // MARK: - File Operations

    /// Create a new file of the specified type in the given folder
    func createFile(type: DocumentType, inFolder folderURL: URL) {
        let ext = type.fileExtension
        var filename = "Untitled.\(ext)"
        var counter = 1
        var fileURL = folderURL.appendingPathComponent(filename)

        // Find unique filename
        while FileManager.default.fileExists(atPath: fileURL.path) {
            filename = "Untitled \(counter).\(ext)"
            fileURL = folderURL.appendingPathComponent(filename)
            counter += 1
        }

        // Create file with initial content
        let initialContent: String
        switch type {
        case .markdown:
            initialContent = "# "
        case .json:
            initialContent = "{}"
        case .env:
            initialContent = ""
        }
        do {
            try initialContent.write(to: fileURL, atomically: true, encoding: .utf8)
            refresh()

            // Open the new file in the editor
            DocumentManager.shared.openDocument(at: fileURL)

            // Start rename so user can name it
            if let doc = DocumentManager.shared.openDocuments.first(where: { $0.url == fileURL }) {
                DocumentManager.shared.startRename(document: doc)
            }
        } catch {
            return
        }
    }

    /// Create a new folder in the given parent folder
    func createFolder(inFolder parentURL: URL) {
        var folderName = "New Folder"
        var counter = 1
        var folderURL = parentURL.appendingPathComponent(folderName)

        // Find unique folder name
        while FileManager.default.fileExists(atPath: folderURL.path) {
            folderName = "New Folder \(counter)"
            folderURL = parentURL.appendingPathComponent(folderName)
            counter += 1
        }

        do {
            try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: false)
            refresh()
        } catch {
            return
        }
    }

    /// Request to delete a node (shows confirmation)
    func requestDelete(node: FileTreeNode) {
        nodeToDelete = node
        showDeleteConfirmation = true
    }

    /// Confirm and execute deletion
    func confirmDelete() {
        guard let node = nodeToDelete else { return }

        do {
            // Close the document if it's open
            if !node.isDirectory {
                if let doc = DocumentManager.shared.openDocuments.first(where: { $0.url == node.url }) {
                    DocumentManager.shared.closeDocument(id: doc.id)
                }
            }

            // Move to trash instead of permanent delete
            try FileManager.default.trashItem(at: node.url, resultingItemURL: nil)
            refresh()
        } catch {
            return
        }

        nodeToDelete = nil
        showDeleteConfirmation = false
    }

    /// Cancel deletion
    func cancelDelete() {
        nodeToDelete = nil
        showDeleteConfirmation = false
    }

    // MARK: - Inline Folder Creation

    /// Begin inline folder creation in the current folder
    func beginFolderCreation() {
        guard currentFolderURL != nil else { return }
        pendingFolderName = "New Folder"
        folderCreationError = nil
        isCreatingFolder = true
    }

    /// Validate the pending folder name
    /// Returns an error message if invalid, nil if valid
    private func validateFolderName(_ name: String) -> String? {
        // Check for empty name
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        if trimmedName.isEmpty {
            return "Folder name cannot be empty"
        }

        // Check for invalid characters
        if trimmedName.contains("/") || trimmedName.contains(":") {
            return "Name contains invalid characters"
        }

        // Check for name collision
        guard let parentURL = currentFolderURL else { return nil }
        let folderURL = parentURL.appendingPathComponent(trimmedName)
        if FileManager.default.fileExists(atPath: folderURL.path) {
            return "A folder with this name already exists"
        }

        return nil
    }

    /// Confirm folder creation with the current pending name
    func confirmFolderCreation() {
        let trimmedName = pendingFolderName.trimmingCharacters(in: .whitespaces)

        // Validate
        if let error = validateFolderName(trimmedName) {
            folderCreationError = error
            return
        }

        guard let parentURL = currentFolderURL else {
            cancelFolderCreation()
            return
        }

        let folderURL = parentURL.appendingPathComponent(trimmedName)

        do {
            try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: false)
            SidebarStore.shared.addRecent(url: folderURL, isDirectory: true)
            cancelFolderCreation()
            refresh()
        } catch {
            folderCreationError = "Failed to create folder"
        }
    }

    /// Cancel folder creation
    func cancelFolderCreation() {
        isCreatingFolder = false
        pendingFolderName = ""
        folderCreationError = nil
    }

    /// Move a file or folder to a new location
    func moveItem(from sourceURL: URL, to destinationFolderURL: URL) {
        let filename = sourceURL.lastPathComponent
        let destinationURL = destinationFolderURL.appendingPathComponent(filename)

        // Don't move to same location
        if sourceURL.deletingLastPathComponent() == destinationFolderURL {
            return
        }

        // Check if destination already exists
        if FileManager.default.fileExists(atPath: destinationURL.path) {
            return
        }

        do {
            try FileManager.default.moveItem(at: sourceURL, to: destinationURL)

            // Update any open document's URL
            if let doc = DocumentManager.shared.openDocuments.first(where: { $0.url == sourceURL }) {
                doc.url = destinationURL
            }

            refresh()
        } catch {
            return
        }
    }

    // MARK: - Private Methods

    private func loadFolder(_ url: URL) {
        isLoading = true
        needsRefreshAfterLoad = false
        let token = folderLoadToken
        ftcLogger.info("loadFolder: starting, token=\(token.uuidString.prefix(8), privacy: .public)")

        // Load tree on background queue
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let node = FileTreeNode(url: url)
            node.loadChildrenIfNeeded()
            let childCount = node.children?.count ?? -1
            ftcLogger.info("loadFolder: background done, children=\(childCount)")

            DispatchQueue.main.async {
                guard let self = self else {
                    ftcLogger.info("loadFolder: self is nil, aborting")
                    return
                }
                guard self.folderLoadToken == token else {
                    ftcLogger.info("loadFolder: token mismatch (current=\(self.folderLoadToken.uuidString.prefix(8), privacy: .public) vs captured=\(token.uuidString.prefix(8), privacy: .public)), aborting")
                    return
                }
                ftcLogger.info("loadFolder: updating rootNode, children=\(childCount)")
                self.rootNode = node
                self.isLoading = false
                // If a refresh was requested while loading, run it now
                if self.needsRefreshAfterLoad {
                    ftcLogger.info("loadFolder: needsRefreshAfterLoad=true, reloading")
                    self.needsRefreshAfterLoad = false
                    self.loadFolder(url)
                }
            }
        }
    }

    private func stopAccessingSecurityScopedResource() {
        if securityScopedAccess, let url = securityScopedURL {
            url.stopAccessingSecurityScopedResource()
            securityScopedAccess = false
        }
        securityScopedURL = nil
    }
}
