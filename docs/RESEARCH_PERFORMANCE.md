# Performance Research: markjason

This document outlines performance improvement opportunities identified through codebase analysis. Each section covers current implementation, observed issues, and potential optimizations.

---

## Table of Contents

1. [Executive Summary](#executive-summary)
2. [Current Performance Architecture](#current-performance-architecture)
3. [Async Parsing Analysis](#async-parsing-analysis)
4. [View Caching Mechanisms](#view-caching-mechanisms)
5. [Rendering Pipeline Analysis](#rendering-pipeline-analysis)
6. [JSONReadView Performance](#jsonreadview-performance)
7. [MarkdownPreviewView Performance](#markdownpreviewview-performance)
8. [Syntax Highlighting Performance](#syntax-highlighting-performance)
9. [Startup Time Analysis](#startup-time-analysis)
10. [Scrolling Performance](#scrolling-performance)
11. [Memory Considerations](#memory-considerations)
12. [Prioritized Recommendations](#prioritized-recommendations)

---

## Executive Summary

The markjason codebase already implements several performance optimizations including LRU caching, background thread parsing, debounced updates, and pre-allocated resources. The architecture is generally sound, but there are opportunities for improvement in specific areas:

**High Impact:**
- JSON flattening is synchronous and can block for large files
- Visible node filtering recalculates on every collapse toggle
- Code block highlighting happens synchronously during markdown rendering

**Medium Impact:**
- Multiple NotificationCenter observers per document view
- AttributedString copying during markdown rendering
- Document views kept alive in ZStack (memory vs performance tradeoff)

**Low Impact:**
- LRU cache could use more granular sizing
- Regex patterns recompiled per instance (though cached per singleton)
- Minor redundant work in margin calculations

---

## Current Performance Architecture

### Existing Optimizations

The codebase already implements several performance patterns:

1. **LRU Caching** (`LRUCache.swift:1-172`)
   - Thread-safe with concurrent queue + barrier writes
   - O(1) get/set with doubly-linked list + hash map
   - Used in: `MarkdownRenderer` (capacity: 100), `SyntaxHighlighter` (capacity: 20), `CodeBlockHighlighter` (capacity: 50)

2. **Background Thread Processing**
   - Document loading: `DocumentManager.swift:53-87`
   - JSON parsing: `JSONReadView.swift:185-207`
   - Markdown rendering: `MarkdownPreviewView.swift:519-542`

3. **Debounced Updates**
   - Syntax highlighting: 150ms debounce (`SyntaxTextView.swift:732-741`)
   - Search in JSON: 150ms debounce (`JSONReadView.swift:115-141`)
   - Auto-save: configurable debounce interval

4. **Pre-allocated Resources** (`ResourcePool.swift`)
   - Fonts, paragraph styles, attribute dictionaries created once at startup
   - Shared singleton pattern

5. **LazyVStack for JSON** (`JSONReadView.swift:36-46`)
   - Uses SwiftUI's lazy loading for virtualized list rendering

---

## Async Parsing Analysis

### JSON Parsing

**Location:** `JSONReadView.swift:179-217`

**Current Implementation:**
```swift
parseTask = Task.detached(priority: .userInitiated) {
    let json = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
    let parsed = FlatJSONNode.flatten(json)  // ⚠️ Potentially slow
    await finishParse(nodes: parsed, error: nil)
}
```

**Issues:**
1. `FlatJSONNode.flatten()` is recursive and synchronous within the task
2. For deeply nested JSON (e.g., 10,000+ nodes), this can take 100ms+
3. No progress indication during flattening

**Optimization Opportunities:**
- Stream-based flattening with periodic main-thread updates for very large files
- Consider `JSONDecoder` + Codable for typed JSON (faster than `JSONSerialization` for known structures)
- Add early cancellation checks within `flatten()` for rapid typing scenarios

### Markdown Parsing

**Location:** `MarkdownRenderer.swift:28-48`

**Current Implementation:**
- Uses Apple's `swift-markdown` (cmark under the hood)
- Synchronous parse + AST walk on calling thread
- Results cached by hash

**Assessment:** Generally fast (microsecond parsing for typical documents). The cache hit rate should be high for static documents.

**Potential Issue:**
- Cache key is `markdown.hashValue` which could collide for large documents
- Consider using a more robust hash (SHA-256 truncated) for collision-free caching

---

## View Caching Mechanisms

### Document View Caching

**Location:** `ContentView.swift:64-73`

**Current Implementation:**
```swift
ForEach(documentManager.openDocuments) { document in
    DocumentEditorView(document: document, isSelected: document.id == documentManager.selectedDocumentId)
        .opacity(document.id == documentManager.selectedDocumentId ? 1 : 0)
        .zIndex(document.id == documentManager.selectedDocumentId ? 1 : 0)
        .allowsHitTesting(document.id == documentManager.selectedDocumentId)
}
```

**Tradeoffs:**
- ✅ Instant tab switching (no re-render)
- ✅ Preserved scroll position and state
- ⚠️ Memory usage grows with open tabs
- ⚠️ All document NSTextViews remain in memory

**Optimization Opportunities:**
- Implement LRU eviction for document views (keep last 5 active, fully deallocate others)
- Store scroll position and restore on re-activation instead of keeping view alive
- Consider using `id()` modifier to force view recreation for inactive tabs

### LRU Cache Sizing

**Current Capacities:**
- `MarkdownRenderer`: 100 entries
- `SyntaxHighlighter`: 20 entries
- `CodeBlockHighlighter`: 50 entries

**Recommendation:** Profile actual hit rates and adjust. For syntax highlighting, the effective cache usage depends on document diversity. Consider adaptive sizing based on available memory.

---

## Rendering Pipeline Analysis

### Markdown Rendering Pipeline

**Flow:**
1. `MarkdownPreviewView.scheduleRender()` called on text change
2. 10ms `Task.sleep` yield to let UI render
3. `MarkdownRenderer.render()` on background thread
4. Result applied to `NSTextStorage` on main thread

**Bottlenecks:**

1. **Code Block Highlighting** (`AttributedStringBuilder.swift:88-161`)
   - `CodeBlockHighlighter.shared.highlight()` called synchronously during AST walk
   - For documents with many code blocks, this serializes highlighting

   **Recommendation:** Pre-process code blocks in parallel before AST walk, or lazy-highlight on scroll

2. **Table Rendering** (`TableRenderer.swift:31-149`)
   - Column width calculation iterates all rows
   - Box-drawing character assembly allocates many small strings

   **Recommendation:** Use `String.reservingCapacity` for string building, cache table renders

3. **AttributedString Copying** (`AttributedStringBuilder.swift:216-218`)
   - `copyResult()` creates a full copy of the buffer
   - For large documents, this is expensive

   **Recommendation:** Return borrowed reference when consumer will cache (they do via `MarkdownRenderer.cache`)

### JSON Rendering Pipeline

**Flow:**
1. Text change triggers `parseJSONAsync()`
2. Background `JSONSerialization` + `FlatJSONNode.flatten()`
3. Main thread state update + `updateVisibleNodesCache()`
4. `LazyVStack` + `ForEach` renders visible nodes

**Bottleneck:**

`updateVisibleNodesCache()` at `JSONReadView.swift:93-103`:
```swift
visibleNodesCache = nodes.filter { node in
    for ancestorId in node.ancestorIds {
        if collapsed.contains(ancestorId) {
            return false
        }
    }
    return true
}
```

This iterates ALL nodes every time `collapsed` changes. For 10,000 nodes, this is expensive.

**Recommendation:**
- Maintain a separate data structure tracking visible ranges
- Only recalculate affected subtree when collapsing/expanding
- Consider using a tree structure instead of flat list for O(log n) operations

---

## JSONReadView Performance

### Current Strengths
- Uses `LazyVStack` for virtualization
- `FlatJSONNode` is value type (stack-allocated)
- `nodesById` dictionary for O(1) lookup
- `matchIdSet` for O(1) match checking

### Issues

1. **Ancestor ID Arrays** (`JSONReadView.swift:268`)
   - Each node stores array of all ancestor IDs
   - For deeply nested JSON, this duplicates data
   - Memory: O(n × d) where d is average depth

2. **Visible Nodes Cache Invalidation**
   - Full recalculation on any collapse toggle
   - No incremental update

3. **Search Performance** (`JSONReadView.swift:129-134`)
   - Searches all nodes linearly
   - No index for search terms

   **Recommendation:** For large files, consider building an inverted index on first search

### Recommendations

1. Replace `ancestorIds: [Int]` with `parentId: Int?` + traversal function
2. Implement incremental visible node updates:
   ```swift
   func toggleNode(_ id: Int) {
       if collapsed.contains(id) {
           // Expanding: add children to visible cache
           insertVisibleChildren(of: id)
       } else {
           // Collapsing: remove children from visible cache
           removeVisibleChildren(of: id)
       }
   }
   ```
3. Pre-compute collapse state to avoid ancestor traversal per-node

---

## MarkdownPreviewView Performance

### Current Strengths
- NSViewRepresentable with coordinator pattern (no SwiftUI view rebuilds)
- Uses custom `BlockquoteLayoutManager` for efficient blockquote rendering
- Source line attribution for scroll sync
- Render caching via `MarkdownRenderer.cache`

### Issues

1. **Full TextStorage Replacement** (`MarkdownPreviewView.swift:550`)
   ```swift
   textView.textStorage?.setAttributedString(rendered)
   ```
   This invalidates all layout, even for small changes.

   **Recommendation:** For incremental edits, diff the attributed strings and apply minimal mutations

2. **Scroll Position Restoration** (`MarkdownPreviewView.swift:591-642`)
   - `enumerateAttribute(.sourceLineNumber)` scans entire document
   - Early exit on first match, but worst case is O(n)

   **Recommendation:** Build source line → character index map during render

3. **Copy as Image** (`MarkdownPreviewView.swift:426-496`)
   - Captures entire document up to 10,000px
   - `bitmapImageRepForCachingDisplay` is expensive

   **Consideration:** This is intentionally bounded and user-triggered, so acceptable

### Recommendations

1. Implement incremental text storage updates using `replaceCharacters(in:with:)`
2. Store source line index during rendering for O(1) scroll position lookup
3. Consider `NSTextView` subclass with custom typing for better SwiftUI integration

---

## Syntax Highlighting Performance

### Current Strengths (`SyntaxHighlighter.swift`)
- Pre-compiled regex patterns (stored as instance properties)
- LRU cache (capacity: 20)
- Batch attribute application via `enumerateMatches`

### Issues

1. **Multiple Regex Passes** (`SyntaxHighlighter.swift:157-212`)
   - Each pattern runs a full regex pass over the text
   - For markdown: ~15 patterns × document length

   **Recommendation:** Combine compatible patterns or use a single-pass lexer

2. **Font Instantiation** (`SyntaxHighlighter.swift:75-84`)
   - `NSFont(name:size:)` called at init time
   - Fallback fonts created if iA Writer not installed

   **Assessment:** One-time cost, acceptable

3. **Debounce Timing** (`SyntaxTextView.swift:740`)
   - 150ms debounce delays visual feedback

   **Recommendation:** For small documents (<1000 chars), highlight immediately

### Code Block Highlighting (`CodeBlockHighlighter.swift`)

**Current Implementation:**
- Per-language rule sets with regex patterns
- Tracks highlighted ranges to prevent overlap
- LRU cache (capacity: 50)

**Issues:**
1. `overlaps()` function is O(n²) for n highlighted ranges
   ```swift
   private func overlaps(_ range: NSRange, _ ranges: [NSRange]) -> Bool {
       ranges.contains { NSIntersectionRange(range, $0).length > 0 }
   }
   ```

**Recommendation:** Use interval tree or sorted ranges with binary search for O(log n) overlap detection

---

## Startup Time Analysis

### Current Startup Sequence

1. `MarkjasonApp.init()` - Creates `UpdaterController` (Sparkle)
2. `ContentView.init()` - Creates `DocumentManager.shared`, `FileTreeController`, `SearchOverlayViewModel`
3. `ResourcePool.shared.init()` - Font loading, paragraph style creation
4. `SyntaxHighlighter.shared.init()` - Regex compilation
5. `CodeBlockHighlighter.shared.init()` - Language rules setup

### Potential Delays

1. **Font Loading** (`ResourcePool.swift:114-139`)
   - 6 heading fonts + 4 body fonts + mono variants
   - `NSFont(name:)` may hit disk if font not cached

   **Mitigation:** Already uses fallback fonts if iA Writer unavailable

2. **Regex Compilation** (`SyntaxHighlighter.swift:86-132`)
   - ~25 regex patterns compiled at init
   - Force-unwrapped `try!` (safe but not lazy)

   **Recommendation:** Lazy-compile patterns on first use, or move to background thread

3. **Sparkle Updater** (`MarkjasonApp.swift:10`)
   - `UpdaterController` initialization

   **Assessment:** Typically fast, but depends on Sparkle's implementation

### Recommendations

1. Profile actual startup time with Instruments
2. Consider lazy singleton initialization for rarely-used services
3. Defer non-critical initialization until after first frame

---

## Scrolling Performance

### JSON View Scrolling

**Implementation:** SwiftUI `LazyVStack` + `ScrollView`

**Assessment:** SwiftUI handles virtualization automatically. Performance should be good for typical JSON sizes.

**Potential Issue:** `JSONRowView` re-creation for each visible row. Consider using `id(\.id)` stable identity.

### Markdown Preview Scrolling

**Implementation:** `NSScrollView` + `NSTextView` (native AppKit)

**Assessment:** AppKit's text system is highly optimized for scrolling. The custom `BlockquoteLayoutManager` may add overhead but is only triggered for blockquote ranges.

**Potential Issue:** `drawBackground(forGlyphRange:at:)` in `BlockquoteLayoutManager.swift:11-37` is called during scroll. For documents with many blockquotes, this could cause jank.

**Recommendation:** Cache blockquote ranges instead of re-enumerating on every draw

### Editor Scrolling (`SyntaxTextView.swift`)

**Assessment:** Native `NSTextView` scrolling is smooth. Syntax highlighting is debounced and won't affect scroll performance.

---

## Memory Considerations

### Document View Retention

**Current:** All open document views kept in memory via ZStack

**Impact:** For 10 tabs with large documents:
- 10 × NSTextStorage (document content)
- 10 × NSLayoutManager (layout cache)
- 10 × NSTextView (view hierarchy)

**Recommendation:** Profile memory usage with 10+ tabs open. Consider view recycling if memory becomes an issue.

### Cache Memory

**Current:**
- `MarkdownRenderer`: 100 × NSAttributedString
- `SyntaxHighlighter`: 20 × NSAttributedString
- `CodeBlockHighlighter`: 50 × NSAttributedString

**Rough Estimate:** For 50KB average cached string, total cache could use 8.5MB

**Recommendation:** Add cache size tracking and implement memory pressure response via `didReceiveMemoryWarning` equivalent

### JSON Node Memory

**Flat Node Structure:**
```swift
struct FlatJSONNode {
    let id: Int            // 8 bytes
    let depth: Int         // 8 bytes
    let key: String?       // 16+ bytes
    let display: Display   // varies
    let ancestorIds: [Int] // 8 bytes per ancestor
}
```

For a JSON file with 10,000 nodes at average depth 5, `ancestorIds` alone uses ~400KB.

---

## Prioritized Recommendations

### High Priority (Significant User Impact)

1. **Incremental JSON Visible Node Updates**
   - Current: O(n) full recalculation on collapse
   - Target: O(subtree size) incremental update
   - Estimated Impact: 10x improvement for large JSON

2. **Lazy Code Block Highlighting**
   - Current: Synchronous during markdown render
   - Target: Highlight visible blocks first, background for off-screen
   - Estimated Impact: Faster initial render for code-heavy documents

3. **Visible Range-Based Search in JSON**
   - Current: Linear search through all nodes
   - Target: Prioritize visible range, then expand
   - Estimated Impact: Instant feedback for first match

### Medium Priority (Quality of Life)

4. **Blockquote Range Caching**
   - Cache blockquote character ranges on render
   - Avoid re-enumeration in `drawBackground`

5. **Overlap Detection Optimization**
   - Replace linear overlap check with sorted intervals
   - Use binary search for O(log n) insertion

6. **Source Line Index Map**
   - Build during render: `[Int: NSRange]` mapping line → attributed string range
   - O(1) scroll position restoration

### Low Priority (Micro-optimizations)

7. **Lazy Regex Compilation**
   - Defer pattern compilation until first highlight request

8. **String Capacity Reservation**
   - Use `String.reservingCapacity` in table rendering

9. **Adaptive Cache Sizing**
   - Monitor hit rates and adjust capacities dynamically

---

## Profiling Recommendations

Before implementing optimizations, profile with Instruments:

1. **Time Profiler** - Identify hot paths during:
   - Document open (large files)
   - Tab switching
   - Typing in editor
   - Collapse/expand in JSON view

2. **Allocations** - Monitor:
   - Memory growth with multiple tabs
   - Cache effectiveness
   - AttributedString allocations

3. **Core Animation** - Check:
   - Dropped frames during scroll
   - Animation smoothness

4. **System Trace** - Verify:
   - Background thread utilization
   - Main thread blocking

---

## Conclusion

The markjason codebase has a solid performance foundation with appropriate use of caching, background threading, and debouncing. The identified opportunities are refinements rather than fundamental architecture changes.

The highest-impact improvements are in the JSON view's visible node management and the markdown renderer's code block handling. These optimizations would particularly benefit users working with large files.
