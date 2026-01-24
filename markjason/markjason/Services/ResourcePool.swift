import AppKit

/// Pre-allocated resources for zero-allocation markdown rendering.
/// All styles and attributes are created once at startup and shared across renders.
/// Colors and typography designed for calm, focused reading (iA Writer inspired).
final class ResourcePool {
    static let shared = ResourcePool()

    // MARK: - Fonts (iA Writer Quattro for reading)

    let baseFont: NSFont
    let monoFont: NSFont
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
    let thematicBreak = "· · ·"  // Subtle divider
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

    // MARK: - Colors (warm, low contrast, easy on eyes)

    enum Colors {
        // Warm off-white text - not harsh
        static let text = NSColor(red: 0.91, green: 0.89, blue: 0.87, alpha: 1)
        static let heading = NSColor(red: 0.93, green: 0.91, blue: 0.88, alpha: 1)
        
        // Muted accents
        static let code = NSColor(red: 0.70, green: 0.78, blue: 0.65, alpha: 1)  // Soft green
        static let codeBackground = NSColor(red: 0.10, green: 0.09, blue: 0.08, alpha: 1)
        static let inlineCode = NSColor(red: 0.75, green: 0.72, blue: 0.68, alpha: 1)
        static let inlineCodeBackground = NSColor(red: 0.14, green: 0.13, blue: 0.11, alpha: 1)
        static let link = NSColor(red: 0.55, green: 0.70, blue: 0.82, alpha: 1)  // Soft blue
        static let blockquote = NSColor(red: 0.60, green: 0.58, blue: 0.55, alpha: 1)
        static let blockquoteBorder = NSColor(red: 0.35, green: 0.33, blue: 0.30, alpha: 1)
        static let listBullet = NSColor(red: 0.45, green: 0.43, blue: 0.40, alpha: 1)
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
    }

    // MARK: - Initialization

