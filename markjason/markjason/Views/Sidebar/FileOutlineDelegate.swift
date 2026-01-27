import AppKit
import SwiftUI

/// NSOutlineViewDelegate implementation for the file browser
class FileOutlineDelegate: NSObject, NSOutlineViewDelegate {
    weak var controller: FileTreeController?
    var onSelectionChanged: ((URL?) -> Void)?

    init(controller: FileTreeController) {
        self.controller = controller
        super.init()
    }

    // MARK: - NSOutlineViewDelegate

    func outlineView(_ outlineView: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView? {
        guard let node = item as? FileTreeNode else { return nil }

        let isExpanded = outlineView.isItemExpanded(item)
        let rowView = FileRowView(node: node, isExpanded: isExpanded)
        return rowView
    }

    func outlineViewSelectionDidChange(_ notification: Notification) {
        guard let outlineView = notification.object as? NSOutlineView else { return }

        let selectedRow = outlineView.selectedRow
        guard selectedRow >= 0,
              let node = outlineView.item(atRow: selectedRow) as? FileTreeNode else {
            controller?.selectedURL = nil
            controller?.selectedFolderURL = nil
            onSelectionChanged?(nil)
            return
        }

        // Update selection state
        controller?.selectedURL = node.url

        // Track selected folder for new file creation
        if node.isDirectory {
            controller?.selectedFolderURL = node.url
        } else {
            controller?.selectedFolderURL = node.url.deletingLastPathComponent()
        }

        // For files, notify SwiftUI to open in editor
        if !node.isDirectory {
            onSelectionChanged?(node.url)
        }
    }

    func outlineView(_ outlineView: NSOutlineView, shouldExpandItem item: Any) -> Bool {
        guard let node = item as? FileTreeNode else { return false }
        // Ensure children are loaded before expanding
        node.loadChildrenIfNeeded()
        return node.isDirectory
    }

    func outlineView(_ outlineView: NSOutlineView, rowViewForItem item: Any) -> NSTableRowView? {
        return FileTableRowView()
    }

    func outlineView(_ outlineView: NSOutlineView, heightOfRowByItem item: Any) -> CGFloat {
        return 24
    }

    // MARK: - Context Menu

    func outlineView(_ outlineView: NSOutlineView, menuForItem item: Any) -> NSMenu? {
        guard let node = item as? FileTreeNode else { return nil }

        let menu = NSMenu()

        let showInFinderItem = NSMenuItem(title: "Show in Finder", action: #selector(showInFinder(_:)), keyEquivalent: "")
        showInFinderItem.target = self
        showInFinderItem.representedObject = node
        menu.addItem(showInFinderItem)

        menu.addItem(NSMenuItem.separator())

        let deleteItem = NSMenuItem(title: "Delete", action: #selector(deleteNode(_:)), keyEquivalent: "")
        deleteItem.target = self
        deleteItem.representedObject = node
        menu.addItem(deleteItem)

        return menu
    }

    @objc private func showInFinder(_ sender: NSMenuItem) {
        guard let node = sender.representedObject as? FileTreeNode else { return }
        NSWorkspace.shared.activateFileViewerSelecting([node.url])
    }

    @objc private func deleteNode(_ sender: NSMenuItem) {
        guard let node = sender.representedObject as? FileTreeNode else { return }
        controller?.requestDelete(node: node)
    }

    // MARK: - Expand/Collapse

    func outlineViewItemDidExpand(_ notification: Notification) {
        guard let outlineView = notification.object as? NSOutlineView,
              let item = notification.userInfo?["NSObject"] else { return }
        outlineView.reloadItem(item, reloadChildren: false)
    }

    func outlineViewItemDidCollapse(_ notification: Notification) {
        guard let outlineView = notification.object as? NSOutlineView,
              let item = notification.userInfo?["NSObject"] else { return }
        outlineView.reloadItem(item, reloadChildren: false)
    }
}

/// Custom row view for selection highlighting
class FileTableRowView: NSTableRowView {
    override func drawSelection(in dirtyRect: NSRect) {
        if selectionHighlightStyle != .none {
            let selectionColor = Theme.sidebarSelectedColor.nsColor
            selectionColor.setFill()
            let selectionPath = NSBezierPath(roundedRect: bounds.insetBy(dx: 4, dy: 1), xRadius: 4, yRadius: 4)
            selectionPath.fill()
        }
    }

    override var interiorBackgroundStyle: NSView.BackgroundStyle {
        return isSelected ? .emphasized : .normal
    }
}
