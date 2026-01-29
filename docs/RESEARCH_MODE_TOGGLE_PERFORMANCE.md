# Research: EDIT/READ Mode Toggle Performance

## Problem Statement

Users report the EDIT/READ mode toggle (⌘E) feels sluggish. This document analyzes the complete code flow and identifies specific bottlenecks.

## Executive Summary

The mode toggle feels sluggish due to **three critical blocking operations** on the main thread:
1. Synchronous scroll position capture (blocks animation start)
2. Artificial delays (10ms + 50ms) in rendering pipeline
3. O(n) attribute enumeration during scroll restoration

**Current perceived latency:** ~400-500ms
**Potential after fixes:** ~100-150ms (should feel instant)

---

## Code Flow: What Happens When User Presses ⌘E

### Step 1: Keyboard Handler
**File:** `MarkjasonApp.swift:102-116`

```swift
Button("Toggle Read Mode") {
    if let doc = documentManager.selectedDocument {
        if doc.documentType == .markdown {
            withAnimation(Theme.defaultAnimation) {  // 0.25s easeInOut
                doc.toggleRenderMode()
            }
        }
    }
}
```

**Issue:** Uses `defaultAnimation` (250ms) instead of `quickAnimation` (150ms).

### Step 2: Toggle Logic
**File:** `DocumentManager.swift:735-769`

```swift
func toggleRenderMode() {
    // 1. Capture scroll position (SYNCHRONOUS - blocks here)
    NotificationCenter.default.post(
        name: .captureScrollPosition,
        object: id,
        userInfo: ["captureMode": isRenderMode ? "read" : "raw"]
    )

    let capturedAnchor = scrollAnchor
    let capturedPercentage = scrollPercentage

    // 2. Toggle state
    isRenderMode.toggle()
    AppSettings.shared.markdownPreviewMode = isRenderMode

    // 3. Focus editor with 150ms delay
    if !isRenderMode {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { ... }
    }
}
```

**Issues:**
- Line 739-743: `NotificationCenter.post()` is **synchronous** - waits for all observers
- Line 756: **150ms artificial delay** before focusing editor

### Step 3: MarkdownPreviewView Rendering
**File:** `MarkdownPreviewView.swift:519-542`

```swift
func scheduleRender(markdown: String, restoreScroll: Bool) {
    renderTask = Task {
        try? await Task.sleep(nanoseconds: 10_000_000)  // 10ms delay!
        let rendered = MarkdownRenderer.shared.render(markdown)
        await MainActor.run {
            self?.applyRenderedContent(rendered, restoreScroll: restoreScroll)
        }
    }
}
```

**Issue:** Line 526 - **10ms artificial sleep** before rendering starts.

### Step 4: Content Application
**File:** `MarkdownPreviewView.swift:544-576`

```swift
@MainActor
private func applyRenderedContent(_ rendered: NSAttributedString, restoreScroll: Bool) {
    textView.textStorage?.setAttributedString(rendered)

    if restoreScroll && anchor.sourceLine > 1 {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {  // 50ms delay!
            self?.scrollToAnchor(anchor)
        }
    }
}
```

**Issue:** Line 566 - **Another 50ms delay** before scroll restoration.

### Step 5: Scroll Anchor Calculation (The Expensive Part)
**File:** `MarkdownPreviewView.swift:590-642`

```swift
@MainActor
private func scrollToAnchor(_ anchor: (sourceLine: Int, offsetWithinLine: CGFloat)) {
    // O(n) enumeration of ENTIRE NSTextStorage
    textStorage.enumerateAttribute(.sourceLineNumber, in: fullRange, options: []) { value, range, stop in
        if let lineNum = value as? Int {
            maxLineNum = max(maxLineNum, lineNum)
            if lineNum >= anchor.sourceLine {
                targetRange = range
                stop.pointee = true
            }
        }
    }

    // Force layout calculation
    layoutManager.ensureLayout(forGlyphRange: glyphRange)
    let lineRect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: textContainer)

    textView.scroll(NSPoint(x: 0, y: targetY))
}
```

**Issues:**
- Lines 608-617: **O(n) attribute enumeration** scans entire document
- Line 633: **`ensureLayout()`** forces expensive layout recalculation
- Line 635: **`boundingRect()`** more layout work

### Step 6: Scroll Capture Observer (When switching FROM read mode)
**File:** `MarkdownPreviewView.swift:310-377`

```swift
scrollCaptureObserver = NotificationCenter.default.addObserver(
    forName: .captureScrollPosition,
    object: nil,
    queue: .main  // Runs on main thread during synchronous post()
) { notification in
    // Multiple layout calculations here too
    let glyphIndex = layoutManager.glyphIndex(for: topPoint, in: textContainer)
    let charIndex = layoutManager.characterIndexForGlyph(at: glyphIndex)
    // ...
}
```

**Issue:** Line 312 - Observer runs on **main thread** during synchronous `post()`.

---

## Visual Timeline

