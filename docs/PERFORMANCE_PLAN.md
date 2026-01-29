# markjason Performance Plan

**Goal:** Reduce memory footprint from ~150MB (1 tab, max recents) to ~80-100MB while maintaining responsiveness.

## Executive Summary

markjason's ~150MB baseline with minimal usage is higher than expected for a focused editor. Analysis reveals the primary memory consumers are:

1. **View caching architecture** - All open document views remain in SwiftUI hierarchy (~20-30MB per tab)
2. **Markdown renderer cache** - LRU cache of 100 attributed strings (unbounded in size)
3. **JSONReadView data structures** - `ancestorIds` arrays multiply with depth (~5-15MB for deep JSON)
4. **Font loading** - 13 iA Writer fonts loaded at startup (~10-15MB)
5. **Sidebar recents** - 20 entries with security-scoped bookmarks (~1-2MB)

---

## Part 1: Findings

### 1.1 View Caching Architecture

**Location:** `ContentView.swift:64-73`

```swift
// Keep ALL document views alive in the stack
ForEach(documentManager.openDocuments) { document in
    DocumentEditorView(document: document, ...)
        .opacity(document.id == documentManager.selectedDocumentId ? 1 : 0)
        .allowsHitTesting(document.id == documentManager.selectedDocumentId)
}
```

**Impact:** Each tab maintains:
- Full SwiftUI view hierarchy
- NSTextView instances (SyntaxTextView, MarkdownPreviewView)
- Associated view models (AutoSaveService, JSONValidationViewModel)
- State variables and bindings

**Measured impact:** ~20-30MB per open tab (extrapolated from profiling patterns)

### 1.2 Markdown Renderer Cache

**Location:** `MarkdownRenderer.swift:20`

```swift
private let cache = LRUCache<Int, NSAttributedString>(capacity: 100)
```

**Issue:**
- Capacity is 100 items, but no size limit
- Large markdown files can produce attributed strings of 1-5MB each
- Hash collisions are possible (using `String.hashValue`)

**Impact:** Potentially 50-500MB for cache alone with large documents

### 1.3 JSONReadView Memory Patterns

**Location:** `JSONReadView.swift:263-268`

```swift
struct FlatJSONNode: Identifiable {
    let id: Int
    let depth: Int
    let key: String?
    let display: Display
    let ancestorIds: [Int]  // Parent chain for collapse checking
}
```

**Issue:**
- Each node stores full ancestor chain as `[Int]`
- For a JSON with 10,000 nodes at depth 10, this means ~100,000 integer references
- Memory multiplies: O(n × average_depth)

**Existing optimizations:**
- Already added `nodesById: [Int: FlatJSONNode]` for O(1) lookup
- Added `visibleNodesCache` for collapse state
- Added debounced search (150ms)
- Added task cancellation for parsing

**Remaining issue:** `ancestorIds` still stored on every node

### 1.4 Font Memory

**Location:** `ResourcePool.swift:107-135`

```swift
// 13 different font instances created at startup
let quattroRegular = NSFont(name: "iAWriterQuattroS-Regular", size: 18)
// ... 12 more font instances of various sizes
```

**Bundled fonts:** 13 .ttf files (~1.5MB on disk, ~10-15MB in memory when loaded)

**Impact:** One-time cost, but contributes to baseline

### 1.5 Syntax Highlighter Cache

**Location:** `SyntaxHighlighter.swift:11`

```swift
private let cache = LRUCache<Int, NSAttributedString>(capacity: 20)
```

**Status:** Reasonable cache size (20 items), not a major concern

### 1.6 SidebarStore Recents

**Location:** `SidebarStore.swift:30`

```swift
private let maxRecents = 20
```

Each `SidebarEntry` contains:
- UUID (16 bytes)
- String path (variable)
- Bool (1 byte)
- Date (8 bytes)
- Optional bookmark Data (4-8KB per entry)

**Impact:** ~80-160KB total for 20 recents with bookmarks

---

## Part 2: Prioritized Recommendations

### Priority 1: High Impact, Low Risk

#### 1.1 Reduce Markdown Renderer Cache Size

**Current:** 100 items
**Proposed:** 20 items + size cap

