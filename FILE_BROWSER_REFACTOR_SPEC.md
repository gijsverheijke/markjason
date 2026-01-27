# File Browser Refactor Spec
## NSOutlineView-Based Implementation

**Goal:** Replace the current SwiftUI-based file browser with an NSOutlineView implementation for rock-solid UX.

**Philosophy:** Awesome speed and UX. The file browser is a core surface — it should feel like Finder.

---

## 1. Architecture Overview

```
┌─────────────────────────────────────────────────────────────────┐
│  FileBrowserView (SwiftUI)                                      │
│  └── NSViewRepresentable wrapper                                │
│       └── OutlineViewContainer (NSView)                         │
│            └── NSScrollView                                     │
│                 └── NSOutlineView                               │
│                      └── FileOutlineDataSource                  │
│                      └── FileOutlineDelegate                    │
└─────────────────────────────────────────────────────────────────┘
```

### Key Components

| Component | Responsibility |
|-----------|---------------|
| `FileBrowserView` | SwiftUI entry point, hosts NSViewRepresentable |
| `OutlineViewWrapper` | NSViewRepresentable bridging SwiftUI ↔ AppKit |
| `FileOutlineDataSource` | NSOutlineViewDataSource - provides tree data |
| `FileOutlineDelegate` | NSOutlineViewDelegate - handles UI/interaction |
| `FileTreeNode` | Data model for tree nodes (replaces FileItem) |
| `FileTreeController` | Manages tree state, file watching, operations |

---

## 2. Data Model

### FileTreeNode

```swift
class FileTreeNode: NSObject {
    let url: URL
    let name: String
    let isDirectory: Bool
    let fileType: DocumentType?  // .markdown, .json, .env, or nil
    
    // Lazy-loaded children (only for directories)
    private(set) var children: [FileTreeNode]?
    private var childrenLoaded = false
    
    // Stable identity for persistence
    var persistentID: String { url.path }
    
    func loadChildrenIfNeeded()
    func reloadChildren()
}
```

**Key differences from current FileItem:**
- Uses `url.path` as stable ID (not regenerating UUID)
- No `isExpanded` property — expansion state lives in NSOutlineView
- `@objc` compatible for NSOutlineView data source

### FileTreeController

```swift
@Observable
class FileTreeController {
    // Tree state
    var rootNode: FileTreeNode?
    var rootURL: URL?
    
    // Selection (bound to SwiftUI)
    var selectedURL: URL?
    
    // File watching
    private var fileWatcher: FileWatcher?
    
    // Operations
    func openFolder(_ url: URL)
    func closeFolder()
    func refresh()
    func createFile(type: DocumentType, in folder: URL)
    func createFolder(in parent: URL)
    func moveItem(from: URL, to: URL)
    func deleteItem(_ url: URL)
    func renameItem(_ url: URL, to newName: String)
}
```

---

## 3. NSOutlineView Configuration

### Setup

```swift
// Source list style (like Finder sidebar)
outlineView.style = .sourceList

// Single column, no header
outlineView.headerView = nil

// Row height
outlineView.rowHeight = 24

// Selection
outlineView.allowsMultipleSelection = false
outlineView.allowsEmptySelection = true

// Expansion persistence (built-in!)
outlineView.autosaveExpandedItems = true
outlineView.autosaveName = "MarkjasonFileBrowser"

// Drag & drop
outlineView.registerForDraggedTypes([.fileURL])
outlineView.setDraggingSourceOperationMask(.move, forLocal: true)
```

### Data Source Protocol

```swift
extension FileOutlineDataSource: NSOutlineViewDataSource {
    func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int
    func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any
    func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool
    
    // For autosaveExpandedItems
    func outlineView(_ outlineView: NSOutlineView, persistentObjectForItem item: Any?) -> Any?
    func outlineView(_ outlineView: NSOutlineView, itemForPersistentObject object: Any) -> Any?
    
    // Drag & drop
    func outlineView(_ outlineView: NSOutlineView, pasteboardWriterForItem item: Any) -> NSPasteboardWriting?
    func outlineView(_ outlineView: NSOutlineView, validateDrop info: NSDraggingInfo, proposedItem item: Any?, proposedChildIndex index: Int) -> NSDragOperation
    func outlineView(_ outlineView: NSOutlineView, acceptDrop info: NSDraggingInfo, item: Any?, childIndex index: Int) -> Bool
}
```

### Delegate Protocol

```swift
extension FileOutlineDelegate: NSOutlineViewDelegate {
    func outlineView(_ outlineView: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView?
    func outlineViewSelectionDidChange(_ notification: Notification)
    func outlineView(_ outlineView: NSOutlineView, shouldExpandItem item: Any) -> Bool
}
```

---

## 4. Row View Design

Each row displays:
```
[▶/▼] [icon] [name]
```

