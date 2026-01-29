# Copy as Image - Spec (Codex)

## Overview
Cmd+Shift+C should render the current markdown preview as a styled image and copy it to the macOS clipboard for fast sharing (e.g., WhatsApp). This is read-mode only and must respect markjason's dark-only design and performance-first principles.

## Goals
- One shortcut: Cmd+Shift+C copies a styled image of the markdown preview.
- Image matches current preview styling (fonts, colors, spacing, max content width, background).
- Works reliably across apps that accept images from the clipboard.
- Minimal main-thread work; no re-rendering unless necessary.
- Clear, lightweight UX feedback on success or failure.

## Non-goals
- No light mode support or conditional styling.
- No export dialog or file saving (clipboard only).
- No custom sizing UI in v1.
- No JSON/Env support in v1.

## Current Architecture Touchpoints (from code)
- Markdown preview is `MarkdownPreviewView` -> `MarkdownRenderedText` (NSViewRepresentable) using an `NSScrollView` + `DoubleClickTextView` (NSTextView).
- Rendering is done by `MarkdownRenderer` (Swift Markdown -> NSAttributedString) with styling defined in `ResourcePool` and `Theme`.
- Preview margins are controlled by `textView.textContainerInset`, calculated from `Theme.maxContentWidth` and the current scroll view width.
- Read mode background color is `Theme.readModeBackgroundColor`.

## UX Spec
- Shortcut: `Cmd+Shift+C` (menu item: "Copy Preview as Image").
- Availability:
  - Enabled only when a markdown document is selected AND in read mode.
  - Disabled otherwise; optional tooltip: "Switch to Read Mode (Cmd+E)".
- Feedback:
  - On success: brief inline toast/LED-style badge near toolbar (similar to existing "Copied!" feedback) that says "Image copied".
  - On failure: soft alert style (e.g., toast with warning icon) and system beep.
- Output:
  - Default behavior is full rendered content (not just visible viewport).
  - If the output height would exceed a safe limit, fall back to scaling or visible-only capture (see Edge Cases).

## Research Notes (primary sources)
- AppKit can capture a view into a bitmap using `bitmapImageRepForCachingDisplayInRect` and `cacheDisplayInRect:toBitmapImageRep:`. The same guide notes you can capture a view even if it is detached from a window, and recommends checking `canDraw` to avoid capturing hidden/invalid views.
  - Source: Apple Cocoa Drawing Guide (archive).
- Pasteboards are the standard mechanism for data exchange between apps on macOS; a pasteboard item can include multiple representations (UTIs) of the same data, and pasteboard APIs support writing binary data.
  - Source: Apple Devpedia "Pasteboard" (archive).
- Copy/cut/paste flows write data to the pasteboard using the appropriate pasteboard class and a representation-specific type (UTI).
  - Source: Apple "Copy, Cut, and Paste Operations" (archive).

## Approach Options

### Option A (Recommended): Snapshot the existing NSTextView
Use the already-rendered `DoubleClickTextView` in `MarkdownRenderedText.Coordinator` and capture its full bounds to a bitmap, then write that image to the pasteboard.

Pros:
- No re-rendering; uses current layout and styling.
- Width/margins match the live preview.
- Fast for typical documents.

Cons:
- Large documents can create very tall bitmaps (memory pressure).

### Option B: Offscreen render (fallback)
Create an offscreen text view (or text system) using `MarkdownRenderer` output and capture it via the same bitmap method. This is useful if the preview view is not available (e.g., not yet rendered) or if we want to avoid transient UI state (selection, find highlights).

Pros:
- Clean output independent of selection/highlight.
- Can compute target width and margins explicitly.

Cons:
- More work; duplicates layout logic.
- Still requires main-thread AppKit layout.

### Option C: SwiftUI snapshot
Host a SwiftUI preview in an `NSHostingView` and capture via NSView APIs. This offers no clear advantage over Option A in the current architecture.

Recommendation: Option A, with Option B as fallback for large or missing views.

## Detailed Implementation Plan

### 1) Command and Notification wiring
- Add a new command in `MarkjasonApp`:
  - Title: "Copy Preview as Image"
  - Shortcut: Cmd+Shift+C
  - Enabled only if selected doc is markdown + read mode.
- Post a notification with the document id (e.g., `.copyPreviewAsImage`).

### 2) Capture entry point in MarkdownRenderedText.Coordinator
- Add an observer in `setupScrollCaptureObserver()` (or a dedicated setup method) to listen for `.copyPreviewAsImage`.
- Guard conditions:
  - `documentId` matches.
  - `textView` exists and has content.
  - `scrollView` exists (width/margins are already correct).
  - `textView.canDraw == true` (avoid invalid capture).

