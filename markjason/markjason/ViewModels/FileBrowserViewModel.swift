import SwiftUI
import AppKit

@Observable
class FileBrowserViewModel {
    /// Weak reference to the active view model for DocumentManager to access
    static weak var shared: FileBrowserViewModel?

    var rootItem: FileItem?
    var isLoading: Bool = false
    var errorMessage: String?

    /// Tracks which folders are expanded by their URL (persists across reloads)
    var expandedFolderURLs: Set<URL> = []

    /// Currently selected/last-clicked folder for new file creation
    var selectedFolderURL: URL?

    /// Get the target folder for new file creation (selected folder or root)
    var targetFolderForNewFile: URL? {
        selectedFolderURL ?? currentFolderURL
    }

    // Delete confirmation state
    var showDeleteConfirmation: Bool = false
    var itemToDelete: FileItem?

    private var fileWatcher: FileWatcher?
    private(set) var currentFolderURL: URL?
    private var securityScopedAccess: Bool = false
    private var refreshObserver: NSObjectProtocol?

    init() {
        FileBrowserViewModel.shared = self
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

    /// Called when a file is opened externally - navigates to show that file
    func revealFile(at fileURL: URL) {
        let parentURL = fileURL.deletingLastPathComponent()

        // If we already have this folder open, just expand to show the file
        if let currentFolder = currentFolderURL {
            if parentURL.path.hasPrefix(currentFolder.path) || currentFolder.path.hasPrefix(parentURL.path) {
                // Expand the path to the file
                expandPathToFile(fileURL)
                return
            }
        }

        // Otherwise, open the parent folder
        openFolder(parentURL)
    }

    func toggleExpanded(_ item: FileItem) {
        if item.isExpanded {
            expandedFolderURLs.remove(item.url)
            item.isExpanded = false
        } else {
            expandedFolderURLs.insert(item.url)
            item.isExpanded = true
            item.loadChildren()
        }
    }

    /// Restores expansion state for an item and its children after a reload
    func restoreExpansionState(for item: FileItem) {
        guard item.isDirectory else { return }
        if expandedFolderURLs.contains(item.url) {
            item.isExpanded = true
            item.loadChildren()
            for child in (item.children ?? []) where child.isDirectory {
                restoreExpansionState(for: child)
            }
        }
    }

    func refresh() {
        guard currentFolderURL != nil else { return }
        rootItem?.reloadChildren()
        if let root = rootItem {
            restoreExpansionState(for: root)
        }
    }

    func closeFolder() {
        stopAccessingSecurityScopedResource()
        rootItem = nil
        currentFolderURL = nil
        fileWatcher = nil
        expandedFolderURLs.removeAll()
        selectedFolderURL = nil
        clearLastOpenedFolder()
    }

    /// Whether we can navigate up one level from the current folder
    var canGoUp: Bool {
        guard let url = currentFolderURL else { return false }
        let parent = url.deletingLastPathComponent()
        // Can go up if parent is different and exists
        return parent.path != url.path && FileManager.default.fileExists(atPath: parent.path)
    }

    /// Navigate up one level in the folder tree
    func goUpOneLevel() {
        guard let url = currentFolderURL else { return }
        let parentURL = url.deletingLastPathComponent()
        guard parentURL.path != url.path else { return }
        
        // Clear current state first to force view update
        let previousRoot = rootItem
        rootItem = nil
        isLoading = true
        
        // Small delay to ensure UI updates before loading new content
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            
            // Check if we can access the parent directory
            let fileManager = FileManager.default
            var isDirectory: ObjCBool = false
            guard fileManager.fileExists(atPath: parentURL.path, isDirectory: &isDirectory),
                  isDirectory.boolValue else {
                // Parent doesn't exist or isn't a directory - restore previous state
                self.rootItem = previousRoot
                self.isLoading = false
                return
            }
            
            // Try to read the parent directory to verify access
            if (try? fileManager.contentsOfDirectory(at: parentURL, includingPropertiesForKeys: nil)) == nil {
                // Can't read parent directory - need to request access via file picker
                self.rootItem = previousRoot
                self.isLoading = false
                self.errorMessage = "Cannot access parent folder. Please select it manually."
                
                // Open file picker at the parent location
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
            
            // We have access - proceed with opening the folder
            self.openFolder(parentURL)
        }
    }

    private func expandPathToFile(_ fileURL: URL) {
        guard let rootItem = rootItem, let currentFolder = currentFolderURL else { return }

        // Build path components from root to file
        var pathComponents: [String] = []
        var url = fileURL.deletingLastPathComponent()

        while url.path != currentFolder.path && url.path.count > currentFolder.path.count {
            pathComponents.insert(url.lastPathComponent, at: 0)
            url = url.deletingLastPathComponent()
        }

        // Expand each folder in the path
        var currentItem = rootItem
        currentItem.loadChildren()
        currentItem.isExpanded = true

        for component in pathComponents {
            if let children = currentItem.children,
               let nextItem = children.first(where: { $0.name == component && $0.isDirectory }) {
                nextItem.loadChildren()
                nextItem.isExpanded = true
                currentItem = nextItem
            } else {
                break
            }
        }
    }

    private func loadInitialFolder() {
        // First, try to restore from security-scoped bookmarks (these grant actual access)
        // Match against saved path if available for proper ordering
        let savedPath = UserDefaults.standard.string(forKey: "lastOpenedFolderPath")

        for bookmark in FolderBookmarkStore.shared.bookmarks {
            if let url = bookmark.resolveURL() {
                // Prefer the bookmark that matches our saved path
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

        // Default: Open home directory (always accessible)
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

        let item = FileItem(url: url)
        item.loadChildren()
        item.isExpanded = true

        rootItem = item
        isLoading = false
    }

    private func startWatching(_ url: URL) {
        // Only watch the current folder, not recursively
        fileWatcher = FileWatcher(url: url) { [weak self] in
            self?.rootItem?.reloadChildren()
        }
    }

    private func stopAccessingSecurityScopedResource() {
        if securityScopedAccess, let url = currentFolderURL {
            url.stopAccessingSecurityScopedResource()
            securityScopedAccess = false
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
    
    /// Request to delete an item (shows confirmation)
    func requestDelete(item: FileItem) {
        itemToDelete = item
        showDeleteConfirmation = true
    }
    
    /// Confirm and execute deletion
    func confirmDelete() {
        guard let item = itemToDelete else { return }
        
        do {
            // Close the document if it's open
            if !item.isDirectory {
                if let doc = DocumentManager.shared.openDocuments.first(where: { $0.url == item.url }) {
                    DocumentManager.shared.closeDocument(id: doc.id)
                }
            }
            
            // Move to trash instead of permanent delete
            try FileManager.default.trashItem(at: item.url, resultingItemURL: nil)
            refresh()
        } catch {
            errorMessage = "Failed to delete: \(error.localizedDescription)"
        }
        
        itemToDelete = nil
        showDeleteConfirmation = false
    }
    
    /// Cancel deletion
    func cancelDelete() {
        itemToDelete = nil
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
    
    /// Get the parent folder URL for an item (or the item itself if it's a folder)
    func getTargetFolder(for item: FileItem) -> URL {
        if item.isDirectory {
            return item.url
        } else {
            return item.url.deletingLastPathComponent()
        }
    }
}
