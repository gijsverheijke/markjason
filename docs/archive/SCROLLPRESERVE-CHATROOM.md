# Scroll Preservation Research Chatroom

**Problem:** When switching between RAW (source) and READ (rendered) modes, the scroll position must be preserved relative to the actual content the user is looking at.

**User Stories:**
1. As a user reading in Read mode, I want to switch to Raw mode to make edits WITHOUT having to scroll to find where I was
2. As a user who finished editing, I want to jump back to Read mode and continue reading from the same spot

**Why it's hard:**
- RAW mode: NSTextView with monospace font, syntax highlighting, line-by-line
- READ mode: NSTextView with rendered markdown (different fonts, line heights, collapsed syntax)
- A "line 50" in RAW might render at completely different Y position in READ
- Content height differs dramatically between modes

**Current approach (not working well):**
- We store `.sourceLineNumber` attribute in rendered text
- On mode switch, we capture the visible line number
- On restore, we try to scroll to that line
- Problem: line-level granularity is too coarse; visual position jumps

---

## Research Questions

1. How do Typora, iA Writer, Obsidian, VS Code handle this?
2. What's the right "anchor" - line number? Character offset? Semantic element?
3. Any SwiftUI/AppKit patterns for synchronized scroll views?
4. Should we use percentage-based position as fallback?

---

## Codex Research Findings

### Quick audit of current Markjason behavior (from code)
- `ModeToggle` posts `.captureScrollPosition` before toggling, then flips `isRenderMode`. When switching to Raw, it posts `.focusEditor` with `sourceLine`. (See `ModeToggle.swift`.)
- `MarkdownPreviewView` handles `.captureScrollPosition` by finding the top visible glyph, converting to a character index, and reading `.sourceLineNumber` from the rendered attributed string. It stores that in `document.scrollSourceLine`. (See `MarkdownPreviewView.swift`.)
- On render, the preview uses `scrollSourceLine` (or `initialSourceLine`) and scrolls to the first rendered range whose `.sourceLineNumber >= targetLine`. This is line-level only; it does not preserve intra-line offsets or exact pixel position.

### What other editors do (scroll sync patterns)
**VS Code**
- Built-in bidirectional scroll sync between editor and preview: selecting a line scrolls the preview to the corresponding element; scrolling preview scrolls editor. Both directions can be disabled via settings. Double-clicking in preview jumps to the nearest source line. citeturn0search0turn0search4

**Obsidian**
- Obsidian’s *Live Preview* shows formatted text inline inside the editor; this reduces the need for separate preview scroll sync because editing and reading are effectively the same surface. citeturn0search1
- Users report scroll position issues when toggling Live Preview / Source mode in some cases (e.g., large embedded images, plugins). citeturn0search6
- Scroll sync between side‑by‑side panes is commonly handled via community plugins rather than core behavior. citeturn0search9

**Typora**
- Typora uses *Live Preview* as a single-pane editor; formatting is inline, so there is no separate preview to keep in sync most of the time. citeturn1search2
- Typora’s *Source Code Mode* is powered by CodeMirror, and *Typewriter Mode* keeps the caret centered, which preserves user context even as content height changes. citeturn1search3turn1search1

### Practical NSTextView / TextKit solutions (AppKit‑friendly)
**1) Anchor by character + fractional offset (not just line)**
Use `NSLayoutManager` to convert the top visible point into a glyph + character index, then store:
- `anchorCharIndex`
- `lineRect` (or line fragment rect)
- `fractionalOffset = (visibleRect.minY - lineRect.minY)`

This is more precise than line numbers while still stable if text shifts slightly.

```swift
// Capture: top visible anchor
let visibleRect = scrollView.documentVisibleRect
let inset = textView.textContainerInset
let pointInContainer = NSPoint(x: inset.width,
                               y: visibleRect.minY + inset.height)

let glyphIndex = layoutManager.glyphIndex(for: pointInContainer,
                                         in: textContainer)
let charIndex = layoutManager.characterIndexForGlyph(at: glyphIndex)
// Store charIndex + fractional offset within its line fragment
```

TextKit exposes glyph positioning + bounding rects via `NSLayoutManager`, which is the canonical way to map between characters and screen coordinates. citeturn2search0turn3search4

**2) Restore using bounding rect + stored offset**
Recompute the bounding rect for the stored character and apply the saved offset.

```swift
// Restore: scroll to anchor + offset
let glyphRange = layoutManager.glyphRange(
    forCharacterRange: NSRange(location: charIndex, length: 1),
    actualCharacterRange: nil
)
let rect = layoutManager.boundingRect(forGlyphRange: glyphRange,
                                      in: textContainer)
let targetY = rect.minY + storedOffset
textView.scroll(NSPoint(x: 0, y: targetY))
```

