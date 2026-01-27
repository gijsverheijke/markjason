import SwiftUI
import AppKit

/// Manages file tree state and operations for the NSOutlineView-based file browser
@Observable
class FileTreeController {
    /// Weak reference to the active controller for DocumentManager to access
    static weak var shared: FileTreeController?

    // MARK: - Tree State
    var rootNode: FileTreeNode?
    private(set) var currentFolderURL: URL?

    // MARK: - Selection (bound to SwiftUI via OutlineViewWrapper)
    var selectedURL: URL?

    /// Currently selected/last-clicked folder for new file creation
    var selectedFolderURL: URL?

    /// Get the target folder for new file creation (selected folder or root)
    var targetFolderForNewFile: URL? {
        selectedFolderURL ?? currentFolderURL
    }

    // MARK: - Loading State
    var isLoading: Bool = false
    var errorMessage: String?

    /// Counter that increments when the tree needs to be reloaded (used by OutlineViewWrapper)
    var refreshCounter: Int = 0

    // MARK: - Delete Confirmation
    var showDeleteConfirmation: Bool = false
    var nodeToDelete: FileTreeNode?

    // MARK: - Private State
    private var fileWatcher: FileWatcher?
    private var securityScopedAccess: Bool = false
    private var refreshObserver: NSObjectProtocol?

    // MARK: - Weak reference to outline view for operations
    weak var outlineView: NSOutlineView?

    init() {
        FileTreeController.shared = self
        loadInitialFolder()
        setupRefreshObserver()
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

    deinit {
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

    func openFolder(_ url: URL) {
        stopAccessingSecurityScopedResource()

        // Start security-scoped access
        securityScopedAccess = url.startAccessingSecurityScopedResource()

        currentFolderURL = url
        saveLastOpenedFolder(url)

        // Save bookmark for future access
        try? FolderBookmarkStore.shared.addBookmark(for: url)

        loadFolder(url)
        startWatching(url)

        // Notify that a folder was opened (so sidebar auto-opens)
        NotificationCenter.default.post(name: .folderOpened, object: url)
    }

    func closeFolder() {
        stopAccessingSecurityScopedResource()
        rootNode = nil
        currentFolderURL = nil
        fileWatcher = nil
        selectedFolderURL = nil
        clearLastOpenedFolder()
    }

    /// Whether we can navigate up one level from the current folder
    var canGoUp: Bool {
        guard let url = currentFolderURL else { return false }
        let parent = url.deletingLastPathComponent()
        return parent.path != url.path && FileManager.default.fileExists(atPath: parent.path)
    }

    /// Navigate up one level in the folder tree
    func goUpOneLevel() {
        guard let url = currentFolderURL else { return }
        let parentURL = url.deletingLastPathComponent()
        guard parentURL.path != url.path else { return }

        // Check if we can access the parent directory
        let fileManager = FileManager.default
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: parentURL.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            return
        }

        // Try to read the parent directory to verify access
        if (try? fileManager.contentsOfDirectory(at: parentURL, includingPropertiesForKeys: nil)) == nil {
            // Can't read parent directory - need to request access via file picker
            errorMessage = "Cannot access parent folder. Please select it manually."

            let panel = NSOpenPanel()
            panel.canChooseFiles = false
            panel.canChooseDirectories = true
            panel.allowsMultipleSelection = false
            panel.message = "Select the parent folder to navigate"
            panel.prompt = "Open"
            panel.directoryURL = parentURL

            panel.begin { [weak self] response in
                if response == .OK, let selectedURL = panel.url {
                    self?.openFolder(selectedURL)
                }
            }
            return
        }

        openFolder(parentURL)
    }

    /// Called when a file is opened externally - navigates to show that file
    func revealFile(at fileURL: URL) {
        let parentURL = fileURL.deletingLastPathComponent()

        // If we already have this folder open, just expand to show the file
        if let currentFolder = currentFolderURL {
            if parentURL.path.hasPrefix(currentFolder.path) || currentFolder.path.hasPrefix(parentURL.path) {
                expandPathToFile(fileURL)
                return
            }
        }

        // Otherwise, open the parent folder
        openFolder(parentURL)
    }

    private func expandPathToFile(_ fileURL: URL) {
        guard let rootNode = rootNode, let currentFolder = currentFolderURL, let outlineView = outlineView else { return }

        // Build path components from root to file
        var pathComponents: [String] = []
        var url = fileURL.deletingLastPathComponent()

        while url.path != currentFolder.path && url.path.count > currentFolder.path.count {
            pathComponents.insert(url.lastPathComponent, at: 0)
            url = url.deletingLastPathComponent()
        }

        // Expand each folder in the path
        var currentNode = rootNode
        currentNode.loadChildrenIfNeeded()

        for component in pathComponents {
            if let children = currentNode.children,
               let nextNode = children.first(where: { $0.name == component && $0.isDirectory }) {
                outlineView.expandItem(nextNode)
                currentNode = nextNode
            } else {
                break
            }
        }
    }

    func refresh() {
        guard currentFolderURL != nil else { return }

        // Store expansion state before reload
        let expandedPaths = captureExpansionState()

        // Reload tree
        rootNode?.reloadChildren()

        // Increment counter to trigger OutlineViewWrapper update
        refreshCounter += 1

        // Restore expansion state
        DispatchQueue.main.async { [weak self] in
            self?.restoreExpansionState(expandedPaths)
        }
    }

    private func captureExpansionState() -> Set<String> {
        guard let outlineView = outlineView, let rootNode = rootNode else { return [] }

        var expandedPaths = Set<String>()

        func captureExpanded(_ node: FileTreeNode) {
            if outlineView.isItemExpanded(node) {
                expandedPaths.insert(node.persistentID)
                for child in node.children ?? [] where child.isDirectory {
                    captureExpanded(child)
                }
            }
        }

        for child in rootNode.children ?? [] {
            captureExpanded(child)
        }

        return expandedPaths
    }

    private func restoreExpansionState(_ expandedPaths: Set<String>) {
        guard let outlineView = outlineView, let rootNode = rootNode else { return }

        func restoreExpanded(_ node: FileTreeNode) {
            if expandedPaths.contains(node.persistentID) {
                outlineView.expandItem(node)
                for child in node.children ?? [] where child.isDirectory {
                    restoreExpanded(child)
                }
            }
        }

        for child in rootNode.children ?? [] {
            restoreExpanded(child)
        }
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
            errorMessage = "Failed to create file: \(error.localizedDescription)"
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
            errorMessage = "Failed to create folder: \(error.localizedDescription)"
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
            errorMessage = "Failed to delete: \(error.localizedDescription)"
        }

        nodeToDelete = nil
        showDeleteConfirmation = false
    }

