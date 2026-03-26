# Table Rendering Fix Plan

## Current State Analysis

### Architecture Overview

Tables in markjason are rendered entirely as **NSAttributedString with box-drawing characters** — not HTML, not SwiftUI views, not a WebView. The rendering pipeline is:

```
Markdown source
  → swift-markdown AST (cmark)
  → MarkdownRenderer.visitTable()
  → TableRenderer.render()
  → NSAttributedString with box-drawing chars (┌─┬┐│└─┴┘)
  → NSTextStorage → BlockquoteLayoutManager → NSTextContainer → DoubleClickTextView (NSTextView)
  → Wrapped in NSScrollView (no horizontal scroll)
```

Key files:
- `Services/TableRenderer.swift` — all table rendering logic (415 lines)
- `Views/Editor/MarkdownPreviewView.swift` — the NSScrollView/NSTextView host
- `Services/ResourcePool.swift` — fonts, colors, paragraph styles for table cells

### What Causes Truncation

There are **two compounding constraints** — both must be fixed:

#### Constraint 1: Hard-coded width caps in TableRenderer.swift

```swift
// Line 12
private let maxColumnWidth = 40      // Hard cap per column

// Line 17
private let maxTableWidth = 80       // Hard cap on total table width
```

**Column cap (line 209):** Column natural widths are clamped to 40 chars.

**Total cap (lines 217–241):** If total width exceeds 80 chars, all columns are scaled down proportionally. If even minimum widths (5 chars each) exceed 80 chars, they all collapse to 5 chars wide.

**Cell truncation (line 394–395):** Once column widths are decided, any cell content that doesn't fit is truncated with an ellipsis (`…`).

The comment in the source says this is based on "~700px content width / ~8.4px per mono char ≈ 83 chars" — but `Theme.maxContentWidth` is actually **800px**, making the hardcoded 80 already too conservative by ~15 characters. Tables are losing ~19% of available display space due to a stale constant.

#### Constraint 2: NSTextView cannot display content wider than the viewport

```swift
// MarkdownPreviewView.swift line 156
scrollView.hasHorizontalScroller = false

// Line 173
textContainer.widthTracksTextView = true

// Line 180
textView.isHorizontallyResizable = false
```

The text container always matches the scroll view width. If a table renders as text wider than the container, NSTextView simply **word-wraps the line**, breaking the box-drawing layout (e.g. `┌──┬──┐` wraps mid-row, destroying the border structure).

**This means: the 80-char hard cap is load-bearing for correctness.** If you remove it without also handling the width constraint, tables wider than the viewport will render as garbled broken borders.

#### What "available width" actually is

The `textContainerInset` is calculated in `updateMarginsForWidth()`:
```swift
// MarkdownPreviewView.swift line 302–303
let targetContentWidth = Theme.maxContentWidth  // 800pt
let horizontalMargin = max(80, (width - targetContentWidth) / 2)
```

This means the available text width is always `scrollViewWidth - 2 × horizontalMargin`. At any window width wide enough (≥960px), the text column is pinned to 800pt. At 14pt iAWriterMonoS-Regular (~8.4px/char), that gives **~95 characters** — but the table renderer only uses 80.

**Bottom line: the truncation is intentional and baked in at two levels. To fix it, we need to either (a) dynamically size the table to the actual available width, (b) wrap cell text across multiple lines, or (c) use a different display mechanism for tables.**

---

## Options

### Option A: Dynamic Width Cap (Quick Win)

**What:** Replace the hardcoded `maxTableWidth = 80` with a dynamically computed value based on the actual available viewport width. Pass this to `TableRenderer` at render time.

**How it works:**
- `updateMarginsForWidth()` already computes `horizontalMargin`
- The coordinator can compute `availableCharWidth = Int((scrollViewWidth - 2 × horizontalMargin) / monoCharWidth)`
- This gets passed into `MarkdownRenderer` which passes it to `TableRenderer.render(availableWidth:)`
- `TableRenderer` uses it instead of `maxTableWidth`
- `MarkdownRenderer`'s LRU cache key must include viewport width, or the cache must be invalidated on resize

