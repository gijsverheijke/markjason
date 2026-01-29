# RAM Optimization Research

**Date:** January 2026
**Current Usage:** ~150MB with 1 tab open and max recents
**Goal:** Identify specific optimization opportunities

---

## Executive Summary

The app uses a **multi-layered caching architecture** with several areas where memory could be reduced:

1. **ZStack tab pattern** keeps all open documents fully rendered in memory
2. **LRU caches** (170 total entries) hold NSAttributedStrings indefinitely
3. **Dual text storage** per document (current + original for dirty tracking)
4. **Pre-allocated resources** are efficient but cannot be released
5. **Bookmark data** in SidebarStore is substantial (~1-2KB per entry)

---

## 1. Document Storage (OpenDocument)

**Location:** `ViewModels/DocumentManager.swift:673-773`

### Current Architecture

Each `OpenDocument` holds:
```swift
var text: String                 // Current document text
var originalText: String         // Text as last saved (for dirty tracking)
var url: URL?                    // File path
var documentType: DocumentType   // markdown, json, env, etc.
var hasUnsavedChanges: Bool      // Computed: text != originalText
var scrollAnchor: (...)          // Scroll position state
var securityScopedURL: URL?      // File access bookmark
```

### Memory Impact

- **Dual text copies**: Every document stores both current and original text
- For a 100KB markdown file, this means ~200KB just for text storage
- **No size limits**: Documents are loaded fully into memory regardless of size

### Optimization Opportunities

| Opportunity | Potential Savings | Complexity | Notes |
|-------------|-------------------|------------|-------|
| Lazy `originalText` computation | ~50% of text memory | Medium | Only compute hash for dirty checking, store hash instead of full text |
| Streaming for large files | Variable | High | Only load visible portion, page in/out content |
| Compressed original text | ~30-50% | Low | LZ4 compress the originalText since it's rarely accessed |

CRITICAL CHECK: DOES THIS INTERFERE WITH FILECHANGEMONITOR SYSTEM AND/OR AUTOSAVE?? 
---

## 2. Tab Lifecycle (ZStack Pattern)

**Location:** `App/ContentView.swift:64-85`

### Current Architecture

```swift
ZStack {
    ForEach(documentManager.openDocuments) { document in
        DocumentEditorView(document: document, isSelected: ...)
            .opacity(document.id == selectedDocumentId ? 1 : 0)
            .zIndex(document.id == selectedDocumentId ? 1 : 0)
            .allowsHitTesting(document.id == selectedDocumentId)
    }
}
```

**All document views remain fully instantiated** with:
- NSTextView and NSTextStorage per document
- Full attributed string in text storage
- Coordinator objects with state
- Observation subscriptions

### Memory Impact

Per inactive tab:
- NSTextView: ~2-5MB (includes layout manager, text container)
- NSTextStorage with attributed string: ~2-10x text size
- View hierarchy and state: ~500KB-1MB
- **Estimated: 5-20MB per inactive tab**

### Optimization Opportunities

| Opportunity | Potential Savings | Complexity | Notes |
|-------------|-------------------|------------|-------|
| Lazy view instantiation | 5-20MB per inactive tab | High | Replace ZStack with conditional view loading; requires state preservation |
| Release NSTextStorage on hide | 2-10MB per inactive tab | Medium | Keep raw text, regenerate NSAttributedString on tab switch |
| Limit open tabs | Depends on limit | Low | Auto-close oldest tabs beyond threshold |
| Memory pressure response | Variable | Medium | Release inactive tab content when system memory is low |

---

## 3. LRU Caches

### Cache Inventory

| Component | Capacity | Value Type | Location |
|-----------|----------|------------|----------|
| MarkdownRenderer | 100 | NSAttributedString | `Services/MarkdownRenderer.swift:19` |
| CodeBlockHighlighter | 50 | NSAttributedString | `Services/CodeBlockHighlighter.swift:11` |
| SyntaxHighlighter | 20 | NSAttributedString | `Services/SyntaxHighlighter.swift:10` |

