import AppKit

enum PDFExporter {
    private static let pdfPageSize = NSSize(width: 595, height: 842)
    private static let pdfPageMargin: CGFloat = 62.5
    private static let pdfPrintableWidth = pdfPageSize.width - (pdfPageMargin * 2)

    /// Render markdown to PDF. Returns a temporary file URL.
    /// Rendering happens off the main thread; PDF creation requires the main thread.
    static func createPDF(markdown: String, documentTitle: String) async throws -> URL {
        let archivedData = try archiveRenderedMarkdown(markdown)

        return try await MainActor.run {
            let rendered = try unarchiveRenderedMarkdown(archivedData)
            return try exportPDF(rendered: rendered, documentTitle: documentTitle)
        }
    }

    private static func archiveRenderedMarkdown(_ markdown: String) throws -> Data {
        let rendered = MarkdownRenderer.shared.renderForPDF(markdown)
        return try NSKeyedArchiver.archivedData(withRootObject: rendered, requiringSecureCoding: true)
    }

    private static func unarchiveRenderedMarkdown(_ data: Data) throws -> NSAttributedString {
        guard let rendered = try NSKeyedUnarchiver.unarchivedObject(ofClass: NSAttributedString.self, from: data) else {
            throw CocoaError(.coderReadCorrupt)
        }
        return rendered
    }

    @MainActor
    private static func exportPDF(rendered: NSAttributedString, documentTitle: String) throws -> URL {
        let tempURL = makeTemporaryPDFURL(documentTitle: documentTitle)

        let printInfo = NSPrintInfo()
        printInfo.paperSize = pdfPageSize
        printInfo.leftMargin = pdfPageMargin
        printInfo.rightMargin = pdfPageMargin
        printInfo.topMargin = pdfPageMargin
        printInfo.bottomMargin = pdfPageMargin
        printInfo.horizontalPagination = .fit
        printInfo.verticalPagination = .automatic
        printInfo.isHorizontallyCentered = false
        printInfo.isVerticallyCentered = false
        printInfo.jobDisposition = .save
        printInfo.dictionary()[NSPrintInfo.AttributeKey.jobSavingURL] = tempURL

        let didExport = autoreleasepool { () -> Bool in
            let offscreen = PDFTextView(frame: NSRect(x: 0, y: 0, width: pdfPrintableWidth, height: 1))
            offscreen.minSize = NSSize(width: pdfPrintableWidth, height: 0)
            offscreen.maxSize = NSSize(width: pdfPrintableWidth, height: CGFloat.greatestFiniteMagnitude)
            offscreen.isVerticallyResizable = true
            offscreen.isHorizontallyResizable = false
            offscreen.drawsBackground = true
            offscreen.backgroundColor = .white
            offscreen.textContainerInset = .zero
            offscreen.textContainer?.containerSize = NSSize(
                width: pdfPrintableWidth,
                height: CGFloat.greatestFiniteMagnitude
            )
            offscreen.textContainer?.widthTracksTextView = true
            offscreen.textContainer?.heightTracksTextView = false
            offscreen.textStorage?.setAttributedString(rendered)

            // Scan for code block background ranges marked by AttributedStringBuilder
            var codeBlockRanges: [(NSRange, NSColor)] = []
            let fullRange = NSRange(location: 0, length: rendered.length)
            rendered.enumerateAttribute(.codeBlockBackground, in: fullRange, options: []) { value, range, _ in
                if let color = value as? NSColor {
                    codeBlockRanges.append((range, color))
                }
            }
            offscreen.codeBlockRanges = codeBlockRanges

            offscreen.sizeToFit()

            let operation = NSPrintOperation(view: offscreen, printInfo: printInfo)
            operation.showsPrintPanel = false
            operation.showsProgressPanel = false
            return operation.run()
        }

        guard didExport, FileManager.default.fileExists(atPath: tempURL.path) else {
            throw CocoaError(.fileWriteUnknown)
        }

        return tempURL
    }

    private static func makeTemporaryPDFURL(documentTitle: String) -> URL {
        let safeTitle = sanitizedFilename(documentTitle)
        let uniqueSuffix = String(UUID().uuidString.prefix(8))
        return FileManager.default.temporaryDirectory
            .appendingPathComponent("\(safeTitle)-\(uniqueSuffix)")
            .appendingPathExtension("pdf")
    }

    private static func sanitizedFilename(_ filename: String) -> String {
        let invalidCharacters = CharacterSet(charactersIn: "/:\\\n\r\t")
            .union(.controlCharacters)
        let cleaned = filename
            .components(separatedBy: invalidCharacters)
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return cleaned.isEmpty ? "document" : cleaned
    }
}

/// NSTextView subclass that draws code block backgrounds as continuous rectangles.
/// Used only for PDF export — NSTextBlock.backgroundColor and .backgroundColor both
/// fail to render in NSPrintOperation output.
class PDFTextView: NSTextView {
    var codeBlockRanges: [(NSRange, NSColor)] = []

    override func drawPageBorder(with borderSize: NSSize) {
        let footerY: CGFloat = 20
        let iconSize: CGFloat = 14
        let leftMargin: CGFloat = 62.5

        if let appIcon = NSImage(named: "AppIcon") {
            let iconRect = NSRect(x: leftMargin, y: footerY - iconSize + 2, width: iconSize, height: iconSize)
            appIcon.draw(in: iconRect, from: .zero, operation: .sourceOver, fraction: 0.5)
        }

        let footerText = "Created with markjason"
        let footerAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 8.5, weight: .regular),
            .foregroundColor: NSColor(red: 0.55, green: 0.55, blue: 0.55, alpha: 1)
        ]
        let textPoint = NSPoint(x: leftMargin + iconSize + 4, y: footerY - 10)
        footerText.draw(at: textPoint, withAttributes: footerAttrs)
    }

    override func draw(_ rect: NSRect) {
        guard let layoutManager = self.layoutManager,
              let textContainer = self.textContainer else {
            super.draw(rect)
            return
        }
        for (range, color) in codeBlockRanges {
            let glyphRange = layoutManager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            let boundingRect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: textContainer)
            let bgRect = NSRect(
                x: 0,
                y: boundingRect.origin.y - 6,
                width: textContainer.containerSize.width,
                height: boundingRect.size.height + 12
            )
            color.setFill()
            bgRect.fill()
        }
        super.draw(rect)
    }
}