**Challenges:**
- Cache invalidation on window resize: `MarkdownRenderer` currently caches keyed by markdown content only. Adding viewport width to the key means every resize busts the cache — expensive. Alternative: skip caching for table-containing documents on resize, or accept the overhead.
- Still truncates at the viewport edge — just at the right place now instead of ~19% too early.
- The character-width calculation (`monoCharWidth`) needs to be either hardcoded (8.4pt for 14pt mono) or measured at startup from `ResourcePool`.

**Pros:**
- Simple change, low risk
- Immediate improvement: tables get ~15 more characters of space
- No rendering architecture changes

**Cons:**
- Still truncates content — just at the viewport boundary instead of 80 chars
- Cache invalidation complexity
- Does not solve the fundamental problem: content in cells is still lost

**Verdict:** Good starting point but insufficient on its own.

---

### Option B: Multi-Line Cell Wrapping (Proper Fix)

**What:** Instead of truncating cell content, wrap it across multiple lines within the cell. A row that has one cell with 3 lines of content renders as 3 attributed-string lines, with the other cells' content padded to align.

**How it works:**
```
Current (truncation):
┌──────────────────────────┬──────────────────────────┐
│ Very long content that g… │ Short                    │
└──────────────────────────┴──────────────────────────┘

Proposed (wrapping):
┌──────────────────────────┬──────────────────────────┐
│ Very long content that   │ Short                    │
│ gets wrapped here        │                          │
└──────────────────────────┴──────────────────────────┘
```

**Algorithm change in `TableRenderer`:**
1. Keep column width calculation (no truncation yet)
2. For each cell, compute `wrapLines(text, maxWidth: columnWidth - 2)` → array of strings
3. For each row, `maxLines = max(lines needed across all cells)`
4. Render each data row as `maxLines` attributed-string lines, padding short cells with spaces on trailing lines
5. Remove the `truncate()` call in `padCell()` — replace with line-based rendering

**New functions needed:**
```swift
// Word-aware wrapping (prefer break at space; hard-break if no space)
private func wrapLines(_ text: String, toVisualWidth maxWidth: Int) -> [String]

// Render a single physical line of a logical row
private func renderRowLine(cells: [[String]], lineIndex: Int, widths: [Int],
                           alignments: [ColumnAlignment], isHeader: Bool) -> NSAttributedString

// Updated: render all physical lines for a logical row
private func renderRow(...) -> NSAttributedString  // now calls renderRowLine N times
```

**Challenges:**
- Word-aware wrapping with visual-width accounting (emoji, CJK) is non-trivial but feasible — the `visualWidth()` infrastructure already exists
- Header rows might wrap too — unusual but correct behavior
- Wrapping changes the visual density of tables; very wide tables with many columns could become very tall
- Still bounded by viewport width (the Constraint 2 problem) — columns will be scaled to fit, then wrapped

**Pros:**
- No content is ever lost — all cell text is visible
- Works within the existing NSTextView architecture
- No interaction model changes required
- Preserves the box-drawing table aesthetic

**Cons:**
- ~150–200 lines of new code in `TableRenderer`
- Tables with many wide-content columns become tall — may feel awkward
- Very many-column tables (e.g. 10 columns) still look cramped at minimum width even with wrapping
- The box-drawing border requires knowing the max line count per row *before* rendering starts — requires two passes

**Verdict:** Best all-around fix for the majority of cases. Recommended as the primary fix.

---

### Option C: Horizontal Scroll on the Entire NSScrollView

**What:** Enable `hasHorizontalScroller = true` and `isHorizontallyResizable = true` on the existing text view/scroll view.

**Why this doesn't work:**
The entire document — all paragraphs, headings, lists, everything — would scroll horizontally alongside the table. Users scrolling left/right to read a wide table would also shift all surrounding text. This is unusable.

**Verdict:** Rejected. Terrible UX.

---

### Option D: Table as Embedded NSView with Horizontal Scroll

**What:** Render tables as a custom `NSView` (a separate `NSScrollView` with horizontal scrolling) embedded in the text via `NSTextAttachment`.

**How it would work:**
- `TableRenderer` produces an `NSTextAttachment` instead of raw attributed string
- The attachment holds a custom `NSTextAttachmentCell` that renders an `NSScrollView` containing an `NSTextView` (with horizontal scrolling enabled) for the table content only
- The table content NSTextView has `hasHorizontalScroller = true`, `isHorizontallyResizable = true`, `widthTracksTextView = false`

