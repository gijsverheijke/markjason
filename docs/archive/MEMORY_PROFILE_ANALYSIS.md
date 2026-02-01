# Memory Profile Analysis

**Date:** January 2026
**Baseline:** ~150MB with 1 tab open, max recents (20)
**Test Conditions:** macOS app, single markdown document loaded

---

## Executive Summary

The 150MB footprint breaks down into:

| Category | Estimated Size | % of Total |
|----------|----------------|------------|
| macOS/SwiftUI Framework Overhead | 70-90MB | 47-60% |
| Text Storage & Layout (per tab) | 10-25MB | 7-17% |
| LRU Caches (NSAttributedStrings) | 2-10MB | 1-7% |
| Pre-allocated Resources | 2-3MB | 1-2% |
| Open Document Data | 1-50MB* | variable |
| File Tree (if folder open) | 1-5MB | 1-3% |
| SidebarStore (recents/pins) | ~50KB | <1% |
| View State & Observation | 2-5MB | 1-3% |

\* Depends on document size; a 100KB file uses ~200KB (current + original text)

---

## Detailed Breakdown

### 1. Framework Overhead (~70-90MB)

This is the **irreducible baseline** for a SwiftUI + AppKit app:

- **SwiftUI runtime**: ~30-40MB
- **AppKit framework**: ~20-30MB
- **Rendering pipeline (Metal/CoreGraphics)**: ~15-20MB
- **Foundation/CoreFoundation**: ~10-15MB

**Evidence:** Even an empty SwiftUI window uses 60-80MB.

**Action:** None - this is the cost of the platform.

---

### 2. Text Storage & Layout (~10-25MB per tab)

**Files:**
- `SyntaxTextView.swift:32` - Creates `NSTextStorage`
- `MarkdownPreviewView.swift:162` - Creates separate `NSTextStorage`

Each open document maintains:

| Component | Size |
|-----------|------|
| `NSTextStorage` | 1-3x document size (stores attributed text) |
| `NSLayoutManager` | ~2-5MB (glyph buffers, line fragment cache) |
| `NSTextContainer` | ~100KB |
| `NSTextView` | ~1-2MB (view hierarchy, selection state) |

**Memory multiplier for markdown:**
- In **Edit mode**: 1x NSTextStorage (syntax-highlighted raw)
- In **Read mode**: 1x NSTextStorage (rendered markdown)
- Both modes keep the `OpenDocument.text` + `OpenDocument.originalText` strings

**For a 50KB markdown file:**
- Raw text: 50KB
- Original text backup: 50KB
- NSTextStorage (edit): ~150KB (attributed)
- NSTextStorage (read): ~200KB (rendered, more attributes)
- Layout manager caches: ~1-3MB
- **Total per document: ~2-5MB minimum**

**ZStack pattern issue (`ContentView.swift`):**
All open documents remain fully instantiated via ZStack with opacity:
```swift
ZStack {
    ForEach(documentManager.openDocuments) { document in
        DocumentEditorView(document: document, isSelected: ...)
            .opacity(document.id == selectedDocumentId ? 1 : 0)
    }
}
```
This means **every tab holds full NSTextStorage/Layout even when hidden**.

---

### 3. LRU Caches (~2-10MB)

**Cache inventory from code:**

| Cache | Location | Capacity | Value Type |
|-------|----------|----------|------------|
| `MarkdownRenderer.cache` | `MarkdownRenderer.swift:20` | **100** | `NSAttributedString` |
| `CodeBlockHighlighter.cache` | `CodeBlockHighlighter.swift:12` | **50** | `NSAttributedString` |
| `SyntaxHighlighter.cache` | `SyntaxHighlighter.swift:11` | **20** | `NSAttributedString` |

**Total: 170 potential cached entries**

**Memory math:**
- `NSAttributedString` is typically 3-10x source text size due to:
  - Font references
  - Paragraph styles
  - Colors
  - Custom attributes (`.sourceLineNumber`)
- Average cache entry: ~50-100KB
- **At full capacity: 170 × 50KB = ~8.5MB**

**Current behavior:**
- No time-based eviction
- No document-close invalidation
- `clearCache()` methods exist but are never called

---

### 4. Pre-allocated Resources (~2-3MB)

**File:** `ResourcePool.swift` (singleton)

Pre-allocated on app launch:

| Resource | Count | Approx. Size |
|----------|-------|--------------|
| NSFont instances | 12+ | ~500KB total |
| NSParagraphStyle instances | 10+ | ~50KB total |
| Attribute dictionaries | 18+ | ~100KB total |
| Pre-built attributed strings | 10+ | ~50KB total |

**Plus compiled regex patterns:**

| Service | Patterns | Approx. Size |
|---------|----------|--------------|
| `SyntaxHighlighter` | 45+ | ~500KB-1MB |
| `CodeBlockHighlighter` | 25+ | ~300KB |

**Total fixed cost: ~2-3MB**

**Trade-off:** This enables zero-allocation rendering. Acceptable.

---

### 5. Open Document Storage

**File:** `DocumentManager.swift:674-773` (`OpenDocument` class)

Each `OpenDocument` holds:

```swift
var text: String              // Current content
var originalText: String      // For dirty detection (full copy!)
var url: URL?
var documentType: DocumentType
var securityScopedURL: URL?   // File access
var scrollAnchor: (Int, CGFloat)
var reloadToken: UUID
// ... more state
```

**Memory impact per document:**

| Document Size | `text` | `originalText` | Total |
|---------------|--------|----------------|-------|
| 10KB | 10KB | 10KB | ~20KB |
| 100KB | 100KB | 100KB | ~200KB |
| 1MB | 1MB | 1MB | ~2MB |

**Key issue:** `originalText` is a **full duplicate** for dirty checking.
Could be replaced with hash comparison.

---

### 6. File Tree (~1-5MB if folder open)

**Files:**
- `FileTreeController.swift:11` - `rootNode: FileTreeNode?`
- `FileTreeNode.swift` - Recursive tree structure

Each `FileTreeNode` holds:
```swift
let url: URL           // ~100-500 bytes
let name: String       // ~50-200 bytes
let isDirectory: Bool
let fileType: DocumentType?
var children: [FileTreeNode]?  // Recursive!
```

**Per node: ~300-700 bytes**

For a folder with 500 files:
- ~350KB for node objects
- Plus string storage for paths: ~500KB
- **Total: ~1-2MB**

Larger projects (thousands of files) could use 5-10MB.

**Good:** Children are lazy-loaded (`loadChildrenIfNeeded`).

---

### 7. SidebarStore (~50KB)

**File:** `SidebarStore.swift`

```swift
var recents: [SidebarEntry]  // Max 20
var pins: [SidebarEntry]     // UNBOUNDED!
```

Each `SidebarEntry`:
```swift
let id: UUID           // 16 bytes
let path: String       // ~100-500 bytes
let isDirectory: Bool  // 1 byte
var lastAccess: Date   // 8 bytes
var bookmarkData: Data? // 300-2000 bytes (dominant!)
```

**Per entry: ~500-2500 bytes**

**20 recents:** ~20-50KB
**Pins:** Unbounded - potential memory leak if user pins hundreds of items

---

### 8. View State & Observation (~2-5MB)

SwiftUI observation framework overhead:

- `@Observable` macro generates additional storage per property
- `@State` variables in views
- `@Binding` chains
- NotificationCenter observers

Views with significant state:
- `ContentView.swift` - 10+ state variables
- `SyntaxTextView.Coordinator` - 7 observer tokens
- `MarkdownPreviewView.Coordinator` - 6 observer tokens
- `FileBrowserView` - tree state

Each observer token: ~100-200 bytes
Each `@State` wrapper: ~50-100 bytes

**Estimated total: ~2-5MB**

---

## Memory Flow Diagram

```
App Launch (~80MB baseline)
    │
    ├── Load SidebarStore (~50KB)
    │       └── 20 recents × ~1KB bookmark data
    │
    ├── Initialize Singletons (~3MB)
    │       ├── ResourcePool (fonts, styles, regex)
    │       ├── SyntaxHighlighter (45 patterns)
    │       ├── CodeBlockHighlighter (25 patterns)
    │       └── MarkdownRenderer (empty cache)
    │
    └── Open Document (+15-25MB per tab)
            │
            ├── OpenDocument struct (~2x text size)
            │       ├── text: String
            │       └── originalText: String
            │
            ├── NSTextStorage + Layout (~5-10MB)
            │       ├── Glyph buffers
            │       └── Line fragment cache
            │
            └── Cache population (~variable)
                    ├── MarkdownRenderer cache fills
                    ├── CodeBlockHighlighter cache fills
                    └── SyntaxHighlighter cache fills
```

---

