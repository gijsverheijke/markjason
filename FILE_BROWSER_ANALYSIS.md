# File Browser Bug Analysis

## Executive Summary

Two bugs have been identified in the file browser:

1. **Folders randomly close** — Root cause: `reloadChildren()` creates new `FileItem` instances, losing expansion state
2. **New file in wrong location** — Root cause: No "selected folder" concept; header "+" button always uses root folder

---

## 1. Current Architecture Summary

### State Management

```
FileBrowserViewModel (@Observable)
├── rootItem: FileItem?           // Root of the tree
├── currentFolderURL: URL?        // The opened folder (root)
└── fileWatcher: FileWatcher      // Triggers refresh on FS changes

FileItem (@Observable)
├── id: UUID                      // Unique identifier (regenerated on reload!)
├── url: URL                      // File path
├── isExpanded: Bool = false      // Expansion state (lost on reload!)
├── children: [FileItem]?         // Child items (recreated on reload!)
└── childrenLoaded: Bool          // Load guard

ContentView
└── selectedFileURL: URL?         // Currently selected FILE (not folder)
```

### Key Flows

**File Tree Refresh:**
```
FileWatcher.callback()
  → FileBrowserViewModel.refresh()
    → rootItem.reloadChildren()
      → children = nil; childrenLoaded = false
      → loadChildren() → children = [NEW FileItem instances]
```

**New File Creation (header button):**
```
"+" button clicked
  → DocumentManager.startFileCreation(folderURL: currentFolderURL)  // Always root!
```

**New File Creation (context menu):**
```
Right-click folder → "New File"
  → DocumentManager.startFileCreation(folderURL: item.url)  // Correct!
```

---

## 2. Bug Root Causes

### Bug 1: Folders Randomly Close

**Root Cause:** `FileItem.reloadChildren()` replaces all children with **new instances** that have `isExpanded = false`.

```swift
// FileItem.swift - The problematic code
func reloadChildren() {
    childrenLoaded = false
    children = nil         // Old children (with isExpanded state) discarded
    loadChildren()         // Creates NEW FileItem instances with isExpanded = false
}
```

**Trigger Conditions:**
1. `FileWatcher` detects any change in the watched folder
2. `NotificationCenter.post(name: .fileBrowserShouldRefresh)` is called (happens after file creation, rename, save)
3. Manual refresh

**Why it seems "random":** Any file system event (autosave, external edit, new file creation) triggers `FileWatcher`, which calls `refresh()` → all folders collapse.

### Bug 2: New File in Wrong Location

**Root Cause:** The header "+" button uses `currentFolderURL` (always the root), ignoring any folder selection.

```swift
// FileBrowserView.swift - Header menu
Button {
    if let folder = viewModel.currentFolderURL {  // ← Always root!
        DocumentManager.shared.startFileCreation(type: .markdown, folderURL: folder)
    }
}
```

**Missing Feature:** There's no `selectedFolderURL` concept. The `selectedFileURL` binding only tracks the selected *file*, not folder.

**Context menu works correctly** because it uses `item.url` directly:
```swift
// FileTreeRow context menu - This works!
Button {
    DocumentManager.shared.startFileCreation(type: .markdown, folderURL: item.url)
}
```

---

## 3. Proposed Fixes

### Fix 1: Preserve Expansion State Across Reloads

**Approach A: Store expansion state by URL (Recommended)**

Store expanded folder URLs in a `Set<URL>` on the ViewModel instead of on `FileItem`:

```swift
// FileBrowserViewModel.swift
@Observable
class FileBrowserViewModel {
    // Add this property
    var expandedFolderURLs: Set<URL> = []
    
    // Modify toggleExpanded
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
    
    // Add helper to restore expansion state after reload
    func restoreExpansionState(for item: FileItem) {
        if expandedFolderURLs.contains(item.url) {
            item.isExpanded = true
            item.loadChildren()
            // Recursively restore for children
            if let children = item.children {
                for child in children where child.isDirectory {
                    restoreExpansionState(for: child)
                }
            }
        }
    }
}
```

**Modify refresh to restore state:**
```swift
func refresh() {
    guard currentFolderURL != nil else { return }
    rootItem?.reloadChildren()
    if let root = rootItem {
        restoreExpansionState(for: root)
    }
}
```