`boundingRect(forGlyphRange:in:)` is designed to translate glyph ranges into container coordinates. citeturn3search4

**3) Fall back to percentage‑based scroll when mapping fails**
If no anchor is found (e.g., after large edits), store:
```
let maxScroll = max(documentHeight - visibleRect.height, 1)
let percent = visibleRect.minY / maxScroll
```
On restore, compute `targetY = percent * maxScroll`. This is coarse but stable when rendering diverges.

**4) Use standard AppKit scrolling APIs**
You can also `scrollRangeToVisible(_:)` when you have a character range, and adjust for `textContainerInset` when translating between view and container coordinates. citeturn3search0turn3search3

**5) Force layout before mapping**
If you render and immediately map glyphs, ensure layout is ready:
```
layoutManager.ensureLayout(for: textContainer)
```
This avoids stale geometry when a render just finished. `NSLayoutManager` lazily computes glyph layout, so forcing layout before mapping improves correctness. citeturn2search0

### Sources (for reference)
- VS Code Markdown preview scroll sync docs
- Obsidian Help: views and editing modes
- Obsidian forum thread on scroll preservation issues
- Obsidian community plugin: Markdown Sync Scroll
- Typora Support: Live Preview and Typewriter Mode docs
- Typora Support: Source Code Mode (CodeMirror)
- Apple Text System / TextKit docs on `NSLayoutManager`
- `NSLayoutManager` `boundingRect(forGlyphRange:in:)`
- `NSTextView` `scrollRangeToVisible` and `textContainerInset`

---

## Claude Research Findings

### 1. How Major Editors Handle Scroll Sync

#### **Joplin** (Most Documented Approach)
Joplin's two-pane Markdown editor has the most comprehensive documentation. Key insights:

**Architecture:**
- Uses a **line-percent intermediate representation** - not direct scroll position mapping
- Editor (CodeMirror) ↔ Line% ↔ Viewer (HTML DOM)
- Translation functions: `E2L()`, `L2E()`, `L2V()`, `V2L()`

**Why line-percent works better than direct mapping:**
1. GUI-independent - survives window resizes, pane hiding/showing
2. Works even when one view is hidden (critical for mode switching!)
3. Separates concerns between editor and viewer processes

**Implementation details:**
- Embeds `source-line` attributes in HTML tags via MarkdownIt
- Builds a **scrollmap** cache for efficient lookups (binary search)
- Uses **linear interpolation** between known line positions for sub-line precision
- Invalidates cache on: note switch, text edit, window resize

**Reference:** https://joplinapp.org/help/dev/spec/sync_scroll/

#### **VS Code**
From GitHub issues #5047, #6992, #19459:
- Bidirectional sync: editor→preview AND preview→editor
- Uses line number mapping with `data-line` attributes in rendered HTML
- Scroll events trigger position translation between views
- Has settings for `synchronizePreviewScrolling` and `experimentalSyncronization`

#### **Obsidian**
- Has "Markdown Sync Scroll" plugin for linked pane synchronization
- Live Preview mode avoids the problem entirely (WYSIWYG-ish editing)
- When using split panes, uses linked scrolling via pane sync

#### **Typora**
- Uses "Live Preview" approach - edit and preview are the SAME view
- No scroll sync needed because there's only one scrollable surface
- Not applicable to our two-view architecture

### 2. Technical Approaches Analyzed

#### **A. Line Number Mapping (Current Approach)**
```
Pros: Simple, already implemented
Cons: Too coarse - jumping to "line 50" ignores WHERE on line 50 user was looking
```

**Improvement:** Store **line + Y-offset within line** for sub-line precision.

#### **B. Character Offset Mapping**
```swift
// Capture: get character index at top of visible rect
let glyphIndex = layoutManager.glyphIndex(for: topPoint, in: textContainer)
let charIndex = layoutManager.characterIndexForGlyph(at: glyphIndex)

// Restore: scroll to character position
let glyphRange = layoutManager.glyphRange(forCharacterRange: NSRange(location: charIndex, length: 1), actualCharacterRange: nil)
let lineRect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: textContainer)
```

```
Pros: Finer granularity than line numbers
Cons: Character positions don't map 1:1 between raw and rendered (syntax removed)
```

#### **C. Percentage-Based Position**
```swift
let scrollPercent = visibleRect.origin.y / (documentHeight - visibleRect.height)
let targetY = scrollPercent * (newDocumentHeight - newVisibleHeight)
```

```
Pros: Simple, always works
Cons: Inaccurate for documents with varying content density (images, code blocks)
```

#### **D. Anchor Element Approach (Best for Semantic Matching)**
Find the **first visible semantic element** (heading, paragraph, list item) and scroll to it in the other view.

