# Markdown Read Mode — Analysis & Proposal (Codex)

Date: January 27, 2026

## 1) Current Implementation Review

**Rendering pipeline**
- `MarkdownPreviewView` uses `NSScrollView` + a non-editable `NSTextView` (`DoubleClickTextView`) for rendered markdown.
- Rendering happens off-main via `MarkdownRenderer.shared.render(markdown)`; UI updates on main. Rendering is cached (LRU).
- Document scroll position is tracked via `.sourceLineNumber` attributes.

**Layout + margins**
- Initial padding: `textView.textContainerInset = NSSize(width: 80, height: 72 + additionalTopInset)`.
- Dynamic margins in `updateMarginsForWidth(_:)`:
  - `targetContentWidth = min(Theme.maxContentWidth, width * 0.7)`
  - `horizontalMargin = max(72, (width - targetContentWidth) / 2)`
  - `verticalMargin = 72 + additionalTopInset`
- `Theme.maxContentWidth = 700`.

**Typography + spacing (ResourcePool)**
- Body font: iA Writer Quattro 17pt (regular), with `kern = 0.2`.
- Headings: H1–H6 sizes 28 / 24 / 20 / 18 / 16 / 16, bold.
- Line height + spacing:
  - Body line height: `lineHeightMultiple = 1.75`
  - Body paragraph spacing: `paragraphSpacing = 20`
  - Lists: lineHeight 1.7, paragraphSpacing 10
  - Blockquotes: lineHeight 1.7, paragraphSpacing 14, spacingBefore 8, headIndent 28
  - Code blocks: lineHeight 1.55, paragraphSpacing 18, spacingBefore 14, headIndent 24
  - Thematic breaks: spacingBefore 32, paragraphSpacing 32
  - Table: lineHeight 1.5
- Headings spacing before/after (H1..H6): (40/18), (36/16), (30/14), (26/14), (22/12), (18/12)

**Read mode visual baseline**
- Content width and margins are driven by view width, using a 70% rule and a max cap (700).
- Spacing rhythm is defined in `ResourcePool` and therefore static across documents.

## 2) Typography Best Practices for Reading

**Baseline guidelines (desktop, 16–18pt body):**
- **Line height:** 1.5–1.7 for light backgrounds, **1.65–1.85** for dark backgrounds (lower contrast benefits from more leading).
- **Line length:** 55–75 characters per line for prose (hard cap around 80). For technical docs with code snippets, 60–70 is ideal.
- **Paragraph spacing:** ~0.6–0.9 × font size (for 17pt, ~10–15pt). Larger spacing if line height is lower; smaller if line height is higher.
- **Headings:** Larger size increases need for breathing space. Typical rule: spacing before ≈ 1.6–2.2 × body line height, spacing after ≈ 0.8–1.2 × body line height.
- **Lists/quotes/code blocks:** Should be slightly tighter than body paragraph spacing but still follow the same vertical rhythm grid.

## 3) What’s Wrong With the Current Spacing

1) **Line-length inconsistency at common window sizes**
   - The `width * 0.7` rule makes columns too narrow on mid-size windows (e.g., 800px width → ~560px column). That can create short lines (~45–55 characters) and increase line breaks, which feels “busy” even if line height is generous.

2) **Line height is high, but paragraph rhythm is uneven**
   - Body line height (1.75) is generous, but **list items (1.7), blockquotes (1.7), and code blocks (1.55)** shift the rhythm. The eye perceives inconsistent spacing between lines when scrolling through mixed content.

3) **Paragraph spacing is large, but doesn’t help line-level clarity**
   - Paragraph spacing (20pt) increases vertical gaps between paragraphs, but it doesn’t improve intra-paragraph clarity. The user’s comment (“needs more space between lines”) suggests *line spacing*, not paragraph spacing.

4) **Heading spacing is visually top-heavy**
   - Heading “before” spacing is large (40/36/30...), which can compress the paragraph after the heading by contrast. The perceived density is at the paragraph level, not the heading level.

5) **Code blocks are tighter than body text**
   - Code blocks are at 1.55 line height with 14pt mono font. This compresses the densest content type and makes the overall page feel cluttered.

## 4) Benchmark Against Great Reading Experiences

