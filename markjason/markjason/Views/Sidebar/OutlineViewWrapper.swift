import SwiftUI
import AppKit

/// NSViewRepresentable wrapper for NSOutlineView-based file browser
struct OutlineViewWrapper: NSViewRepresentable {
    @Bindable var controller: FileTreeController
    @Binding var selectedFileURL: URL?

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = false

        let outlineView = NSOutlineView()
        outlineView.style = .sourceList
        outlineView.headerView = nil
        outlineView.rowHeight = 24
        outlineView.allowsMultipleSelection = false
        outlineView.allowsEmptySelection = true
        outlineView.indentationPerLevel = 14
        outlineView.autoresizingMask = [.width, .height]
        outlineView.usesAutomaticRowHeights = false

        // Expansion persistence
        outlineView.autosaveExpandedItems = true
        outlineView.autosaveName = "MarkjasonFileBrowser"

        // Drag & drop
        outlineView.registerForDraggedTypes([.fileURL])
        outlineView.setDraggingSourceOperationMask(.move, forLocal: true)

        // Single column
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("FileColumn"))
        column.width = 250
        column.minWidth = 100
        column.maxWidth = 1000
        outlineView.addTableColumn(column)
        outlineView.outlineTableColumn = column

        // Background
        outlineView.backgroundColor = Theme.sidebarBackgroundColor.nsColor

        // Set data source and delegate
        let dataSource = FileOutlineDataSource(controller: controller)
        let delegate = FileOutlineDelegate(controller: controller)
        context.coordinator.dataSource = dataSource
        context.coordinator.delegate = delegate

        outlineView.dataSource = dataSource
        outlineView.delegate = delegate

        // Store reference for programmatic operations
        controller.outlineView = outlineView
        context.coordinator.outlineView = outlineView

        // Handle selection changes - opens the file when a file is selected
        delegate.onSelectionChanged = { url in
            if let url = url {
                selectedFileURL = url
                DocumentManager.shared.openDocument(at: url)
            }
        }

        scrollView.documentView = outlineView

        // Initial reload
        outlineView.reloadData()

        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let outlineView = scrollView.documentView as? NSOutlineView else { return }

        // Check if root node changed or children were refreshed
        let needsReload = context.coordinator.lastRootNodePath != controller.rootNode?.persistentID ||
                          context.coordinator.lastRefreshCounter != controller.refreshCounter

        if needsReload {
            context.coordinator.lastRootNodePath = controller.rootNode?.persistentID
            context.coordinator.lastRefreshCounter = controller.refreshCounter
            outlineView.reloadData()
        }

        // Sync selection from SwiftUI to NSOutlineView
        if let selectedURL = controller.selectedURL,
           let rootNode = controller.rootNode,
           let node = rootNode.findNode(for: selectedURL) {
            let row = outlineView.row(forItem: node)
            if row >= 0 && outlineView.selectedRow != row {
                outlineView.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
                outlineView.scrollRowToVisible(row)
            }
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    class Coordinator {
        var dataSource: FileOutlineDataSource?
        var delegate: FileOutlineDelegate?
        weak var outlineView: NSOutlineView?
        var lastRootNodePath: String?
        var lastRefreshCounter: Int = 0
    }
}