## Where 150MB Goes (1 Tab Scenario)

| Component | Size | Notes |
|-----------|------|-------|
| macOS Framework | 70-80MB | Irreducible |
| NSTextStorage + Layout | 10-15MB | 1 tab with both modes available |
| LRU Caches | 2-5MB | Partially filled |
| Pre-allocated Resources | 2-3MB | Fonts, regex, styles |
| Open Document | ~100KB | Assuming small file |
| SidebarStore | ~50KB | 20 recents |
| View State | 2-3MB | Observation overhead |
| **Total** | **~90-110MB** | + 40-50MB unaccounted |

**The "unaccounted" 40-50MB** is likely:
- Additional AppKit/SwiftUI internal buffers
- CoreText font caches
- Metal rendering buffers
- Auto-release pool contents
- Memory fragmentation

---

## Key Memory Consumers Ranked

1. **Framework overhead** - 70-90MB (fixed, unavoidable)
2. **NSTextStorage/Layout** - 10-25MB per tab (scales with tabs)
3. **LRU caches** - 2-10MB (can be tuned)
4. **Pre-allocated resources** - 2-3MB (fixed, acceptable)
5. **Document text storage** - 2x file size (could optimize)
6. **File tree** - 1-5MB (only when folder open)
7. **View observation** - 2-5MB (acceptable)
8. **SidebarStore** - ~50KB (minimal, but pins unbounded)

---

## Optimization Opportunities

### Low-Hanging Fruit (Easy, Low Risk)

| Optimization | Savings | File to Modify |
|--------------|---------|----------------|
| Reduce MarkdownRenderer cache: 100→25 | ~2MB | `MarkdownRenderer.swift:20` |
| Reduce CodeBlockHighlighter cache: 50→15 | ~1MB | `CodeBlockHighlighter.swift:12` |
| Reduce SyntaxHighlighter cache: 20→10 | ~0.5MB | `SyntaxHighlighter.swift:11` |
| Cap pins at 20 (like recents) | Prevents growth | `SidebarStore.swift` |
| Clear caches on tab close | ~1-3MB per close | `DocumentManager.swift:forceCloseDocument()` |

### Medium Effort (Moderate Risk)

| Optimization | Savings | Complexity |
|--------------|---------|------------|
| Replace `originalText` with hash | 50% of text memory | Need to verify autosave/filewatcher compatibility |
| Release hidden tab NSTextStorage | 5-15MB per hidden tab | Need state restoration on tab switch |
| Time-based cache eviction | Variable | Add timestamp tracking |

### High Effort (Higher Risk)

| Optimization | Savings | Complexity |
|--------------|---------|------------|
| Lazy view instantiation (replace ZStack) | 10-20MB per tab | Major architecture change |
| Streaming for large files | Unbounded | Virtual text view needed |

---

## Recommended Actions

### Phase 1: Cache Tuning (Immediate, safe)

1. Reduce cache capacities:
   - `MarkdownRenderer`: 100 → 25
   - `CodeBlockHighlighter`: 50 → 15
   - `SyntaxHighlighter`: 20 → 10

2. Add cache clearing on document close:
   ```swift
   // In DocumentManager.forceCloseDocument()
   MarkdownRenderer.shared.clearCache()
   ```

3. Cap pins at 20

**Expected savings: 3-5MB**

### Phase 2: Text Deduplication (Medium term)

Replace `originalText: String` with `originalHash: Int`:
```swift
var originalHash: Int
var hasUnsavedChanges: Bool {
    text.hashValue != originalHash
}
```

**Expected savings: 50% of document text memory**

### Phase 3: Hidden Tab Optimization (Longer term)

Release NSTextStorage for inactive tabs, regenerate on switch.

**Expected savings: 10-20MB per hidden tab**

---

## Conclusion

The ~150MB footprint is **reasonable** for a SwiftUI text editor with:
- Rich text rendering (NSAttributedString)
- Syntax highlighting
- Multiple caches for performance

Most memory is **framework overhead** (70-90MB) which is unavoidable.

The **actionable** ~30-50MB can be reduced through:
1. Cache capacity reduction (~5MB)
2. Hash-based dirty tracking (~50% of text storage)
3. Hidden tab memory release (~15MB per tab)

The app prioritizes **instant responsiveness** over memory efficiency - a valid trade-off for a desktop text editor. Optimization efforts should focus on preventing unbounded growth (pins, caches) rather than aggressive reduction.
