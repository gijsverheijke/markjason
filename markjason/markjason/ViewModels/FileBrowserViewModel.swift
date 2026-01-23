import SwiftUI
import AppKit

@Observable
class FileBrowserViewModel {
    /// Weak reference to the active view model for DocumentManager to access
    static weak var shared: FileBrowserViewModel?

    var rootItem: FileItem?
    var isLoading: Bool = false
    var errorMessage: String?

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
        item.isExpanded.toggle()
        if item.isExpanded {
            item.loadChildren()
        }
    }

    func refresh() {
        guard currentFolderURL != nil else { return }
        rootItem?.reloadChildren()
    }

    func closeFolder() {
        stopAccessingSecurityScopedResource()
        rootItem = nil
        currentFolderURL = nil
        fileWatcher = nil
        clearLastOpenedFolder()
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
}
