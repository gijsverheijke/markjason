# Performance + RAM Research (Codex)

Date: 2026-01-29

## Scope
- Investigate high RAM (~150MB with 1 tab) and performance opportunities.
- Answer recents/tabs limit questions.
- Re-evaluate JSONReadView optimization potential.
- Incorporate notes from `docs/archive/PERFORMANCE_SIMPLICITY_REVIEW.md`.

## Findings

### 1) RAM hotspots in current code
- **Per-tab view caching is intentional and memory-expensive.** `ContentView` keeps *all* `DocumentEditorView`s alive in a `ZStack` and toggles visibility via `opacity`/`allowsHitTesting` instead of creating/destroying views. This preserves instant tab switching but means each tab retains a full `NSScrollView + NSTextView + textStorage` and associated state. (`markjason/markjason/App/ContentView.swift`)
- **Document text is stored multiple times.** `OpenDocument` stores `text` *and* `originalText` (plus `renderedText` in preview mode). When edits occur, copy-on-write breaks sharing and doubles memory for the buffer. (`markjason/markjason/ViewModels/DocumentManager.swift`, `markjason/markjason/Views/Editor/MarkdownPreviewView.swift`)
- **Syntax/Markdown caches can retain large attributed strings.**
  - Markdown renderer LRU cache capacity = 100. (`markjason/markjason/Services/MarkdownRenderer.swift`)
  - Syntax highlighter LRU cache capacity = 20. (`markjason/markjason/Services/SyntaxHighlighter.swift`)
  - Code-block highlighter LRU cache capacity = 50. (`markjason/markjason/Services/CodeBlockHighlighter.swift`)
  These caches are **count-based**, not size-based, and can retain large `NSAttributedString` payloads long after a document closes.
- **JSONReadView data model is memory-heavy.** `FlatJSONNode` stores `ancestorIds` array for *every node*, and `visibleNodesCache`, `matchIdSet`, and `nodesById` duplicate data. Large JSON can create a sizable “flat” model and caches. (`markjason/markjason/Views/Editor/JSONReadView.swift`)
- **Rendering stack creates additional copies.**
  - Markdown preview uses `NSAttributedString` in `textStorage` and also stores a separate `renderedText` string for find. (`markjason/markjason/Views/Editor/MarkdownPreviewView.swift`)
  - SyntaxTextView uses attributed text storage even for plain-text editing, which adds per-character attribute overhead. (`markjason/markjason/Views/Editor/SyntaxTextView.swift`)
- **Recents have a fixed limit; tabs don’t.** `SidebarStore` caps recents at 20. There is no open-tab limit in `DocumentManager`. (`markjason/markjason/ViewModels/SidebarStore.swift`, `markjason/markjason/ViewModels/DocumentManager.swift`)

### 2) SwiftUI/NSViewRepresentable memory patterns observed
- **NSViewRepresentable retains AppKit views even when hidden.** Since the “hidden tab” is still in the view tree, it keeps its `NSTextView` and `NSTextStorage` alive (attributes are the biggest per-byte cost in text UIs).
- **`@State` caches scale with view lifetime.** `JSONReadView` keeps `nodes`, `visibleNodesCache`, `matchIdSet`, etc. in `@State`, so they persist for the life of that view (and thus for the life of the tab in the ZStack).
- **Count-based LRU caches can balloon with large files.** A single large markdown file can occupy a large portion of the cache; 100 entries can be massive if the user opens many different large docs.

### 3) JSONReadView status vs earlier review
The prior review in `docs/archive/PERFORMANCE_SIMPLICITY_REVIEW.md` suggested:
- Debounce search ✅ (implemented as `searchWorkItem` with 150ms delay)
- Parse cancellation ✅ (now uses cancellable `Task`)
- Cached visibility ✅ (now uses `visibleNodesCache`)
- Node lookup optimization ✅ (`nodesById`)

**Remaining optimization potential** is mostly about *memory* (ancestor arrays, duplicated caches) and *avoiding duplicated data structures* rather than runtime speed.

### 4) Questions about recents/tabs limits
- **Recents:** Hard-coded to 20, which is reasonable for a lightweight app and keeps sidebar operations cheap. (`SidebarStore.maxRecents`)
- **Tabs:** Unlimited today; memory usage will scale linearly with tab count because the views are retained for performance.

## Prioritized Recommendations

### High impact / medium risk
1) **Reduce duplicate text buffers in `OpenDocument`.**
   - Replace `originalText: String` with a lightweight `originalTextHash + length` (or a change counter) for unsaved-change checks.
   - Maintain `hasUnsavedChanges` directly in `updateText` and only compute hash on save/load.
   - This reduces worst-case memory from 2x buffer size to 1x buffer size for each document.

