# Share as PDF

**Issue:** #23 — P0
**Status:** Spec

## Problem

Users need to share markdown files with non-technical colleagues. "Copy as Image" exists but is unusable for long docs (truncated at 10K px, low resolution). Users say PDF export is "the only thing they still use VS Code for."

## UX

**Replace "Copy as Image" with "Share as PDF."** Same shortcut: **Cmd+Shift+C**.

1. User is in **read mode** viewing a markdown file
2. **Cmd+Shift+C** (or File menu → "Share as PDF")
3. PDF generates to temp file → **macOS Share Sheet** opens
4. User picks destination: AirDrop, Slack, Mail, Messages, Save to Files, whatever

One shortcut. The share sheet handles every sharing scenario including saving to disk.

**PDF defaults:**
- A4 page size
- Margins matching the preview's reading width
- Same fonts/styling as the rendered preview
- Code blocks keep background color + monospace font
- Clickable links
- Proper table rendering

## Implementation

### Approach: NSTextView → PDF → NSSharingServicePicker

The rendered preview is already an NSAttributedString in an NSTextView. Generate PDF data with `dataWithPDF(inside:)`, write to temp file, present share sheet.

```
MarkdownRenderer.render(markdown) → NSAttributedString → off-screen NSTextView → dataWithPDF → temp file → NSSharingServicePicker
```

### Steps

1. **Remove Copy as Image**
   - Delete `copyAsImage()` and `restoreState()` from `MarkdownPreviewView.Coordinator`
   - Delete `copyAsImageObserver` and its setup in `setupObservers()`
   - Remove `.copyPreviewAsImage` notification definition
   - Remove "Copy as Image" menu item from `MarkjasonApp.swift`

2. **Add Share as PDF to Coordinator**

   ```swift
   private func shareAsPDF() {
       guard let markdown = currentMarkdown else {
           showFeedback("Nothing to share", isError: true)
           return
       }

       Task {
           // Render off main thread
           let rendered = MarkdownRenderer.shared.render(markdown)

           await MainActor.run {
               // Off-screen text view sized for A4 printable area
               let printableWidth: CGFloat = 470  // A4 minus margins at 72dpi
               let textView = NSTextView(frame: NSRect(x: 0, y: 0, width: printableWidth, height: 0))
               textView.textStorage?.setAttributedString(rendered)
               textView.sizeToFit()

               // Generate PDF
               let pdfData = textView.dataWithPDF(inside: textView.bounds)

               // Write to temp file (share sheet needs a file URL for proper filename)
               let filename = "\(documentTitle).pdf"
               let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
               do {
                   try pdfData.write(to: tempURL)
               } catch {
                   showFeedback("Failed to create PDF", isError: true)
                   return
               }

               // Present share sheet
               guard let view = self.textView, let window = view.window else { return }
               let picker = NSSharingServicePicker(items: [tempURL])
               picker.show(relativeTo: .zero, of: view, preferredEdge: .minY)
           }
       }
   }
   ```

3. **Wire up menu command in MarkjasonApp.swift**
   - Replace "Copy as Image" with "Share as PDF"
   - Keep **Cmd+Shift+C**
   - Post `.sharePreviewAsPDF` notification (same pattern as old `.copyPreviewAsImage`)
   - Same guard: only enabled when markdown file + read mode

4. **Add observer in Coordinator**
   - Replace `copyAsImageObserver` with `shareAsPDFObserver`
   - On notification → call `shareAsPDF()`

### Files Changed

- `MarkdownPreviewView.swift` — Remove copyAsImage, add shareAsPDF
- `MarkjasonApp.swift` — Replace menu item label, swap notification name
- Notification extension file — Replace `.copyPreviewAsImage` with `.sharePreviewAsPDF`

3 files. No new dependencies.
