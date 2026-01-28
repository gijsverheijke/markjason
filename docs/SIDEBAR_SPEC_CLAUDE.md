# Sidebar Feature Specifications (Claude)

> Generated for markjason — the lightning-fast markdown & JSON editor for Mac.
> These specs align with the brand philosophy: fast, dark, keyboard-first, zero friction.

---

## Table of Contents

1. [New Folder Functionality](#1-new-folder-functionality)
2. [Pinning Items](#2-pinning-items)
3. [CMD+K Search for Recents](#3-cmdk-search-for-recents)

---

## 1. New Folder Functionality

### Problem Statement

The current "New Folder" implementation has critical UX failures:

1. **No naming step**: Folders are created with automatic names (`New Folder`, `New Folder 2`, etc.) without giving the user the opportunity to name them
2. **Location ambiguity**: When triggered from the Recents home view, users have no idea where the folder is being created
3. **No feedback**: Creation happens silently with no visual confirmation or error handling
4. **Violates core principle**: "One action = one outcome" is broken when the outcome is unclear

**Current broken flow:**
```
User clicks "New Folder" → Folder appears somewhere → User confused
```

**User expectation:**
```
User clicks "New Folder" → User names folder → Folder created at known location
```

### Solution

Implement an **inline folder creation UI** with clear location context and immediate naming.

#### Flow A: Folder View Active (Primary)

When the sidebar is showing a folder's contents:

1. User triggers new folder (click menu or `Cmd+Shift+N`)
2. A temporary "creation row" appears at the top of the folder listing
3. Row contains an editable text field pre-filled with `Untitled Folder` (text fully selected)
4. User types desired name and presses Enter
5. Folder is created, row converts to normal folder row
6. Folder is automatically added to recents

```
┌─────────────────────────────────────┐
│ ← projects                          │
│   /Users/me/projects                │
├─────────────────────────────────────┤
│ 📁 [New Folder Name______] ✓ ✗    │  ← Creation row (focused)
│ 📁 markjason                        │
│ 📁 other-project                    │
│ 📄 README.md                        │
└─────────────────────────────────────┘
```

#### Flow B: Recents Home View (Secondary)

When on the Recents home screen with no folder open:

1. User triggers new folder
2. `NSOpenPanel` (folder selection) opens with prompt "Choose where to create the new folder"
> Ensure consistency with the new file/document UI but provide clarity that it's about a folder. Use .sheet() to avoid regressing on I-beam vs arrow cursor behavior

3. User selects parent directory
4. Sidebar navigates to that directory
5. Inline creation row appears (Flow A continues)

> Handle permission? Alternative, why not handle naming immediately in the dialog, and then we don't even have to navigate to the folder but just show it in recents view so the user can click into it?

This ensures users always know WHERE the folder will be created.

### UI/UX Specification

#### Visual Design

**Creation Row:**
- Background: `Theme.secondaryBackgroundColor` with subtle border
- Text field: Native `NSTextField` styled to match sidebar font
- Icons: Folder icon (dimmed), checkmark button, X button
- Height: Same as normal row (~32pt)

**States:**
| State | Appearance |
|-------|------------|
| Editing | Field focused, text selected, subtle glow border |
| Error | Red border, error text below field |
| Submitting | Field disabled, subtle spinner |

**Keyboard Shortcuts:**
| Shortcut | Action |
|----------|--------|
| `Cmd+Shift+N` | Trigger new folder creation |
| `Enter` | Confirm creation |
| `Escape` | Cancel creation |
| `Tab` | Move to confirm button |

#### Naming Validation

- **Empty name**: Show inline error "Folder name cannot be empty"
- **Name collision**: Show inline error "A folder with this name already exists"
- **Invalid characters** (`/`, `:`): Show inline error "Name contains invalid characters"
- **Name too long** (>255 chars): Show inline error "Name is too long"

#### Animation

- Creation row slides in from top (150ms ease-out)
- On success: row morphs into normal folder row (100ms)
- On cancel: row slides out (100ms)

### Code Architecture

#### Modified Files

**`ViewModels/FileTreeController.swift`**

```swift
// Add state for inline creation
var isCreatingFolder: Bool = false
var pendingFolderName: String = "Untitled Folder"
var folderCreationError: String? = nil

/// Begin inline folder creation flow
func beginFolderCreation() {
    guard currentFolderURL != nil else {
        // No folder open - show folder picker first
        showFolderPickerForCreation()
        return
    }
    isCreatingFolder = true
    pendingFolderName = generateUniqueFolderName()
    folderCreationError = nil
}

/// Validate and create the folder
func confirmFolderCreation() -> Bool {
    guard let parentURL = currentFolderURL else { return false }
    
    // Validate name
    let trimmedName = pendingFolderName.trimmingCharacters(in: .whitespaces)
    if trimmedName.isEmpty {
        folderCreationError = "Folder name cannot be empty"
        return false
    }
    if trimmedName.contains("/") || trimmedName.contains(":") {
        folderCreationError = "Name contains invalid characters"
        return false
    }
    
    let folderURL = parentURL.appendingPathComponent(trimmedName)
    if FileManager.default.fileExists(atPath: folderURL.path) {
        folderCreationError = "A folder with this name already exists"
        return false
    }
    
    do {
        try FileManager.default.createDirectory(
            at: folderURL,
            withIntermediateDirectories: false
        )
        SidebarStore.shared.addRecent(url: folderURL, isDirectory: true)
        cancelFolderCreation()
        refresh()
        return true
    } catch {
        folderCreationError = "Could not create folder: \(error.localizedDescription)"
        return false
    }
}

/// Cancel folder creation
func cancelFolderCreation() {
    isCreatingFolder = false
    pendingFolderName = "Untitled Folder"
    folderCreationError = nil
}

private func generateUniqueFolderName() -> String {
    guard let parentURL = currentFolderURL else { return "Untitled Folder" }
    var name = "Untitled Folder"
    var counter = 1
    while FileManager.default.fileExists(atPath: parentURL.appendingPathComponent(name).path) {
        counter += 1
        name = "Untitled Folder \(counter)"
    }
    return name
}
```

**`Views/Sidebar/FileBrowserView.swift`**

Add a new `FolderCreationRow` component:

```swift
@ViewBuilder
private var folderCreationRow: some View {
    if controller.isCreatingFolder {
        FolderCreationRowView(
            name: $controller.pendingFolderName,
            error: controller.folderCreationError,
            onConfirm: { _ = controller.confirmFolderCreation() },
            onCancel: { controller.cancelFolderCreation() }
        )
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}
```

**New: `Views/Sidebar/FolderCreationRowView.swift`**

```swift
struct FolderCreationRowView: View {
    @Binding var name: String
    let error: String?
    let onConfirm: () -> Void
    let onCancel: () -> Void
    
    @FocusState private var isFocused: Bool
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: Theme.smallPadding) {
                Image(systemName: "folder.badge.plus")
                    .foregroundColor(Theme.tertiaryTextColor)
                    .frame(width: 16)
                
                TextField("Folder name", text: $name)
                    .textFieldStyle(.plain)
                    .font(Theme.sidebarFont)
                    .focused($isFocused)
                    .onSubmit { onConfirm() }
                
                Button(action: onConfirm) {
                    Image(systemName: "checkmark")
                        .foregroundColor(Theme.successColor)
                }
                .buttonStyle(.plain)
                
                Button(action: onCancel) {
                    Image(systemName: "xmark")
                        .foregroundColor(Theme.tertiaryTextColor)
                }
                .buttonStyle(.plain)
            }
            .padding(.vertical, 6)
            .padding(.horizontal, Theme.smallPadding)
            .background(
                RoundedRectangle(cornerRadius: Theme.smallRadius)
                    .fill(Theme.secondaryBackgroundColor)
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.smallRadius)
                            .stroke(error != nil ? Theme.errorColor : Theme.tertiaryTextColor.opacity(0.3), lineWidth: 1)
                    )
            )
            
            if let error = error {
                Text(error)
                    .font(.system(size: 10))
                    .foregroundColor(Theme.errorColor)
                    .padding(.leading, 24)
            }
        }
        .onAppear {
            isFocused = true
        }
        .onExitCommand {
            onCancel()
        }
    }
}
```

### Edge Cases

| Scenario | Handling |
|----------|----------|
| User navigates away during creation | Cancel creation, clear state |
| Permission denied on parent folder | Show error "You don't have permission to create folders here" |
| Disk full | Show error "Not enough disk space" 
> Really? Disk full for creating a folder? No need to handle, just show 'something went wrong' user will find out a different way
| Parent folder deleted while creating | Cancel creation, show alert |
| Very long folder name | Truncate display, validate on submit |
| Rapid double-click on create | Debounce, only one creation row at a time |
| Sandbox restrictions | Check bookmark validity, re-prompt if needed |

---

## 2. Pinning Items

### Problem Statement

The pinning feature exists in code (`SidebarStore.togglePin`) but has zero user-visible effect:

1. **No visual distinction**: Pinned items look identical to unpinned items
2. **No dedicated section**: Pins are not separated from recents
3. **No persistence feedback**: Users don't know if pinning worked
4. **Discovery failure**: Users don't know pinning exists (context menu only)

**Current state:**
- `togglePin()` stores data in UserDefaults ✓
- `isPinned()` can check status ✓
- `pins` array is persisted ✓
- **UI shows nothing** ✗

### Solution

Implement a visible, functional pinning system with clear visual hierarchy and intuitive interactions.

#### Pinned Section

Display pinned items in a dedicated section at the TOP of the sidebar, above Recents:

```
┌─────────────────────────────────────┐
│ My Stuff                        📁 +│
├─────────────────────────────────────┤
│ PINNED                              │
│ 📌 projects                     ✕   │  ← Pinned folder
│ 📌 notes.md                     ✕   │  ← Pinned file
├─────────────────────────────────────┤
│ RECENTS                             │
│ 📁 markjason                        │
│ 📄 README.md                        │
│ 📄 config.json                      │
└─────────────────────────────────────┘
```

#### Visual Indicators

- **Pin icon**: Filled pin (📌) next to pinned item names
- **Section header**: "PINNED" with same styling as "RECENTS"
- **Unpin affordance**: Subtle ✕ button on hover
- **Pin affordance**: Pin outline on hover for unpinned items

### UI/UX Specification

#### Pinning Interactions

| Action | Trigger |
|--------|---------|
| Pin item | Right-click → "Pin" / Click pin icon on hover |
| Unpin item | Right-click → "Unpin" / Click ✕ on hover in pinned section |
| Reorder pins | Drag and drop within pinned section (v2, optional) |

#### Visual States

**Pinned Item Row:**
```swift
HStack {
    Image(systemName: "pin.fill")  // Always visible for pinned items
        .foregroundColor(Theme.accentColor.opacity(0.7))
        .font(.system(size: 10))
        .rotationEffect(.degrees(45))
    
    // ... rest of row
    
    // On hover, show unpin button
    if isHovering {
        Button { unpin() } label: {
            Image(systemName: "xmark")
                .font(.system(size: 9))
                .foregroundColor(Theme.tertiaryTextColor)
        }
    }
}
```

**Unpinned Item Row (on hover):**
```swift
HStack {
    // On hover, show pin button
    if isHovering {
        Button { pin() } label: {
            Image(systemName: "pin")
                .font(.system(size: 10))
                .foregroundColor(Theme.tertiaryTextColor)
        }
    }
    
    // ... rest of row
}
```

#### Keyboard Shortcuts

| Shortcut | Action |
|----------|--------|
| `Cmd+D` | Toggle pin for selected/focused item |
| `↑/↓` in sidebar | Navigate items (including pins) |

#### Animation

- Pin: Item slides up to pinned section (200ms ease-in-out)
- Unpin: Item fades out of pinned section (150ms)
- Section appears/disappears with smooth height animation

### Code Architecture

#### Data Model Enhancement

**`ViewModels/SidebarStore.swift`** - Already has most of what's needed, minor additions:

```swift
// Add ordering support for future drag-reorder
struct SidebarEntry: Codable, Identifiable, Hashable {
    let id: UUID
    let path: String
    let isDirectory: Bool
    var lastAccess: Date
    var bookmarkData: Data?
    var pinnedAt: Date?  // NEW: Track when item was pinned for ordering
    
    // ... existing init
}

// Enhance togglePin to track pin time
func togglePin(url: URL, isDirectory: Bool) {
    let bookmarkData = makeBookmarkData(for: url)
    var items = pins
    if let index = items.firstIndex(where: { $0.path == url.path }) {
        items.remove(at: index)
    } else {
        var entry = SidebarEntry(url: url, isDirectory: isDirectory, bookmarkData: bookmarkData)
        entry.pinnedAt = Date()
        items.insert(entry, at: 0)
    }
    pins = items
}
```

#### View Updates

**`Views/Sidebar/FileBrowserView.swift`**

Update `homeView` to properly separate and style sections:

```swift
private var homeView: some View {
    ScrollView {
        LazyVStack(spacing: Theme.smallPadding) {
            // PINNED SECTION - Always show if pins exist
            if !store.pins.isEmpty {
                pinnedSection
            }
            
            // RECENTS SECTION
            if !store.recents.isEmpty {
                recentsSection
            }
            
            // EMPTY STATE
            if store.recents.isEmpty && store.pins.isEmpty {
                emptyHomeView
            }
        }
        .padding(.horizontal, Theme.mediumPadding)
        .padding(.vertical, Theme.mediumPadding)
    }
}

private var pinnedSection: some View {
    VStack(spacing: Theme.smallPadding) {
        sectionHeader("Pinned")
        ForEach(store.pins) { entry in
            PinnedItemRow(
                entry: entry,
                onOpen: { openSidebarEntry(entry) },
                onUnpin: { store.togglePin(url: entry.url, isDirectory: entry.isDirectory) }
            )
        }
    }
}

private var recentsSection: some View {
    VStack(spacing: Theme.smallPadding) {
        sectionHeader("Recents")
        ForEach(filteredRecents) { entry in
            RecentItemRow(
                entry: entry,
                isPinned: store.isPinned(url: entry.url),
                onOpen: { openSidebarEntry(entry) },
                onPin: { store.togglePin(url: entry.url, isDirectory: entry.isDirectory) }
            )
        }
    }
}

// Filter recents to exclude pinned items (avoid duplication)
private var filteredRecents: [SidebarEntry] {
    store.recents.filter { !store.isPinned(url: $0.url) }
}
```

**New: `Views/Sidebar/PinnedItemRow.swift`**

```swift
struct PinnedItemRow: View {
    let entry: SidebarEntry
    let onOpen: () -> Void
    let onUnpin: () -> Void
    
    @State private var isHovering = false
    
    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: Theme.smallPadding) {
                // Pin indicator
                Image(systemName: "pin.fill")
                    .font(.system(size: 9))
                    .foregroundColor(Theme.accentColor.opacity(0.6))
                    .rotationEffect(.degrees(45))
                    .frame(width: 12)
                
                // File/folder icon
                Image(systemName: iconName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(iconColor)
                    .frame(width: 16)
                
                // Name
                Text(entry.url.lastPathComponent)
                    .font(Theme.sidebarFont)
                    .foregroundColor(Theme.secondaryTextColor)
                    .lineLimit(1)
                
                Spacer()
                
                // Unpin button (on hover)
                if isHovering {
                    Button(action: onUnpin) {
                        Image(systemName: "xmark")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundColor(Theme.tertiaryTextColor)
                    }
                    .buttonStyle(.plain)
                    .transition(.opacity)
                }
            }
            .padding(.vertical, 6)
            .padding(.horizontal, Theme.smallPadding)
            .background(
                RoundedRectangle(cornerRadius: Theme.smallRadius)
                    .fill(isHovering ? Theme.secondaryBackgroundColor.opacity(0.5) : Color.clear)
            )
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .contextMenu {
            Button("Unpin") { onUnpin() }
            Divider()
            Button("Show in Finder") {
                NSWorkspace.shared.activateFileViewerSelecting([entry.url])
            }
        }
    }
    
    // Icon helpers (same as existing)
    private var iconName: String { /* ... */ }
    private var iconColor: Color { /* ... */ }
}
```

### Edge Cases

| Scenario | Handling |
|----------|----------|
| Pinned file/folder deleted | Show "Missing" badge, offer "Remove Pin" in context menu |
| Pinned file/folder moved | Bookmark resolution handles this; update path if possible |
| Duplicate pin attempt | No-op (already pinned) |
| Pin from folder view | Works same as home view; item appears in pinned section |
| Many pins (>10) | Scroll within section; consider collapse/expand for v2 |
| Pin file that's in recents | Remove from recents display (no duplication) |
| App restart | Pins persist via UserDefaults + bookmarks |

---

## 3. CMD+K Search for Recents

### Problem Statement

Users need to quickly find files without visual scanning:

1. **No search exists**: Users must scroll through recents manually
2. **Scaling problem**: With 20 recent items, finding one is slow
3. **Keyboard-first violation**: Power users expect `Cmd+K` command palette
4. **Brand alignment**: "Opens before your finger leaves the trackpad" should apply to finding files too

**User expectation:**
```
Cmd+K → Type "read" → See "README.md" → Enter → File opens
Total time: <1 second
```

### Solution

Implement a **Cmd+K command palette** optimized for recent files and pinned items.

#### Search Scope (Priority Order)

1. **Pinned items** (highest priority - user explicitly marked these)
2. **Recent files** (files opened/edited recently)
3. **Recent folders** (folders browsed recently)
4. **Current folder contents** (if a folder is open in sidebar)
5. **One-level deep scan** (optional, async - files inside recent folders)

#### Visual Design

```
┌─────────────────────────────────────────────────────────┐
│ 🔍  Search recents...                                   │
├─────────────────────────────────────────────────────────┤
│ PINNED                                                  │
│   📌 README.md                    ~/projects/markjason  │ ← Selected
│   📌 config.json                  ~/projects/markjason  │
├─────────────────────────────────────────────────────────┤
│ RECENTS                                                 │
│   📄 notes.md                     ~/Documents           │
│   📁 other-project                ~/projects            │
│   📄 package.json                 ~/projects/webapp     │
└─────────────────────────────────────────────────────────┘
        Press Enter to open • Esc to close
```

### UI/UX Specification

#### Overlay Appearance

- **Position**: Centered horizontally, 20% from top of window
- **Size**: 500px wide, max 400px tall (scrollable)
- **Background**: `Theme.primaryBackgroundColor` with subtle shadow
- **Border**: 1px `Theme.tertiaryTextColor.opacity(0.2)`
- **Corner radius**: 12px

#### Search Behavior

| Behavior | Specification |
|----------|---------------|
| Activation | `Cmd+K` anywhere in app |
| Debounce | 100ms (fast enough to feel instant) |
| Matching | Fuzzy match on filename, case-insensitive |
| Ranking | Pinned > Recents by lastAccess > Folder contents |
| Max results | 20 items (performance) |

#### Keyboard Navigation

| Key | Action |
|-----|--------|
| `↓` / `Ctrl+N` | Next result |
| `↑` / `Ctrl+P` | Previous result |
| `Enter` | Open selected item |
| `Cmd+Enter` | Open and close palette |
| `Escape` | Close palette |
| `Tab` | Cycle through sections |

#### Result Item Display

```
┌────────────────────────────────────────────┐
│ 📄  README.md          ~/projects/markjason │
│ ↑    ↑                        ↑             │
│ icon filename              path (muted)     │
└────────────────────────────────────────────┘
```

- **Icon**: File type icon (same as sidebar)
- **Filename**: Primary text, `Theme.secondaryTextColor`
- **Path**: Secondary text, `Theme.tertiaryTextColor`, truncated from left if needed

#### Empty/Loading States

**No query:**
```
┌─────────────────────────────────────┐
│ 🔍  Search recents...               │
├─────────────────────────────────────┤
│     Type to search pinned items     │
│     and recent files                │
└─────────────────────────────────────┘
```

**No results:**
```
┌─────────────────────────────────────┐
│ 🔍  xyz123                          │
├─────────────────────────────────────┤
│     No matching files found         │
│     Try a different search term     │
└─────────────────────────────────────┘
```

**Loading (deep scan):**
```
┌─────────────────────────────────────┐
│ 🔍  config                          │
├─────────────────────────────────────┤
│   📄 config.json         ~/projects │
│   ⏳ Searching folders...           │  ← Only shows during async scan
└─────────────────────────────────────┘
```

### Code Architecture

#### New Files

**`Views/Components/SearchOverlayView.swift`**

```swift
import SwiftUI

struct SearchOverlayView: View {
    @Binding var isPresented: Bool
    @StateObject private var viewModel = SearchOverlayViewModel()
    @FocusState private var isSearchFocused: Bool
    
    var body: some View {
        ZStack {
            // Backdrop
            Color.black.opacity(0.3)
                .ignoresSafeArea()
                .onTapGesture { isPresented = false }
            
            // Palette
            VStack(spacing: 0) {
                searchField
                Divider().overlay(Theme.dividerColor)
                resultsList
                footer
            }
            .frame(width: 500)
            .frame(maxHeight: 400)
            .background(Theme.primaryBackgroundColor)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.tertiaryTextColor.opacity(0.2), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.3), radius: 20, y: 10)
        }
        .onAppear {
            isSearchFocused = true
            viewModel.loadInitialResults()
        }
        .onExitCommand { isPresented = false }
    }
    
    private var searchField: some View {
        HStack(spacing: Theme.smallPadding) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(Theme.tertiaryTextColor)
            
            TextField("Search recents...", text: $viewModel.query)
                .textFieldStyle(.plain)
                .font(.system(size: 16))
                .foregroundColor(Theme.primaryTextColor)
                .focused($isSearchFocused)
                .onSubmit { openSelectedResult() }
        }
        .padding(Theme.mediumPadding)
    }
    
    private var resultsList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(viewModel.groupedResults.enumerated()), id: \.offset) { sectionIndex, section in
                        searchSection(section, proxy: proxy)
                    }
                }
            }
            .onChange(of: viewModel.selectedIndex) { _, newIndex in
                if let item = viewModel.flatResults[safe: newIndex] {
                    proxy.scrollTo(item.id, anchor: .center)
                }
            }
        }
    }
    
    private func searchSection(_ section: SearchResultSection, proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Section header
            Text(section.title.uppercased())
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(Theme.tertiaryTextColor)
                .tracking(1)
                .padding(.horizontal, Theme.mediumPadding)
                .padding(.top, Theme.smallPadding)
                .padding(.bottom, 4)
            
            // Results
            ForEach(section.results) { result in
                SearchResultRow(
                    result: result,
                    isSelected: viewModel.isSelected(result),
                    onSelect: { selectAndOpen(result) }
                )
                .id(result.id)
            }
        }
    }
    
    private var footer: some View {
        HStack {
            Text("↵ Open")
            Text("•")
            Text("↑↓ Navigate")
            Text("•")
            Text("esc Close")
        }
        .font(.system(size: 10))
        .foregroundColor(Theme.tertiaryTextColor)
        .padding(.vertical, Theme.smallPadding)
    }
    
    private func openSelectedResult() {
        guard let result = viewModel.selectedResult else { return }
        selectAndOpen(result)
    }
    
    private func selectAndOpen(_ result: SearchResult) {
        isPresented = false
        
        if result.isDirectory {
            SidebarStore.shared.addRecent(url: result.url, isDirectory: true)
            FileTreeController.shared?.openFolder(result.url)
        } else {
            SidebarStore.shared.addRecent(url: result.url, isDirectory: false)
            DocumentManager.shared.openDocument(at: result.url)
        }
    }
}
```

**`ViewModels/SearchOverlayViewModel.swift`**

```swift
import SwiftUI
import Combine

struct SearchResult: Identifiable, Hashable {
    let id: UUID
    let url: URL
    let isDirectory: Bool
    let isPinned: Bool
    let matchScore: Int
    
    var name: String { url.lastPathComponent }
    var pathHint: String {
        let parent = url.deletingLastPathComponent().path
        return parent.replacingOccurrences(of: NSHomeDirectory(), with: "~")
    }
}

struct SearchResultSection {
    let title: String
    let results: [SearchResult]
}

@Observable
class SearchOverlayViewModel {
    var query: String = "" {
        didSet { debouncedSearch() }
    }
    var groupedResults: [SearchResultSection] = []
    var selectedIndex: Int = 0
    var isSearching: Bool = false
    
    private var searchTask: Task<Void, Never>?
    private let debounceMs: UInt64 = 100_000_000 // 100ms in nanoseconds
    
    var flatResults: [SearchResult] {
        groupedResults.flatMap(\.results)
    }
    
    var selectedResult: SearchResult? {
        flatResults[safe: selectedIndex]
    }
    
    func isSelected(_ result: SearchResult) -> Bool {
        selectedResult?.id == result.id
    }
    
    func loadInitialResults() {
        // Show all pinned + recent items when query is empty
        performSearch(query: "")
    }
    
    func selectNext() {
        let max = flatResults.count - 1
        selectedIndex = min(selectedIndex + 1, max)
    }
    
    func selectPrevious() {
        selectedIndex = max(selectedIndex - 1, 0)
    }
    
    private func debouncedSearch() {
        searchTask?.cancel()
        searchTask = Task {
            try? await Task.sleep(nanoseconds: debounceMs)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                performSearch(query: query)
            }
        }
    }
    
    private func performSearch(query: String) {
        let store = SidebarStore.shared
        let normalizedQuery = query.lowercased().trimmingCharacters(in: .whitespaces)
        
        var sections: [SearchResultSection] = []
        
        // 1. Pinned items
        let pinnedMatches = store.pins
            .filter { matchesQuery($0, query: normalizedQuery) }
            .map { SearchResult(id: $0.id, url: $0.url, isDirectory: $0.isDirectory, isPinned: true, matchScore: scoreMatch($0, query: normalizedQuery)) }
            .sorted { $0.matchScore > $1.matchScore }
        
        if !pinnedMatches.isEmpty {
            sections.append(SearchResultSection(title: "Pinned", results: pinnedMatches))
        }
        
        // 2. Recent items (excluding already-shown pinned items)
        let pinnedPaths = Set(store.pins.map(\.path))
        let recentMatches = store.recents
            .filter { !pinnedPaths.contains($0.path) }
            .filter { matchesQuery($0, query: normalizedQuery) }
            .map { SearchResult(id: $0.id, url: $0.url, isDirectory: $0.isDirectory, isPinned: false, matchScore: scoreMatch($0, query: normalizedQuery)) }
            .sorted { $0.matchScore > $1.matchScore }
            .prefix(15)
        
        if !recentMatches.isEmpty {
            sections.append(SearchResultSection(title: "Recents", results: Array(recentMatches)))
        }
        
        // 3. Current folder contents (if folder is open)
        if let controller = FileTreeController.shared,
           let children = controller.rootNode?.children,
           !normalizedQuery.isEmpty {
            let folderMatches = children
                .filter { normalizedQuery.isEmpty || $0.name.lowercased().contains(normalizedQuery) }
                .map { SearchResult(id: UUID(), url: $0.url, isDirectory: $0.isDirectory, isPinned: false, matchScore: scoreName($0.name, query: normalizedQuery)) }
                .sorted { $0.matchScore > $1.matchScore }
                .prefix(10)
            
            if !folderMatches.isEmpty {
                sections.append(SearchResultSection(title: "Current Folder", results: Array(folderMatches)))
            }
        }
        
        groupedResults = sections
        selectedIndex = 0
    }
    
    private func matchesQuery(_ entry: SidebarEntry, query: String) -> Bool {
        if query.isEmpty { return true }
        return entry.url.lastPathComponent.lowercased().contains(query)
    }
    
    private func scoreMatch(_ entry: SidebarEntry, query: String) -> Int {
        scoreName(entry.url.lastPathComponent, query: query)
    }
    
    private func scoreName(_ name: String, query: String) -> Int {
        if query.isEmpty { return 0 }
        let lowercaseName = name.lowercased()
        
        // Exact match = highest score
        if lowercaseName == query { return 100 }
        
        // Prefix match = high score
        if lowercaseName.hasPrefix(query) { return 80 }
        
        // Contains = medium score
        if lowercaseName.contains(query) { return 50 }
        
        return 0
    }
}

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
```

**`Views/Components/SearchResultRow.swift`**

```swift
struct SearchResultRow: View {
    let result: SearchResult
    let isSelected: Bool
    let onSelect: () -> Void
    
    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: Theme.smallPadding) {
                // Icon
                Image(systemName: iconName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(iconColor)
                    .frame(width: 16)
                
                // Name
                Text(result.name)
                    .font(.system(size: 13))
                    .foregroundColor(Theme.secondaryTextColor)
                    .lineLimit(1)
                
                Spacer()
                
                // Path hint
                Text(result.pathHint)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.tertiaryTextColor)
                    .lineLimit(1)
                    .truncationMode(.head)
            }
            .padding(.vertical, 8)
            .padding(.horizontal, Theme.mediumPadding)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isSelected ? Theme.accentColor.opacity(0.15) : Color.clear)
            )
        }
        .buttonStyle(.plain)
    }
    
    private var iconName: String {
        if result.isDirectory { return "folder" }
        let ext = result.url.pathExtension.lowercased()
        switch ext {
        case "md", "markdown": return "doc.text"
        case "json": return "curlybraces"
        case "env": return "key.fill"
        default: return "doc"
        }
    }
    
    private var iconColor: Color {
        if result.isDirectory { return Theme.tertiaryTextColor }
        let ext = result.url.pathExtension.lowercased()
        switch ext {
        case "md", "markdown": return Theme.markdownColor.opacity(0.7)
        case "json": return Theme.jsonColor.opacity(0.7)
        default: return Theme.tertiaryTextColor
        }
    }
}
```

#### Integration

**`App/ContentView.swift`** - Add keyboard shortcut and overlay:

```swift
struct ContentView: View {
    @State private var showSearchOverlay = false
    
    var body: some View {
        // ... existing content
        .overlay {
            if showSearchOverlay {
                SearchOverlayView(isPresented: $showSearchOverlay)
            }
        }
        .keyboardShortcut("k", modifiers: .command) {
            showSearchOverlay = true
        }
    }
}
```

### Edge Cases

| Scenario | Handling |
|----------|----------|
| Empty query | Show all pinned items + recent items (browsing mode) |
| No results | Show "No matching files found" with hint |
| Missing pinned file | Still show in results with "Missing" indicator; show error on open |
| Query too short | Start filtering at 1 character (no minimum) |
| Very long results list | Virtual scroll with `LazyVStack`; max 20 visible results |
| Rapid typing | Debounce prevents excessive re-renders |
| File opened from search | Add to recents, close palette |
| Folder opened from search | Navigate sidebar to folder, close palette |
| Search while loading folder | Show available results; don't block on folder load |
| Special characters in query | Escape regex special chars; allow literal search |

### Performance Constraints

- **No recursive scans**: Only search in-memory lists (pins, recents) and current folder
- **Async deep scan** (optional, v2): Can add one-level-deep scan of recent folders with strict timeout (200ms)
- **Result caching**: Cache folder contents for 30 seconds to avoid repeated disk access
- **Memory budget**: Keep result list under 100 items total across all sections

---

## Implementation Priority

| Priority | Feature | Effort | Impact |
|----------|---------|--------|--------|
| **P0** | CMD+K Search | Medium | High - unlocks keyboard-first workflow |
| **P1** | New Folder naming | Low | High - fixes broken feature |
| **P2** | Pinning visibility | Low | Medium - makes existing feature usable |

**Recommended order:**
1. Fix new folder (quick win, fixes embarrassing bug)
2. Add pinning UI (builds on existing code, easy)
3. Implement CMD+K (largest effort, biggest impact)

---

## Testing Checklist

### New Folder
- [ ] Create folder in active folder view
- [ ] Create folder from home view (picker flow)
- [ ] Duplicate name handling
- [ ] Cancel creation with Escape
- [ ] Permission denied error
- [ ] Navigate away during creation

### Pinning
- [ ] Pin from context menu
- [ ] Unpin from context menu
- [ ] Unpin from hover ✕ button
- [ ] Pinned section displays correctly
- [ ] Pins persist across app restart
- [ ] Missing pinned item handling
- [ ] No duplicate display (pinned item not in recents too)

### CMD+K Search
- [ ] Opens with Cmd+K
- [ ] Closes with Escape
- [ ] Keyboard navigation (↑/↓)
- [ ] Enter opens file
- [ ] Search filters correctly
- [ ] Empty state displays
- [ ] No results state displays
- [ ] Pinned items prioritized
- [ ] Performance with 20 recents

---

*Spec version: 1.0 — January 2025*
*Author: Claude (Anthropic)*
