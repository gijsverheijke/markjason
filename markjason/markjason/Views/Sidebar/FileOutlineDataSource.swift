import AppKit

/// NSOutlineViewDataSource implementation for the file browser
class FileOutlineDataSource: NSObject, NSOutlineViewDataSource {
    weak var controller: FileTreeController?

    init(controller: FileTreeController) {
        self.controller = controller
        super.init()
    }

    // MARK: - NSOutlineViewDataSource

    func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
        if item == nil {
            // Root level - return children of rootNode
            controller?.rootNode?.loadChildrenIfNeeded()
            return controller?.rootNode?.children?.count ?? 0
        }

        guard let node = item as? FileTreeNode else { return 0 }
        node.loadChildrenIfNeeded()
        return node.children?.count ?? 0
    }

    func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
        if item == nil {
            // Root level
            controller?.rootNode?.loadChildrenIfNeeded()
            return controller?.rootNode?.children?[index] as Any
        }

        guard let node = item as? FileTreeNode else { return NSNull() }
        node.loadChildrenIfNeeded()
        return node.children?[index] as Any
    }

    func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool {
        guard let node = item as? FileTreeNode else { return false }
        return node.isDirectory
    }

    // MARK: - Expansion Persistence

    func outlineView(_ outlineView: NSOutlineView, persistentObjectForItem item: Any?) -> Any? {
        guard let node = item as? FileTreeNode else { return nil }
        return node.persistentID
    }

    func outlineView(_ outlineView: NSOutlineView, itemForPersistentObject object: Any) -> Any? {
        guard let path = object as? String,
              let rootNode = controller?.rootNode else { return nil }
        return rootNode.findNode(byPersistentID: path)
    }

    // MARK: - Drag & Drop

    func outlineView(_ outlineView: NSOutlineView, pasteboardWriterForItem item: Any) -> NSPasteboardWriting? {
        guard let node = item as? FileTreeNode else { return nil }
        return node.url as NSURL
    }

    func outlineView(_ outlineView: NSOutlineView, validateDrop info: NSDraggingInfo, proposedItem item: Any?, proposedChildIndex index: Int) -> NSDragOperation {
        // Only allow dropping onto folders
        guard let targetNode = item as? FileTreeNode, targetNode.isDirectory else {
            // If dropping on root, use rootNode as target
            if item == nil && controller?.rootNode != nil {
                return validateDropOnRoot(info: info)
            }
            return []
        }

        // Get the dragged URLs
        guard let urls = info.draggingPasteboard.readObjects(forClasses: [NSURL.self]) as? [URL],
              let sourceURL = urls.first else {
            return []
        }

        // Prevent dropping on self or child
        if sourceURL == targetNode.url || targetNode.url.path.hasPrefix(sourceURL.path) {
            return []
        }

        // Prevent dropping to same parent
        if sourceURL.deletingLastPathComponent() == targetNode.url {
            return []
        }

        return .move
    }

    private func validateDropOnRoot(info: NSDraggingInfo) -> NSDragOperation {
        guard let rootURL = controller?.currentFolderURL,
              let urls = info.draggingPasteboard.readObjects(forClasses: [NSURL.self]) as? [URL],
              let sourceURL = urls.first else {
            return []
        }

        // Prevent dropping to same parent (root)
        if sourceURL.deletingLastPathComponent() == rootURL {
            return []
        }

        return .move
    }

    func outlineView(_ outlineView: NSOutlineView, acceptDrop info: NSDraggingInfo, item: Any?, childIndex index: Int) -> Bool {
        let targetURL: URL
        if let targetNode = item as? FileTreeNode, targetNode.isDirectory {
            targetURL = targetNode.url
        } else if let rootURL = controller?.currentFolderURL {
            targetURL = rootURL
        } else {
            return false
        }

        guard let urls = info.draggingPasteboard.readObjects(forClasses: [NSURL.self]) as? [URL],
              let sourceURL = urls.first else {
            return false
        }

        controller?.moveItem(from: sourceURL, to: targetURL)
        return true
    }
}