**Major challenges:**
- `NSTextAttachment` for custom views is complex: sizing, click handling, accessibility, copy-paste all need bespoke implementations
- Source line number tracking (used for editor↔preview scroll sync) breaks — the line number attribute is on the attributed string, but now the table is a view attachment
- Find-in-document (`NSRange`-based search in `NSTextStorage`) would no longer find text inside the table attachment
- Share as PDF export (`makeNSView` renders to PDF) would need special handling for embedded views
- High architectural complexity for a niche feature

**Verdict:** Architecturally correct in principle, but too complex given the existing integrations (scroll sync, find, PDF export). Not recommended.

---

### Option E: Full-Screen Table Overlay (Tap to Expand)

**What:** Tables are displayed in the document in a compact but non-truncated form (e.g. wrapped). Clicking on any table opens a full-screen modal with that table rendered at natural width in a 2D-scrollable view.

**How it would work:**

**Detection:** Add a custom `.tableIdentifier` attribute to the attributed string for all characters that are part of a table. Store the `ParsedTable` struct (or an ID into a registry) as the attribute value.

**Interaction:** `DoubleClickTextView` already has custom `mouseDown` / double-click handling. On double-click, check character attributes at the click position. If `.tableIdentifier` is present, post a notification with the table data.

**Modal:** A new `TableDetailView` — a SwiftUI sheet or `NSPanel` — contains:
- A plain `NSScrollView` with both `hasHorizontalScroller = true` and `hasVerticalScroller = true`
- Table rendered at natural width (no column cap, no truncation)
- A close button / ESC to dismiss

**Rendering in modal:** Call `TableRenderer.renderFull(parsed: ParsedTable)` — same renderer but with `maxColumnWidth = .max` and `maxTableWidth = .max`.

**Challenges:**
- Storing `ParsedTable` structs in `NSAttributedString` attributes requires them to be `NSObject`-compatible — either box in `NSValue`/custom subclass, or use a global registry keyed by table ID
- Source caching: `MarkdownRenderer` caches attributed strings — storing view-state (ParsedTable) in attributes is fine since the cache produces new strings per document change
- The compact (wrapped) form in the document still needs to be implemented (wraps back to Option B for the inline view)
- UX discoverability: users need to know tables are clickable

**Pros:**
- Keeps document view clean and inline tables readable
- Full-screen modal can render table with any width/height
- No layout complexity for inline wrapped cells
- Works for tables with many columns (10+) where inline wrapping would be impractical

**Cons:**
- Requires Option B (wrapping) anyway for the inline document view — otherwise the table is still truncated inline
- Two rendering paths to maintain (compact inline + full modal)
- UX friction: extra click to read a table

**Verdict:** Good *complement* to Option B for very wide tables, but not a standalone fix.

---

## Recommendation

### Recommended Approach: Option B (Wrapping) + Option A as setup

**Phase 1: Fix the dynamic width cap (Option A)**

Before implementing wrapping, fix the 80-char constant so columns use the true available width. This is a quick win that can ship independently and reduces how often wrapping is even needed.

Specific change: pass `availableCharWidth` into `TableRenderer`. In `MarkdownRenderedText.Coordinator`, compute:
```swift
// In updateMarginsForWidth()
let monoCharWidth: CGFloat = 8.4  // 14pt iAWriterMonoS measured
let availablePixels = width - 2 * horizontalMargin
let availableChars = Int(availablePixels / monoCharWidth)
// Pass availableChars to MarkdownRenderer → TableRenderer
```

Cache invalidation: simplest approach is to re-render when the available char width changes by more than 2 characters (debounced on resize).

**Phase 2: Multi-line cell wrapping (Option B)**

Implement word-aware wrapping in `TableRenderer`. This ensures no content is ever truncated, regardless of table width.

**Phase 3 (optional): Full-screen overlay for very wide tables (Option E)**

For tables that have many columns and would be very tall when wrapped, add tap-to-expand. This is a polish feature, not a correctness fix.

---

## Implementation Steps (Phase 1 + Phase 2)

### Phase 1: Dynamic Width Cap

