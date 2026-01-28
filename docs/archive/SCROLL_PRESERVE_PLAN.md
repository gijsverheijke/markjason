# Scroll Preservation Implementation Plan

**Goal:** Preserve exact scroll position when switching between Raw and Read modes.

---

## Phase 1: Fix the Foundation

### Problem
Three code paths, inconsistent behavior:
- **CMD+E**: No scroll capture at all → jumps to top
- **ModeToggle click**: Captures, but both views respond → race condition
- **Double-click**: Separate callback path

### Solution: Unified `toggleRenderMode()` on OpenDocument

```swift
// OpenDocument.swift
extension OpenDocument {
    func toggleRenderMode() {
        guard documentType == .markdown else { return }
        
        // 1. Capture from current view (scoped by mode)
        NotificationCenter.default.post(
            name: .captureScrollPosition,
            object: id,
            userInfo: ["captureMode": isRenderMode ? "read" : "raw"]
        )
        
        // 2. Toggle immediately (notifications are synchronous)
        isRenderMode.toggle()
        AppSettings.shared.markdownPreviewMode = isRenderMode
        
        // 3. Focus editor if switching to Raw
        if !isRenderMode {
            NotificationCenter.default.post(
                name: .focusEditor,
                object: id,
                userInfo: ["sourceLine": scrollSourceLine]
            )
        }
    }
}
```

### Files to Change

1. **OpenDocument.swift** — Add `toggleRenderMode()` extension
2. **MarkjasonApp.swift** — CMD+E calls `doc.toggleRenderMode()`
3. **ModeToggle.swift** — Call `document.toggleRenderMode()` instead of inline logic
4. **ContentView.swift** — Double-click handler uses `toggleRenderMode()`
5. **SyntaxTextView.swift** — Scope capture: `guard captureMode == "raw"`
6. **MarkdownPreviewView.swift** — Scope capture: `guard captureMode == "read"`

---

## Phase 2: Add Sub-line Precision

### Problem
Line-level granularity is too coarse. "Line 50" could be a 500px tall code block.

### Solution: Store `ScrollAnchor` with offset

```swift
// OpenDocument.swift (inside OpenDocument class, NOT a new struct)
var scrollAnchor: (sourceLine: Int, offsetWithinLine: CGFloat) = (1, 0)

// Reset on document switch - handled automatically since it's per-document instance
// No persistence needed - scroll position is ephemeral session state
```

### Capture (in both views)

```swift
func captureScrollAnchor() {
    let visibleRect = scrollView.documentVisibleRect
    // Account for textContainerInset in both X and Y
    let inset = textView.textContainerInset
    let topY = visibleRect.origin.y + inset.height
    let topPoint = NSPoint(x: inset.width, y: topY)
    
    let glyphIndex = layoutManager.glyphIndex(for: topPoint, in: textContainer)
    let charIndex = layoutManager.characterIndexForGlyph(at: glyphIndex)
    
    // Get source line and element bounds
    var effectiveRange = NSRange()
    guard let lineNum = textStorage.attribute(.sourceLineNumber, at: charIndex, 
                                               effectiveRange: &effectiveRange) as? Int else { return }
    
    let glyphRange = layoutManager.glyphRange(forCharacterRange: effectiveRange, actualCharacterRange: nil)
    let lineRect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: textContainer)
    
    let offset = (topY - lineRect.origin.y) / max(lineRect.height, 1)
    document.scrollAnchor = (sourceLine: lineNum, offsetWithinLine: min(1, max(0, offset)))
}
```

### Restore (in both views)