    private init() {
        // Fonts - iA Writer Quattro for beautiful reading, with fallbacks
        let quattroRegular = NSFont(name: "iAWriterQuattroS-Regular", size: 17) ?? NSFont.systemFont(ofSize: 17)
        let quattroBold = NSFont(name: "iAWriterQuattroS-Bold", size: 17) ?? NSFont.boldSystemFont(ofSize: 17)
        let quattroItalic = NSFont(name: "iAWriterQuattroS-Italic", size: 17) ?? {
            let descriptor = quattroRegular.fontDescriptor.withSymbolicTraits(.italic)
            return NSFont(descriptor: descriptor, size: 17) ?? quattroRegular
        }()
        let monoRegular = NSFont(name: "iAWriterMonoS-Regular", size: 14) ?? NSFont.monospacedSystemFont(ofSize: 14, weight: .regular)
        let monoBold = NSFont(name: "iAWriterMonoS-Bold", size: 14) ?? NSFont.monospacedSystemFont(ofSize: 14, weight: .bold)
        
        baseFont = quattroRegular
        monoFont = monoRegular
        boldFont = quattroBold
        italicFont = quattroItalic
        tableHeaderFont = monoBold

        // Heading fonts - clear hierarchy
        headingFonts = [
            1: NSFont(name: "iAWriterQuattroS-Bold", size: 32) ?? NSFont.boldSystemFont(ofSize: 32),
            2: NSFont(name: "iAWriterQuattroS-Bold", size: 26) ?? NSFont.boldSystemFont(ofSize: 26),
            3: NSFont(name: "iAWriterQuattroS-Bold", size: 22) ?? NSFont.boldSystemFont(ofSize: 22),
            4: NSFont(name: "iAWriterQuattroS-Bold", size: 19) ?? NSFont.boldSystemFont(ofSize: 19),
            5: NSFont(name: "iAWriterQuattroS-Bold", size: 17) ?? NSFont.boldSystemFont(ofSize: 17),
            6: NSFont(name: "iAWriterQuattroS-Bold", size: 17) ?? NSFont.boldSystemFont(ofSize: 17)
        ]

        // Paragraph styles - generous line height and spacing
        func makeStyle(lineHeightMultiple: CGFloat = 1.6, paragraphSpacing: CGFloat = 0, spacingBefore: CGFloat = 0, headIndent: CGFloat = 0, tailIndent: CGFloat = 0) -> NSParagraphStyle {
            let style = NSMutableParagraphStyle()
            style.lineHeightMultiple = lineHeightMultiple
            style.paragraphSpacing = paragraphSpacing
            style.paragraphSpacingBefore = spacingBefore
            style.headIndent = headIndent
            style.firstLineHeadIndent = headIndent
            style.tailIndent = tailIndent
            return style.copy() as! NSParagraphStyle
        }

        baseParagraphStyle = makeStyle(paragraphSpacing: 12)
        codeBlockParagraphStyle = makeStyle(lineHeightMultiple: 1.5, paragraphSpacing: 16, spacingBefore: 16, headIndent: 16, tailIndent: -16)
        blockquoteParagraphStyle = makeStyle(paragraphSpacing: 8, headIndent: 24)
        listItemParagraphStyle = makeStyle(paragraphSpacing: 6)
        thematicBreakParagraphStyle = makeStyle(paragraphSpacing: 24, spacingBefore: 24)
        tableParagraphStyle = makeStyle(lineHeightMultiple: 1.4)

        // Heading styles - generous vertical rhythm
        let headingSpacings: [(CGFloat, CGFloat)] = [(32, 16), (28, 14), (24, 12), (20, 12), (16, 12), (14, 12)]
        headingParagraphStyles = Dictionary(uniqueKeysWithValues: (1...6).map { level in
            let (before, after) = headingSpacings[level - 1]
            return (level, makeStyle(lineHeightMultiple: 1.3, paragraphSpacing: after, spacingBefore: before))
        })

        // Attribute dictionaries
        baseAttributes = [.font: baseFont, .foregroundColor: Colors.text, .paragraphStyle: baseParagraphStyle]

        let localHeadingFonts = headingFonts
        let localHeadingParagraphStyles = headingParagraphStyles
        headingAttributes = Dictionary(uniqueKeysWithValues: (1...6).map { level in
            (level, [.font: localHeadingFonts[level]!, .foregroundColor: Colors.heading, .paragraphStyle: localHeadingParagraphStyles[level]!] as [NSAttributedString.Key: Any])
        })

        codeBlockAttributes = [.font: monoFont, .foregroundColor: Colors.code, .backgroundColor: Colors.codeBackground, .paragraphStyle: codeBlockParagraphStyle]
        inlineCodeAttributes = [.font: monoFont, .foregroundColor: Colors.inlineCode, .backgroundColor: Colors.inlineCodeBackground]
        linkAttributes = [.foregroundColor: Colors.link, .underlineStyle: NSUnderlineStyle.single.rawValue]
        blockquoteAttributes = [.font: italicFont, .foregroundColor: Colors.blockquote, .paragraphStyle: blockquoteParagraphStyle]
        blockquoteIndicatorAttributes = [.font: baseFont, .foregroundColor: Colors.blockquoteBorder]
        listBulletAttributes = [.font: baseFont, .foregroundColor: Colors.listBullet]
        thematicBreakAttributes = [.font: NSFont.systemFont(ofSize: 14), .foregroundColor: Colors.divider, .paragraphStyle: thematicBreakParagraphStyle]
        tableBorderAttributes = [.font: monoFont, .foregroundColor: Colors.tableBorder, .paragraphStyle: tableParagraphStyle]
        tableCellAttributes = [.font: monoFont, .foregroundColor: Colors.text, .paragraphStyle: tableParagraphStyle]
        tableHeaderCellAttributes = [.font: tableHeaderFont, .foregroundColor: Colors.text, .backgroundColor: Colors.tableHeaderBackground, .paragraphStyle: tableParagraphStyle]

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
