# Markjason Performance Optimization Plan (Codex)

Generated: 2026-03-18

Scope:
- Reviewed all 70 Swift files under `markjason/markjason`.
- This document is analysis only. No app code was changed.
- Focus areas: editor latency, hidden-tab work, file I/O, parsing, memory churn, observation fan-out, and string/regex hot paths.

## Executive Summary

Highest-return work, in order:

1. Move all document save paths off the main thread.
2. Stop full-document syntax highlighting on the main thread after each edit.
3. Reduce hidden-tab work by scoping or disabling heavyweight observers when a tab is not selected.
4. Replace `text.hashValue`-driven invalidation with explicit edit revisions and incremental metadata.
5. Make JSON read mode collapse/search updates incremental instead of refiltering the full node list.
6. Stop clearing global render/highlight caches every time any tab closes.

The biggest current cost centers are not isolated micro-optimizations; they are architectural hot paths in the editing loop:
- disk writes during autosave/manual save
- full-document highlighting and attribute resets
- broad `NotificationCenter` fan-out across all cached tabs
- whole-string hashing/splitting for derived data

## Main-Thread I/O and Parsing

### 1. Move all save/write paths off the main thread

- Impact: High
- Files:
  - `markjason/markjason/App/ContentView.swift:474-493`
  - `markjason/markjason/App/ContentView.swift:707-728`
  - `markjason/markjason/ViewModels/DocumentManager.swift:575-627`
- Current code:

```swift
DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
    try document.text.write(to: url, atomically: true, encoding: .utf8)
}

autoSaveService.documentDidChange { [self] in
    try newText.write(to: url, atomically: true, encoding: .utf8)
}

try document.text.write(to: url, atomically: true, encoding: .utf8)
```

- Proposed change:
  - Introduce a serial save executor per document or per file URL.
  - Perform disk writes and file-attribute refreshes off main.
  - Hop back to main only to update `hasUnsavedChanges`, `originalHash`, watcher metadata, and UI error state.
  - Make queued autosaves last-write-wins so older closures cannot overwrite newer text.
- Expected impact:
  - Removes visible typing hitches during autosave.
  - Reduces UI stalls on slow disks, network volumes, or large files.
  - Improves tab close/save responsiveness.

### 2. JSON read-mode edits reparse and reserialize the full document on the main thread

- Impact: Medium
- File: `markjason/markjason/Views/Editor/JSONReadView.swift:270-318`
- Current code:

```swift
var json = try JSONSerialization.jsonObject(with: data, options: [.mutableContainers, .mutableLeaves])
...
let updatedData = try JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys])
if let updatedText = String(data: updatedData, encoding: .utf8) {
    text = updatedText
}
```

- Proposed change:
  - Reuse the existing detached-task pattern already used by `parseJSONAsync()`.
  - Apply JSON mutation, pretty-printing, and string conversion off main, then publish the resulting text back on main.
  - If editable JSON read mode stays enabled for large files, consider mutating a structured model first and serializing lazily.
- Expected impact:
  - Removes a synchronous UI stall each time a value is edited in read mode.
  - Especially noticeable for large pretty-printed JSON documents.

### 3. File watchers do synchronous change verification and retries on the main queue

- Impact: Medium
- Files:
  - `markjason/markjason/Services/FileWatcherService.swift:33-50`
  - `markjason/markjason/Services/FileWatcherService.swift:75-143`
  - `markjason/markjason/Services/FolderWatcherService.swift:29-46`
  - `markjason/markjason/Services/FolderWatcherService.swift:77-129`
- Current code:

```swift
let source = DispatchSource.makeFileSystemObjectSource(..., queue: .main)
...
guard let document = DocumentManager.shared.document(byId: documentId),
      DocumentManager.shared.checkFileChanged(document: document) else {
    return
}
...
let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir)
```

- Proposed change:
  - Keep the event handler minimal on main or move the dispatch source to a utility queue.
  - Push `fileExists`, file-attribute reads, watcher restart retries, and directory-gone verification off main.
  - Reduce verbose `logger.info` calls for high-frequency folder changes in production builds.