### Row Components

| Element | Description |
|---------|-------------|
| Disclosure | Built-in NSOutlineView disclosure triangle |
| Icon | Folder (open/closed), or file type icon |
| Name | File/folder name, truncated with ellipsis |

### Icons (same as current)

| Type | Icon | Color |
|------|------|-------|
| Folder (collapsed) | `folder` | tertiaryText |
| Folder (expanded) | `folder.fill` | tertiaryText |
| Markdown | `doc.text` | markdownColor |
| JSON | `curlybraces` | jsonColor |
| ENV | `key.fill` | envColor |

### Row View Implementation

Use `NSTableCellView` subclass or custom `NSView`:

```swift
class FileRowView: NSTableCellView {
    let iconView: NSImageView
    let nameLabel: NSTextField
    
    func configure(with node: FileTreeNode, isExpanded: Bool)
}
```

---

## 5. Features to Implement

### 5.1 Core Navigation

| Feature | Implementation |
|---------|---------------|
| Open folder | NSOpenPanel → load tree → set as root |
| Close folder | Clear root, stop file watcher |
| Go up one level | Navigate to parent URL |
| Expand/collapse | Built-in NSOutlineView behavior |
| Single-click folder | Toggle expand |
| Single-click file | Select → notify SwiftUI → open in editor |
| Double-click file | Same as single-click (files open immediately) |

### 5.2 File Operations

| Feature | Trigger | Implementation |
|---------|---------|---------------|
| New File | Cmd+N / header + / context menu | Show naming dialog, create at selected folder |
| New Folder | Header + / context menu | Create "New Folder", inline rename |
| Rename | Context menu / Enter key | Inline editing via `NSTextField` |
| Delete | Context menu / Cmd+Backspace | Confirm dialog → trash |
| Move | Drag & drop | NSOutlineView drag/drop delegates |
| Show in Finder | Context menu | `NSWorkspace.shared.activateFileViewerSelecting` |

### 5.3 Context Menus

**Folder context menu:**
- New File
- New Folder
- ---
- Show in Finder
- ---
- Move to Trash

**File context menu:**
- Open
- ---
- Rename...
- Show in Finder
- ---
- Move to Trash

### 5.4 Drag & Drop

| Drag Source | Drop Target | Action |
|-------------|-------------|--------|
| File/folder | Folder | Move into folder |
| File/folder | Between items | Move to that position (same parent) |
| File/folder | Self/child | Reject (prevent circular) |

Visual feedback:
- Highlight drop target folder
- Show insertion line for reordering (if supported)

### 5.5 File Watching

```swift
// On file system change:
1. Debounce (500ms)
2. Diff old tree vs new tree
3. Apply incremental updates:
   - insertItems(at:inParent:withAnimation:)
   - removeItems(at:inParent:withAnimation:)
   - reloadItem(_:reloadChildren:)
4. Expansion state preserved automatically by NSOutlineView
```

### 5.6 Selection Sync

```swift
// SwiftUI → NSOutlineView
controller.$selectedURL
    .sink { url in
        if let node = findNode(for: url) {
            outlineView.selectRowIndexes(...)
        }
    }

// NSOutlineView → SwiftUI
func outlineViewSelectionDidChange(_ notification: Notification) {
    if let node = outlineView.item(atRow: outlineView.selectedRow) as? FileTreeNode {
        controller.selectedURL = node.url
    }
}
```

### 5.7 File Reveal Behavior (VS Code Pattern)

**Important UX decision:** Follow VS Code's reveal pattern, not auto-sync on every tab switch.

| Event | Behavior |
|-------|----------|
| **File open** (click, Cmd+P, external) | Reveal file in sidebar (expand parents, select) |
| **Tab switch** (between open files) | Do NOT move sidebar — keep tree position stable |
| **Manual reveal** | User-triggered "Reveal in Explorer" command |

**Rationale:**
- Auto-jumping on every tab switch is **disorienting** (tree constantly moving)
- Auto-jumping is **expensive** (full tree traversal + expansion for every tab change)
- Users navigate the sidebar intentionally; don't hijack their position

**Implementation:**
- `revealFile()` called from `openDocument()` — reveals on open ✓
- `revealFile()` NOT called from tab selection changes — stable tree ✓
- Future: Add "Reveal Active File in Explorer" menu command for manual reveal

**VS Code reference:**
- Setting: `explorer.autoReveal` can be `true`, `false`, or `focusNoScroll`
- Default behavior: reveal on open, not on switch
- Manual: "Reveal Active File in Explorer" command available

### 5.8 Keyboard Navigation

| Key | Action |
|-----|--------|
| ↑/↓ | Navigate selection |
| ←/→ | Collapse/expand folder |
| Enter | Open file / Rename (with delay) |
| Space | Quick Look preview (optional) |
| Cmd+Backspace | Delete |
| Cmd+N | New file |

