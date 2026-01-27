# File Browser Sidebar Research for macOS Swift/SwiftUI Apps

This document summarizes research on implementing file browser sidebars in Swift/SwiftUI for macOS applications.

---

## Table of Contents
1. [NSOutlineView vs SwiftUI List/OutlineGroup](#nsoutlineview-vs-swiftui-listoutlinegroup)
2. [Tree Expansion State Persistence](#tree-expansion-state-persistence)
3. [Handling FileSystem Events Without Losing UI State](#handling-filesystem-events-without-losing-ui-state)
4. [Open Source Implementations](#open-source-implementations)
5. [Recommendations](#recommendations)

---

## NSOutlineView vs SwiftUI List/OutlineGroup

### SwiftUI Approach (List with children / OutlineGroup)

**Pros:**
- Declarative, minimal code to display hierarchical data
- Uses `children` KeyPath parameter for automatic nesting
- Works with `DisclosureGroup` for expand/collapse
- Built-in support for `SidebarListStyle()`

**Cons (as of macOS 13/14):**
- **Bug-prone updates**: Miscalculated updates on lists with OutlineGroups lead to incorrect cell updates and crashes when accessing invalid indices
- **Limited lazy loading**: OutlineGroup is NOT truly lazy—it loads all children immediately, problematic for large file systems
- **Drag & Drop limitations**: Cannot drag multiple selected items on macOS (works on iPadOS)
- **No row animation control**: Limited control over update animations
- **Tap gesture issues**: When using selection, clicking anywhere in row no longer expands; must click on text

**Basic Implementation:**
```swift
struct FileItem: Identifiable {
    let id = UUID()
    let name: String
    let children: [FileItem]?  // Must be optional for leaf detection
}

// Simple list with children
List(items, children: \.children) { item in
    Text(item.name)
}
.listStyle(SidebarListStyle())

// Or using OutlineGroup in a List
List {
    OutlineGroup(items, children: \.children) { item in
        Text(item.name)
    }
}
```

**Source:** [Swift with Majid - OutlineGroup](https://swiftwithmajid.com/2020/09/02/displaying-recursive-data-using-outlinegroup-in-swiftui/)

### NSOutlineView Approach (AppKit)

**Pros:**
- Mature, battle-tested API
- Fine-grained control over updates (`insertItems`, `removeItems` with animation)
- Built-in `autosaveExpandedItems` for expansion state persistence
- Proper lazy loading by design
- Full drag & drop support
- Row animations for updates by default

**Cons:**
- More boilerplate code (DataSource + Delegate protocols)
- Requires NSViewRepresentable wrapper for SwiftUI integration
- Cell-based vs View-based modes add complexity

**Key DataSource Methods:**
```swift
func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int
func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any
func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool
func outlineView(_ outlineView: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView?
```

**Preserving Selection on reloadData:**
```swift
// Save selection before reload
let selectedRow = outlineView.selectedRow
let selectedItem = outlineView.item(atRow: selectedRow)

outlineView.reloadData()

// Restore selection after reload
if let item = selectedItem {
    let newRow = outlineView.row(forItem: item)
    outlineView.selectRowIndexes(IndexSet(integer: newRow), byExtendingSelection: false)
}
```

**Sources:**
- [AppCoda NSOutlineView Guide](https://www.appcoda.com/macos-programming-nsoutlineview/)
- [Kodeco NSOutlineView Tutorial](https://www.kodeco.com/1201-nsoutlineview-on-macos-tutorial)
- [Apple SourceView Sample (Swift)](https://github.com/ooper-shlab/SourceView-Swift)

### SwiftUI Wrapper for NSOutlineView

The **Sameesunkaria/OutlineView** package provides a SwiftUI wrapper around NSOutlineView:

```swift
OutlineView(data, selection: $selection, children: \.children) { item in
    NSTextField(string: item.description)
}
.outlineViewStyle(.sourceList)
.outlineViewIndentation(20)
.rowSeparator(.visible)
```

**Features:**
- Full drag & drop support
- Row animations
- macOS 10.15+ support
- Source list styling

**Caveat:** Content must be NSView (NSTableCellView), not SwiftUI views, due to AppKit's internal text color handling for selection.

**Source:** [Sameesunkaria/OutlineView](https://github.com/Sameesunkaria/OutlineView)

---

## Tree Expansion State Persistence

### SwiftUI: Using SceneStorage with DisclosureGroup

The key insight is to use `@SceneStorage` with a Set of expanded item IDs and create custom bindings:

```swift
// Extension to make Set<UUID> work with SceneStorage
extension Set: RawRepresentable where Element == UUID {
    public init?(rawValue: String) {
        guard let data = rawValue.data(using: .utf8),
              let result = try? JSONDecoder().decode(Set<UUID>.self, from: data) 
        else { return nil }
        self = result
    }

    public var rawValue: String {
        guard let data = try? JSONEncoder().encode(self),
              let result = String(data: data, encoding: .utf8)
        else { return "[]" }
        return result
    }
}

// In your View
struct FileRow: View {
    @SceneStorage("expandedFolders") var expandedFolders: Set<UUID> = []
    let folder: FileItem
    
    var isExpandedBinding: Binding<Bool> {
        Binding<Bool> {
            self.expandedFolders.contains(self.folder.id)
        } set: { isExpanded in
            if isExpanded {
                self.expandedFolders.insert(self.folder.id)
            } else {
                self.expandedFolders.remove(self.folder.id)
            }
        }
    }
    
    var body: some View {
        DisclosureGroup(isExpanded: isExpandedBinding) {
            ForEach(folder.children ?? []) { child in
                FileRow(folder: child)
            }
        } label: {
            Text(folder.name)
        }
    }
}
```

**Source:** [NilCoalescing - State Restoration for DisclosureGroup](https://nilcoalescing.com/blog/StateRestorationForDisclosureGroupExpansionInListRows/)

### NSOutlineView: Using autosaveExpandedItems

NSOutlineView has built-in support, but requires implementing persistent object methods:

```swift
// Enable autosave
outlineView.autosaveExpandedItems = true
outlineView.autosaveName = "MyFileTreeOutlineView"

// Implement delegate methods for persistence
func outlineView(_ outlineView: NSOutlineView, 
                 persistentObjectForItem item: Any?) -> Any? {
    // Return a unique identifier that can be archived
    return (item as? FileItem)?.path
}

func outlineView(_ outlineView: NSOutlineView, 
                 itemForPersistentObject object: Any) -> Any? {
    // Return the item matching the persistent object
    guard let path = object as? String else { return nil }
    return findItem(byPath: path)
}
```

**Important:** After `reloadData()`, the expansion state may be ignored. Use incremental updates (`insertItems`/`removeItems`) when possible, or manually restore expansion state.

---

## Handling FileSystem Events Without Losing UI State

### Using DispatchSource for File Monitoring

```swift
protocol FileMonitorDelegate: AnyObject {
    func didReceive(changes: String)
}

final class FileMonitor {
    let url: URL
    let fileHandle: FileHandle
    let source: DispatchSourceFileSystemObject
    weak var delegate: FileMonitorDelegate?

    init(url: URL) throws {
        self.url = url
        self.fileHandle = try FileHandle(forReadingFrom: url)

        source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fileHandle.fileDescriptor,
            eventMask: [.write, .extend, .delete, .rename, .link],
            queue: DispatchQueue.main
        )

        source.setEventHandler { [weak self] in
            guard let self = self else { return }
            let event = self.source.data
            self.processEvent(event)
        }

        source.setCancelHandler { [weak self] in
            try? self?.fileHandle.close()
        }

        fileHandle.seekToEndOfFile()
        source.resume()
    }

    deinit {
        source.cancel()
    }

    private func processEvent(_ event: DispatchSource.FileSystemEvent) {
        // Handle specific events
        if event.contains(.write) || event.contains(.extend) {
            // File content changed
        }
        if event.contains(.delete) {
            // File deleted
        }
        if event.contains(.rename) {
            // File renamed/moved
        }
    }
}
```

**Source:** [SwiftRocks - DispatchSource File Monitoring](https://swiftrocks.com/dispatchsource-detecting-changes-in-files-and-folders-in-swift)

### Best Practices for UI State Preservation

1. **Use incremental updates instead of full reload:**
   ```swift
   // Instead of outlineView.reloadData()
   outlineView.insertItems(at: IndexSet([index]), inParent: parentItem, withAnimation: .slideDown)
   outlineView.removeItems(at: IndexSet([index]), inParent: parentItem, withAnimation: .slideUp)
   ```

2. **Diff your data model:**
   - Keep track of old vs new state
   - Calculate insertions, deletions, and moves
   - Apply changes incrementally

3. **Store expansion state externally:**
   - Maintain a Set<UUID> or Set<String> of expanded item IDs
   - On file system changes, diff the tree structure
   - Reapply expansion state after updates

4. **Debounce file system events:**
   ```swift
   var debounceWorkItem: DispatchWorkItem?
   
   func handleFileChange() {
       debounceWorkItem?.cancel()
       debounceWorkItem = DispatchWorkItem { [weak self] in
           self?.refreshTree()
       }
       DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: debounceWorkItem!)
   }
   ```

---

## Open Source Implementations

### 1. CodeEdit (⭐ 22.6k)
**The most comprehensive example** - A full native macOS code editor written in Swift.

- **URL:** [github.com/CodeEditApp/CodeEdit](https://github.com/CodeEditApp/CodeEdit)
- **File Navigator:** Implements a full project navigator sidebar
- **Architecture:** Modular with separate packages for editor, languages, etc.
- **Notable:** Community-driven, actively maintained

### 2. ProjectNavigator by Manuel Chakravarty
A dedicated Swift package for SwiftUI project navigation.

- **URL:** [github.com/mchakravarty/ProjectNavigator](https://github.com/mchakravarty/ProjectNavigator)
- **Features:**
  - FileNavigator view for NavigationSplitView
  - UUID-based file identification with persistence support
  - Editable text labels for inline file renaming
  - Context menu support
  - Cross-platform (macOS 14+ / iOS 17+)
- **Usage:**
  ```swift
  NavigationSplitView {
      List(selection: $viewState.selection) {
          FileNavigator(
              name: "Root",
              item: .constant(fileTree.root),
              parent: .constant(nil),
              viewState: viewState,
              fileLabel: { cursor, editing, _ in Text(cursor.name) },
              folderLabel: { cursor, editing, _ in Text(cursor.name) }
          )
      }
  } detail: {
      // Detail view
  }
  ```

### 3. OutlineView SwiftUI Wrapper
NSOutlineView wrapper for SwiftUI with full feature support.

- **URL:** [github.com/Sameesunkaria/OutlineView](https://github.com/Sameesunkaria/OutlineView)
- **Features:**
  - Drag & drop (from and to the view)
  - Row separators and animations
  - Source list styling
  - macOS 10.15+ support

### 4. swiftui-macos-tree-list-demo
Demonstrates workarounds for SwiftUI tree list limitations.

- **URL:** [github.com/shufflingB/swiftui-macos-tree-list-demo](https://github.com/shufflingB/swiftui-macos-tree-list-demo)
- **Approach:** Uses DisclosureGroup with onDrag/onDrop/onInsert
- **Features:**
  - Folder auto-expansion during drag
  - Multi-level nesting
- **Limitations documented:** Drag selection bug on macOS (works on iPadOS)

### 5. NSOutlineViewInSwift
Educational project showing NSOutlineView basics.

- **URL:** [github.com/danielpi/NSOutlineViewInSwift](https://github.com/danielpi/NSOutlineViewInSwift)
- **Includes:**
  - File system browsing example
  - Cell-based and View-based examples
  - Source list implementation

---

## Recommendations

### For Production File Browsers

1. **Use NSOutlineView via NSViewRepresentable** if you need:
   - Reliable drag & drop for multiple items
   - Large file trees (1000+ items)
   - Smooth animations on updates
   - Built-in expansion state persistence

2. **Use SwiftUI List/OutlineGroup** if you need:
   - Quick prototyping
   - Simple, shallow hierarchies (< 100 items)
   - No drag & drop requirements
   - iOS/iPadOS compatibility

### Hybrid Approach (Recommended)

Consider using **Sameesunkaria/OutlineView** or creating your own NSViewRepresentable wrapper that:
- Uses NSOutlineView under the hood
- Exposes a SwiftUI-friendly API
- Handles state synchronization between SwiftUI @State and NSOutlineView

### State Persistence Strategy

1. Assign stable UUIDs to all tree items (persist in metadata)
2. Store expanded state as `Set<UUID>` in `@SceneStorage` or `UserDefaults`
3. On file system changes:
   - Diff old vs new tree
   - Apply incremental updates
   - Preserve expanded UUIDs where items still exist

### File System Monitoring

1. Use `DispatchSource.makeFileSystemObjectSource` for individual files
2. Use `FSEvents` API for directory trees (more efficient for deep hierarchies)
3. Debounce rapid changes (300ms is a good default)
4. Queue UI updates on main thread
5. Diff changes to minimize UI disruption

---

## Additional Resources

- [Apple WWDC 2020: Stacks, Grids, and Outlines in SwiftUI](https://developer.apple.com/videos/play/wwdc2020/10031/)
- [Apple Developer Forums: FSEventStream Usage](https://developer.apple.com/forums/thread/115387)
- [Apple Documentation: NSOutlineView](https://developer.apple.com/documentation/appkit/nsoutlineview)
- [Apple Documentation: OutlineGroup](https://developer.apple.com/documentation/swiftui/outlinegroup)

---

*Last updated: January 2026*
