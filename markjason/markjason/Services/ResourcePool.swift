import AppKit

/// Pre-allocated resources for zero-allocation markdown rendering.
/// All styles and attributes are created once at startup and shared across renders.
final class ResourcePool {
    static let shared = ResourcePool()

    // MARK: - Fonts (Immutable, safe to share)

    let baseFont: NSFont
    let monoFont: NSFont
    let boldFont: NSFont
    let headingFonts: [Int: NSFont]
    let tableHeaderFont: NSFont

    // MARK: - Paragraph Styles (Immutable, safe to share)

    let baseParagraphStyle: NSParagraphStyle
    let headingParagraphStyles: [Int: NSParagraphStyle]
    let codeBlockParagraphStyle: NSParagraphStyle
    let blockquoteParagraphStyle: NSParagraphStyle
    let listItemParagraphStyle: NSParagraphStyle
    let thematicBreakParagraphStyle: NSParagraphStyle
    let tableParagraphStyle: NSParagraphStyle

    // MARK: - Attribute Dictionaries (Immutable, safe to share)

    let baseAttributes: [NSAttributedString.Key: Any]
    let headingAttributes: [Int: [NSAttributedString.Key: Any]]
    let codeBlockAttributes: [NSAttributedString.Key: Any]
    let inlineCodeAttributes: [NSAttributedString.Key: Any]
    let linkAttributes: [NSAttributedString.Key: Any]
    let blockquoteAttributes: [NSAttributedString.Key: Any]
    let blockquoteIndicatorAttributes: [NSAttributedString.Key: Any]
    let listBulletAttributes: [NSAttributedString.Key: Any]
    let thematicBreakAttributes: [NSAttributedString.Key: Any]
    let tableBorderAttributes: [NSAttributedString.Key: Any]
    let tableCellAttributes: [NSAttributedString.Key: Any]
    let tableHeaderCellAttributes: [NSAttributedString.Key: Any]

    // MARK: - Pre-allocated Strings

    let newline: NSAttributedString
    let space: NSAttributedString
    let bullet: String = "• "
    let thematicBreak: String = "────────────────────────────────"
    let blockquoteIndicator: String = "│ "

    // MARK: - Table Box Characters

    let tableVertical: String = "│"
    let tableHorizontal: String = "─"
    let tableTopLeft: String = "┌"
    let tableTopRight: String = "┐"
    let tableBottomLeft: String = "└"
    let tableBottomRight: String = "┘"
    let tableLeftTee: String = "├"
    let tableRightTee: String = "┤"
    let tableTopTee: String = "┬"
    let tableBottomTee: String = "┴"
    let tableCross: String = "┼"

    // MARK: - Colors (Static for zero allocation)

    enum Colors {
        static let text = NSColor(red: 0.88, green: 0.88, blue: 0.88, alpha: 1)
        static let heading = NSColor(red: 0.93, green: 0.93, blue: 0.93, alpha: 1)
        static let code = NSColor(red: 0.29, green: 0.85, blue: 0.50, alpha: 1)
        static let codeBackground = NSColor(red: 0.12, green: 0.12, blue: 0.12, alpha: 1)
        static let inlineCode = NSColor(red: 0.29, green: 0.85, blue: 0.50, alpha: 1)
        static let inlineCodeBackground = NSColor(red: 0.15, green: 0.15, blue: 0.15, alpha: 1)
        static let link = NSColor(red: 0.29, green: 0.62, blue: 1.0, alpha: 1)
        static let blockquote = NSColor(red: 0.60, green: 0.65, blue: 0.70, alpha: 1)
        static let blockquoteBorder = NSColor(red: 0.40, green: 0.40, blue: 0.40, alpha: 1)
        static let listBullet = NSColor(red: 0.55, green: 0.55, blue: 0.55, alpha: 1)
        static let divider = NSColor(red: 0.30, green: 0.30, blue: 0.30, alpha: 1)
        static let tableBorder = NSColor(red: 0.40, green: 0.40, blue: 0.40, alpha: 1)
        static let tableHeaderBackground = NSColor(red: 0.15, green: 0.15, blue: 0.15, alpha: 1)

        // Syntax highlighting colors
        static let keyword = NSColor(red: 0.98, green: 0.47, blue: 0.51, alpha: 1)
        static let string = NSColor(red: 0.62, green: 0.80, blue: 1.0, alpha: 1)
        static let comment = NSColor(red: 0.42, green: 0.45, blue: 0.49, alpha: 1)
        static let number = NSColor(red: 0.98, green: 0.74, blue: 0.24, alpha: 1)
        static let type = NSColor(red: 0.29, green: 0.85, blue: 0.50, alpha: 1)
        static let function = NSColor(red: 0.38, green: 0.65, blue: 0.98, alpha: 1)
        static let property = NSColor(red: 0.75, green: 0.52, blue: 0.98, alpha: 1)
    }

    // MARK: - Initialization

