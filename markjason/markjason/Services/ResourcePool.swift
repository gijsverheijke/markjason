import AppKit

extension NSAttributedString.Key {
    static let isBlockquote = NSAttributedString.Key("isBlockquote")
}

/// Pre-allocated resources for zero-allocation markdown rendering.
/// All styles and attributes are created once at startup and shared across renders.
/// Colors and typography designed for calm, focused reading (iA Writer inspired).
final class ResourcePool {
    static let shared = ResourcePool()

    // MARK: - Fonts (iA Writer Quattro for reading)

    let baseFont: NSFont
    let monoFont: NSFont
    let inlineCodeFont: NSFont  // Larger mono for inline code (matches body text better)
    let boldFont: NSFont
    let italicFont: NSFont
    let headingFonts: [Int: NSFont]
    let tableHeaderFont: NSFont

    // MARK: - Paragraph Styles (generous spacing)

    let baseParagraphStyle: NSParagraphStyle
    let headingParagraphStyles: [Int: NSParagraphStyle]
    let codeBlockParagraphStyle: NSParagraphStyle
    let blockquoteParagraphStyle: NSParagraphStyle
    let listItemParagraphStyle: NSParagraphStyle
    let thematicBreakParagraphStyle: NSParagraphStyle
    let tableParagraphStyle: NSParagraphStyle
    let frontmatterParagraphStyle: NSParagraphStyle

    // MARK: - Attribute Dictionaries

    let baseAttributes: [NSAttributedString.Key: Any]
    let headingAttributes: [Int: [NSAttributedString.Key: Any]]
    let codeBlockAttributes: [NSAttributedString.Key: Any]
    let inlineCodeAttributes: [NSAttributedString.Key: Any]
    let linkAttributes: [NSAttributedString.Key: Any]
    let blockquoteAttributes: [NSAttributedString.Key: Any]
    let blockquoteIndicatorAttributes: [NSAttributedString.Key: Any]
    let listBulletAttributes: [NSAttributedString.Key: Any]
    let listItemAttributes: [NSAttributedString.Key: Any]
    let thematicBreakAttributes: [NSAttributedString.Key: Any]
    let tableBorderAttributes: [NSAttributedString.Key: Any]
    let tableCellAttributes: [NSAttributedString.Key: Any]
    let tableHeaderCellAttributes: [NSAttributedString.Key: Any]
    let frontmatterAttributes: [NSAttributedString.Key: Any]
    let frontmatterKeyAttributes: [NSAttributedString.Key: Any]
    let frontmatterBorderAttributes: [NSAttributedString.Key: Any]
    let checkedItemAttributes: [NSAttributedString.Key: Any]

    // MARK: - Pre-allocated Strings

    let newline: NSAttributedString
    let space: NSAttributedString
    let bullet = "• "
    let checkboxChecked = "☑ "
    let checkboxUnchecked = "☐ "
    let thematicBreak = "· · ·"  // Subtle divider
    let blockquoteIndicator = "│ "
    let frontmatterLine = "───────────────────────"  // Box-drawing horizontal line

    // MARK: - Table Box Characters

    let tableVertical = "│"
    let tableHorizontal = "─"
    let tableTopLeft = "┌"
    let tableTopRight = "┐"
    let tableBottomLeft = "└"
    let tableBottomRight = "┘"
    let tableLeftTee = "├"
    let tableRightTee = "┤"
    let tableTopTee = "┬"
    let tableBottomTee = "┴"
    let tableCross = "┼"

    // MARK: - Colors (warm, low contrast, easy on eyes)

    enum Colors {
        // Soft warm gray text - easy on the eyes, slightly muted for calm reading
        static let text = NSColor(red: 0.72, green: 0.70, blue: 0.68, alpha: 1)

        // Headings - blue gradient matching Raw mode for consistency
        // Makes scanning documents much easier
        static let h1 = NSColor(red: 0.45, green: 0.65, blue: 0.90, alpha: 1)    // Bright blue
        static let h2 = NSColor(red: 0.50, green: 0.68, blue: 0.85, alpha: 1)    // Medium blue
        static let h3 = NSColor(red: 0.55, green: 0.70, blue: 0.80, alpha: 1)    // Soft blue
        static let h4 = NSColor(red: 0.58, green: 0.70, blue: 0.78, alpha: 1)    // Muted blue
        static let h5 = NSColor(red: 0.60, green: 0.70, blue: 0.76, alpha: 1)    // Subtle blue
        static let h6 = NSColor(red: 0.62, green: 0.70, blue: 0.74, alpha: 1)    // Faint blue
        