2) **Introduce a memory-pressure strategy and size-aware caches.**
   - Convert LRU caches to **size-based eviction** (limit by total character count or byte estimate).
   - Add a memory-pressure observer that clears render/syntax caches and optionally releases offscreen textStorage when pressure is signaled.
   - Provide a “clear caches” command (debug or hidden) to validate effectiveness.

3) **Add a tab-memory policy (soft limit + suspend inactive tabs).**
   - Keep existing ZStack caching for instant switching, but add **tab suspension** for large tab counts or memory pressure.
   - “Suspend” can replace the NSTextStorage contents with a small placeholder and re-render when tab becomes active.
   - This preserves UX while preventing linear memory growth for heavy files.

### Medium impact / lower risk
4) **Trim JSONReadView memory footprint.**
   - Replace `ancestorIds` with `parentId` + computed visibility in a single pass.
   - Drop `nodesById` dictionary by enforcing `id == index` and use array indexing.
   - Replace `visibleNodesCache` with a `[Bool] isVisible` array to avoid duplicating nodes.

5) **Avoid storing full `renderedText` when not necessary.**
   - For Markdown find, use lazy `textStorage?.string` when search changes instead of storing a duplicate string.
   - Or store only search indices, not the entire string copy.

6) **Adjust recents/tabs limits via AppSettings.**
   - Keep recents default at 20, but expose as a user setting if needed.
   - Add a **soft tab limit** default 12–16 with a subtle UI nudge ("Too many tabs — use Cmd+K to jump").

## Implementation Approach

### Phase 0 — Measurement / validation (no functional change)
- Use Instruments (Allocations + VM Tracker) to capture:
  - Baseline app idle memory.
  - Open 1 markdown file (small, medium, large), note incremental memory.
  - Open 5–10 tabs and observe linear growth.
  - Toggle read mode to measure markdown render memory.
  - Open large JSON and measure `FlatJSONNode` footprint.
- Record a table of “memory delta per tab” to guide limits.

### Phase 1 — Quick wins
1) **Replace `originalText` storage with hash/length.**
   - Add `originalTextHash: Int` and `originalTextLength: Int` to `OpenDocument`.
   - Update on load/save; in `updateText`, compare `(hash,length)` to avoid storing full string.
2) **Size-aware caches + memory pressure flush.**
   - Extend `LRUCache` with `totalCost` and per-entry cost (e.g., `NSAttributedString.length`).
   - Add a “hard cap” (e.g., 5–10MB per cache) with eviction by cost.
   - Add a memory-pressure listener to `MarkdownRenderer`, `SyntaxHighlighter`, `CodeBlockHighlighter` to clear on pressure.

### Phase 2 — Tab memory policy
- Add `OpenDocument.isSuspended` and `DocumentManager.suspendInactiveTabsIfNeeded()`.
- Rules:
  - If `openDocuments.count > maxOpenTabs` or memory-pressure event fires, suspend inactive tabs.
  - On select, restore the tab by reloading text into `NSTextView` and re-render preview.
- Keep current ZStack caching; just swap heavy content with light placeholder while suspended.

### Phase 3 — JSONReadView structural reduction
- Change `FlatJSONNode` to store:
  - `parentId: Int?` instead of `ancestorIds: [Int]`.
  - `id == index` for O(1) access without dictionary.
- Compute `visibleNodesCache` in a single pass using a stack of collapsed ancestors (no per-node ancestor arrays).
- Optionally store `isCollapsedAncestor: Bool` in a parallel array for fast visibility checks.

### Phase 4 — Limits & UX
- Add `AppSettings.maxRecents` (default 20) and `AppSettings.maxOpenTabs` (default 12–16).
- For tabs over the limit, either:
  - Auto-suspend oldest inactive tabs, or
  - Prompt user: “Too many tabs open; suspend inactive?”

## Risk / Tradeoffs
- **Tab suspension** trades instant switching for lower RAM when tab count is large; must preserve scroll state and selection.
- **Removing `originalText`** requires careful unsaved-change detection; hash collisions are unlikely but possible (mitigate with hash+length or checksum).
- **Size-based cache eviction** can increase render frequency; target only large files and clear under memory pressure.

## Summary
The current architecture intentionally prioritizes instant switching and rich text rendering, which explains the memory footprint. The largest wins will come from reducing duplicate text buffers, bounding caches by size, and suspending inactive tabs when memory or tab count grows. JSONReadView is already optimized for runtime but still has meaningful memory savings available by removing ancestor arrays and duplicate caches.