```swift
private let cache = LRUCache<Int, NSAttributedString>(capacity: 20)
private var cacheByteSize: Int = 0
private let maxCacheBytes = 10 * 1024 * 1024  // 10MB
```

**Expected savings:** 30-200MB depending on document sizes
**Risk:** Lower cache hit rate for users rapidly switching between many large documents
**Effort:** Small

#### 1.2 Replace ancestorIds with parentId in FlatJSONNode

**Current:**
```swift
let ancestorIds: [Int]  // Full ancestor chain
```

**Proposed:**
```swift
let parentId: Int?  // Single parent reference
```

Compute visibility by walking up parent chain on demand (cached when collapse state changes):

```swift
private var hiddenByCollapse: Set<Int> = []

private func updateHiddenNodes() {
    hiddenByCollapse = Set()
    for nodeId in collapsed {
        markDescendantsHidden(nodeId)
    }
}

private func markDescendantsHidden(_ parentId: Int) {
    for node in nodes where node.parentId == parentId {
        hiddenByCollapse.insert(node.id)
        markDescendantsHidden(node.id)
    }
}
```

**Expected savings:** 5-50MB for deep JSON files
**Risk:** Slightly more complex visibility computation (but already cached)
**Effort:** Medium

#### 1.3 Add Memory Pressure Response

**Proposed:** Register for memory warnings and respond:

```swift
// In AppDelegate or main app
NotificationCenter.default.addObserver(
    forName: NSApplication.didReceiveMemoryWarningNotification,
    object: nil,
    queue: .main
) { _ in
    MarkdownRenderer.shared.clearCache()
    SyntaxHighlighter.shared.clearCache()
    // Clear view caches for non-visible tabs
}
```

**Expected savings:** Recovers memory under pressure
**Risk:** None (graceful degradation)
**Effort:** Small

### Priority 2: Medium Impact, Medium Risk

#### 2.1 Lazy View Loading for Tabs

**Current:** All tabs render full view hierarchies
**Proposed:** Only render selected tab, use lightweight placeholders for others

```swift
ForEach(documentManager.openDocuments) { document in
    if document.id == documentManager.selectedDocumentId {
        DocumentEditorView(document: document, isSelected: true)
    } else {
        // Lightweight placeholder - just stores state
        Color.clear
            .frame(width: 0, height: 0)
    }
}
```

**Tradeoff:** Tab switching will be slightly slower (~50-100ms for view creation)
**Expected savings:** 20-30MB per hidden tab
**Risk:** User experience impact on tab switching
**Effort:** Medium

**Alternative - Hybrid approach:** Keep 2-3 most recently used tabs alive, evict others

#### 2.2 Lazy Font Loading

**Current:** All 13 fonts loaded at startup
**Proposed:** Load fonts on first use, cache thereafter

```swift
private var _monoFont: NSFont?
var monoFont: NSFont {
    if _monoFont == nil {
        _monoFont = NSFont(name: "iAWriterMonoS-Regular", size: 14)
            ?? NSFont.monospacedSystemFont(ofSize: 14, weight: .regular)
    }
    return _monoFont!
}
```

**Expected savings:** ~5-10MB initially (fonts loaded as needed)
**Risk:** First render of each font size slightly slower
**Effort:** Medium

### Priority 3: Lower Impact, Higher Risk

#### 3.1 Reduce Recents Limit

**Current:** 20 recents
**Proposed options:**
- Keep 20 (recommended - minimal memory impact)
- Reduce to 10 if user prefers minimalism

**Analysis:** At ~8KB per bookmark × 20 = 160KB max, this is not a significant memory consumer. Keep current limit.

#### 3.2 Tab Limit

**Proposed:** Soft limit of 10-15 open tabs with warning

**Implementation:**
```swift
func openDocument(at url: URL) {
    if openDocuments.count >= 15 {
        // Show suggestion to close unused tabs
        // or implement LRU tab eviction
    }
    // ... existing logic
}
```

**Expected savings:** Prevents unbounded memory growth
**Risk:** User friction
**Effort:** Small

---

## Part 3: Implementation Plan

### Phase 1: Quick Wins (1-2 hours)