```swift
// Capture: find first visible element with source line
func captureVisibleAnchor() -> (sourceLine: Int, offsetRatio: CGFloat) {
    let visibleRect = scrollView.documentVisibleRect
    let topY = visibleRect.origin.y + textView.textContainerInset.height
    
    // Find element at topY and calculate offset within it
    let glyphIndex = layoutManager.glyphIndex(for: NSPoint(x: 0, y: topY), in: textContainer)
    let charIndex = layoutManager.characterIndexForGlyph(at: glyphIndex)
    
    // Get source line and calculate how far INTO the element we are
    if let lineNum = textStorage.attribute(.sourceLineNumber, at: charIndex, effectiveRange: nil) as? Int {
        let elementRect = /* bounding rect for this element */
        let offsetRatio = (topY - elementRect.origin.y) / elementRect.height
        return (lineNum, offsetRatio)
    }
}

// Restore: scroll to element + offset
func scrollToAnchor(sourceLine: Int, offsetRatio: CGFloat) {
    // Find element for sourceLine
    // Calculate target Y = element.origin.y + (element.height * offsetRatio)
    // Scroll to targetY
}
```

```
Pros: Semantically meaningful, handles different renderings well
Cons: Requires element boundary detection, more complex
```

#### **E. Visible Rect Intersection (Sophisticated)**
Track ALL visible elements and their visibility percentages, then restore the "most visible" one.

```swift
struct VisibleElement {
    let sourceLine: Int
    let visibilityRatio: CGFloat  // 0.0-1.0 how much is visible
    let topOffset: CGFloat        // pixels from top of viewport
}
```

### 3. NSTextView-Specific Patterns

From Stack Overflow and Apple docs, useful NSLayoutManager methods:

```swift
// Get character range for visible rect
let glyphRange = layoutManager.glyphRange(forBoundingRect: visibleRect, in: textContainer)
let charRange = layoutManager.characterRange(forGlyphRange: glyphRange, actualGlyphRange: nil)

// Get rect for character position
let glyphRange = layoutManager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
let rect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: textContainer)

// Line fragment rect for precise positioning
let lineRect = layoutManager.lineFragmentRect(forGlyphAt: glyphIndex, effectiveRange: nil)
```

### 4. Recommended Implementation for markjason

**Hybrid Approach: Line + Sub-line Offset**

Given markjason's architecture (both views are NSTextView with `.sourceLineNumber` attributes), I recommend:

#### Phase 1: Quick Win - Add Sub-line Precision

```swift
// In Document model
struct ScrollAnchor {
    var sourceLine: Int = 1
    var offsetWithinLine: CGFloat = 0  // 0.0 = top of line, 1.0 = bottom
}
var scrollAnchor = ScrollAnchor()

// Capture (in both SyntaxTextView and MarkdownPreviewView)
func captureScrollAnchor() -> ScrollAnchor {
    let visibleRect = scrollView.documentVisibleRect
    let topY = visibleRect.origin.y + textView.textContainerInset.height
    
    let glyphIndex = layoutManager.glyphIndex(for: NSPoint(x: 0, y: topY), in: textContainer)
    let charIndex = layoutManager.characterIndexForGlyph(at: glyphIndex)
    
    // Get source line
    var effectiveRange = NSRange()
    guard let lineNum = textStorage.attribute(.sourceLineNumber, at: charIndex, effectiveRange: &effectiveRange) as? Int else {
        return ScrollAnchor(sourceLine: 1, offsetWithinLine: 0)
    }
    
    // Get line bounds and calculate offset
    let lineGlyphRange = layoutManager.glyphRange(forCharacterRange: effectiveRange, actualCharacterRange: nil)
    let lineRect = layoutManager.boundingRect(forGlyphRange: lineGlyphRange, in: textContainer)
    
    let offsetWithinLine = (topY - lineRect.origin.y) / max(lineRect.height, 1)
    return ScrollAnchor(sourceLine: lineNum, offsetWithinLine: min(1, max(0, offsetWithinLine)))
}

// Restore
func scrollToAnchor(_ anchor: ScrollAnchor) {
    // Find character range for source line
    var targetCharIndex: Int? = nil
    var targetRange = NSRange()
    
    textStorage.enumerateAttribute(.sourceLineNumber, in: NSRange(location: 0, length: textStorage.length)) { value, range, stop in
        if let lineNum = value as? Int, lineNum >= anchor.sourceLine {
            targetCharIndex = range.location
            targetRange = range
            stop.pointee = true
        }
    }
    
    guard let charIndex = targetCharIndex else { return }
    
    // Get line rect
    let glyphRange = layoutManager.glyphRange(forCharacterRange: targetRange, actualCharacterRange: nil)
    let lineRect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: textContainer)
    
    // Calculate target Y with sub-line offset
    let targetY = lineRect.origin.y + (lineRect.height * anchor.offsetWithinLine)
    textView.scroll(NSPoint(x: 0, y: targetY))
}
```