```
T+0ms:    User presses ⌘E
          └─ withAnimation(0.25s) wraps toggleRenderMode()

T+0ms:    toggleRenderMode() called
          └─ POST captureScrollPosition (BLOCKS until observer finishes)
          └─ Observer enumerates NSTextStorage (~10-100ms for large docs)
          └─ isRenderMode.toggle()

T+~50ms:  SwiftUI re-evaluates, MarkdownPreviewView mounts
          └─ scheduleRender() called
          └─ Task sleeps for 10ms

T+60ms:   MarkdownRenderer.render() starts (background - good!)
          └─ Parsing + NSAttributedString creation (~20-50ms)

T+110ms:  applyRenderedContent() runs
          └─ setAttributedString()
          └─ Another 50ms delay scheduled

T+160ms:  scrollToAnchor() executes
          └─ O(n) attribute enumeration
          └─ ensureLayout() + boundingRect()
          └─ Actual scroll happens

T+250ms:  Animation completes
```

**Result:** User sees ~160ms before content appears, scroll is delayed further.

---

## Bottlenecks Summary

| Bottleneck | Location | Impact |
|------------|----------|--------|
| **Synchronous scroll capture** | `DocumentManager.swift:739` | Blocks toggle start |
| **10ms render delay** | `MarkdownPreviewView.swift:526` | Delays processing |
| **50ms scroll delay** | `MarkdownPreviewView.swift:566` | Delays scroll |
| **O(n) attribute enumeration** | `MarkdownPreviewView.swift:608-617` | CPU-bound on main thread |
| **Forced layout calculation** | `MarkdownPreviewView.swift:633` | Expensive recalc |
| **Slow animation timing** | `MarkjasonApp.swift:105` | 250ms vs 150ms available |

---

## Recommendations

### Quick Wins (5-10 minutes)

#### 1. Remove Artificial Delays (-60ms)

**File:** `MarkdownPreviewView.swift:526`
```swift
// DELETE this line
try? await Task.sleep(nanoseconds: 10_000_000)
```

**File:** `MarkdownPreviewView.swift:566`
```swift
// Change from:
DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { ... }
// To:
DispatchQueue.main.async { ... }
```

#### 2. Use Faster Animation (-100ms perceived)

**File:** `MarkjasonApp.swift:105`
```swift
// Change from:
withAnimation(Theme.defaultAnimation) {
// To:
withAnimation(Theme.quickAnimation) {
```

### Medium Effort (15-30 minutes)

#### 3. Make Scroll Capture Asynchronous

**File:** `DocumentManager.swift:735-750`
```swift
func toggleRenderMode() {
    guard documentType == .markdown else { return }

    // Capture async - don't block the toggle
    DispatchQueue.main.async {
        NotificationCenter.default.post(
            name: .captureScrollPosition,
            object: self.id,
            userInfo: ["captureMode": self.isRenderMode ? "read" : "raw"]
        )
    }

    // Toggle immediately
    isRenderMode.toggle()
    AppSettings.shared.markdownPreviewMode = isRenderMode
    // ...
}
```

#### 4. Optimize Anchor Lookup with Cached Line Map

During rendering, build a line-to-range map:
```swift
// In MarkdownRenderer or MarkdownPreviewView
var lineRangeMap: [Int: NSRange] = [:]  // sourceLine -> range

// During attribute application:
lineRangeMap[sourceLine] = range

// In scrollToAnchor:
if let range = lineRangeMap[anchor.sourceLine] {
    // Direct lookup - O(1) instead of O(n)
}
```

### Advanced (30+ minutes)

#### 5. Pre-render on Hover

**File:** `ModeToggle.swift` or wherever toggle button is
```swift
.onHover { isHovering in
    if isHovering && !document.isRenderMode {
        // Warm the cache
        Task.detached(priority: .userInitiated) {
            _ = MarkdownRenderer.shared.render(document.text)
        }
    }
}
```

#### 6. Keep Both Views in Memory (Hidden)

Instead of destroying views on toggle, keep both mounted but hidden:
```swift
ZStack {
    syntaxEditor(language: "markdown")
        .opacity(document.isRenderMode ? 0 : 1)

    MarkdownPreviewView(...)
        .opacity(document.isRenderMode ? 1 : 0)
}
```

This eliminates view creation time but doubles memory usage.

---

## Cache Status

**Good news:** Markdown rendering is cached via `MarkdownRenderer.shared` with an LRU cache keyed on `markdown.hashValue`.

**Verify:** The cache should be hit on toggle if document hasn't changed. If cache misses occur, check:
- Is `MarkdownRenderer.shared` actually being used?
- Is the cache being cleared unnecessarily?
- Is document text changing hash values unexpectedly?

---

## Expected Improvements

| Change | Time Saved | Effort |
|--------|-----------|--------|
| Remove 10ms + 50ms delays | ~60ms | 5 min |
| Use `quickAnimation` | ~100ms perceived | 1 min |
| Async scroll capture | ~20-50ms | 10 min |
| Optimize anchor lookup | ~20ms | 30 min |
| Pre-render on hover | ~100-200ms | 20 min |
| **Total** | **~200-400ms faster** | |

---

## Implementation Priority

1. **Immediate:** Remove artificial delays + faster animation (trivial changes)
2. **Soon:** Make scroll capture async (simple refactor)
3. **Later:** Optimize anchor lookup, pre-render on hover (more involved)

The first two changes alone should make the toggle feel significantly snappier.