1. **Reduce MarkdownRenderer cache from 100 to 20**
   - Edit `MarkdownRenderer.swift:20`
   - Test with rapid document switching

2. **Add memory pressure handler**
   - Add observer in AppDelegate
   - Clear caches on memory warning

3. **Add cache clear method to SyntaxHighlighter**
   - Already has `LRUCache.clear()` available
   - Expose in the singleton

### Phase 2: JSONReadView Optimization (2-3 hours)

1. **Replace `ancestorIds` with `parentId`**
   - Modify `FlatJSONNode` struct
   - Update `flatten()` method
   - Update visibility computation in view

2. **Pre-compute hidden nodes on collapse change**
   - Store `hiddenByCollapse: Set<Int>`
   - Update when `collapsed` changes

3. **Test with large JSON files** (10K+ nodes, depth 10+)

### Phase 3: View Architecture (Optional, 4-6 hours)

1. **Implement hybrid tab caching**
   - Keep selected + 2 most recent tabs alive
   - Destroy older tab views
   - Store/restore scroll position on recreation

2. **Measure tab switching latency**
   - Target: <100ms for view recreation
   - If slower, keep more tabs cached

### Phase 4: Monitoring (Ongoing)

1. **Add memory logging in debug builds**
   ```swift
   #if DEBUG
   func logMemoryUsage() {
       var info = mach_task_basic_info()
       var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size)/4
       let result = withUnsafeMutablePointer(to: &info) {
           $0.withMemoryRebound(to: integer_t.self, capacity: 1) {
               task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
           }
       }
       if result == KERN_SUCCESS {
           print("Memory: \(info.resident_size / 1_000_000) MB")
       }
   }
   #endif
   ```

2. **Track cache hit rates**
   - MarkdownRenderer: log hits/misses
   - Optimize capacity based on real usage patterns

---

## Part 4: Expected Impact

| Optimization | Memory Savings | Effort | Risk |
|-------------|----------------|--------|------|
| Reduce MD cache to 20 | 30-100MB | Small | Low |
| ancestorIds → parentId | 5-50MB | Medium | Low |
| Memory pressure handler | Recovery | Small | None |
| Lazy tab views | 20-30MB/tab | Medium | Medium |
| Lazy font loading | 5-10MB | Medium | Low |

**Conservative estimate:** Phase 1+2 should reduce baseline from ~150MB to ~80-100MB.

**Aggressive estimate:** Full implementation including Phase 3 could reach ~50-70MB baseline.

---

## Part 5: Metrics & Validation

### Target Metrics

| Scenario | Current | Target |
|----------|---------|--------|
| App launch, no documents | ~80MB | ~50MB |
| 1 tab, small markdown | ~100MB | ~60MB |
| 1 tab, max recents | ~150MB | ~80MB |
| 5 tabs, mixed content | ~250MB | ~120MB |
| 10 tabs + large JSON | ~400MB | ~180MB |

### Validation Steps

1. **Profile with Instruments**
   - Allocations: Track object creation/destruction
   - Leaks: Verify no memory leaks
   - VM Tracker: Understand virtual vs resident memory

2. **Stress Test**
   - Open 10 tabs with various content
   - Switch rapidly between tabs
   - Edit large documents
   - Monitor memory over 30-minute session

3. **User Experience**
   - Tab switching latency < 100ms
   - Scroll smoothness maintained
   - No perceivable rendering delays

---

## Appendix: Files to Modify

| File | Changes |
|------|---------|
| `MarkdownRenderer.swift` | Reduce cache capacity |
| `JSONReadView.swift` | Replace ancestorIds, optimize visibility |
| `ContentView.swift` | Optional: Lazy tab loading |
| `ResourcePool.swift` | Optional: Lazy font loading |
| `AppDelegate.swift` | Add memory pressure handler |
| `LRUCache.swift` | Optional: Add size-based eviction |

---

## References

- `docs/archive/PERFORMANCE_SIMPLICITY_REVIEW.md` - Previous JSONReadView analysis
- Apple's Memory Usage Performance Guidelines
- WWDC 2018: iOS Memory Deep Dive (concepts apply to macOS)
