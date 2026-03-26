# Performance Optimization Plan — markjason

> **Generated:** 2026-03-18
> **Scope:** Analysis only — no code has been changed.
> **Codebase:** ~17.5k lines, SwiftUI + AppKit, macOS

---

## Priority Summary

| Priority | Count | Estimated effort |
|----------|-------|-----------------|
| High     | 5     | ~4–8 h          |
| Medium   | 10    | ~10–20 h        |
| Low      | 7     | ~4–8 h          |

---

## 1. SwiftUI Re-Render / State Management

### 1.1 `@State` wrapper around singletons causes double observations
**Impact: HIGH**

**Files:**
- `markjason/App/MarkjasonApp.swift:10`
- `markjason/App/ContentView.swift:4`

**Current code:**
```swift
// MarkjasonApp.swift
@State private var documentManager = DocumentManager.shared

// ContentView.swift
@State private var documentManager = DocumentManager.shared
```

**Problem:** Each `@State` creates an independent observation registration around the *same* singleton. When `documentManager` publishes a change both wrappers fire, so every subscriber receives two invalidations. The entire view hierarchy re-renders twice for every single property change on `DocumentManager`.

**Proposed change:** Thread the singleton through SwiftUI's environment once, at the root:
```swift
// MarkjasonApp.swift
var body: some Scene {
    WindowGroup {
        ContentView()
            .environment(DocumentManager.shared)
            .environment(SidebarStore.shared)
    }
}

// ContentView.swift
@Environment(DocumentManager.self) private var documentManager
```

**Expected impact:** Eliminates ~50 % of spurious re-renders on every document mutation.

---

### 1.2 `OpenDocument` conforms to *both* `@Observable` and `ObservableObject`
**Impact: HIGH**

**File:** `markjason/ViewModels/DocumentManager.swift:722`

**Current code:**
```swift
@Observable
class OpenDocument: Identifiable, ObservableObject {
```

**Problem:** The `@Observable` macro and `ObservableObject` each install their own observation tracking (`_$observationRegistrar` vs `objectWillChange`). Every property mutation fires *both* pipelines, causing every view that holds or lists `OpenDocument` to recompute twice per keystroke.

**Proposed change:** Remove `ObservableObject`:
```swift
@Observable
class OpenDocument: Identifiable {
```

Audit all call sites for `objectWillChange.send()` and replace with direct property mutation (the macro handles it automatically).

**Expected impact:** Halves re-render frequency for all editor views during typing.

---

### 1.3 `DocumentManager.openDocuments` observer is too broad
**Impact: MEDIUM**

**File:** `markjason/ViewModels/DocumentManager.swift:6–35`

**Current code:**
```swift
@Observable
class DocumentManager {
    var openDocuments: [OpenDocument] = []      // tabs
    var selectedDocumentId: UUID?
    var fileNamingState = FileNamingDialogState()
    var unsavedChangesState = UnsavedChangesDialogState()
    var recentFiles: [RecentFile] = []
    // …15+ more properties
}
```

**Problem:** `@Observable` tracks access at the *property* level, but because all properties live on the same object, any view that reads *any* property invalidates when *any* other property changes. Opening a dialog (`fileNamingState`) invalidates the editor. Typing (`openDocuments[n].text`) invalidates the sidebar.

**Proposed change:** Split into focused observable objects:
```swift
@Observable class DocumentManager { /* tabs + selection only */ }
@Observable class DialogManager   { var fileNamingState …; var unsavedChangesState … }
@Observable class RecentFilesStore { var recentFiles … }
```

Inject each separately via `.environment(…)`.

**Expected impact:** Reduces cascading re-renders by isolating dialog/state changes from editor views.

---

### 1.4 `SidebarStore` / `FileTreeController` accessed via `@Bindable` in every view
**Impact: MEDIUM**

**File:** `markjason/Views/Sidebar/FileBrowserView.swift:5`

**Current code:**
```swift
@Bindable var controller: FileTreeController
@Bindable private var store = SidebarStore.shared
```

**Problem:** `@Bindable` creates a `Bindable<T>` projection *per view instance*. Every `FileBrowserView` initialisation allocates a new binding wrapper around the singleton. For a sidebar that refreshes frequently, this multiplies observation registrations.

**Proposed change:** Keep a plain reference for the singleton; only use `@Bindable` when you actually need to pass `$store.someField` as a two-way binding:
```swift
private let store = SidebarStore.shared  // plain reference
```