```swift
func scrollToAnchor(_ anchor: (sourceLine: Int, offsetWithinLine: CGFloat)) {
    // Only ensure layout for character range we need (NOT entire document)
    // This avoids forcing full document layout
    
    // Find element for source line - early exit on first match
    var targetRange: NSRange?
    let fullRange = NSRange(location: 0, length: textStorage.length)
    textStorage.enumerateAttribute(.sourceLineNumber, in: fullRange, options: []) { value, range, stop in
        if let lineNum = value as? Int, lineNum >= anchor.sourceLine {
            targetRange = range
            stop.pointee = true  // EARLY EXIT - O(1) to O(n) depending on position
        }
    }
    
    guard let range = targetRange else { return }
    
    // Ensure layout only for the target range, not entire document
    let glyphRange = layoutManager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
    layoutManager.ensureLayout(forGlyphRange: glyphRange)
    
    let lineRect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: textContainer)
    
    // Apply sub-line offset, accounting for inset
    let targetY = lineRect.origin.y + (lineRect.height * anchor.offsetWithinLine)
    textView.scroll(NSPoint(x: 0, y: targetY))
}
```

### Restore Trigger

The restore is triggered by existing mechanisms:
- **Read mode**: `MarkdownPreviewView` already restores scroll in `applyRenderedContent()` using `document.scrollSourceLine`
- **Raw mode**: `SyntaxTextView` already handles `.focusEditor` notification with `sourceLine` in userInfo

Update these to use the new `scrollAnchor` tuple instead of just `scrollSourceLine`.

---

## Phase 3: Edge Cases

1. **Document shorter than viewport** — Skip restore, stay at top
2. **Source line not found** — Fall back to percentage-based scroll
3. **Layout not ready** — Use `ensureLayout(forGlyphRange:)` for just the target range
4. **Rapid toggles** — No delay needed (synchronous), but could add debounce if issues arise

---

## Performance Analysis

### RAM Impact: **Negligible**
- `scrollAnchor` is a tuple of (Int, CGFloat) = ~16 bytes per document
- No caching of large data structures
- No retained attributed strings or layout data

### CPU Impact: **Low for typical documents, medium for very large files**

| Operation | Complexity | Impact |
|-----------|------------|--------|
| `glyphIndex(for:in:)` | O(log n) | Fast - binary search |
| `characterIndexForGlyph(at:)` | O(1) | Instant |
| `attribute(.sourceLineNumber, at:)` | O(1) | Instant - direct lookup |
| `enumerateAttribute(in:)` | O(n) worst, O(position) typical | **See below** |
| `ensureLayout(forGlyphRange:)` | O(range) | Only target line, not full doc |
| `boundingRect(forGlyphRange:)` | O(1) | Instant after layout |

### The O(n) Enumeration

`enumerateAttribute` scans from start until it finds the target line. Mitigations:
1. **Early exit** with `stop.pointee = true` — average case is O(position), not O(n)
2. **User is looking at visible content** — typically near their last position
3. **For truly large docs** (10k+ lines): could cache line→range map, but premature optimization

### Worst Case Scenario
- 10,000 line document
- User scrolled to very end
- Toggle mode

**Expected hitch**: ~5-10ms on M1 Mac. Imperceptible.

### When to Optimize
Only if testing reveals hitches on:
- Documents > 20,000 lines
- Older Intel Macs
- Documents with many attributed ranges (complex formatting)

**Optimization if needed**: Build cached `[Int: NSRange]` map of sourceLine → range on document load, invalidate on edit.

---

## Testing Checklist

- [ ] CMD+E preserves position (currently broken)
- [ ] ModeToggle click preserves position
- [ ] Double-click in Read mode jumps to correct Raw position
- [ ] Large code blocks: sub-line precision works
- [ ] Long documents (5k+ lines): no perceptible hitch
- [ ] Rapid CMD+E spam: no glitches
- [ ] Window resize doesn't break scroll anchor

---

## Implementation Order

1. **Phase 1 first** — Unified toggle, scoped capture (fixes CMD+E completely broken)
2. **Test Phase 1** — Verify line-level works for all paths
3. **Phase 2** — Add sub-line precision with offset
4. **Test Phase 2** — Verify pixel-accurate positioning
5. **Phase 3** — Handle edge cases as discovered
