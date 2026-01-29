# Copy as Image — Final Implementation Plan (v2)

**Feature:** `Cmd+Shift+C` copies markdown preview as styled image to clipboard.

**Approach:** Snapshot existing NSTextView with fixed-width capture rect.

---

## Review Feedback Incorporated

| Issue | Resolution |
|-------|------------|
| Capture rect ignores `textContainerInset` | Use actual inset values from textView |
| Padding mismatch (60px vs 80px) | Use codebase's 80px margins |
| Double-scaling risk | Use `window.backingScaleFactor`, single bitmap allocation |
| Find highlights captured | Clear temporary attributes before capture |
| Caret visible at NSRange(0,0) | Resign first responder temporarily |
| Wrong file paths | Corrected to actual locations |
| No toast system | Use simple overlay feedback pattern |
| Empty doc crash | Guard for zero height |
| Shortcut conflict | ✓ No conflict — different responders in edit vs read mode |

---

## Technical Spec

### Image Dimensions

| Property | Value | Notes |
|----------|-------|-------|
| Content width | 700px | `Theme.maxContentWidth` |
| Horizontal padding | 80px each side | Matches `textContainerInset` |
| **Total width** | **860px** | Fixed, always |
| Height | Actual content height | Variable per document |
| Max height | 10,000px | Cap for memory safety |
| Scale | `backingScaleFactor` | Usually 2x on Retina |

### Capture Rect Calculation

```swift
// Get actual content bounds accounting for textContainerInset
let inset = textView.textContainerInset
let contentOriginX = inset.width  // Left margin
let contentWidth = textView.textContainer?.size.width ?? textView.bounds.width

// Fixed output width: content + padding
let targetWidth: CGFloat = 860  // 700 content + 160 padding (80 each side)
let captureHeight = min(textView.bounds.height, 10_000)

// Guard empty doc
guard captureHeight > 0 else {
    showFeedback("Nothing to copy")
    return
}

// Calculate centered rect based on actual content position
let captureX = contentOriginX - 80  // 80px padding before content
let captureRect = CGRect(
    x: max(0, captureX),
    y: 0,
    width: min(targetWidth, textView.bounds.width),
    height: captureHeight
)
```

---

## Implementation Steps

### 1. Add Notification

**File:** `App/ContentView.swift` (in existing `Notification.Name` extension)

```swift
extension Notification.Name {
    // ... existing notifications ...
    static let copyPreviewAsImage = Notification.Name("copyPreviewAsImage")
}
```

### 2. Add Menu Command

**File:** `App/MarkjasonApp.swift` (in `CommandGroup(after: .sidebar)`)

```swift
Button("Copy as Image") {
    if let doc = documentManager.selectedDocument,
       doc.documentType == .markdown,
       doc.isRenderMode {
        NotificationCenter.default.post(name: .copyPreviewAsImage, object: doc.id)
    }
}
.keyboardShortcut("c", modifiers: [.command, .shift])
.disabled(!canCopyAsImage)

// Computed property
var canCopyAsImage: Bool {
    guard let doc = documentManager.selectedDocument else { return false }
    return doc.documentType == .markdown && doc.isRenderMode
}
```

### 3. Capture Handler

**File:** `Views/Editor/MarkdownPreviewView.swift` (in Coordinator for MarkdownRenderedText)

```swift
private func setupCopyAsImageObserver() {
    NotificationCenter.default.addObserver(
        forName: .copyPreviewAsImage,
        object: nil,
        queue: .main
    ) { [weak self] notification in
        guard let self = self,
              let docId = notification.object as? UUID,
              docId == self.documentId else { return }
        self.copyAsImage()
    }
}

private func copyAsImage() {
    guard let textView = textView,
          let window = textView.window,
          textView.canDraw else {
        showFeedback("Preview not ready", isError: true)
        return
    }
    
    // 1. Calculate capture rect
    let inset = textView.textContainerInset
    let targetWidth: CGFloat = 860
    let captureHeight = min(textView.bounds.height, 10_000)
    let wasTruncated = textView.bounds.height > 10_000
    
    guard captureHeight > 0 else {
        showFeedback("Nothing to copy", isError: true)
        return
    }
    
    let captureX = max(0, inset.width - 80)
    let captureRect = CGRect(
        x: captureX,
        y: 0,
        width: min(targetWidth, textView.bounds.width),
        height: captureHeight
    )
    
    // 2. Store state to restore later
    let savedSelection = textView.selectedRanges
    let wasFirstResponder = window.firstResponder === textView
    
    // 3. Clear selection and resign first responder (prevents caret)
    textView.setSelectedRange(NSRange(location: 0, length: 0))
    if wasFirstResponder {
        window.makeFirstResponder(nil)
    }
    
    // 4. Clear find highlights (temporary attributes)
    if let layoutManager = textView.layoutManager,
       let textStorage = textView.textStorage {
        let fullRange = NSRange(location: 0, length: textStorage.length)
        layoutManager.removeTemporaryAttribute(.backgroundColor, forCharacterRange: fullRange)
    }
    
    // 5. Capture to bitmap using window's backing scale
    let scale = window.backingScaleFactor
    let pixelWidth = Int(captureRect.width * scale)
    let pixelHeight = Int(captureRect.height * scale)
    
    guard let bitmapRep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelWidth,
        pixelsHigh: pixelHeight,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        restoreState(selection: savedSelection, firstResponder: wasFirstResponder, textView: textView, window: window)
        showFeedback("Capture failed", isError: true)
        return
    }
    
    bitmapRep.size = captureRect.size  // Set point size for proper scaling
    
    NSGraphicsContext.saveGraphicsState()
    guard let context = NSGraphicsContext(bitmapImageRep: bitmapRep) else {
        NSGraphicsContext.restoreGraphicsState()
        restoreState(selection: savedSelection, firstResponder: wasFirstResponder, textView: textView, window: window)
        showFeedback("Capture failed", isError: true)
        return
    }
    
    NSGraphicsContext.current = context
    context.imageInterpolation = .high
    
    // Scale context for Retina
    let transform = NSAffineTransform()
    transform.scale(by: scale)
    transform.concat()
    
    // Translate to capture rect origin
    let translateTransform = NSAffineTransform()
    translateTransform.translateX(by: -captureRect.origin.x, yBy: -captureRect.origin.y)
    translateTransform.concat()
    
    // Draw the text view
    textView.draw(textView.bounds)
    
    NSGraphicsContext.restoreGraphicsState()
    
    // 6. Restore state
    restoreState(selection: savedSelection, firstResponder: wasFirstResponder, textView: textView, window: window)
    
    // 7. Copy to clipboard as PNG
    let pasteboard = NSPasteboard.general
    pasteboard.clearContents()
    
    if let pngData = bitmapRep.representation(using: .png, properties: [:]) {
        pasteboard.setData(pngData, forType: .png)
        
        if wasTruncated {
            showFeedback("Copied (large doc truncated)")
        } else {
            showFeedback("Copied as image")
        }
    } else {
        showFeedback("Failed to create image", isError: true)
    }
}

private func restoreState(selection: [NSValue], firstResponder: Bool, textView: NSTextView, window: NSWindow) {
    textView.selectedRanges = selection
    if firstResponder {
        window.makeFirstResponder(textView)
    }
    // Re-apply find highlights if find bar is active (trigger via existing mechanism)
}

private func showFeedback(_ message: String, isError: Bool = false) {
    if isError {
        NSSound.beep()
    }
    // Post notification for feedback overlay
    NotificationCenter.default.post(
        name: .showCopyFeedback,
        object: nil,
        userInfo: ["message": message, "isError": isError]
    )
}
```