Create targeted bindings at specific call sites: `Binding { store.x } set: { store.x = $0 }`.

**Expected impact:** Removes redundant observation wrappers; sidebar refresh becomes cheaper.

---

### 1.5 `isSaving` on `AutoSaveService` triggers broad re-renders
**Impact: MEDIUM**

**File:** `markjason/Services/AutoSaveService.swift:26`

**Current code:**
```swift
@Observable
class AutoSaveService {
    var isSaving: Bool = false
    // …other config properties
}
```

**Problem:** Every view that reads *any* property on `AutoSaveService` also reads `isSaving` implicitly (shared object). Toggling the spinner during auto-save invalidates views that do not display a spinner.

**Proposed change:** Isolate spinner state in a tiny dedicated observable:
```swift
@Observable final class SaveProgress {
    var isSaving: Bool = false
}
```

Inject `SaveProgress` separately so only the toolbar/status area observes it.

**Expected impact:** Auto-save no longer re-renders the editor body.

---

### 1.6 `filteredRecents` recomputed on every body evaluation
**Impact: LOW–MEDIUM**

**File:** `markjason/Views/Sidebar/FileBrowserView.swift:108–112`

**Current code:**
```swift
private var filteredRecents: [SidebarEntry] {
    let pinnedPaths = Set(store.pins.map { $0.path })   // new Set every call
    return store.recents.filter { !pinnedPaths.contains($0.path) }
}
```

**Problem:** Computed property creates a new `Set<String>` and filters the recents array on *every* body evaluation, even when neither `pins` nor `recents` changed.

**Proposed change:** Cache inside `SidebarStore` using `.onChange`:
```swift
// SidebarStore.swift — add a derived property
var filteredRecents: [SidebarEntry] {
    let pinSet = Set(pins.map(\.path))
    return recents.filter { !pinSet.contains($0.path) }
}
```

Because `SidebarStore` is `@Observable`, this computed property will only re-evaluate when `pins` or `recents` mutate (SwiftUI tracks access). Views stop recalculating it on every unrelated invalidation.

**Expected impact:** Eliminates redundant Set allocations during high-frequency sidebar refreshes.

---

## 2. Main Thread Blocking

### 2.1 File *writes* happen synchronously on the main thread
**Impact: HIGH**

**File:** `markjason/ViewModels/DocumentManager.swift:583, 617`

**Current code:**
```swift
// save()
try document.text.write(to: url, atomically: true, encoding: .utf8)

// saveAs()
try document.text.write(to: url, atomically: true, encoding: .utf8)
```

**Problem:** `.write(to:atomically:encoding:)` is a synchronous write. On an HDD or a slow network volume, writing even a 1 MB file can stall the main thread by 200–500 ms, freezing the UI entirely.

**Note:** File *reads* are already correctly dispatched to a background queue (line 78). Writes should match.

**Proposed change:**
```swift
let textSnapshot = document.text
let targetURL = url
Task.detached(priority: .userInitiated) {
    try textSnapshot.write(to: targetURL, atomically: true, encoding: .utf8)
    await MainActor.run {
        document.hasUnsavedChanges = false
    }
}
```

**Expected impact:** Eliminates UI freezes on save for large files or slow volumes.

---

### 2.2 JSON validation and formatting block the main thread
**Impact: HIGH**

**File:** `markjason/Services/JSONValidator.swift:35–50, 126–141`

**Current code:**
```swift
func validate(_ jsonString: String) -> JSONValidationResult {
    guard let data = jsonString.data(using: .utf8) else { … }
    do {
        _ = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        return .valid
    } catch { … }
}

func format(_ jsonString: String, indent: Int = 2) -> String? {
    guard let data = jsonString.data(using: .utf8),
          let obj = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
    else { return nil }
    guard let formatted = try? JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys])
    else { return nil }
    return String(data: formatted, encoding: .utf8)
}
```

**Problem:** Both functions run on the main thread. `JSONSerialization` for a 500 KB payload can take 150–300 ms. The *format* call doubles the work (parse + re-serialize). This blocks typing feedback.

**Proposed change:** Add async variants; call sites use `async/await`:
```swift
func validateAsync(_ jsonString: String) async -> JSONValidationResult {
    await Task.detached(priority: .userInitiated) {
        self.validate(jsonString)
    }.value
}
```

**Expected impact:** JSON paste/format operations no longer freeze the editor.

---