1. **Add `availableCharWidth` parameter to `TableRenderer.render()`:**
   ```swift
   func render(_ table: Table, sourceLine: Int = 0, availableCharWidth: Int = 80) -> NSAttributedString
   ```
   Replace `maxTableWidth` constant usage with `availableCharWidth` argument.

2. **Thread the width through `MarkdownRenderer`:**
   - Add `availableCharWidth: Int` parameter to the render function
   - Include it in the LRU cache key (so re-renders happen when the viewport changes significantly)

3. **Compute width in `MarkdownRenderedText.Coordinator`:**
   - In `updateMarginsForWidth()`, after computing `horizontalMargin`, also compute `availableChars`
   - Store it on the coordinator
   - On resize (frame observer), call re-render if `availableChars` changed by >2

4. **Update `maxColumnWidth`:** Scale it proportionally to `availableCharWidth` (e.g. `min(availableCharWidth / 2, 40)` instead of hardcoded 40).

5. **Test:** A table with 10 columns on a wide window should show more content than on a narrow window.

### Phase 2: Multi-Line Cell Wrapping

1. **Implement `wrapLines(_ text: String, toVisualWidth maxWidth: Int) -> [String]`** in `TableRenderer`:
   - Greedy word-wrap: accumulate words (split on space) until line would exceed `maxWidth`
   - Hard-break (by character) for words longer than `maxWidth`
   - Handle CJK/emoji via existing `visualWidth()`

2. **Remove truncation from `padCell()`**: The `if textWidth > contentWidth { finalText = truncate(...) }` block (lines 394–395) is replaced by the multi-line path. `padCell()` now pads a single pre-wrapped line.

3. **Update `renderRow()` to multi-line:**
   ```swift
   // Pre-compute lines for each cell
   let cellLines: [[String]] = cells.enumerated().map { (index, cell) in
       let columnWidth = index < widths.count ? widths[index] - 2 : 3
       return wrapLines(cell, toVisualWidth: columnWidth)
   }
   let maxLines = cellLines.map { $0.count }.max() ?? 1

   // Render maxLines attributed-string lines
   for lineIndex in 0..<maxLines {
       // Render one physical line across all columns
   }
   ```

4. **Update `renderRow()` helper to produce one physical line at `lineIndex`:** For each cell, use `cellLines[cellIndex][lineIndex]` if available, else empty string. Pad to column width.

5. **No changes needed** to `renderTopBorder`, `renderSeparator`, or `renderBottomBorder` — they only depend on `columnWidths`.

6. **Update `ParsedTable`**: Remove the `maxColumnWidth` cap on natural column widths during parsing (line 209). Let columns be as wide as their content. The total-width scaling (lines 217–242) still applies to ensure the table fits the viewport — but now instead of truncating to fit, we wrap to fit.

7. **Consider minimum column width for wrapping:** Set a `minColumnWidthForWrap = 8` — columns narrower than this would produce many tiny lines. If a column gets scaled below this, keep it at minimum and let the table extend (or add a horizontal-scroll affordance as a future enhancement).

8. **Test cases:**
   - Table with one very long cell (single column)
   - Table with many columns (6+), all with long content
   - Table with CJK/emoji content
   - Empty cells
   - Header rows with long content
   - Table at narrow window width

---

## Files to Modify

| File | Change |
|------|--------|
| `Services/TableRenderer.swift` | Add `availableCharWidth` param; add `wrapLines()`; update `renderRow()` for multi-line; remove truncation from `padCell()` |
| `Services/MarkdownRenderer.swift` | Thread `availableCharWidth` parameter through to `TableRenderer` |
| `Views/Editor/MarkdownPreviewView.swift` | Compute `availableCharWidth` from viewport width; pass to renderer; re-render on significant resize |

No new files needed.

---

## Tradeoffs Not Taken

- **HTML/WebView rendering**: Would give full CSS layout power (including `overflow-x: scroll` per table). But markjason is architecturally committed to NSTextView + attributed strings for performance, scroll sync, find-in-document, and PDF export. A full switch to WebView is out of scope.
- **SwiftUI Table view**: Only available on macOS 12+, requires data to be typed structs, and would be completely separate from the existing rendering pipeline.
- **Horizontal scroll on whole preview**: Degrades UX for all content.
- **Custom NSTextAttachment views**: Too complex, breaks find, scroll sync, and PDF export.