**iA Writer**
- Uses a narrow-to-medium column (~66–72 chars), generous line height, and consistent vertical rhythm. The reading view feels “quiet,” with minimal rhythm breaks.

**Apple Books / Kindle**
- Prioritizes *consistent* line height and stable margins; line length is controlled, and leading is noticeably more generous in dark modes.

**Readwise Reader / Instapaper**
- Typically use a 620–740px text column for desktop, line height ~1.6–1.75, and restrained paragraph spacing. These apps emphasize calm reading more than strong typographic contrast.

**Medium / Substack**
- Large body size (≈ 18–20pt), line height ≈ 1.6–1.7, and wide margins. The takeaway: **line length control matters as much as line height**.

## Proposal

### 1) Concrete SwiftUI / AppKit Styling Values

**Body text**
- Font size: **17pt** (keep)
- Line height: **1.85** (from 1.75)
- Paragraph spacing: **22pt** (from 20)
- Letter spacing: **0.2** (keep)

**Lists**
- Line height: **1.85** (match body)
- Paragraph spacing: **12pt** (from 10)

**Blockquotes**
- Line height: **1.85** (from 1.7)
- Paragraph spacing: **16pt** (from 14)
- Spacing before: **10pt** (from 8)
- Head indent: **32pt** (from 28)

**Code blocks**
- Font size: **14pt** (keep)
- Line height: **1.65** (from 1.55)
- Paragraph spacing: **20pt** (from 18)
- Spacing before: **16pt** (from 14)
- Head indent: **28pt** (from 24)
- Tail indent: **-28pt** (from -24)

**Headings** (size unchanged, spacing adjusted to be less top-heavy and more consistent)
- H1: before **44**, after **22**
- H2: before **38**, after **20**
- H3: before **32**, after **18**
- H4: before **26**, after **16**
- H5: before **22**, after **14**
- H6: before **18**, after **12**

**Content width + margins**
- `Theme.maxContentWidth`: **760** (from 700)
- New `Theme.minContentWidth`: **520**
- New `Theme.minHorizontalInset`: **72**
- New `Theme.readTopInset`: **80** (from 72)
- New `Theme.readBottomInset`: **72**

**Margin calculation (in `updateMarginsForWidth`)**
```
let minInset: CGFloat = 72
let maxWidth: CGFloat = 760
let minWidth: CGFloat = 520
let available = width - (minInset * 2)
let contentWidth = max(minWidth, min(maxWidth, available))
let horizontalMargin = max(minInset, (width - contentWidth) / 2)
```

This produces ~65–75 characters per line on common 13–15" Mac widths while keeping lines from getting too short on smaller windows.

### 2) Before/After Mental Model

**Before**
- Feels narrow and “busy” on mid-size windows.
- Vertical rhythm shifts between text, lists, and code blocks.
- Headings push down content but don’t improve intra-paragraph clarity.

**After**
- Reads like a calm, magazine-style column: consistent leading, predictable rhythm, and fewer abrupt density shifts.
- Code blocks are still compact, but no longer feel cramped.
- Column width is controlled with a minimum for readability, so paragraphs don’t “strobe” with short line breaks.

### 3) Implementation Approach

1) **Update `Theme` constants**
   - Add `minContentWidth`, `minHorizontalInset`, `readTopInset`, `readBottomInset`, and update `maxContentWidth` to 760.

2) **Update `ResourcePool` paragraph styles**
   - Adjust `lineHeightMultiple` and paragraph spacing values (body, lists, blockquote, code).
   - Update heading spacing array with the proposed values.

3) **Refine margin logic in `MarkdownPreviewView`**
   - Replace `width * 0.7` rule with min/max content width clamp.
   - Use new top/bottom insets in `textContainerInset`.

4) **Verify visual rhythm on mixed-content docs**
   - Test with headings + paragraphs + lists + code blocks in the same document (use `test-tables.md` or any markdown fixtures).

### 4) Performance Considerations

- All paragraph styles remain pre-allocated in `ResourcePool` (no runtime allocations per render).
- Margin updates happen only when width changes; store `lastWidth` in coordinator to avoid redundant `textContainerInset` updates.
- Rendering stays off-main; changes do not add extra per-frame work.
- Wider columns reduce the number of line breaks, which **slightly reduces layout work** in `NSTextView` for large files.

---

If you want, I can follow up with an implementation PR using the exact numbers above.