### 3) Prepare the view state for a clean capture
- Temporarily clear selection and remove find highlight attributes.
- Store previous selection and highlights to restore after capture.
- Ensure the text view background is set (`drawsBackground = true`) with `Theme.readModeBackgroundColor`.

### 4) Render to bitmap
- Capture the full content bounds:
  - `let bounds = textView.bounds`
  - `let rep = textView.bitmapImageRepForCachingDisplay(in: bounds)`
  - `textView.cacheDisplay(in: bounds, to: rep)`
- Wrap the rep in `NSImage` (or use the rep directly).
- Optional: apply a 2x backing scale for retina-quality output if the bitmap size is within limits.

### 5) Write to pasteboard
- Clear the general pasteboard.
- Write a bitmap representation (PNG preferred for size, TIFF as fallback) using `NSPasteboardItem` so multiple representations can be included.

### 6) UX feedback
- Show "Image copied" toast for ~1 second.
- If an error occurs (view missing, render fails, memory limit exceeded), show a warning toast and beep.

## Code Patterns (pseudocode)

### Notification name
```
extension Notification.Name {
    static let copyPreviewAsImage = Notification.Name("copyPreviewAsImage")
}
```

### Command (MarkjasonApp)
```
Button("Copy Preview as Image") {
    if let doc = documentManager.selectedDocument,
       doc.documentType == .markdown,
       doc.isRenderMode {
        NotificationCenter.default.post(name: .copyPreviewAsImage, object: doc.id)
    }
}
.keyboardShortcut("c", modifiers: [.command, .shift])
.disabled(documentManager.selectedDocument?.documentType != .markdown ||
          documentManager.selectedDocument?.isRenderMode == false)
```

### Capture in Coordinator
```
func handleCopyAsImage() {
    guard let textView = textView, textView.canDraw else { return }

    let bounds = textView.bounds
    guard let rep = textView.bitmapImageRepForCachingDisplay(in: bounds) else { return }

    textView.cacheDisplay(in: bounds, to: rep)

    let image = NSImage(size: bounds.size)
    image.addRepresentation(rep)

    let pasteboard = NSPasteboard.general
    pasteboard.clearContents()

    let item = NSPasteboardItem()
    if let pngData = rep.representation(using: .png, properties: [:]) {
        item.setData(pngData, forType: .png)
    }
    // Optionally add TIFF fallback
    pasteboard.writeObjects([item])
}
```

## Performance Considerations
- Rendering a full-height bitmap can be memory-heavy. Establish a hard maximum pixel count (e.g., 100 MP) or height cap (e.g., 12k-16k px). If exceeded:
  - Option 1: scale down proportionally.
  - Option 2: capture only the visible viewport and show a "Copied visible area" toast.
- Avoid re-rendering markdown; reuse the existing rendered `NSTextView` when available.
- Do not block the main thread for longer than a frame or two; wrap capture in a short Task on the main actor and show a spinner/toast if needed.

## Edge Cases
- Document is markdown but not in read mode: command disabled and/or toast hint.
- Preview not yet rendered (`lastRenderedAt == nil`): trigger render and copy when complete, or show a brief "Rendering..." toast and retry.
- Find bar visible: capture only the text view (no find UI). The top inset may be larger; keep it to match current preview.
- Text selection and find highlights: avoid capturing highlights by temporarily clearing selection and temporary attributes.
- Very large documents: enforce size caps and scale or fallback to visible-only.
- External reload in progress: avoid capture during reload to prevent stale content.

## Testing Plan (manual)
- Small doc: headers, lists, code blocks, tables, links.
- Large doc: 100+ KB markdown; ensure capture completes and clipboard paste works.
- Find bar visible + selection active: ensure highlights are not captured.
- Toggle read mode; shortcut only works in read mode.
- Paste into Slack, WhatsApp, Notes, and Preview.

## Future Enhancements
- Export to file (PNG) with a save dialog.
- Add a menu item to copy only the visible viewport.
- Include optional watermark or filename footer.

## References
- Apple Cocoa Drawing Guide (Images / Capturing view contents):
  https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/CocoaDrawingGuide/Images/Images.html
- Apple Devpedia: Pasteboard (macOS):
  https://developer.apple.com/library/archive/documentation/General/Devpedia-CocoaApp-MOSX/Pasteboard.html
- Apple Devpedia: Pasteboard (general):
  https://developer.apple.com/library/archive/documentation/General/Conceptual/Devpedia-CocoaApp/Pasteboard.html
- Apple Copy, Cut, and Paste Operations (archive):
  https://developer.apple.com/library/archive/documentation/StringsTextFonts/Conceptual/TextAndWebiPhoneOS/UsingCopy%2CCut%2CandPasteOperations/UsingCopy%2CCut%2CandPasteOperations.html
