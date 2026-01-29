# Copy as Image Feature Specification

**Feature:** `Cmd+Shift+C` renders the current markdown preview as a styled image and copies to clipboard.

**Use Case:** Share beautifully formatted markdown (Claude Code output, notes, documentation) to WhatsApp, Slack, email, or other platforms that don't render markdown.

---

## Table of Contents

1. [Approach Recommendation](#approach-recommendation)
2. [Implementation Steps](#implementation-steps)
3. [Code Patterns](#code-patterns)
4. [Edge Cases](#edge-cases)
5. [Performance Considerations](#performance-considerations)
6. [UX Design](#ux-design)
7. [Complexity Estimate](#complexity-estimate)

---

## Approach Recommendation

### Recommended: Off-Screen NSTextView Rendering

**Why this approach:**
1. **Reuses existing infrastructure** - The markdown rendering pipeline (`MarkdownRenderer.shared.render()`) already produces styled `NSAttributedString` with all theme colors, fonts, and formatting.
2. **Pixel-perfect styling** - The `ResourcePool` colors and typography are designed for reading; the image will look exactly like the preview.
3. **No view hierarchy capture needed** - Avoids issues with scroll position, clipping, and SwiftUI/AppKit bridging.
4. **Full document capture** - Can render the entire document at once, not just the visible viewport.

**Alternative approaches considered:**

| Approach | Pros | Cons |
|----------|------|------|
| **NSView.dataWithPDF()/bitmapImageRepForCachingDisplay()** | Direct view capture | Only captures visible portion; scroll position issues |
| **SwiftUI ImageRenderer** | Modern API | Doesn't work with NSViewRepresentable (AppKit bridge) |
| **WebKit snapshot** | Rich formatting | Requires HTML conversion; adds complexity |
| **Off-screen NSTextView** ✓ | Full control, reuses renderer | Need to manage sizing |

---

## Implementation Steps

### Phase 1: Core Image Generation Service

**Create `ImageExporter.swift`**

```
markjason/markjason/Services/ImageExporter.swift
```

1. **Create off-screen text view** matching preview styling:
   - Use `Theme.readModeBackgroundColor` as background
   - Apply `ResourcePool` fonts and paragraph styles
   - Set `Theme.maxContentWidth` (700px) as content width
   - Add generous padding (80pt horizontal, 60pt vertical)

2. **Render markdown to NSAttributedString** using existing pipeline:
   ```swift
   let attributedString = MarkdownRenderer.shared.render(markdown)
   ```

3. **Configure text container and layout**:
   - Create `NSTextStorage` with rendered content
   - Set up `NSLayoutManager` and `NSTextContainer`
   - Force layout to calculate actual height
   - Calculate total bounds including padding

4. **Render to NSImage**:
   - Create `NSImage` with calculated dimensions
   - Lock focus, fill background
   - Draw text using `NSLayoutManager.drawGlyphs()`
   - Unlock focus

5. **Handle Retina scaling**:
   - Use 2x scale for crisp images
   - `NSImage` with `NSBitmapImageRep` at 144 DPI

### Phase 2: Clipboard Integration

**Extend existing clipboard patterns**

1. **Copy image to clipboard**:
   ```swift
   NSPasteboard.general.clearContents()
   NSPasteboard.general.writeObjects([image])
   ```

   This uses the `NSPasteboardWriting` protocol conformance of `NSImage`.

2. **Alternative: Write PNG data**:
   ```swift
   let tiff = image.tiffRepresentation
   let bitmap = NSBitmapImageRep(data: tiff!)
   let png = bitmap?.representation(using: .png, properties: [:])
   NSPasteboard.general.setData(png, forType: .png)
   ```

### Phase 3: Keyboard Shortcut & Menu Integration

**In `MarkjasonApp.swift`**

Add menu item alongside existing View commands:

```swift
Button("Copy as Image") {
    if let doc = documentManager.selectedDocument,
       doc.documentType == .markdown,
       doc.isRenderMode {
        NotificationCenter.default.post(name: .copyAsImage, object: doc.id)
    }
}
.keyboardShortcut("c", modifiers: [.command, .shift])
.disabled(!canCopyAsImage)
```

**Note on shortcut conflict:**
- `Cmd+Shift+C` is currently assigned to "Inline code" in editing mode (see `KeyboardShortcutsGuideView.swift:75`)
- The feature only activates in **read mode**, so there's no conflict
- The context-sensitive behavior is consistent with `Cmd+E` toggling different views per document type

**In `DocumentEditorView.swift` or new handler**

Listen for notification and trigger export:

```swift
.onReceive(NotificationCenter.default.publisher(for: .copyAsImage)) { notification in
    guard let docId = notification.object as? UUID,
          docId == document.id else { return }
    copyDocumentAsImage()
}
```

### Phase 4: Visual Feedback

**Reuse existing feedback pattern** from `copyFilename()`:

```swift
withAnimation(Theme.quickAnimation) {
    showCopiedFeedback = true
}
DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
    withAnimation(Theme.quickAnimation) {
        showCopiedFeedback = false
    }
}
```

Show toast/indicator: "Copied as image" with checkmark icon.

---

## Code Patterns

### Pattern 1: Off-Screen Rendering

```swift
final class ImageExporter {
    static let shared = ImageExporter()

    func exportMarkdownAsImage(_ markdown: String) -> NSImage? {
        // 1. Render markdown (reuse existing renderer)
        let attributedString = MarkdownRenderer.shared.render(markdown)

        // 2. Create text system
        let textStorage = NSTextStorage(attributedString: attributedString)
        let layoutManager = NSLayoutManager()
        textStorage.addLayoutManager(layoutManager)

        // 3. Configure container with max width
        let padding: CGFloat = 80
        let maxWidth = Theme.maxContentWidth
        let textContainer = NSTextContainer(containerSize: CGSize(
            width: maxWidth,
            height: CGFloat.greatestFiniteMagnitude
        ))
        textContainer.lineFragmentPadding = 0
        layoutManager.addTextContainer(textContainer)

        // 4. Force layout and get bounds
        layoutManager.ensureLayout(for: textContainer)
        let usedRect = layoutManager.usedRect(for: textContainer)

        // 5. Calculate image size with padding
        let imageWidth = maxWidth + (padding * 2)
        let imageHeight = usedRect.height + (padding * 2)

        // 6. Create Retina-ready image
        let scale: CGFloat = 2.0  // Retina
        let image = NSImage(size: CGSize(width: imageWidth, height: imageHeight))

        let bitmapRep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(imageWidth * scale),
            pixelsHigh: Int(imageHeight * scale),
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        )!
        bitmapRep.size = CGSize(width: imageWidth, height: imageHeight)

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmapRep)

        // 7. Fill background
        Theme.readModeBackgroundColor.nsColor.setFill()
        NSRect(x: 0, y: 0, width: imageWidth, height: imageHeight).fill()

        // 8. Draw text (flip coordinates for text rendering)
        let glyphRange = layoutManager.glyphRange(for: textContainer)
        let origin = NSPoint(x: padding, y: padding)
        layoutManager.drawGlyphs(forGlyphRange: glyphRange, at: origin)

        NSGraphicsContext.restoreGraphicsState()

        image.addRepresentation(bitmapRep)
        return image
    }
}
```

### Pattern 2: Notification-Based Architecture

Match existing patterns in the codebase:

```swift
// Notification.Name+Extensions.swift
extension Notification.Name {
    static let copyAsImage = Notification.Name("copyAsImage")
}
```

### Pattern 3: Clipboard Writing

Match existing patterns from `copyFilename()` and `copyToClipboard()`:

```swift
func copyImageToClipboard(_ image: NSImage) {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.writeObjects([image])
}
```

---

## Edge Cases

### 1. Empty Document
**Handling:** Disable menu item / show no feedback
```swift
guard !document.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
    return
}
```

### 2. Very Large Documents
**Risk:** Memory pressure, slow rendering
**Mitigations:**
- Set maximum image height (e.g., 10,000 pixels ≈ 100 pages)
- Show alert for documents exceeding limit
- Consider pagination for very long docs (future enhancement)

```swift
let maxImageHeight: CGFloat = 10_000
if imageHeight > maxImageHeight {
    showTruncationWarning()
    imageHeight = maxImageHeight
}
```

### 3. Images in Markdown
**Current behavior:** Markdown images render as `[image]` or `[alt text]` link text
**For MVP:** Accept this limitation - it matches preview behavior
**Future:** Could embed actual images if URLs are accessible

### 4. Code Blocks with Very Long Lines
**Risk:** Horizontal overflow
**Handling:** Lines will wrap within container (matches preview behavior)
**Alternative:** Could use `lineBreakMode = .byTruncatingTail` for code blocks

### 5. Wrong Mode (Raw/Edit Mode)
**Handling:** Only enable when in read/preview mode
```swift
.disabled(document.documentType != .markdown || !document.isRenderMode)
```

### 6. JSON and ENV Documents
**Scope:** MVP is markdown-only
**Future:** Could extend to JSON (pretty-printed) and ENV (table view)
**Note:** The TODO.md mentions "Copy as Image from read mode" specifically for markdown

### 7. Text Selection (Partial Copy)
**MVP:** Always copy full document
**Future enhancement:** If user has text selected, only copy selected portion
```swift
if let selection = getSelectedText(), !selection.isEmpty {
    renderMarkdown(selection)
} else {
    renderMarkdown(document.text)
}
```

### 8. Theme Consistency
**Requirement:** Image must match current preview exactly
**Implementation:** Use same `ResourcePool` colors and fonts
**Note:** Currently dark-mode only, so no light/dark variants needed

---

## Performance Considerations

### Rendering Performance

| Document Size | Expected Time | Memory |
|--------------|---------------|--------|
| Small (<1KB) | <50ms | ~5MB |
| Medium (10KB) | ~100ms | ~20MB |
| Large (100KB) | ~500ms | ~100MB |
| Very Large (1MB+) | 1-2s | 500MB+ |

**Optimizations:**
1. **Async rendering** - Don't block UI thread
   ```swift
   Task {
       let image = await ImageExporter.shared.exportAsync(markdown)
       await MainActor.run { copyToClipboard(image) }
   }
   ```

2. **Reuse cached attributed string** - `MarkdownRenderer` has LRU cache (100 entries)

3. **Layout caching** - Consider caching layout for repeated exports of same content

### Memory Management

1. **Autoreleasepool** for large renders:
   ```swift
   autoreleasepool {
       let image = exportMarkdownAsImage(markdown)
       copyImageToClipboard(image)
   }
   ```

2. **Limit image dimensions** - Cap at reasonable maximum (10,000px height)

3. **Release graphics context** - Ensure proper cleanup with `defer`

---

## UX Design

### Keyboard Shortcut

| Shortcut | Action | Mode |
|----------|--------|------|
| `Cmd+Shift+C` | Copy as Image | Read mode (markdown) |
| `Cmd+Shift+C` | Inline code wrap | Edit mode |

This context-sensitive behavior matches the app's philosophy (same key, different modes).

### Menu Location

Add to existing View menu section:
```
View
├── Toggle Read Mode        ⌘E
├── Find...                 ⌘F
├── Copy as Image           ⇧⌘C  ← NEW
├── Jump to JSON Error      ⌥⌘J
└── ...
```

### Feedback

**Success state:**
- Brief toast notification: "Copied as image ✓"
- Duration: 1.5 seconds (match existing `copyFilename` pattern)
- Position: Near toolbar or floating overlay

**Error states:**
- Empty document: No feedback (disabled state)
- Document too large: Alert dialog with option to copy truncated version
- System error: Brief error toast

### Accessibility

- Menu item should have proper label for VoiceOver
- Announce success/failure to assistive technologies
- Respect reduced motion preferences for animations

---

## Complexity Estimate

### Implementation Breakdown

| Component | Complexity | Estimate |
|-----------|------------|----------|
| ImageExporter service | Medium | Core rendering logic, text layout |
| Clipboard integration | Low | Reuse existing patterns |
| Menu/shortcut wiring | Low | Follow existing patterns |
| Visual feedback | Low | Reuse copyFilename pattern |
| Edge case handling | Medium | Size limits, empty checks |
| Testing | Medium | Various document sizes |

### Total Estimate

**Scope:** Medium feature
**Core implementation:** ~200-300 lines of code
**Primary risk:** Memory usage for large documents
**Testing focus:** Various document sizes, edge cases

### Files to Create/Modify

**New:**
- `markjason/markjason/Services/ImageExporter.swift`

**Modify:**
- `markjason/markjason/App/MarkjasonApp.swift` - Menu item
- `markjason/markjason/App/ContentView.swift` - Notification handler, feedback UI
- `markjason/markjason/Views/Components/KeyboardShortcutsGuideView.swift` - Document shortcut
- `markjason/markjason/Utilities/Notifications.swift` - Add `.copyAsImage` notification

### Dependencies

- No external dependencies required
- Uses existing: `MarkdownRenderer`, `ResourcePool`, `Theme`

---

## Future Enhancements (Out of Scope for MVP)

1. **Partial selection** - Copy only selected text as image
2. **JSON/ENV support** - Extend to other document types
3. **Export options** - Choose format (PNG, JPEG), quality, scale
4. **Direct share** - Share sheet integration
5. **Custom styling** - Allow theme selection for export
6. **Pagination** - Split very long documents into multiple images

---

*Document version: 1.0 — January 2026*