#### Phase 2: Caching scrollmap (Performance)

If performance becomes an issue with large documents, build a cached scrollmap like Joplin:

```swift
class ScrollMap {
    // Maps source line → (startY, endY) in rendered view
    private var linePositions: [(line: Int, startY: CGFloat, endY: CGFloat)] = []
    private var isDirty = true
    
    func rebuild(from textView: NSTextView) {
        // Build sorted array of (sourceLine, yPosition) pairs
        // Use binary search for O(log n) lookups
    }
    
    func positionForLine(_ line: Int, offset: CGFloat) -> CGFloat {
        // Binary search + interpolation
    }
    
    func lineForPosition(_ y: CGFloat) -> (line: Int, offset: CGFloat) {
        // Reverse lookup
    }
}
```

#### Phase 3: Edge Cases

1. **Document shorter than viewport:** Fall back to percentage-based
2. **No matching source line found:** Interpolate between nearest known lines
3. **Images/async content:** Consider deferring scroll restore until layout settles

### 5. Key Insights

1. **Line-level is too coarse** - The current implementation stores only `scrollSourceLine`. Adding `offsetWithinLine` (0.0-1.0) gives sub-line precision with minimal code change.

2. **Don't map scroll directly** - Use intermediate representation (line + offset) that survives re-renders.

3. **Attribute scanning is already there** - Both views use `.sourceLineNumber` enumeration; just need to capture more precise position.

4. **Layout timing matters** - Defer scroll restoration until after layout completes (current 50ms delay is good, but could use `layoutManager.ensureLayout(for:)` for reliability).

5. **Binary search for large docs** - If enumeration becomes slow, build a cached scrollmap with invalidation on edit/resize.

### References

- Joplin Sync Scroll Spec: https://joplinapp.org/help/dev/spec/sync_scroll/
- VS Code markdown scroll issues: https://github.com/microsoft/vscode/issues/5047
- NSLayoutManager docs: https://developer.apple.com/documentation/uikit/nslayoutmanager
- Stack Overflow NSTextView scroll: https://stackoverflow.com/questions/15956497/saving-and-restoring-nstextviews-position

---

## Synthesis & Proposed Approach

### Both Agents Agree On:

1. **Line-level granularity is too coarse** — storing just `scrollSourceLine` causes visible jumps
2. **Need sub-line offset** — store `(sourceLine, offsetWithinLine)` where offset is 0.0–1.0
3. **NSLayoutManager is the right tool** — glyph/character mapping, bounding rects, line fragments
4. **Call `ensureLayout(for:)` before mapping** — layout is lazy, can be stale after render
5. **Percentage-based fallback** — when source line mapping fails (large edits, missing lines)

### Key Difference in Framing:

- **Claude** emphasizes Joplin's line-percent intermediate representation
- **Codex** emphasizes character index + fractional pixel offset

Both are essentially the same: **line + sub-line precision**.

---

---

## Critical Bug Found (Clawd Analysis)

**The research was premature.** Before adding sub-line precision, we have a fundamental architecture problem.

### Three Code Paths, Three Behaviors

| Trigger | Scroll Capture? | Scroll Restore? |
|---------|-----------------|-----------------|
| **ModeToggle (mouse click)** | ✅ Posts `.captureScrollPosition` | ✅ Uses `document.scrollSourceLine` |
| **CMD+E (keyboard)** | ❌ **NO CAPTURE!** | ❌ Falls to default (line 1 = top) |
| **Double-click in Read mode** | ⚠️ Gets line via callback | ⚠️ Uses `focusEditor` userInfo |

### Evidence

**MarkjasonApp.swift (CMD+E handler) - NO scroll capture:**
```swift
Button("Toggle Preview") {
    if let doc = documentManager.selectedDocument {
        if doc.documentType == .markdown {
            doc.isRenderMode.toggle()  // Just toggles directly!
            AppSettings.shared.markdownPreviewMode = doc.isRenderMode
        }
        if !doc.isRenderMode {
            NotificationCenter.default.post(name: .focusEditor, object: doc.id)
        }
    }
}
.keyboardShortcut("e", modifiers: .command)
```

**ModeToggle.swift - DOES capture:**
```swift
private func captureScrollAndSwitchMode(toRenderMode: Bool) {
    if let docId = documentId {
        NotificationCenter.default.post(name: .captureScrollPosition, object: docId)  // ✅
    }
    withAnimation(Theme.quickAnimation) {
        isRenderMode = toRenderMode
        // ...
    }
}
```