- Expected impact:
  - Fewer UI interruptions during external edits, AI-generated file writes, or bulk folder activity.
  - Better responsiveness while a watched folder is changing rapidly.

### 4. Opening files uses a double-allocation read path

- Impact: Medium
- File: `markjason/markjason/ViewModels/DocumentManager.swift:76-110`
- Current code:

```swift
guard let data = try? Data(contentsOf: url),
      let text = String(data: data, encoding: .utf8) else {
    ...
}
```

- Proposed change:
  - Prefer a single-step string read or memory-mapped data when safe.
  - Keep the background queue, but avoid `Data -> String` duplication for large documents.
  - Mirror the same optimization in the reload path, which uses the same pattern.
- Expected impact:
  - Lower peak memory while opening or reloading large files.
  - Less allocator pressure during document open bursts.

## Editor Rendering and Hidden-Tab Work

### 5. Cached tabs keep heavyweight editors and previews fully alive, including broad observers

- Impact: High
- Files:
  - `markjason/markjason/App/ContentView.swift:34-74`
  - `markjason/markjason/Views/Editor/SyntaxTextView.swift:315-420`
  - `markjason/markjason/Views/Editor/SyntaxTextView.swift:572-591`
  - `markjason/markjason/Views/Editor/MarkdownPreviewView.swift:307-489`
  - `markjason/markjason/Views/Editor/EditorFindOverlay.swift:45-107`
- Current code:

```swift
ForEach(documentManager.openDocuments) { document in
    DocumentEditorView(document: document, isSelected: document.id == documentManager.selectedDocumentId)
        .opacity(document.id == documentManager.selectedDocumentId ? 1 : 0)
        .zIndex(document.id == documentManager.selectedDocumentId ? 1 : 0)
        .allowsHitTesting(document.id == documentManager.selectedDocumentId)
}
```

and multiple observers of the form:

```swift
NotificationCenter.default.addObserver(forName: ..., object: nil, queue: .main) { ... }
```

- Proposed change:
  - Keep the current no-destroy tab strategy if needed for UX, but deactivate expensive observer paths for non-selected tabs.
  - Scope observers to concrete objects whenever possible instead of `object: nil`.
  - Move command routing higher in the tree so only the active editor/preview responds.
  - Gate scroll tracking, find highlighting, copy-as-image, and reload work behind `isSelected`.
- Expected impact:
  - Prevents event fan-out from growing linearly with open tab count.
  - Reduces hidden work during scroll, find, reload, and mode-switch events.
  - Improves scalability for users with many open documents.

### 6. Full-document syntax highlighting and attribute reset happen on the main thread after each edit

- Impact: High
- Files:
  - `markjason/markjason/Views/Editor/SyntaxTextView.swift:913-968`
  - `markjason/markjason/Services/SyntaxHighlighter.swift:161-214`
- Current code:

```swift
let workItem = DispatchWorkItem { [weak self] in
    self?.applyHighlighting()
}
DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: workItem)

let highlighted = SyntaxHighlighter.shared.highlight(code: text, language: language)
textStorage.setAttributes([:], range: fullRange)
highlighted.enumerateAttributes(...) { attrs, range, _ in
    textStorage.addAttributes(mergedAttrs, range: range)
}
```

- Proposed change:
  - Separate parsing/tokenization from AppKit mutation.
  - Highlight an immutable text snapshot on a background executor, then apply only dirty ranges on main.
  - Prefer incremental highlighting around the edited region, visible range, or syntactic block instead of always reprocessing the full document.
  - If full highlighting must remain, at least avoid clearing/reapplying the entire attribute set every cycle.
- Expected impact:
  - Major improvement to typing smoothness in markdown, JSON, and env files.
  - Lower CPU spikes on large documents.

### 7. `updateNSView` performs a full-string comparison during SwiftUI updates

- Impact: Medium
- File: `markjason/markjason/Views/Editor/SyntaxTextView.swift:151-157`
- Current code:

```swift
let textDiffers = textView.currentText != text
let shouldUpdate = textDiffers && (!context.coordinator.isEditing || context.coordinator.forceNextUpdate)
```

- Proposed change:
  - Replace full string equality with an explicit revision or edit-generation number on `OpenDocument`.
  - Use `reloadToken` only for forced reload behavior inside `NSViewRepresentable`, not as a general text-diff signal.
  - Cache the last applied revision in the coordinator.
- Expected impact:
  - Eliminates repeated O(n) string comparisons during frequent SwiftUI reconciliation.
  - Reduces needless work for large open documents.

### 8. Find-as-you-type does full-document scans in multiple views

- Impact: Medium
- Files:
  - `markjason/markjason/Views/Editor/EditorFindOverlay.swift:45-128`
  - `markjason/markjason/Views/Editor/MarkdownPreviewView.swift:64-118`
  - `markjason/markjason/Views/Editor/JSONReadView.swift:136-161`
  - `markjason/markjason/Views/Editor/EnvReadView.swift:65-72`
- Current code:

```swift
let matches = findRanges(in: text, query: query)
...
let matches = nodes.compactMap { node in
    node.matchesSearch(query) ? node.id : nil
}
...
return entries.filter {
    $0.key.lowercased().contains(query) ||
    $0.value.lowercased().contains(query)
}
```

- Proposed change:
  - Centralize document search indexing/caching instead of reimplementing full scans in each view.
  - Cache lowercased searchable forms where possible.
  - Keep searches debounced and off main for large documents when the find UI is visible.
- Expected impact:
  - Less lag while typing in find bars.
  - Avoids duplicated logic and duplicated scans across read/raw modes.

## State Invalidation, Caching, and Observation

### 9. Hash-based invalidation causes repeated whole-text work for headings, token count, and dirty state

- Impact: High
- Files:
  - `markjason/markjason/ViewModels/DocumentManager.swift:775-797`
  - `markjason/markjason/ViewModels/DocumentManager.swift:857-862`
  - `markjason/markjason/App/ContentView.swift:695-703`
  - `markjason/markjason/Services/HeadingExtractor.swift:11-45`
  - `markjason/markjason/Services/TokenEstimator.swift:6-8`
- Current code:

```swift
let currentHash = text.hashValue
guard _headingsTextHash != currentHash else { return }
headings = HeadingExtractor.extractHeadings(from: text)

let currentHash = text.hashValue
if let cached = _cachedTokenCount, _tokenCountTextHash == currentHash { ... }

hasUnsavedChanges = text.hashValue != originalHash

document.text.components(separatedBy: "\n").count >= 100
```

- Proposed change:
  - Add an explicit `textRevision` or `contentVersion` to `OpenDocument`.
  - Derive `hasUnsavedChanges` from revision comparison or a dirty flag set at mutation time.
  - Maintain cached line count, heading list, and token estimate incrementally or recompute them on a background queue after a debounce.
  - Avoid `components(separatedBy:)` when only the line count is needed.
- Expected impact:
  - Large CPU reduction in the edit loop for long markdown files.
  - More stable performance as document size grows.

### 10. Closing any tab flushes all render/highlight caches

- Impact: High
- Files:
  - `markjason/markjason/ViewModels/DocumentManager.swift:468-476`
  - `markjason/markjason/Services/MarkdownRenderer.swift:15-20`
- Current code:

```swift
MarkdownRenderer.shared.clearCache()
CodeBlockHighlighter.shared.clearCache()
SyntaxHighlighter.shared.clearCache()
```

- Proposed change:
  - Do not clear global caches on every close.
  - Let the existing LRU policies evict naturally.
  - If per-document cleanup is required, namespace cache keys by document or source hash and evict only affected entries.
- Expected impact:
  - Preserves warm caches for remaining tabs.
  - Improves tab switching, preview reopen, and repeated mode toggles.
  - Reduces CPU churn caused by rebuilding highlights/renders that were already cached.

### 11. Search overlay does repeated grouping and index lookup work in the view layer