**Total: 170 cached NSAttributedStrings**

### Memory Impact

- NSAttributedString is typically 3-10x the size of source text due to:
  - Font references
  - Paragraph style objects
  - Color objects
  - Custom attributes (line numbers, etc.)
- A 10KB markdown file might produce a 50-100KB attributed string
- **At full capacity: 170 × 50KB average = ~8.5MB in caches**

### Current Behavior

- No time-based eviction
- No document-specific invalidation on close
- No memory pressure response
- `clearCache()` methods exist but are never called

### Optimization Opportunities

| Opportunity | Potential Savings | Complexity | Notes |
|-------------|-------------------|------------|-------|
| Reduce cache capacities | 2-6MB | Trivial | Markdown: 100→50, CodeBlock: 50→25, Syntax: 20→10 |
| Clear caches on document close | Variable | Low | Call `clearCache()` when tab is closed |
| Memory pressure listener | 4-8MB on demand | Medium | Clear caches when `MemoryWarning` received |
| Time-based eviction | Variable | Medium | Evict entries older than N minutes |
| Size-aware caching | Variable | Medium | Track actual memory size, evict by MB not count |

---

## 4. ResourcePool (Pre-allocated Styles)

**Location:** `Services/ResourcePool.swift`

### Current Architecture

Singleton with pre-allocated:
- 8+ NSFont instances (base, mono, heading levels)
- 8+ NSParagraphStyle instances
- 10+ attribute dictionaries
- Pre-built attributed strings (newlines, bullets, etc.)

### Memory Impact

- **Fixed ~200-500KB** regardless of document count
- Cannot be released without app restart
- This is an **acceptable trade-off** for zero-allocation rendering

### Optimization Opportunities

- **None recommended**: This pattern is efficient and the memory cost is fixed and reasonable

---

## 5. SidebarStore (Recents & Pins)

**Location:** `ViewModels/SidebarStore.swift`

### Current Architecture

```swift
struct SidebarEntry: Codable {
    let id: UUID
    let path: String
    let isDirectory: Bool
    var lastAccess: Date
    var bookmarkData: Data?    // 300-2000+ bytes per entry
}

var recents: [SidebarEntry]    // Max 20 items
var pins: [SidebarEntry]       // Unbounded!
```

### Memory Impact

- **Per entry:** 400-2500 bytes (bookmarkData dominates)
- **20 recents:** ~20-50KB
- **Pins:** Unbounded, could grow indefinitely

### Optimization Opportunities

| Opportunity | Potential Savings | Complexity | Notes |
|-------------|-------------------|------------|-------|
| Cap pins count | Variable | Trivial | Add `maxPins = 50` similar to recents |
| Lazy bookmark resolution | ~30KB | Low | Only store path, resolve bookmark on access |
| Compress bookmark data | ~10-20KB | Low | LZ4 compress before storing |

---

## 6. Markdown Preview Rendering

**Location:** `Views/Editor/MarkdownPreviewView.swift`

### Current Architecture

- Each preview has its own Coordinator holding:
  - `lastMarkdown: String` - previous markdown for change detection
  - `lastRenderedAt: Date?` - timestamp
  - `renderTask: Task<Void, Never>?` - async task reference
- NSTextView with full attributed string copy

### Memory Impact

- **Duplicate text storage**: Raw markdown + rendered attributed string
- Coordinator holds `lastMarkdown` even when tab is hidden
- **Per preview: 2-3x document size**

### Optimization Opportunities

| Opportunity | Potential Savings | Complexity | Notes |
|-------------|-------------------|------------|-------|
| Clear `lastMarkdown` when hidden | ~50% of preview memory | Low | Set to empty string when tab loses selection |
| Release NSTextStorage on hide | 50-80% of preview memory | Medium | Regenerate from raw text on show |
| Hash-based change detection | Minor | Low | Store hash instead of full previous markdown |

CRITICAL NUANCE: IS THIS NEEDED TO SUPPORT SCROLL PERSERVATION WHEN SWITCHING TO RAW???
---