### 2.3 Find/search in Markdown preview runs regex synchronously on every keystroke
**Impact: HIGH**

**File:** `markjason/Views/Editor/MarkdownPreviewView.swift:74–89`

**Current code:**
```swift
private func updateMatches() {
    let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !query.isEmpty else { … }
    let matches = findRanges(in: renderedText, query: query)   // synchronous regex
    matchRanges = matches
    currentMatchIndex = 0
    postHighlights()
}

.onChange(of: searchQuery) { _, _ in updateMatches() }
```

**Problem:** `findRanges` walks the entire rendered string with a regex on the main thread. On a 200 KB document, a single evaluation can take 50–200 ms. Rapid typing triggers this on every character, causing visible input lag.

**Proposed change:** Debounce via `Task` cancellation:
```swift
@State private var findTask: Task<Void, Never>?

private func updateMatches() {
    findTask?.cancel()
    let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !query.isEmpty else {
        matchRanges = []
        postHighlights()
        return
    }
    findTask = Task {
        try? await Task.sleep(for: .milliseconds(150))
        guard !Task.isCancelled else { return }
        let text = renderedText
        let matches = await Task.detached(priority: .userInitiated) {
            self.findRanges(in: text, query: query)
        }.value
        guard !Task.isCancelled else { return }
        matchRanges = matches
        postHighlights()
    }
}
```

**Expected impact:** Eliminates find-bar lag; regex runs in background with 150 ms debounce.

---

### 2.4 `SidebarStore` writes `UserDefaults` from background queue
**Impact: MEDIUM**

**File:** `markjason/ViewModels/SidebarStore.swift:154–160`

**Current code:**
```swift
private func saveEntriesAsync(_ items: [SidebarEntry], forKey key: String) {
    DispatchQueue.global(qos: .utility).async {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: key)   // ← off main thread
        }
    }
}
```

**Problem:** Apple's documentation states that `UserDefaults` is *generally* thread-safe for individual reads/writes, but rapid concurrent mutations from multiple background queues can produce torn writes. The encode is correct on background; the `set` should be on main.

**Proposed change:**
```swift
private func saveEntriesAsync(_ items: [SidebarEntry], forKey key: String) {
    let snapshot = items
    DispatchQueue.global(qos: .utility).async {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        DispatchQueue.main.async {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
```

**Expected impact:** Prevents potential data corruption on rapid pin/unpin operations.

---

### 2.5 Syntax highlighting regex runs on main thread for uncached content
**Impact: MEDIUM**

**File:** `markjason/Services/SyntaxHighlighter.swift:161–217`

**Current code:**
```swift
func highlightMarkdown(_ code: String) -> NSAttributedString {
    let attributed = NSMutableAttributedString(string: code)
    // Applies 20+ compiled NSRegularExpression patterns sequentially
    applyRegex(mdCodeBlock, …)
    applyRegex(mdCodeBlockLang, …)
    applyRegex(mdInlineCode, …)
    // …17 more
}
```

**Problem:** The LRU cache (capacity 10) prevents re-runs for already-seen content, but the *first render* of a large document runs 20+ regex sweeps on the main thread. A 50 KB file with 100 code blocks involves ~2 000 regex evaluations in one synchronous call.

**Proposed change:** Add an async path for initial renders:
```swift
func highlightAsync(_ code: String, completion: @escaping (NSAttributedString) -> Void) {
    if let cached = cache.get(code.hashValue) {
        completion(cached)
        return
    }
    Task.detached(priority: .userInitiated) { [weak self] in
        guard let self else { return }
        let result = self.highlightMarkdown(code)
        await MainActor.run { completion(result) }
    }
}
```

**Expected impact:** Initial load of large files no longer jank; subsequent loads still O(1) from cache.

---

## 3. Memory Inefficiencies

### 3.1 Render `Task` not cancelled in `MarkdownPreviewView.Coordinator.deinit`
**Impact: MEDIUM**

**File:** `markjason/Views/Editor/MarkdownPreviewView.swift:245–288`

**Current code:**
```swift
class Coordinator {
    private var renderTask: Task<Void, Never>?
    // …7 NotificationCenter observers

    deinit {
        if let observer = scrollCaptureObserver { NotificationCenter.default.removeObserver(observer) }
        // …removes other observers
        // renderTask is NOT cancelled here
    }
}
```

**Problem:** If the coordinator is deallocated while a render task is in-flight (e.g., switching documents rapidly), the task continues to hold a reference to the NSTextStorage and associated objects until it completes. Under rapid tab switching this can keep 5–10 document render contexts alive simultaneously.