- Impact: Medium
- Files:
  - `markjason/markjason/Views/Components/SearchOverlayView.swift:105-126`
  - `markjason/markjason/ViewModels/SearchOverlayViewModel.swift:133-209`
- Current code:

```swift
ForEach(groupedResults, id: \.category) { group in
    ForEach(Array(group.results.enumerated()), id: \.element.id) { localIndex, result in
        let globalIndex = globalIndex(for: result)
```

and:

```swift
let categoryResults = viewModel.results.filter { $0.category == category }
...
viewModel.results.firstIndex(where: { $0.id == result.id }) ?? 0
```

- Proposed change:
  - Build grouped sections once in the view model when `results` changes.
  - Precompute each row's global index and selected state.
  - Keep the view layer render-only.
- Expected impact:
  - Lower overlay render cost during rapid keyboard navigation and query updates.
  - Cleaner separation between observation and rendering.

### 12. Sidebar render path repeatedly rebuilds pinned-path state and performs linear pin lookups

- Impact: Medium
- Files:
  - `markjason/markjason/Views/Sidebar/FileBrowserView.swift:108-112`
  - `markjason/markjason/Views/Sidebar/FileBrowserView.swift:183-201`
  - `markjason/markjason/Views/Sidebar/FileBrowserView.swift:229-236`
  - `markjason/markjason/ViewModels/SidebarStore.swift:79-94`
  - `markjason/markjason/ViewModels/SidebarStore.swift:154-160`
- Current code:

```swift
let pinnedPaths = Set(store.pins.map { $0.path })
return store.recents.filter { !pinnedPaths.contains($0.path) }

isPinned: store.isPinned(url: node.url)

func isPinned(url: URL) -> Bool {
    pins.contains(where: { $0.path == url.path })
}
```

- Proposed change:
  - Maintain an observed `Set<String>` of pinned paths in `SidebarStore`.
  - Expose prefiltered recents and pin membership from the store instead of recomputing inside the view.
  - Coalesce `saveEntriesAsync()` so repeated recent/pin updates do not spawn a separate encode task each time.
- Expected impact:
  - Lower sidebar recomputation cost.
  - Fewer background encoding tasks when the sidebar state changes quickly.

## JSON and Folder Data Structures

### 13. JSON read mode refilters all nodes on every collapse/search update

- Impact: High
- Files:
  - `markjason/markjason/Views/Editor/JSONReadView.swift:114-123`
  - `markjason/markjason/Views/Editor/JSONReadView.swift:136-161`
  - `markjason/markjason/Views/Editor/JSONReadView.swift:320-357`
- Current code:

```swift
visibleNodesCache = nodes.filter { node in
    for ancestorId in node.ancestorIds {
        if collapsed.contains(ancestorId) { return false }
    }
    return true
}

let matches = nodes.compactMap { node in
    node.matchesSearch(query) ? node.id : nil
}

nodesById = Dictionary(uniqueKeysWithValues: newNodes.map { ($0.id, $0) })
updateVisibleNodesCache()
scheduleSearch()
```

- Proposed change:
  - Precompute child spans or subtree ranges so expand/collapse can splice visible rows incrementally.
  - Precompute lowercase searchable strings per node at parse time.
  - Build `nodesById`, visible-row state, and search index off main before calling `finishParse`.
- Expected impact:
  - Much faster expand/collapse behavior for large JSON files.
  - Lower main-thread work after parsing.

### 14. Folder loading still does avoidable per-child metadata work

- Impact: Medium
- File: `markjason/markjason/Models/FileSystem/FileTreeNode.swift:84-118`
- Current code:

```swift
let contents = try? fileManager.contentsOfDirectory(
    at: url,
    includingPropertiesForKeys: [.isDirectoryKey, .isHiddenKey],
    options: []
)

let items = contents
    .compactMap { url -> FileTreeNode? in
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isHiddenKey])
        let isDir = values?.isDirectory ?? false
        let isHidden = values?.isHidden ?? false
        let node = FileTreeNode(url: url, isDirectory: isDir, isHidden: isHidden)
```