**Approach B: In-place child update (More complex)**

Instead of replacing children, update in-place preserving existing items:

```swift
// FileItem.swift
func reloadChildren() {
    guard isDirectory else { return }
    
    let fileManager = FileManager.default
    guard let contents = try? fileManager.contentsOfDirectory(
        at: url,
        includingPropertiesForKeys: [.isDirectoryKey, .isHiddenKey],
        options: [.skipsHiddenFiles]
    ) else { return }
    
    let newURLs = Set(contents.filter { /* filter logic */ }.map { $0.absoluteString })
    let existingByURL = Dictionary(uniqueKeysWithValues: (children ?? []).map { ($0.url.absoluteString, $0) })
    
    // Keep existing items, add new ones, remove deleted
    var updatedChildren: [FileItem] = []
    for content in contents {
        if let existing = existingByURL[content.absoluteString] {
            // Keep existing (preserves isExpanded)
            existing.reloadChildren() // Recursive refresh
            updatedChildren.append(existing)
        } else {
            // New item
            let item = FileItem(url: content)
            if item.isDirectory || item.isSupportedFile {
                updatedChildren.append(item)
            }
        }
    }
    
    children = updatedChildren.sorted { /* sort logic */ }
    childrenLoaded = true
}
```

**Recommendation:** Use **Approach A** — it's simpler, less error-prone, and allows easy persistence to UserDefaults later.

---

### Fix 2: Implement Selected Folder for New Files

**Step 1: Add selectedFolderURL to ViewModel or ContentView**

```swift
// Option A: Add to FileBrowserViewModel
@Observable
class FileBrowserViewModel {
    var selectedFolderURL: URL?  // Currently selected/last-clicked folder
    
    /// Get the target folder for new file creation
    var targetFolderForNewFile: URL? {
        // Priority: selected folder → current folder root
        selectedFolderURL ?? currentFolderURL
    }
}
```

**Step 2: Update folder selection on click**

```swift
// FileTreeRow.swift
.onTapGesture {
    if item.isDirectory {
        // Update selected folder
        viewModel.selectedFolderURL = item.url
        
        withAnimation(Theme.quickAnimation) {
            viewModel.toggleExpanded(item)
        }
    } else {
        // File click - set selected folder to parent
        viewModel.selectedFolderURL = item.url.deletingLastPathComponent()
        selectedFileURL = item.url
    }
}
```

**Step 3: Update header "+" button**

```swift
// FileBrowserView.swift header
Button {
    if let folder = viewModel.targetFolderForNewFile {
        DocumentManager.shared.startFileCreation(type: .markdown, folderURL: folder)
    }
}
```

**Step 4: Visual indicator for selected folder (optional)**

Add a subtle highlight to show which folder is "active":

```swift
// FileTreeRow - add to backgroundColor computed property
private var backgroundColor: Color {
    if isDropTargeted {
        return Theme.accentColor.opacity(0.2)
    } else if item.isDirectory && item.url == viewModel.selectedFolderURL {
        return Theme.sidebarSelectedColor.opacity(0.5)  // Subtle folder selection
    } else if isSelected {
        return Theme.sidebarSelectedColor
    } else if isHovering {
        return Theme.sidebarHoverColor
    }
    return Color.clear
}
```

---

## 4. Recommended Improvements

### A. Persist Expansion State (Optional Enhancement)

Save expanded folders to UserDefaults so they survive app restart:

```swift
// FileBrowserViewModel.swift
private func saveExpandedState() {
    let paths = expandedFolderURLs.map { $0.path }
    UserDefaults.standard.set(paths, forKey: "expandedFolderPaths")
}

private func loadExpandedState() {
    guard let paths = UserDefaults.standard.stringArray(forKey: "expandedFolderPaths") else { return }
    expandedFolderURLs = Set(paths.compactMap { URL(fileURLWithPath: $0) })
}
```

### B. Debounce FileWatcher Refreshes

The current debounce (0.5s) may be too aggressive. Consider:

```swift
// FileWatcher.swift
private let debounceInterval: TimeInterval = 1.0  // Increase to 1 second
```