**Proposed change:** Add `renderTask?.cancel()` as the first line of `deinit`:
```swift
deinit {
    renderTask?.cancel()    // ← add this
    if let observer = scrollCaptureObserver { … }
    // …
}
```

**Expected impact:** Prevents memory pile-up during rapid document switching; each switch now releases resources immediately.

---

### 3.2 Repeated `lowercased()` string allocation in `FileTreeNode` init
**Impact: MEDIUM**

**File:** `markjason/Models/FileSystem/FileTreeNode.swift:34–48`

**Current code:**
```swift
let ext      = url.pathExtension.lowercased()        // new String allocation
let filename = url.lastPathComponent.lowercased()    // new String allocation

if ext == "md" || ext == "markdown" || ext == "mdx" || ext == "mdoc"
    || ext == "mdown" || ext == "mkd" || ext == "mkdn" {
    self.fileType = .markdown
} else if ext == "json" { … }
  else if ext == "env" || filename.hasPrefix(".env") { … }
```

**Problem:** `lowercased()` allocates a new heap string on every call. For a directory with 10 000 files this creates 20 000 short-lived heap strings during the initial tree build. Multiple string-equality checks (8 for markdown alone) also means O(k) comparisons per node.

**Proposed change:** Use a static `Set` for O(1) lookup:
```swift
private static let markdownExtensions: Set<String> = ["md","markdown","mdx","mdoc","mdown","mkd","mkdn"]
private static let jsonExtensions:     Set<String> = ["json"]
private static let yamlExtensions:     Set<String> = ["yaml","yml"]

// In init:
let ext = url.pathExtension.lowercased()
let filename = url.lastPathComponent   // avoid second lowercased() unless needed
if Self.markdownExtensions.contains(ext) {
    fileType = .markdown; isSupportedFile = true
} else if Self.jsonExtensions.contains(ext) { … }
```

**Expected impact:** Faster tree load for large directories; fewer small heap allocations during folder open.

---

### 3.3 `DocumentManager` rebuilds entire document index on every array mutation
**Impact: MEDIUM**

**File:** `markjason/ViewModels/DocumentManager.swift:10–14`

**Current code:**
```swift
var openDocuments: [OpenDocument] = [] {
    didSet {
        rebuildDocumentIndex()   // O(n) dictionary rebuild on every append/remove
    }
}

private func rebuildDocumentIndex() {
    documentsById = Dictionary(uniqueKeysWithValues: openDocuments.map { ($0.id, $0) })
}
```

**Problem:** Opening or closing *any* document triggers a full O(n) dictionary rebuild. With 30 open documents, every tab open/close allocates a new 30-entry dictionary. Batch-opening 10 files at startup = 10 rebuilds = 10 dictionary allocations.

**Proposed change:** Maintain the index incrementally:
```swift
// Remove the didSet rebuild; expose explicit mutating methods instead:
func addDocument(_ doc: OpenDocument) {
    openDocuments.append(doc)
    documentsById[doc.id] = doc
}

func removeDocument(_ id: UUID) {
    openDocuments.removeAll { $0.id == id }
    documentsById.removeValue(forKey: id)
}
```

**Expected impact:** O(n) → O(1) per tab open/close; startup with many files is noticeably faster.

---

## 4. Redundant Computations / Caching

### 4.1 `FileTreeNode.findNode` is O(n) depth-first search with no index
**Impact: MEDIUM**

**File:** `markjason/Models/FileSystem/FileTreeNode.swift:123–138`

**Current code:**
```swift
func findNode(for targetURL: URL) -> FileTreeNode? {
    if url == targetURL { return self }
    guard isDirectory else { return nil }
    loadChildrenIfNeeded()
    for child in children ?? [] {
        if let found = child.findNode(for: targetURL) { return found }
    }
    return nil
}
```

**Problem:** Every call traverses the tree depth-first. This is called from sidebar refreshes, file change notifications, and selection restoration. On a 5 000-node tree each call is up to 5 000 comparisons. When the folder watcher fires 10 events per second, this is 50 000 URL comparisons/second.