- Proposed change:
  - Reuse the prefetched directory resource values instead of forcing another metadata lookup pass.
  - Filter unsupported file extensions before constructing full `FileTreeNode` instances.
  - If folder sizes grow, consider sorting lightweight structs first and creating view models only for visible entries.
- Expected impact:
  - Lower folder open/refresh latency.
  - Less object churn when a folder contains many unsupported files.

## String, Regex, and Allocation Hot Paths

### 15. Regex compilation still occurs inside hot methods

- Impact: Medium
- Files:
  - `markjason/markjason/Services/SyntaxHighlighter.swift:313-338`
  - `markjason/markjason/Models/Document/DocumentType.swift:103-118`
  - `markjason/markjason/Utilities/JSONPasteHelper.swift:37-109`
- Current code:

```swift
let fencePattern = try! NSRegularExpression(...)
let listPattern = try! NSRegularExpression(...)

guard let regex = try? NSRegularExpression(pattern: envPattern) else { return false }

if let regex = try? NSRegularExpression(pattern: trailingCommaPattern, options: []) { ... }
if let regex = try? NSRegularExpression(pattern: singleQuotePattern, options: []) { ... }
if let regex = try? NSRegularExpression(pattern: unquotedKeyPattern, options: []) { ... }
```

- Proposed change:
  - Hoist these to `static let` compiled regexes.
  - Avoid rebuilding regex objects in routines that can run repeatedly while editing or pasting.
- Expected impact:
  - Fewer transient allocations.
  - Lower CPU overhead in highlighting, env detection, and smart-paste repair flows.

### 16. Code block highlighting uses O(matches²) overlap checks

- Impact: Medium
- File: `markjason/markjason/Services/CodeBlockHighlighter.swift:173-248`
- Current code:

```swift
var highlighted: [NSRange] = []
...
guard let r = match?.range, !overlaps(r, tracked) else { return }
...
private func overlaps(_ range: NSRange, _ ranges: [NSRange]) -> Bool {
    ranges.contains { NSIntersectionRange(range, $0).length > 0 }
}
```

- Proposed change:
  - Track highlighted ranges in sorted order and short-circuit by last end offset, or use a lightweight interval structure.
  - If precedence ordering is sufficient, avoid checking every prior match for every new match.
- Expected impact:
  - Faster code-block highlighting in long fenced blocks with many regex matches.
  - Less superlinear growth as match count increases.

### 17. ENV read mode reparses and refilters the full dataset on the main thread

- Impact: Low to Medium
- Files:
  - `markjason/markjason/Views/Editor/EnvReadView.swift:55-72`
  - `markjason/markjason/Views/Editor/EnvReadView.swift:108-109`
  - `markjason/markjason/Views/Editor/EnvReadView.swift:142-194`
- Current code:

```swift
.onAppear { parseEnv() }
.onChange(of: text) { _, _ in parseEnv() }

private var filteredEntries: [EnvEntry] {
    let query = searchQuery.lowercased()
    return entries.filter {
        $0.key.lowercased().contains(query) ||
        $0.value.lowercased().contains(query)
    }
}
```

- Proposed change:
  - Parse env text off main for large files.
  - Store lowercased search keys/values once per entry when parsing.
  - Reuse filtered results while `searchQuery` is unchanged.
- Expected impact:
  - Modest improvement for large `.env` files and filter-as-you-type.

### 18. Markdown render path still does avoidable split/join and fresh-builder allocation work

- Impact: Low
- Files:
  - `markjason/markjason/Services/MarkdownRenderer.swift:15-48`
  - `markjason/markjason/Services/HeadingExtractor.swift:11-45`
- Current code:

```swift
let builder = AttributedStringBuilder()
...
let lines = markdown.components(separatedBy: "\n")
...
let lines = text.components(separatedBy: "\n")
```

- Proposed change:
  - Avoid repeated `components(separatedBy:)` when line streaming or substring traversal is sufficient.
  - Consider pooling `AttributedStringBuilder` scratch state if rendering frequency stays high.
  - Keep this lower priority than save/highlight/observer work, because the LRU cache already masks part of the cost.