## 7. Syntax Highlighting

**Location:** `Services/SyntaxHighlighter.swift`, `Services/CodeBlockHighlighter.swift`

### Current Architecture

- 45+ pre-compiled regex patterns in SyntaxHighlighter
- 17+ shared patterns in CodeBlockHighlighter
- Per-language rule sets (Swift, JS, Python, etc.)

### Memory Impact

- **Fixed ~100-200KB** for compiled patterns
- This is **acceptable** - regex compilation is expensive, caching is correct

### Optimization Opportunities

- **None recommended**: Pattern pre-compilation is the right approach

---

## 8. File Watcher Service

**Location:** `Services/FileWatcherService.swift`

### Current Architecture

- One watcher per active document
- Uses DispatchSource for file descriptor monitoring
- Properly stops on tab switch

### Memory Impact

- **Minimal**: ~1-2KB per watcher
- Properly released when switching tabs

### Optimization Opportunities

- **None needed**: Current implementation is efficient

---

## Priority Recommendations

### High Impact, Low Complexity

1. **Reduce LRU cache capacities** (Save ~4MB)
   - MarkdownRenderer: 100 → 50
   - CodeBlockHighlighter: 50 → 25
   - SyntaxHighlighter: 20 → 10

**Stage 1**

2. **Clear caches on document close** (Save variable)
   - Add cache invalidation when `forceCloseDocument()` is called

**Stage 1**

3. **Cap pins count** (Prevent unbounded growth)
   - Add `maxPins = 50` enforcement

**Stage 1: Cap PINS at 20**

### High Impact, Medium Complexity

4. **Release hidden tab content** (Save 5-20MB per tab)
   - Clear NSTextStorage of inactive tabs
   - Regenerate attributed string on tab switch
   - May add ~100ms delay on tab switch

**Stage 3**

5. **Memory pressure response** (Save 8-20MB on demand)
   - Listen for `MemoryWarning` notifications
   - Clear all caches
   - Release inactive tab NSTextStorage

**No**

6. **Hash-based dirty tracking** (Save ~50% of text memory)
   - Replace `originalText: String` with `originalHash: Int`
   - Trade-off: Can't show diff of changes

**Stage 2**

### Medium Impact, High Complexity

7. **Lazy view instantiation** (Save 5-20MB per tab)
   - Replace ZStack pattern with conditional loading
   - Requires careful state preservation
   - May cause tab switch delay

**NO, TRADEOFF NOT WORTH IT**

8. **Streaming for large files** (Prevents worst-case)
   - Only for files > 1MB
   - Complex implementation with virtual scrolling

**NO TOO HARD**

---

## Measurement Strategy

Before implementing optimizations, establish baseline measurements:

1. **Instruments Memory Profile**
   - Heap allocations by class
   - VM regions breakdown
   - Generation analysis across tab operations

2. **Xcode Memory Graph**
   - Object reference chains
   - Identify unexpected retentions

3. **Custom Logging**
   - Add memory snapshot logging at key points
   - Track cache hit rates to validate capacity reductions

---

## Estimated Savings

| Optimization | Estimated Savings |
|--------------|-------------------|
| Reduce cache capacities | 2-6MB |
| Clear caches on close | 2-4MB (depends on usage) |
| Release hidden tab content | 5-20MB per inactive tab |
| Memory pressure response | 8-20MB on demand |
| Hash-based dirty tracking | 50% of text storage |

**Total potential savings: 15-50MB** depending on number of open tabs and document sizes.

---

## Architecture Notes

### Why Current Design Uses More Memory

The app prioritizes **instant responsiveness** over memory efficiency:
- ZStack keeps all views ready for instant switching
- Caches avoid recomputation
- Dual text storage enables instant dirty detection

This is a reasonable trade-off for a text editor, but could be adjusted for memory-constrained scenarios.

### iOS vs macOS Considerations

If porting to iOS/iPadOS:
- Aggressive memory cleanup becomes mandatory
- ZStack pattern would need replacement
- Background tab content must be released