**Proposed change:** Maintain a path→node dictionary in `FileTreeController` (already a singleton):
```swift
// FileTreeController.swift
private(set) var nodeIndex: [String: FileTreeNode] = [:]  // url.path → node

// Populate during tree build and maintain during insertions/deletions
func registerNode(_ node: FileTreeNode) { nodeIndex[node.url.path] = node }
func unregisterNode(_ node: FileTreeNode) { nodeIndex.removeValue(forKey: node.url.path) }

// findNode becomes:
func findNode(for url: URL) -> FileTreeNode? { nodeIndex[url.path] }
```

**Expected impact:** O(n) → O(1) sidebar lookups; file-watch refresh cost becomes independent of tree size.

---

### 4.2 `GeometryReader` margin recalculated on every layout pass
**Impact: LOW–MEDIUM**

**File:** `markjason/Views/Editor/MarkdownPreviewView.swift:25–27`

**Current code:**
```swift
var body: some View {
    GeometryReader { geometry in
        let horizontalMargin = max(60, (geometry.size.width - Theme.maxContentWidth) / 2)
        let topInset: CGFloat = isFindVisible ? 52 : 0
```

**Problem:** `GeometryReader` re-evaluates its closure on every parent layout pass (including animated window resize at 60 fps). `horizontalMargin` is a pure function of `geometry.size.width`, but it's recomputed and, more importantly, causes the rest of the closure to re-evaluate, invalidating child view layouts.

**Proposed change:** Store the computed margin in a `@State` and only recalculate on actual width changes:
```swift
@State private var horizontalMargin: CGFloat = 60

var body: some View {
    GeometryReader { geometry in
        Color.clear
            .onChange(of: geometry.size.width) { _, w in
                horizontalMargin = max(60, (w - Theme.maxContentWidth) / 2)
            }
        contentView
            .padding(.horizontal, horizontalMargin)
    }
}
```

**Expected impact:** Eliminates repeated child layout invalidation during window resize.

---

## 5. File System Operations

### 5.1 `FolderWatcherService` fires synchronous `fileExists` on the event-handler thread
**Impact: LOW–MEDIUM**

**File:** `markjason/Services/FolderWatcherService.swift:94–111`

**Current code:**
```swift
var isDir: ObjCBool = false
let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir)
if !exists || !isDir.boolValue {
    var isDir2: ObjCBool = false
    let exists2 = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir2)
    if !exists2 || !isDir2.boolValue { … }
}
```

**Problem:** Two sequential `fileExists` calls on the DispatchSource event handler thread. While the defensive double-check is intentionally resilient (see the recent fix for APFS transient false-negatives), calling `fileExists` twice means two synchronous kernel calls per event. On burst events (e.g., `git checkout` replacing 1 000 files) this can saturate the event queue.

**Proposed change:** Introduce a small async delay between the two checks instead of calling them back-to-back synchronously:
```swift
if !exists || !isDir.boolValue {
    DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.05) { [weak self] in
        var isDir2: ObjCBool = false
        let exists2 = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir2)
        if !exists2 || !isDir2.boolValue { … }
    }
}
```

**Expected impact:** Event handler returns immediately; the retry check is deferred without blocking the kqueue thread.

---

### 5.2 No debounce on rapid file-tree rebuild from `FolderWatcherService`
**Impact: MEDIUM**

**File:** `markjason/Services/FolderWatcherService.swift` (event handler), `markjason/Controllers/FileTreeController.swift` (rebuild)

**Problem:** `FolderWatcherService` has a 300 ms debounce on its internal event coalescing, but every surviving event triggers a full `FileTreeController` tree rebuild. Operations like `git checkout`, `npm install`, or `rsync` generate hundreds of events per second — coalesced to one rebuild per 300 ms, but each rebuild still walks and re-allocates the full node graph.

**Proposed change:** Implement *incremental* tree updates: instead of a full rebuild, walk only the changed sub-path:
```swift
// When a change event arrives for path P:
// 1. Find the nearest parent directory node via nodeIndex (O(1))
// 2. Re-enumerate only that directory (not the entire tree)
// 3. Diff children array; insert/remove only changed nodes
```

This is a larger refactor but has high payoff for large repositories.

**Expected impact:** Folder refresh for a 10 000-file repo drops from O(n) to O(changed_files).

---

## 6. LRU Cache Contention

### 6.1 `LRUCache.set` uses `.barrier` even for non-mutating list operations
**Impact: LOW**

**File:** `markjason/Services/LRUCache.swift:50–69`