- Expected impact:
  - Small but measurable reduction in allocations during uncached renders and heading extraction.

## Reviewed With No Material Performance Action

I reviewed the remaining files and did not find a meaningful performance-specific change worth prioritizing over the items above. Most of these are static UI, low-frequency workflows, or already follow acceptable patterns for the current app size.

Representative examples:
- `markjason/markjason/App/AppDelegate.swift`
- `markjason/markjason/App/MarkjasonApp.swift`
- `markjason/markjason/Models/Document/HeadingItem.swift`
- `markjason/markjason/Models/Document/MarkjasonDocument.swift`
- `markjason/markjason/Models/FileNamingState.swift`
- `markjason/markjason/Models/Settings/AppSettings.swift`
- `markjason/markjason/Services/AutoSaveService.swift`
- `markjason/markjason/Services/BlockquoteLayoutManager.swift`
- `markjason/markjason/Services/DefaultAppService.swift`
- `markjason/markjason/Services/JSONValidator.swift`
- `markjason/markjason/Services/LRUCache.swift`
- `markjason/markjason/Services/ResourcePool.swift`
- `markjason/markjason/Services/TableRenderer.swift`
- `markjason/markjason/Services/UpdaterController.swift`
- `markjason/markjason/Utilities/ButtonStyles.swift`
- `markjason/markjason/Utilities/Constants.swift`
- `markjason/markjason/Utilities/FileTypeHelper.swift`
- `markjason/markjason/Utilities/HoverStyles.swift`
- `markjason/markjason/Utilities/JSONSortHelper.swift`
- `markjason/markjason/Utilities/Theme.swift`
- `markjason/markjason/ViewModels/FileTreeController.swift`
- `markjason/markjason/ViewModels/JSONValidationViewModel.swift`
- `markjason/markjason/Views/Components/ArrowCursorWrapper.swift`
- `markjason/markjason/Views/Components/AutoSaveIndicator.swift`
- `markjason/markjason/Views/Components/DocumentTabBar.swift`
- `markjason/markjason/Views/Components/EmptyStateView.swift`
- `markjason/markjason/Views/Components/EnvSuggestionBanner.swift`
- `markjason/markjason/Views/Components/ExternalChangeBanner.swift`
- `markjason/markjason/Views/Components/FileNamingDialog.swift`
- `markjason/markjason/Views/Components/HelpSidepanelView.swift`
- `markjason/markjason/Views/Components/JSONValidityBadge.swift`
- `markjason/markjason/Views/Components/KeyboardShortcutsGuideView.swift`
- `markjason/markjason/Views/Components/LogoView.swift`
- `markjason/markjason/Views/Components/MarkdownSyntaxGuideView.swift`
- `markjason/markjason/Views/Components/ModeToggle.swift`
- `markjason/markjason/Views/Components/MultilineStringEditor.swift`
- `markjason/markjason/Views/Components/OutlinePanelView.swift`
- `markjason/markjason/Views/Components/SearchResultRow.swift`
- `markjason/markjason/Views/Components/SmartPasteBanner.swift`
- `markjason/markjason/Views/Components/UnsavedChangesDialog.swift`
- `markjason/markjason/Views/Editor/FindBarView.swift`
- `markjason/markjason/Views/Editor/JSONEditorView.swift`
- `markjason/markjason/Views/Onboarding/DefaultAppPromptView.swift`
- `markjason/markjason/Views/Overlays/FirstRunOnboarding.swift`
- `markjason/markjason/Views/Sidebar/FolderCreationRowView.swift`
- `markjason/markjason/Views/Sidebar/PinnedItemRow.swift`

## Suggested Implementation Order

1. Main-thread save path removal.
2. Incremental/background syntax highlighting.
3. Hidden-tab observer gating and event scoping.
4. Hash-based invalidation replacement with explicit text revisions.
5. JSON read-mode visible-row/search indexing.
6. Cache-eviction fix on tab close.
7. Sidebar/search overlay cleanup and regex hoisting.
