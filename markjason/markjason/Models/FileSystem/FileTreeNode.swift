import Foundation
import AppKit

/// Data model for file tree nodes - compatible with NSOutlineView
/// Uses url.path as stable identity for expansion persistence
class FileTreeNode: NSObject {
    let url: URL
    let name: String
    let isDirectory: Bool
    let fileType: DocumentType?

    /// Pre-computed for performance - avoid recalculating
    let isSupportedFile: Bool

    /// Lazy-loaded children (only for directories)
    private(set) var children: [FileTreeNode]?
    private var childrenLoaded = false

    /// Stable identity for NSOutlineView persistence
    var persistentID: String { url.path }

    /// Initialize with pre-fetched isDirectory to avoid N+1 fileExists() calls
    init(url: URL, isDirectory: Bool) {
        self.url = url
        self.name = url.lastPathComponent
        self.isDirectory = isDirectory

        if isDirectory {
            self.fileType = nil
            self.isSupportedFile = false
        } else {
            let ext = url.pathExtension.lowercased()
            let filename = url.lastPathComponent.lowercased()
            if ext == "md" || ext == "markdown" || ext == "mdx" || ext == "mdoc" || ext == "mdown" || ext == "mkd" || ext == "mkdn" {
                self.fileType = .markdown
                self.isSupportedFile = true
            } else if ext == "json" {
                self.fileType = .json
                self.isSupportedFile = true
            } else if ext == "env" || filename.hasPrefix(".env") {
                self.fileType = .env
                self.isSupportedFile = true
            } else {
                self.fileType = nil
                self.isSupportedFile = false
            }
        }

        super.init()
    }

    /// Convenience initializer that checks isDirectory via fileExists (for root nodes)
    convenience init(url: URL) {
        var isDir: ObjCBool = false
        FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir)
        self.init(url: url, isDirectory: isDir.boolValue)
    }

    var hasChildren: Bool {
        isDirectory
    }

    /// Load immediate children of this folder (not recursive)
    func loadChildrenIfNeeded() {
        guard isDirectory, !childrenLoaded else { return }
        loadChildren()
    }

    /// Force reload children
    func reloadChildren() {
        childrenLoaded = false
        children = nil
        loadChildren()
    }

    private func loadChildren() {
        guard isDirectory else { return }

        let fileManager = FileManager.default

        guard let contents = try? fileManager.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: [.isDirectoryKey, .isHiddenKey],
            options: [.skipsHiddenFiles]
        ) else {
            children = []
            childrenLoaded = true
            return
        }

        // Filter and sort children - use prefetched isDirectory from resourceValues
        let items = contents
            .compactMap { url -> FileTreeNode? in
                let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
                let node = FileTreeNode(url: url, isDirectory: isDir)
                // Only include directories and supported files
                if node.isDirectory || node.isSupportedFile {
                    return node
                }
                return nil
            }
            .sorted { item1, item2 in
                // Directories first, then alphabetically
                if item1.isDirectory != item2.isDirectory {
                    return item1.isDirectory
                }
                return item1.name.localizedCaseInsensitiveCompare(item2.name) == .orderedAscending
            }

        children = items
        childrenLoaded = true
    }

    /// Find a node by URL in the tree
    func findNode(for targetURL: URL) -> FileTreeNode? {
        if url == targetURL {
            return self
        }

        guard isDirectory else { return nil }
        loadChildrenIfNeeded()

        for child in children ?? [] {
            if let found = child.findNode(for: targetURL) {
                return found
            }
        }

        return nil
    }

    /// Find a node by persistent ID (path)
    func findNode(byPersistentID path: String) -> FileTreeNode? {
        if persistentID == path {
            return self
        }

        guard isDirectory else { return nil }
        loadChildrenIfNeeded()

        for child in children ?? [] {
            if let found = child.findNode(byPersistentID: path) {
                return found
            }
        }

        return nil
    }
}