**DoubleClickTextView - Uses callback, separate path:**
```swift
override func mouseDown(with event: NSEvent) {
    if event.clickCount == 2 {
        // Calculates sourceLine locally
        onDoubleClick?(sourceLine)  // Callback, not notification
    }
}
```

### The Real Problem

The architecture is **fragmented**. Three entry points, three different mechanisms:
1. ModeToggle uses notification system
2. CMD+E bypasses it entirely  
3. Double-click uses a callback

No wonder scroll preservation is "very inaccurate" - it literally doesn't run for keyboard shortcuts!

### Proposed Solution: Unified Mode Switch

Create ONE canonical function that all paths use:

```swift
// In DocumentManager.swift
func toggleRenderMode(for document: OpenDocument) {
    guard document.documentType == .markdown else { return }
    
    // 1. Capture scroll position from CURRENT view
    NotificationCenter.default.post(name: .captureScrollPosition, object: document.id)
    
    // 2. Small delay to let capture complete (notification is async)
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.016) {  // One frame
        // 3. Toggle mode
        document.isRenderMode.toggle()
        AppSettings.shared.markdownPreviewMode = document.isRenderMode
        
        // 4. Focus editor if switching to Raw
        if !document.isRenderMode {
            NotificationCenter.default.post(name: .focusEditor, object: document.id,
                userInfo: ["sourceLine": document.scrollSourceLine])
        }
    }
}
```

Then update all entry points:
- **MarkjasonApp.swift CMD+E:** Call `documentManager.toggleRenderMode(for: doc)`
- **ModeToggle.swift:** Call `DocumentManager.shared.toggleRenderMode(for: document)`
- **Double-click:** Set `document.scrollSourceLine` first, then call `toggleRenderMode`

### Questions for Review

1. Is the async delay (0.016s) the right approach, or should we use a completion handler?
2. Should `toggleRenderMode` be on DocumentManager or somewhere else?
3. Any concerns with the notification → delay → toggle sequence?

## Codex Review of Architecture Fix

**Short take:** Unifying mode switches is the right fix, but the 0.016s delay is a brittle hack. Capture should be synchronous (or explicitly awaited), and capture notifications must be scoped to the active view to avoid races.

### Answers to the questions

- **Async delay (0.016s):** No. `NotificationCenter.default.post` is synchronous on the main thread, and both observers are already on `.main`, so capture completes before `post` returns. A fixed delay adds latency, is frame-rate dependent (8.3ms at 120Hz), and opens race windows if the user toggles twice quickly.
- **Where `toggleRenderMode` lives:** DocumentManager is acceptable if it is already acting as a UI coordinator (it posts other UI notifications today). Cleaner separation would be a small `RenderModeCoordinator` (or `DocumentManager+RenderMode.swift` extension) owned by `ContentView` so the model layer is not the place where UI notifications live.
- **Notification → delay → toggle concerns:** Yes. Two big ones:
  1) With ZStack view caching, **both** `SyntaxTextView` and `MarkdownPreviewView` receive `.captureScrollPosition` and both write `document.scrollSourceLine` — the last one wins, and order is undefined.  
  2) The delay allows stale toggles (user taps Cmd+E twice, closes doc, or switches tabs) to apply after state changed.

### Concrete improvements

**1) Make capture deterministic and scoped to the active view.**  
Pass the current mode in the notification and make each observer opt in only when it is the active view.

```swift
// Call site (pre-toggle, current mode is the source-of-truth)
NotificationCenter.default.post(
    name: .captureScrollPosition,
    object: document.id,
    userInfo: ["captureMode": document.isRenderMode ? "read" : "raw"]
)

// In MarkdownPreviewView observer
guard (notification.userInfo?["captureMode"] as? String) == "read" else { return }

// In SyntaxTextView observer
guard (notification.userInfo?["captureMode"] as? String) == "raw" else { return }
```

**2) Make the toggle synchronous and avoid the delay.**  
If capture needs layout, call `layoutManager.ensureLayout(for:)` inside capture (already planned in Phase 1). If you truly need to wait for a view to appear, use a structured completion/async instead of a magic sleep.

```swift
@MainActor
func toggleRenderMode(for document: OpenDocument, sourceLineOverride: Int? = nil) {
    guard document.documentType == .markdown else { return }

    if let override = sourceLineOverride {
        document.scrollSourceLine = override
    } else {
        NotificationCenter.default.post(
            name: .captureScrollPosition,
            object: document.id,
            userInfo: ["captureMode": document.isRenderMode ? "read" : "raw"]
        )
    }

    document.isRenderMode.toggle()
    AppSettings.shared.markdownPreviewMode = document.isRenderMode

    if !document.isRenderMode {
        NotificationCenter.default.post(
            name: .focusEditor,
            object: document.id,
            userInfo: ["sourceLine": document.scrollSourceLine]
        )
    }
}
```