**Current code:**
```swift
func set(_ key: Key, value: Value) {
    queue.async(flags: .barrier) { [weak self] in
        guard let self = self else { return }
        if let existing = self.cache[key] {
            existing.value = value
            self.moveToFront(existing)   // ← doubly-linked list operations
        } else {
            let node = Node(key: key, value: value)
            self.cache[key] = node
            self.addToFront(node)
            if self.cache.count > self.capacity { self.removeLRU() }
        }
    }
}
```

**Problem:** The `.barrier` flag serialises ALL concurrent reads while *any* write is in-flight. For a 80/20 read-write ratio, this reduces cache throughput proportionally. The doubly-linked list `moveToFront` also runs inside the barrier, adding unnecessary hold time.

**Proposed change:** Use an `os_unfair_lock` for the minimal critical section (dictionary mutation + pointer update):
```swift
private var lock = os_unfair_lock()

func set(_ key: Key, value: Value) {
    os_unfair_lock_lock(&lock)
    let needsEvict: Bool
    if let existing = cache[key] { existing.value = value; needsEvict = false }
    else { let n = Node(key: key, value: value); cache[key] = n; needsEvict = cache.count > capacity }
    os_unfair_lock_unlock(&lock)
    if needsEvict { … }   // eviction outside lock if safe
}
```

**Expected impact:** Higher cache throughput during rapid syntax-highlight invalidation.

---

## 7. Positive Findings (Already Well-Optimized)

These areas are correctly implemented and should not be changed:

| Area | File | Notes |
|------|------|-------|
| File *reads* on background queue | `DocumentManager.swift:78` | Correctly dispatched to `DispatchQueue.global(qos: .userInitiated)` |
| Markdown render cache | `MarkdownRenderer.swift:20` | LRU cache prevents repeated NSAttributedString construction |
| Syntax highlight cache | `SyntaxHighlighter.swift:11` | LRU cache makes repeated highlighting O(1) |
| FolderWatcher debounce | `FolderWatcherService.swift` | 300 ms debounce prevents notification storms |
| APFS transient-false-negative guard | `FolderWatcherService.swift:94` | Double-check is intentional and correct after recent fix |
| Scroll-position anchor early exit | `MarkdownRenderer.swift:667` | `stop.pointee = true` prevents full-document enumeration |
| Token count memoization | `DocumentManager.swift:789` | Hash-based cache avoids re-estimation while text is unchanged |
| Load token guard | `DocumentManager.swift:82` | Correctly discards stale async loads when user switches tabs |

---

## Appendix: All Issues by File

| File | Issue | Section | Impact |
|------|-------|---------|--------|
| `App/MarkjasonApp.swift:10` | `@State` around singleton | 1.1 | High |
| `App/ContentView.swift:4` | `@State` around singleton | 1.1 | High |
| `ViewModels/DocumentManager.swift:722` | Dual Observable | 1.2 | High |
| `ViewModels/DocumentManager.swift:6–35` | @Observable too broad | 1.3 | Medium |
| `ViewModels/DocumentManager.swift:583, 617` | Sync file writes | 2.1 | High |
| `ViewModels/DocumentManager.swift:10–14` | Index rebuild per mutation | 3.3 | Medium |
| `ViewModels/SidebarStore.swift:154` | UserDefaults off main | 2.4 | Medium |
| `Views/Sidebar/FileBrowserView.swift:5` | Singleton via @Bindable | 1.4 | Medium |
| `Views/Sidebar/FileBrowserView.swift:108` | filteredRecents per body | 1.6 | Low–Med |
| `Views/Editor/MarkdownPreviewView.swift:74` | Sync find on keystroke | 2.3 | High |
| `Views/Editor/MarkdownPreviewView.swift:25` | GeometryReader each layout | 4.2 | Low–Med |
| `Views/Editor/MarkdownPreviewView.swift:245` | renderTask not cancelled | 3.1 | Medium |
| `Services/JSONValidator.swift:35, 126` | Sync JSON on main thread | 2.2 | High |
| `Services/SyntaxHighlighter.swift:161` | Sync regex first render | 2.5 | Medium |
| `Services/AutoSaveService.swift:26` | isSaving triggers wide rerenders | 1.5 | Medium |
| `Services/LRUCache.swift:50` | Barrier over-blocking | 6.1 | Low |
| `Services/FolderWatcherService.swift:94` | Sync fileExists on event thread | 5.1 | Low–Med |
| `Models/FileSystem/FileTreeNode.swift:34` | lowercased() per node | 3.2 | Medium |
| `Models/FileSystem/FileTreeNode.swift:123` | O(n) findNode | 4.1 | Medium |