        // Muted accents
        static let code = NSColor(red: 0.70, green: 0.78, blue: 0.65, alpha: 1)  // Soft green
        static let codeBackground = NSColor(red: 0.10, green: 0.09, blue: 0.08, alpha: 1)
        static let inlineCode = NSColor(red: 0.72, green: 0.78, blue: 0.68, alpha: 1)  // Soft olive
        static let inlineCodeBackground = NSColor(red: 0.12, green: 0.11, blue: 0.09, alpha: 1)
        static let link = NSColor(red: 0.55, green: 0.70, blue: 0.82, alpha: 1)  // Soft blue
        static let blockquote = NSColor(red: 0.72, green: 0.70, blue: 0.76, alpha: 1)  // Soft lavender
        static let blockquoteBorder = NSColor(red: 0.40, green: 0.38, blue: 0.44, alpha: 1)  // Matching border
        static let listBullet = NSColor(red: 0.55, green: 0.50, blue: 0.48, alpha: 1)  // Muted warm gray
        static let checkboxChecked = NSColor(red: 0.50, green: 0.68, blue: 0.52, alpha: 1)    // Muted green
        static let checkboxUnchecked = NSColor(red: 0.55, green: 0.50, blue: 0.48, alpha: 1)  // Muted warm gray
        static let checkedText = NSColor(red: 0.50, green: 0.48, blue: 0.46, alpha: 0.6)      // Dimmed text
        static let divider = NSColor(red: 0.30, green: 0.28, blue: 0.26, alpha: 1)
        static let tableBorder = NSColor(red: 0.30, green: 0.28, blue: 0.26, alpha: 1)
        static let tableHeaderBackground = NSColor(red: 0.12, green: 0.11, blue: 0.10, alpha: 1)

        // Syntax highlighting - muted, not distracting
        static let keyword = NSColor(red: 0.82, green: 0.58, blue: 0.58, alpha: 1)
        static let string = NSColor(red: 0.65, green: 0.75, blue: 0.82, alpha: 1)
        static let comment = NSColor(red: 0.45, green: 0.43, blue: 0.40, alpha: 1)
        static let number = NSColor(red: 0.82, green: 0.72, blue: 0.55, alpha: 1)
        static let type = NSColor(red: 0.65, green: 0.78, blue: 0.65, alpha: 1)
        static let function = NSColor(red: 0.60, green: 0.70, blue: 0.82, alpha: 1)
        static let property = NSColor(red: 0.72, green: 0.62, blue: 0.80, alpha: 1)

        // Frontmatter - subtle warm purple-gray
        static let frontmatter = NSColor(red: 0.55, green: 0.53, blue: 0.58, alpha: 1)      // Soft warm purple-gray
        static let frontmatterBorder = NSColor(red: 0.35, green: 0.33, blue: 0.38, alpha: 1) // Subtle border
        static let frontmatterKey = NSColor(red: 0.60, green: 0.55, blue: 0.65, alpha: 1)    // Brighter for keys
    }

    // MARK: - Initialization

