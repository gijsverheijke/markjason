import AppKit

/// Pre-allocated resources for zero-allocation markdown rendering.
/// All styles and attributes are created once at startup and shared across renders.
final class ResourcePool {
    static let shared = ResourcePool()

    // MARK: - Fonts

    let baseFont: NSFont
    let monoFont: NSFont
    let boldFont: NSFont
    let headingFonts: [Int: NSFont]
    let tableHeaderFont: NSFont

    // MARK: - Paragraph Styles

    let baseParagraphStyle: NSParagraphStyle
    let headingParagraphStyles: [Int: NSParagraphStyle]
    let codeBlockParagraphStyle: NSParagraphStyle
    let blockquoteParagraphStyle: NSParagraphStyle
    let listItemParagraphStyle: NSParagraphStyle
    let thematicBreakParagraphStyle: NSParagraphStyle
    let tableParagraphStyle: NSParagraphStyle

    // MARK: - Attribute Dictionaries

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
    let bullet = "• "
    let thematicBreak = "────────────────────────────────"
    let blockquoteIndicator = "│ "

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

    // MARK: - Colors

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

        // Syntax highlighting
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
        // Fonts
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

        // Paragraph styles
        func makeStyle(lineSpacing: CGFloat = 0, paragraphSpacing: CGFloat = 0, spacingBefore: CGFloat = 0, headIndent: CGFloat = 0, tailIndent: CGFloat = 0) -> NSParagraphStyle {
            let style = NSMutableParagraphStyle()
            style.lineSpacing = lineSpacing
            style.paragraphSpacing = paragraphSpacing
            style.paragraphSpacingBefore = spacingBefore
            style.headIndent = headIndent
            style.firstLineHeadIndent = headIndent
            style.tailIndent = tailIndent
            return style.copy() as! NSParagraphStyle
        }

        baseParagraphStyle = makeStyle(lineSpacing: 4, paragraphSpacing: 8)
        codeBlockParagraphStyle = makeStyle(paragraphSpacing: 12, spacingBefore: 12, headIndent: 12, tailIndent: -12)
        blockquoteParagraphStyle = makeStyle(paragraphSpacing: 4, headIndent: 20)
        listItemParagraphStyle = makeStyle(lineSpacing: 4, paragraphSpacing: 4)
        thematicBreakParagraphStyle = makeStyle(paragraphSpacing: 12, spacingBefore: 12)
        tableParagraphStyle = makeStyle()

        let headingSpacings: [(CGFloat, CGFloat)] = [(24, 12), (20, 12), (16, 12), (14, 12), (12, 12), (10, 12)]
        headingParagraphStyles = Dictionary(uniqueKeysWithValues: (1...6).map { level in
            let (before, after) = headingSpacings[level - 1]
            return (level, makeStyle(paragraphSpacing: after, spacingBefore: before))
        })

        // Attribute dictionaries
        baseAttributes = [.font: baseFont, .foregroundColor: Colors.text, .paragraphStyle: baseParagraphStyle]

        // Capture local references to avoid 'self' capture in closure during init
        let localHeadingFonts = headingFonts
        let localHeadingParagraphStyles = headingParagraphStyles
        headingAttributes = Dictionary(uniqueKeysWithValues: (1...6).map { level in
            (level, [.font: localHeadingFonts[level]!, .foregroundColor: Colors.heading, .paragraphStyle: localHeadingParagraphStyles[level]!] as [NSAttributedString.Key: Any])
        })

        codeBlockAttributes = [.font: monoFont, .foregroundColor: Colors.code, .backgroundColor: Colors.codeBackground, .paragraphStyle: codeBlockParagraphStyle]
        inlineCodeAttributes = [.font: monoFont, .foregroundColor: Colors.inlineCode, .backgroundColor: Colors.inlineCodeBackground]
        linkAttributes = [.foregroundColor: Colors.link, .underlineStyle: NSUnderlineStyle.single.rawValue]
        blockquoteAttributes = [.font: baseFont, .foregroundColor: Colors.blockquote, .paragraphStyle: blockquoteParagraphStyle]
        blockquoteIndicatorAttributes = [.font: baseFont, .foregroundColor: Colors.blockquoteBorder]
        listBulletAttributes = [.font: baseFont, .foregroundColor: Colors.listBullet]
        thematicBreakAttributes = [.font: NSFont.systemFont(ofSize: 8), .foregroundColor: Colors.divider, .paragraphStyle: thematicBreakParagraphStyle]
        tableBorderAttributes = [.font: monoFont, .foregroundColor: Colors.tableBorder, .paragraphStyle: tableParagraphStyle]
        tableCellAttributes = [.font: monoFont, .foregroundColor: Colors.text, .paragraphStyle: tableParagraphStyle]
        tableHeaderCellAttributes = [.font: tableHeaderFont, .foregroundColor: Colors.text, .backgroundColor: Colors.tableHeaderBackground, .paragraphStyle: tableParagraphStyle]

        newline = NSAttributedString(string: "\n", attributes: baseAttributes)
        space = NSAttributedString(string: " ", attributes: baseAttributes)
    }

    // MARK: - Utility

    func italicVariant(of font: NSFont) -> NSFont {
        NSFontManager.shared.font(withFamily: font.familyName ?? "System", traits: .italicFontMask, weight: 5, size: font.pointSize) ?? font
    }

    func boldVariant(of font: NSFont) -> NSFont {
        NSFont.systemFont(ofSize: font.pointSize, weight: .bold)
    }

    func numberedMarker(_ number: Int) -> String { "\(number). " }
    func listIndent(depth: Int) -> String { String(repeating: "  ", count: max(0, depth - 1)) }
}