**3) Guard against stale toggles.**  
If you keep any async step, add a token check to prevent out-of-order toggles:

```swift
document.modeToggleToken = UUID()
let token = document.modeToggleToken
DispatchQueue.main.async { [weak document] in
    guard document?.modeToggleToken == token else { return }
    // apply toggle...
}
```

**Net:** Fixing the three entry points is necessary, but the bigger risk is capture ambiguity (two observers writing). Solve that first, then tighten the toggle flow without arbitrary delays.

---

## Implementation Plan

### Data Model Change

```swift
// In OpenDocument.swift
struct ScrollAnchor {
    var sourceLine: Int = 1
    var offsetWithinLine: CGFloat = 0  // 0.0 = top of line, 1.0 = bottom
}
var scrollAnchor = ScrollAnchor()
```

### Capture Logic (both views)

```swift
func captureScrollAnchor() -> ScrollAnchor {
    guard let layoutManager = textView.layoutManager,
          let textContainer = textView.textContainer,
          let textStorage = textView.textStorage,
          let scrollView = textView.enclosingScrollView else {
        return ScrollAnchor()
    }
    
    // Ensure layout is current
    layoutManager.ensureLayout(for: textContainer)
    
    let visibleRect = scrollView.documentVisibleRect
    let topY = visibleRect.origin.y + textView.textContainerInset.height
    let topPoint = NSPoint(x: textView.textContainerInset.width, y: topY)
    
    // Find glyph/character at top
    let glyphIndex = layoutManager.glyphIndex(for: topPoint, in: textContainer)
    let charIndex = layoutManager.characterIndexForGlyph(at: glyphIndex)
    
    guard charIndex < textStorage.length else { return ScrollAnchor() }
    
    // Get source line and effective range
    var effectiveRange = NSRange()
    guard let lineNum = textStorage.attribute(.sourceLineNumber, at: charIndex, effectiveRange: &effectiveRange) as? Int else {
        return ScrollAnchor()
    }
    
    // Calculate sub-line offset
    let glyphRange = layoutManager.glyphRange(forCharacterRange: effectiveRange, actualCharacterRange: nil)
    let lineRect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: textContainer)
    
    let offset = lineRect.height > 0 ? (topY - lineRect.origin.y) / lineRect.height : 0
    return ScrollAnchor(sourceLine: lineNum, offsetWithinLine: min(1, max(0, offset)))
}
```

### Restore Logic (both views)

```swift
func scrollToAnchor(_ anchor: ScrollAnchor) {
    guard let layoutManager = textView.layoutManager,
          let textContainer = textView.textContainer,
          let textStorage = textView.textStorage else { return }
    
    // Ensure layout is current
    layoutManager.ensureLayout(for: textContainer)
    
    // Find character range for source line
    var targetRange: NSRange?
    textStorage.enumerateAttribute(.sourceLineNumber, in: NSRange(location: 0, length: textStorage.length)) { value, range, stop in
        if let lineNum = value as? Int, lineNum >= anchor.sourceLine {
            targetRange = range
            stop.pointee = true
        }
    }
    
    guard let range = targetRange else {
        // Fallback: percentage-based
        scrollToPercentage(anchor)
        return
    }
    
    // Get line rect
    let glyphRange = layoutManager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
    let lineRect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: textContainer)
    
    // Apply sub-line offset
    let targetY = lineRect.origin.y + (lineRect.height * anchor.offsetWithinLine)
    textView.scroll(NSPoint(x: 0, y: targetY))
}

func scrollToPercentage(_ anchor: ScrollAnchor) {
    // Fallback when source line not found
    guard let scrollView = textView.enclosingScrollView else { return }
    let docHeight = scrollView.documentView?.frame.height ?? 0
    let visibleHeight = scrollView.documentVisibleRect.height
    let maxScroll = max(docHeight - visibleHeight, 1)
    // Use source line as rough percentage
    let lineCount = textView.textStorage?.string.components(separatedBy: .newlines).count ?? 1
    let percent = CGFloat(anchor.sourceLine) / CGFloat(max(lineCount, 1))
    let targetY = percent * maxScroll
    textView.scroll(NSPoint(x: 0, y: targetY))
}
```

### Files to Modify

1. **OpenDocument.swift** — Add `ScrollAnchor` struct, replace `scrollSourceLine: Int` with `scrollAnchor: ScrollAnchor`
2. **MarkdownPreviewView.swift** — Update capture/restore to use `ScrollAnchor`
3. **SyntaxTextView.swift** — Add capture/restore logic (currently only stores line number)
4. **ModeToggle.swift** — Already posts `.captureScrollPosition`, no changes needed

