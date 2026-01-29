import AppKit

/// Custom layout manager that draws a continuous vertical border for blockquotes.
/// The border spans all wrapped lines within blockquote ranges, providing a CSS-like appearance.
final class BlockquoteLayoutManager: NSLayoutManager {

    private let borderWidth: CGFloat = 3
    private let borderOffset: CGFloat = 0  // Distance from left edge of text container
    private let topInset: CGFloat = 6  // Trim from top to align with text (accounts for line height multiple)

    override func drawBackground(forGlyphRange glyphsToShow: NSRange, at origin: NSPoint) {
        super.drawBackground(forGlyphRange: glyphsToShow, at: origin)

        guard let textStorage = textStorage,
              let textContainer = textContainers.first else { return }

        // Find all blockquote ranges within the visible glyph range
        let charRange = characterRange(forGlyphRange: glyphsToShow, actualGlyphRange: nil)

        // Collect blockquote ranges
        var blockquoteRanges: [NSRange] = []
        textStorage.enumerateAttribute(.isBlockquote, in: charRange, options: []) { value, range, _ in
            if let isBlockquote = value as? Bool, isBlockquote {
                blockquoteRanges.append(range)
            }
        }

        guard !blockquoteRanges.isEmpty else { return }

        // Set the border color
        ResourcePool.Colors.blockquoteBorder.setFill()

        // Draw border for each blockquote range
        for range in blockquoteRanges {
            drawBorder(forCharacterRange: range, at: origin, in: textContainer)
        }
    }

    private func drawBorder(forCharacterRange charRange: NSRange, at origin: NSPoint, in textContainer: NSTextContainer) {
        let glyphRange = glyphRange(forCharacterRange: charRange, actualCharacterRange: nil)

        // Collect all line fragment rects to find the overall bounds
        var minY: CGFloat = .greatestFiniteMagnitude
        var maxY: CGFloat = 0
        var isFirstLine = true

        enumerateLineFragments(forGlyphRange: glyphRange) { _, usedRect, _, _, _ in
            let top = usedRect.origin.y + (isFirstLine ? self.topInset : 0)
            let bottom = usedRect.origin.y + usedRect.height
            minY = min(minY, top)
            maxY = max(maxY, bottom)
            isFirstLine = false
        }

        guard minY < maxY else { return }

        // Draw one continuous vertical border
        let borderRect = NSRect(
            x: origin.x + self.borderOffset,
            y: origin.y + minY,
            width: self.borderWidth,
            height: maxY - minY
        )
        borderRect.fill()
    }
}