    private init() {
        // Initialize fonts
        baseFont = NSFont.systemFont(ofSize: 15, weight: .regular)
        monoFont = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
        boldFont = NSFont.systemFont(ofSize: 15, weight: .bold)
        tableHeaderFont = NSFont.monospacedSystemFont(ofSize: 13, weight: .bold)

        headingFonts = [
            1: NSFont.systemFont(ofSize: 28, weight: .bold),
            2: NSFont.systemFont(ofSize: 24, weight: .bold),
            3: NSFont.systemFont(ofSize: 20, weight: .semibold),
            4: NSFont.systemFont(ofSize: 18, weight: .semibold),
            5: NSFont.systemFont(ofSize: 16, weight: .medium),
            6: NSFont.systemFont(ofSize: 15, weight: .medium)
        ]

        // Initialize paragraph styles
        let baseStyle = NSMutableParagraphStyle()
        baseStyle.lineSpacing = 4
        baseStyle.paragraphSpacing = 8
        baseParagraphStyle = baseStyle.copy() as! NSParagraphStyle

        // Heading paragraph styles with proper spacing
        let headingSpacings: [Int: (top: CGFloat, bottom: CGFloat)] = [
            1: (24, 12), 2: (20, 12), 3: (16, 12), 4: (14, 12), 5: (12, 12), 6: (10, 12)
        ]

        var tempHeadingStyles: [Int: NSParagraphStyle] = [:]
        for level in 1...6 {
            let style = NSMutableParagraphStyle()
            let spacing = headingSpacings[level] ?? (10, 12)
            style.paragraphSpacingBefore = spacing.top
            style.paragraphSpacing = spacing.bottom
            tempHeadingStyles[level] = style.copy() as! NSParagraphStyle
        }
        headingParagraphStyles = tempHeadingStyles

        // Code block paragraph style
        let codeStyle = NSMutableParagraphStyle()
        codeStyle.paragraphSpacingBefore = 12
        codeStyle.paragraphSpacing = 12
        codeStyle.headIndent = 12
        codeStyle.firstLineHeadIndent = 12
        codeStyle.tailIndent = -12
        codeBlockParagraphStyle = codeStyle.copy() as! NSParagraphStyle

        // Blockquote paragraph style
        let quoteStyle = NSMutableParagraphStyle()
        quoteStyle.headIndent = 20
        quoteStyle.firstLineHeadIndent = 20
        quoteStyle.paragraphSpacing = 4
        blockquoteParagraphStyle = quoteStyle.copy() as! NSParagraphStyle

        // List item paragraph style
        let listStyle = NSMutableParagraphStyle()
        listStyle.lineSpacing = 4
        listStyle.paragraphSpacing = 4
        listItemParagraphStyle = listStyle.copy() as! NSParagraphStyle

        // Thematic break paragraph style
        let breakStyle = NSMutableParagraphStyle()
        breakStyle.paragraphSpacingBefore = 12
        breakStyle.paragraphSpacing = 12
        thematicBreakParagraphStyle = breakStyle.copy() as! NSParagraphStyle

        // Table paragraph style
        let tableStyle = NSMutableParagraphStyle()
        tableStyle.lineSpacing = 0
        tableStyle.paragraphSpacing = 0
        tableParagraphStyle = tableStyle.copy() as! NSParagraphStyle

        // Initialize attribute dictionaries
        baseAttributes = [
            .font: baseFont,
            .foregroundColor: Colors.text,
            .paragraphStyle: baseParagraphStyle
        ]

        var tempHeadingAttrs: [Int: [NSAttributedString.Key: Any]] = [:]
        for level in 1...6 {
            tempHeadingAttrs[level] = [
                .font: headingFonts[level]!,
                .foregroundColor: Colors.heading,
                .paragraphStyle: headingParagraphStyles[level]!
            ]
        }
        headingAttributes = tempHeadingAttrs

        codeBlockAttributes = [
            .font: monoFont,
            .foregroundColor: Colors.code,
            .backgroundColor: Colors.codeBackground,
            .paragraphStyle: codeBlockParagraphStyle
        ]

        inlineCodeAttributes = [
            .font: monoFont,
            .foregroundColor: Colors.inlineCode,
            .backgroundColor: Colors.inlineCodeBackground
        ]

        linkAttributes = [
            .foregroundColor: Colors.link,
            .underlineStyle: NSUnderlineStyle.single.rawValue
        ]

        blockquoteAttributes = [
            .font: baseFont,
            .foregroundColor: Colors.blockquote,
            .paragraphStyle: blockquoteParagraphStyle
        ]

        blockquoteIndicatorAttributes = [
            .font: baseFont,
            .foregroundColor: Colors.blockquoteBorder
        ]

        listBulletAttributes = [
            .font: baseFont,
            .foregroundColor: Colors.listBullet
        ]

        thematicBreakAttributes = [
            .font: NSFont.systemFont(ofSize: 8),
            .foregroundColor: Colors.divider,
            .paragraphStyle: thematicBreakParagraphStyle
        ]

        tableBorderAttributes = [
            .font: monoFont,
            .foregroundColor: Colors.tableBorder,
            .paragraphStyle: tableParagraphStyle
        ]

        tableCellAttributes = [
            .font: monoFont,
            .foregroundColor: Colors.text,
            .paragraphStyle: tableParagraphStyle
        ]

        tableHeaderCellAttributes = [
            .font: tableHeaderFont,
            .foregroundColor: Colors.text,
            .backgroundColor: Colors.tableHeaderBackground,
            .paragraphStyle: tableParagraphStyle
        ]

        // Pre-allocated common strings
        newline = NSAttributedString(string: "\n", attributes: baseAttributes)
        space = NSAttributedString(string: " ", attributes: baseAttributes)
    }

    // MARK: - Utility Methods

    /// Returns italic variant of a font, or the original if italic isn't available.
    func italicVariant(of font: NSFont) -> NSFont {
        NSFontManager.shared.font(
            withFamily: font.familyName ?? "System",
            traits: .italicFontMask,
            weight: 5,
            size: font.pointSize
        ) ?? font
    }

    /// Returns bold variant of a font.
    func boldVariant(of font: NSFont) -> NSFont {
        NSFont.systemFont(ofSize: font.pointSize, weight: .bold)
    }

    /// Creates numbered list marker.
    func numberedMarker(_ number: Int) -> String {
        "\(number). "
    }

    /// Creates indentation string for nested lists.
    func listIndent(depth: Int) -> String {
        String(repeating: "  ", count: max(0, depth - 1))
    }
}