Or batch multiple events:

```swift
private var pendingRefresh: DispatchWorkItem?

private func handleEvents(numEvents: Int) {
    pendingRefresh?.cancel()
    pendingRefresh = DispatchWorkItem { [weak self] in
        self?.callback()
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: pendingRefresh!)
}
```

### C. Smart Refresh (Only Changed Subtrees)

Instead of refreshing the entire tree, pass event paths to only refresh affected directories:

```swift
// More targeted refresh
func refreshSubtree(at url: URL) {
    guard let item = findItem(at: url) else { return }
    item.reloadChildren()
    restoreExpansionState(for: item)
}
```

---

## 5. Implementation Priority

| Priority | Fix | Effort | Impact |
|----------|-----|--------|--------|
| **P0** | Fix 1A: Store expansion state by URL | 1-2 hours | High - Fixes major UX issue |
| **P0** | Fix 2: Implement selectedFolderURL | 1 hour | High - Fixes major UX issue |
| P1 | Persist expansion state | 30 min | Medium - Nice to have |
| P2 | Debounce/batch FileWatcher | 30 min | Low - Edge case improvement |
| P3 | Smart subtree refresh | 2-3 hours | Low - Performance optimization |

---

## 6. Implementation Checklist

### Phase 1: Critical Bug Fixes

- [ ] Add `expandedFolderURLs: Set<URL>` to `FileBrowserViewModel`
- [ ] Modify `toggleExpanded()` to update the Set
- [ ] Add `restoreExpansionState()` method
- [ ] Call `restoreExpansionState()` after `reloadChildren()` in `refresh()`
- [ ] Add `selectedFolderURL: URL?` to `FileBrowserViewModel`
- [ ] Add `targetFolderForNewFile` computed property
- [ ] Update `FileTreeRow` click handler to set `selectedFolderURL`
- [ ] Update header "+" button to use `targetFolderForNewFile`
- [ ] Test: expand folders, create file, verify folders stay expanded
- [ ] Test: select folder, create file, verify file appears in correct folder

### Phase 2: Enhancements (Optional)

- [ ] Add visual indicator for selected folder
- [ ] Persist expanded state to UserDefaults
- [ ] Improve FileWatcher debouncing
- [ ] Add smart subtree refresh

---

## Appendix: Full Code Patches

### Patch 1: FileBrowserViewModel.swift

```swift
// Add to class properties
var expandedFolderURLs: Set<URL> = []
var selectedFolderURL: URL?

var targetFolderForNewFile: URL? {
    selectedFolderURL ?? currentFolderURL
}

// Replace toggleExpanded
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

// Add new method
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

// Modify refresh
func refresh() {
    guard currentFolderURL != nil else { return }
    rootItem?.reloadChildren()
    if let root = rootItem {
        restoreExpansionState(for: root)
    }
}

// Modify closeFolder to clear state
func closeFolder() {
    stopAccessingSecurityScopedResource()
    rootItem = nil
    currentFolderURL = nil
    fileWatcher = nil
    expandedFolderURLs.removeAll()  // Add this
    selectedFolderURL = nil          // Add this
    clearLastOpenedFolder()
}
```

### Patch 2: FileBrowserView.swift (Header)

```swift
// In headerView, change the new file menu:
Menu {
    Button {
        if let folder = viewModel.targetFolderForNewFile {
            DocumentManager.shared.startFileCreation(type: .markdown, folderURL: folder)
        }
    } label: {
        Label("New File", systemImage: "doc.badge.plus")
    }
    
    Button {
        if let folder = viewModel.targetFolderForNewFile {
            viewModel.createFolder(inFolder: folder)
        }
    } label: {
        Label("New Folder", systemImage: "folder.badge.plus")
    }
}
```

### Patch 3: FileTreeRow (Selection)

```swift
// In onTapGesture:
.onTapGesture {
    if item.isDirectory {
        viewModel.selectedFolderURL = item.url
        withAnimation(Theme.quickAnimation) {
            viewModel.toggleExpanded(item)
        }
    } else {
        viewModel.selectedFolderURL = item.url.deletingLastPathComponent()
        selectedFileURL = item.url
    }
}
```

---

*Analysis completed: 2025-01-26*