---

## 6. SwiftUI Integration

### FileBrowserView (SwiftUI wrapper)

```swift
struct FileBrowserView: View {
    @Bindable var controller: FileTreeController
    @Binding var selectedFileURL: URL?
    var onCloseSidebar: (() -> Void)?
    
    var body: some View {
        VStack(spacing: 0) {
            // Header (SwiftUI - keep current design)
            FileBrowserHeader(
                rootName: controller.rootNode?.name,
                canGoUp: controller.canGoUp,
                onGoUp: { controller.goUp() },
                onNewFile: { showNewFileMenu = true },
                onOpenFolder: { controller.showOpenPanel() },
                onClose: { controller.closeFolder() }
            )
            
            // NSOutlineView (AppKit)
            OutlineViewWrapper(
                controller: controller,
                selectedURL: $selectedFileURL
            )
            
            // Footer (SwiftUI - brand)
            FileBrowserFooter()
        }
        .background(Theme.sidebarBackgroundColor)
    }
}
```

### Bindings

| SwiftUI | NSOutlineView |
|---------|--------------|
| `selectedFileURL` | `outlineViewSelectionDidChange` |
| `controller.rootNode` | Reload data source |

---

## 7. File Filtering

Only show:
- Directories
- `.md`, `.markdown` files
- `.json` files  
- `.env` files, files starting with `.env`

Hide:
- Hidden files (starting with `.`)
- Other file types

Sort order:
1. Directories first
2. Alphabetical (case-insensitive)

---

## 8. Theming

Use existing Theme constants:
- `Theme.sidebarBackgroundColor`
- `Theme.sidebarSelectedColor`
- `Theme.sidebarHoverColor`
- `Theme.primaryTextColor`
- `Theme.secondaryTextColor`
- `Theme.tertiaryTextColor`
- `Theme.markdownColor`
- `Theme.jsonColor`
- `Theme.envColor`

NSOutlineView theming:
```swift
outlineView.backgroundColor = Theme.sidebarBackgroundColor.nsColor
// Selection color via NSTableRowView subclass
```

---

## 9. Security-Scoped Bookmarks

Keep existing `FolderBookmarkStore` implementation:
- Save bookmark when folder opened
- Restore access on app launch
- Handle bookmark staleness

---

## 10. Migration Path

### Files to Remove
- `FileBrowserView.swift` (current SwiftUI implementation)

### Files to Keep/Modify
- `FileBrowserViewModel.swift` → Rename to `FileTreeController.swift`, refactor
- `FileItem.swift` → Rename to `FileTreeNode.swift`, simplify
- `FileWatcher.swift` → Keep as-is
- `FolderBookmarkStore.swift` → Keep as-is

### New Files
- `OutlineViewWrapper.swift` — NSViewRepresentable
- `FileOutlineDataSource.swift` — Data source
- `FileOutlineDelegate.swift` — Delegate
- `FileRowView.swift` — Custom row view

---

## 11. Testing Checklist

### Core Functionality
- [ ] Open folder via picker
- [ ] Tree displays correctly
- [ ] Expand/collapse folders
- [ ] Select file → opens in editor
- [ ] Expansion state persists across refresh
- [ ] Expansion state persists across app restart

### File Operations
- [ ] Create new file (Cmd+N)
- [ ] Create new folder
- [ ] Rename file/folder
- [ ] Delete file/folder (to trash)
- [ ] Drag & drop move

### Edge Cases
- [ ] Large folder (1000+ items) — lazy loading works
- [ ] Rapid file changes — debouncing works
- [ ] External file changes detected
- [ ] Security-scoped bookmark restoration
- [ ] Go up one level

### Integration
- [ ] Selection syncs with editor tabs
- [ ] New file created in correct folder
- [ ] Theme colors correct in dark mode
- [ ] Context menus work

---

## 12. Reference Implementations

1. **Sameesunkaria/OutlineView** — SwiftUI wrapper for NSOutlineView
   https://github.com/Sameesunkaria/OutlineView

2. **CodeEdit** — Full macOS code editor (22k ⭐)
   https://github.com/CodeEditApp/CodeEdit
   Look at: `CodeEditSourceEditor/Sources/Views/NavigatorSidebar`

3. **Apple SourceView Sample** — Official Apple sample
   https://developer.apple.com/documentation/appkit/nsoutlineview

---

## 13. Success Criteria

1. **Zero expansion state bugs** — Folders never randomly collapse
2. **Correct file creation location** — New files go in selected/active folder
3. **Snappy performance** — Large folders load instantly (lazy)
4. **Native feel** — Keyboard nav, drag & drop feel like Finder

---

*Spec version: 1.0*
*Date: 2026-01-27*