    /// Cancel deletion
    func cancelDelete() {
        nodeToDelete = nil
        showDeleteConfirmation = false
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
            errorMessage = "A file with this name already exists in the destination"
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
            errorMessage = "Failed to move: \(error.localizedDescription)"
        }
    }

    // MARK: - Private Methods

    private func loadInitialFolder() {
        // First, try to restore from security-scoped bookmarks
        let savedPath = UserDefaults.standard.string(forKey: "lastOpenedFolderPath")

        for bookmark in FolderBookmarkStore.shared.bookmarks {
            if let url = bookmark.resolveURL() {
                if savedPath == nil || url.path == savedPath {
                    openFolder(url)
                    return
                }
            }
        }

        // If saved path didn't match any bookmark, try any available bookmark
        for bookmark in FolderBookmarkStore.shared.bookmarks {
            if let url = bookmark.resolveURL() {
                openFolder(url)
                return
            }
        }

        // Default: Open home directory
        let homeURL = FileManager.default.homeDirectoryForCurrentUser
        openFolder(homeURL)
    }

    private func saveLastOpenedFolder(_ url: URL) {
        UserDefaults.standard.set(url.path, forKey: "lastOpenedFolderPath")
    }

    private func clearLastOpenedFolder() {
        UserDefaults.standard.removeObject(forKey: "lastOpenedFolderPath")
    }

    private func loadFolder(_ url: URL) {
        isLoading = true
        errorMessage = nil

        let node = FileTreeNode(url: url)
        node.loadChildrenIfNeeded()

        rootNode = node
        isLoading = false
    }

    private func startWatching(_ url: URL) {
        fileWatcher = FileWatcher(url: url) { [weak self] in
            self?.refresh()
        }
    }

    private func stopAccessingSecurityScopedResource() {
        if securityScopedAccess, let url = currentFolderURL {
            url.stopAccessingSecurityScopedResource()
            securityScopedAccess = false
        }
    }
}