### 4. Feedback Overlay

**File:** `App/ContentView.swift`

Add notification and simple overlay (or integrate with existing feedback patterns if any):

```swift
// Add to Notification.Name extension
static let showCopyFeedback = Notification.Name("showCopyFeedback")

// In ContentView, add state and overlay
@State private var copyFeedbackMessage: String?

.overlay(alignment: .top) {
    if let message = copyFeedbackMessage {
        Text(message)
            .font(.system(size: 13, weight: .medium))
            .foregroundColor(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color.black.opacity(0.75))
            .cornerRadius(8)
            .padding(.top, 60)
            .transition(.opacity.combined(with: .move(edge: .top)))
    }
}
.onReceive(NotificationCenter.default.publisher(for: .showCopyFeedback)) { notification in
    if let message = notification.userInfo?["message"] as? String {
        withAnimation(Theme.quickAnimation) {
            copyFeedbackMessage = message
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation(Theme.quickAnimation) {
                copyFeedbackMessage = nil
            }
        }
    }
}
```

### 5. Update Keyboard Shortcuts Guide

**File:** `Views/Components/KeyboardShortcutsGuideView.swift`

Add row:
```swift
ShortcutRow("Copy as Image", "⇧⌘C", note: "Read mode only")
```

---

## Edge Cases

| Case | Handling |
|------|----------|
| Not in read mode | Menu disabled |
| Empty document | Guard with feedback |
| View not rendered yet | Guard with "Preview not ready" |
| Height > 10,000px | Cap and show "large doc truncated" |
| Window narrower than 860px | Capture full width (graceful degrade) |
| Selection active | Clear, capture, restore |
| Find highlights active | Clear temp attributes, capture, re-apply |
| First responder (caret) | Resign, capture, restore |

---

## Files to Modify

| File | Change |
|------|--------|
| `App/ContentView.swift` | Add `.copyPreviewAsImage` + `.showCopyFeedback` notifications, feedback overlay |
| `App/MarkjasonApp.swift` | Add menu item + shortcut in `CommandGroup(after: .sidebar)` |
| `Views/Editor/MarkdownPreviewView.swift` | Add capture handler in MarkdownRenderedText Coordinator |
| `Views/Components/KeyboardShortcutsGuideView.swift` | Document shortcut |

**New files:** None required.

---

## Memory Profile

| Document | Capture Size | Temporary RAM |
|----------|--------------|---------------|
| Small (500px tall) | 860 × 500 × 2x | ~6.9 MB |
| Medium (2000px) | 860 × 2000 × 2x | ~27.5 MB |
| Large (5000px) | 860 × 5000 × 2x | ~68.8 MB |
| Max (10,000px) | 860 × 10000 × 2x | ~137.6 MB |

All temporary — released immediately after clipboard write.

---

## Testing Checklist

- [ ] Small doc with headers, code blocks, lists
- [ ] Large doc (100KB+) — verify height cap works
- [ ] Narrow window (<860px) — graceful degrade
- [ ] Wide window with sidebar open/closed — same output width
- [ ] With text selected — selection not captured
- [ ] With find bar active — highlights not captured
- [ ] With caret blinking — caret not captured
- [ ] Paste into: WhatsApp, Slack, Notes, Preview
- [ ] Not in read mode — menu disabled
- [ ] JSON/ENV doc — menu disabled
- [ ] Empty doc — shows feedback, no crash

---

## Complexity

**Estimate:** ~150-200 lines of new code  
**Risk:** Low — uses proven AppKit APIs, all issues from reviews addressed  
**Dependencies:** None new  

---

*Final spec v2 — January 2026 (incorporates Claude + Codex review feedback)*