    private init() {
        // Fonts - iA Writer Quattro for beautiful reading, with fallbacks
        // 18pt for reading (slightly larger than editing for sustained reading comfort)
        let quattroRegular = NSFont(name: "iAWriterQuattroS-Regular", size: 18) ?? NSFont.systemFont(ofSize: 18)
        let quattroBold = NSFont(name: "iAWriterQuattroS-Bold", size: 18) ?? NSFont.boldSystemFont(ofSize: 18)
        let quattroItalic = NSFont(name: "iAWriterQuattroS-Italic", size: 18) ?? {
            let descriptor = quattroRegular.fontDescriptor.withSymbolicTraits(.italic)
            return NSFont(descriptor: descriptor, size: 18) ?? quattroRegular
        }()
        let monoRegular = NSFont(name: "iAWriterMonoS-Regular", size: 14) ?? NSFont.monospacedSystemFont(ofSize: 14, weight: .regular)
        let monoForInline = NSFont(name: "iAWriterMonoS-Regular", size: 16) ?? NSFont.monospacedSystemFont(ofSize: 16, weight: .regular)
        let monoBold = NSFont(name: "iAWriterMonoS-Bold", size: 14) ?? NSFont.monospacedSystemFont(ofSize: 14, weight: .bold)

        baseFont = quattroRegular
        monoFont = monoRegular
        inlineCodeFont = monoForInline
        boldFont = quattroBold
        italicFont = quattroItalic
        tableHeaderFont = monoBold

        // Heading fonts - clear hierarchy (refined sizes)
        headingFonts = [
            1: NSFont(name: "iAWriterQuattroS-Bold", size: 28) ?? NSFont.boldSystemFont(ofSize: 28),
            2: NSFont(name: "iAWriterQuattroS-Bold", size: 24) ?? NSFont.boldSystemFont(ofSize: 24),
            3: NSFont(name: "iAWriterQuattroS-Bold", size: 20) ?? NSFont.boldSystemFont(ofSize: 20),
            4: NSFont(name: "iAWriterQuattroS-Bold", size: 18) ?? NSFont.boldSystemFont(ofSize: 18),
            5: NSFont(name: "iAWriterQuattroS-Bold", size: 16) ?? NSFont.boldSystemFont(ofSize: 16),
            6: NSFont(name: "iAWriterQuattroS-Bold", size: 16) ?? NSFont.boldSystemFont(ofSize: 16)
        ]

        // Paragraph styles - comfortable reading with consistent vertical rhythm
        // Base unit: ~16px (half of line height with 18pt × 1.8)
        func makeStyle(lineHeightMultiple: CGFloat = 1.65, paragraphSpacing: CGFloat = 0, spacingBefore: CGFloat = 0, headIndent: CGFloat = 0, tailIndent: CGFloat = 0) -> NSParagraphStyle {
            let style = NSMutableParagraphStyle()
            style.lineHeightMultiple = lineHeightMultiple
            style.paragraphSpacing = paragraphSpacing
            style.paragraphSpacingBefore = spacingBefore
            style.headIndent = headIndent
            style.firstLineHeadIndent = headIndent
            style.tailIndent = tailIndent
            return style.copy() as! NSParagraphStyle
        }

        // Paragraphs: ~0.5× line height spacing for clear but not excessive separation
        baseParagraphStyle = makeStyle(paragraphSpacing: 14)
        // Code blocks: symmetric spacing (padding handled via space chars in AttributedStringBuilder)
        codeBlockParagraphStyle = makeStyle(lineHeightMultiple: 1.5, paragraphSpacing: 16, spacingBefore: 16)
        // Blockquotes: similar to paragraphs, with left indent for border + padding
        blockquoteParagraphStyle = makeStyle(lineHeightMultiple: 1.6, paragraphSpacing: 14, spacingBefore: 14, headIndent: 12)
        // Lists: tighter spacing to group items visually (~0.3× line height)
        listItemParagraphStyle = makeStyle(lineHeightMultiple: 1.8, paragraphSpacing: 10)
        // Thematic breaks: clear section divider
        thematicBreakParagraphStyle = makeStyle(paragraphSpacing: 24, spacingBefore: 24)
        tableParagraphStyle = makeStyle(lineHeightMultiple: 1.5)
        // Frontmatter: compact line spacing for metadata
        frontmatterParagraphStyle = makeStyle(lineHeightMultiple: 1.4, paragraphSpacing: 4)

        // Heading styles - more space before than after (heading belongs to what follows)
        // Proportional to heading importance
        let headingSpacings: [(CGFloat, CGFloat)] = [
            (32, 14),  // H1: major section break
            (26, 12),  // H2: clear subsection
            (22, 10),  // H3: topic change
            (18, 8),   // H4: subtle break
            (16, 6),   // H5: minor heading
            (14, 6)    // H6: inline-ish
        ]
        headingParagraphStyles = Dictionary(uniqueKeysWithValues: (1...6).map { level in
            let (before, after) = headingSpacings[level - 1]
            return (level, makeStyle(lineHeightMultiple: 1.35, paragraphSpacing: after, spacingBefore: before))
        })

        // Attribute dictionaries - slightly looser letter-spacing for screen readability
        // iA Writer Quattro is designed for tight spacing in print; 0.3 is subtle but noticeable on screen
        baseAttributes = [.font: baseFont, .foregroundColor: Colors.text, .paragraphStyle: baseParagraphStyle, .kern: 0.3]

        let localHeadingFonts = headingFonts
        let localHeadingParagraphStyles = headingParagraphStyles
        let headingColors: [Int: NSColor] = [
            1: Colors.h1, 2: Colors.h2, 3: Colors.h3,
            4: Colors.h4, 5: Colors.h5, 6: Colors.h6
        ]
        // Heading letter-spacing: tighter for large headers, looser for small
        let headingKerns: [Int: CGFloat] = [1: -0.3, 2: -0.2, 3: 0.0, 4: 0.1, 5: 0.2, 6: 0.3]
        headingAttributes = Dictionary(uniqueKeysWithValues: (1...6).map { level in
            (level, [.font: localHeadingFonts[level]!, .foregroundColor: headingColors[level]!, .paragraphStyle: localHeadingParagraphStyles[level]!, .kern: headingKerns[level]!] as [NSAttributedString.Key: Any])
        })

        codeBlockAttributes = [.font: monoFont, .foregroundColor: Colors.code, .backgroundColor: Colors.codeBackground, .paragraphStyle: codeBlockParagraphStyle]
        // No background - just mono font + color is enough distinction
        inlineCodeAttributes = [.font: inlineCodeFont, .foregroundColor: Colors.inlineCode]
        linkAttributes = [.foregroundColor: Colors.link, .underlineStyle: NSUnderlineStyle.single.rawValue]
        blockquoteAttributes = [.font: italicFont, .foregroundColor: Colors.blockquote, .paragraphStyle: blockquoteParagraphStyle, .kern: 0.3]
        blockquoteIndicatorAttributes = [.font: baseFont, .foregroundColor: Colors.blockquoteBorder]
        listBulletAttributes = [.font: baseFont, .foregroundColor: Colors.listBullet, .paragraphStyle: listItemParagraphStyle, .kern: 0.3]
        listItemAttributes = [.font: baseFont, .foregroundColor: Colors.text, .paragraphStyle: listItemParagraphStyle, .kern: 0.3]
        thematicBreakAttributes = [.font: NSFont.systemFont(ofSize: 14), .foregroundColor: Colors.divider, .paragraphStyle: thematicBreakParagraphStyle]
        tableBorderAttributes = [.font: monoFont, .foregroundColor: Colors.tableBorder, .paragraphStyle: tableParagraphStyle]
        tableCellAttributes = [.font: monoFont, .foregroundColor: Colors.text, .paragraphStyle: tableParagraphStyle]
        tableHeaderCellAttributes = [.font: tableHeaderFont, .foregroundColor: Colors.text, .backgroundColor: Colors.tableHeaderBackground, .paragraphStyle: tableParagraphStyle]

        // Frontmatter attributes - mono font, muted color
        frontmatterAttributes = [.font: monoFont, .foregroundColor: Colors.frontmatter, .paragraphStyle: frontmatterParagraphStyle]
        frontmatterKeyAttributes = [.font: monoFont, .foregroundColor: Colors.frontmatterKey, .paragraphStyle: frontmatterParagraphStyle]
        frontmatterBorderAttributes = [.font: monoFont, .foregroundColor: Colors.frontmatterBorder, .paragraphStyle: frontmatterParagraphStyle]
        checkedItemAttributes = [.font: baseFont, .foregroundColor: Colors.checkedText, .paragraphStyle: listItemParagraphStyle, .kern: 0.3, .strikethroughStyle: NSUnderlineStyle.single.rawValue, .strikethroughColor: Colors.checkedText]

        newline = NSAttributedString(string: "\n", attributes: baseAttributes)
        space = NSAttributedString(string: " ", attributes: baseAttributes)
    }

    // MARK: - Utility

    func italicVariant(of font: NSFont) -> NSFont {
        // Try to get iA Writer italic first
        if let iaItalic = NSFont(name: "iAWriterQuattroS-Italic", size: font.pointSize) {
            return iaItalic
        }
        return NSFontManager.shared.font(withFamily: font.familyName ?? "System", traits: .italicFontMask, weight: 5, size: font.pointSize) ?? font
    }

    func boldVariant(of font: NSFont) -> NSFont {
        // Try to get iA Writer bold first
        if let iaBold = NSFont(name: "iAWriterQuattroS-Bold", size: font.pointSize) {
            return iaBold
        }
        return NSFont.boldSystemFont(ofSize: font.pointSize)
    }

    func numberedMarker(_ number: Int) -> String { "\(number). " }
    func listIndent(depth: Int) -> String { String(repeating: "   ", count: max(0, depth - 1)) }
}