### Edge Cases

- **Document shorter than viewport:** Skip scroll restore
- **Source line not found:** Use percentage fallback
- **Async rendering:** Wait for layout to complete (current 50ms delay + ensureLayout)
- **Window resize:** Re-capture anchor after resize

---

## Claude Review of Architecture Fix

### Executive Summary

The bug diagnosis is **spot-on**. The three fragmented code paths are the root cause, and unifying them is the right approach. However, the proposed solution has issues with its timing model. I recommend a **synchronous capture + callback-based toggle** pattern instead.

### Answering the Questions

#### 1. Is the async delay (0.016s) the right approach, or should we use a completion handler?

**No. The delay is fragile.** Here's why:

- **Notifications are synchronous** when posted on the main thread (which this is). The handler executes immediately, blocking until complete. The 0.016s delay doesn't "let the capture complete"—it's already complete by the time `post()` returns.
- The delay is actually waiting for **nothing**. It introduces unnecessary latency and creates a window for race conditions.
- If rapid CMD+E presses occur, you could have overlapping toggle sequences.

**Better approach: Synchronous capture, then toggle immediately.**

```swift
// The capture notification handler runs synchronously.
// By the time post() returns, document.scrollAnchor is already set.
NotificationCenter.default.post(name: .captureScrollPosition, object: document.id)
// Now scrollAnchor is populated - proceed immediately
document.isRenderMode.toggle()
```

If you want explicit control flow without relying on notification timing, use a **direct method call with completion**:

```swift
func toggleRenderMode(for document: OpenDocument) {
    guard document.documentType == .markdown else { return }
    
    // Direct call, not notification - explicit control flow
    captureScrollPosition(for: document) {
        document.isRenderMode.toggle()
        AppSettings.shared.markdownPreviewMode = document.isRenderMode
        
        if !document.isRenderMode {
            NotificationCenter.default.post(name: .focusEditor, object: document.id,
                userInfo: ["scrollAnchor": document.scrollAnchor])
        }
    }
}

private func captureScrollPosition(for document: OpenDocument, completion: @escaping () -> Void) {
    // Post notification and let handler populate document.scrollAnchor
    NotificationCenter.default.post(name: .captureScrollPosition, object: document.id)
    // Notification handlers run synchronously - scrollAnchor is now set
    completion()
}
```

Or even simpler—since notifications are synchronous, just remove the delay entirely:

```swift
func toggleRenderMode(for document: OpenDocument) {
    guard document.documentType == .markdown else { return }
    
    // 1. Capture (synchronous - handler runs immediately)
    NotificationCenter.default.post(name: .captureScrollPosition, object: document.id)
    
    // 2. Toggle immediately (scrollAnchor is already captured)
    document.isRenderMode.toggle()
    AppSettings.shared.markdownPreviewMode = document.isRenderMode
    
    // 3. Focus if needed
    if !document.isRenderMode {
        NotificationCenter.default.post(name: .focusEditor, object: document.id,
            userInfo: ["scrollAnchor": document.scrollAnchor])
    }
}
```

#### 2. Should `toggleRenderMode` be on DocumentManager or somewhere else?

**I recommend putting it on `OpenDocument` itself**, not DocumentManager. Here's my reasoning:

| Location | Pros | Cons |
|----------|------|------|
| **DocumentManager** | Central coordination point | Tight coupling, manager knows too much about document internals |
| **OpenDocument** | Self-contained, document controls its own state | Need to pass/inject dependencies for notifications |
| **Separate ViewModel** | Clean separation | Over-engineering for this use case |

**Recommendation: OpenDocument with a static notification poster**

```swift
// In OpenDocument.swift
extension OpenDocument {
    func toggleRenderMode() {
        guard documentType == .markdown else { return }
        
        // Request scroll capture from whoever is displaying us
        NotificationCenter.default.post(name: .captureScrollPosition, object: id)
        
        // Toggle
        isRenderMode.toggle()
        AppSettings.shared.markdownPreviewMode = isRenderMode
        
        // Request focus if switching to raw
        if !isRenderMode {
            NotificationCenter.default.post(name: .focusEditor, object: id,
                userInfo: ["scrollAnchor": scrollAnchor])
        }
    }
}
```

This keeps the document in control of its own mode switching while using notifications for view coordination (which is the appropriate decoupling for SwiftUI/AppKit views).

**Call sites become clean:**

```swift
// MarkjasonApp.swift (CMD+E)
Button("Toggle Preview") {
    documentManager.selectedDocument?.toggleRenderMode()
}
.keyboardShortcut("e", modifiers: .command)

// ModeToggle.swift
Button(action: { document.toggleRenderMode() }) { ... }
```

#### 3. Any concerns with the notification → delay → toggle sequence?

**Yes, several:**

1. **Race condition window**: If user presses CMD+E twice quickly, two toggle sequences start. With a delay, they can interleave badly.

2. **Unnecessary UX latency**: 16ms delay is perceivable. Users expect instant response to keyboard shortcuts.

3. **Timer fragility**: `asyncAfter` is not guaranteed to fire at exactly the requested time, especially under system load.

4. **Order inversion risk**: Nothing prevents the toggles from executing out of order if spammed.

**Mitigations if you must use async:**

```swift
// Debounce approach - cancel previous toggle if new one comes
private var pendingToggle: DispatchWorkItem?

func toggleRenderMode(for document: OpenDocument) {
    pendingToggle?.cancel()
    
    let work = DispatchWorkItem { [weak document] in
        guard let document = document else { return }
        // ... do the toggle
    }
    pendingToggle = work
    
    NotificationCenter.default.post(name: .captureScrollPosition, object: document.id)
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.016, execute: work)
}
```

But this is over-engineering. **Just remove the delay** since notifications are synchronous.

### Additional Concerns Not Mentioned

#### 4. The `ensureLayout(for:)` timing

The capture code calls `layoutManager.ensureLayout(for: textContainer)` which can be **expensive for large documents**. If this runs synchronously in the notification handler, CMD+E could feel sluggish on large files.

**Consider:**
```swift
// Only ensure layout for visible portion, not entire document
let visibleGlyphRange = layoutManager.glyphRange(forBoundingRect: visibleRect, in: textContainer)
layoutManager.ensureLayout(forGlyphRange: visibleGlyphRange)
```

#### 5. The restore timing needs attention too

The **restore** is trickier than capture. When switching TO Read mode, the rendered view needs to:
1. Receive the new markdown content
2. Parse and render it
3. Complete layout
4. THEN scroll to the anchor

This is where a delay might actually be needed—but it should be on the **restore** side, not the capture side. Consider:

```swift
// In MarkdownPreviewView.swift
.onReceive(document.$isRenderMode) { isRenderMode in
    if isRenderMode {
        // Delay restore until layout settles
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            scrollToAnchor(document.scrollAnchor)
        }
    }
}
```

Or better, hook into layout completion:

```swift
// Use NSLayoutManager delegate
func layoutManager(_ layoutManager: NSLayoutManager, 
                   didCompleteLayoutFor textContainer: NSTextContainer?, 
                   atEnd layoutFinishedFlag: Bool) {
    if layoutFinishedFlag && pendingScrollRestore {
        scrollToAnchor(document.scrollAnchor)
        pendingScrollRestore = false
    }
}
```

### Recommended Final Implementation

```swift
// OpenDocument.swift
extension OpenDocument {
    struct ScrollAnchor: Equatable {
        var sourceLine: Int = 1
        var offsetWithinLine: CGFloat = 0
    }
    
    @Published var scrollAnchor = ScrollAnchor()
    
    func toggleRenderMode() {
        guard documentType == .markdown else { return }
        
        // Capture is synchronous via notification
        NotificationCenter.default.post(name: .captureScrollPosition, object: id)
        
        // Toggle immediately
        isRenderMode.toggle()
        AppSettings.shared.markdownPreviewMode = isRenderMode
        
        // Focus editor if switching to raw (restore happens in receiver)
        if !isRenderMode {
            NotificationCenter.default.post(name: .focusEditor, object: id)
        }
        // If switching to read mode, MarkdownPreviewView observes isRenderMode
        // and handles scroll restore after layout completes
    }
}
```

### Summary

| Question | Answer |
|----------|--------|
| Async delay (0.016s)? | **No.** Notifications are synchronous. Remove the delay. |
| Where to put `toggleRenderMode`? | **On `OpenDocument`** for self-contained state management. |
| Concerns with sequence? | **Yes.** Race conditions, latency, fragility. Solution: remove async, handle restore timing separately on the view side. |

The architecture insight is correct—unification is needed. Just make it synchronous for capture, and handle the async complexity only on the restore side where layout timing actually matters.

---

## Priority

**Phase 1 (Quick Win):**
- Add `offsetWithinLine` to `ScrollAnchor`
- Update capture/restore in `MarkdownPreviewView`
- Test with typical markdown documents

**Phase 2 (Complete):**
- Add same logic to `SyntaxTextView` for Raw mode
- Test bidirectional switching (Read→Raw→Read)

**Phase 3 (Polish):**
- Percentage fallback
- Edge case handling
- Performance testing with large documents
