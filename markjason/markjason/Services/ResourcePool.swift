import AppKit

extension NSAttributedString.Key {
    static let isBlockquote = NSAttributedString.Key("isBlockquote")
    static let codeBlockBackground = NSAttributedString.Key("codeBlockBackground")
}

/// Rendering context determines color palette and typography.
enum RenderingContext {
    case screen
    case pdf
}

/// Pre-allocated resources for zero-allocation markdown rendering.
/// Two instances: `.shared` for on-screen dark mode, `.pdf` for print on white paper.
/// Colors and typography designed for calm, focused reading (iA Writer inspired).
final class ResourcePool {
    static let shared = ResourcePool(context: .screen)
    static let pdf = ResourcePool(context: .pdf)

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

    // MARK: - Instance Colors (for callers that apply colors directly)

    let textColor: NSColor
    let inlineCodeColor: NSColor
    let linkColor: NSColor
    let codeBackgroundColor: NSColor
    let checkboxCheckedColor: NSColor
    let checkboxUncheckedColor: NSColor
    let tableHeaderBackgroundColor: NSColor
    let commentColor: NSColor
    let stringColor: NSColor
    let numberColor: NSColor
    let keywordColor: NSColor
    let typeColor: NSColor
    let functionColor: NSColor
    let propertyColor: NSColor
    let isPDF: Bool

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

    // MARK: - Screen Colors (warm, low contrast, easy on eyes)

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

    // MARK: - Print Colors (high contrast on white paper, professional)

    enum PrintColors {
        static let text = NSColor(red: 0.13, green: 0.13, blue: 0.13, alpha: 1)         // Near-black

        // Headings - saturated dark blues for print
        static let h1 = NSColor(red: 0.10, green: 0.29, blue: 0.48, alpha: 1)           // Dark navy
        static let h2 = NSColor(red: 0.12, green: 0.32, blue: 0.53, alpha: 1)
        static let h3 = NSColor(red: 0.14, green: 0.35, blue: 0.59, alpha: 1)
        static let h4 = NSColor(red: 0.17, green: 0.38, blue: 0.64, alpha: 1)
        static let h5 = NSColor(red: 0.19, green: 0.42, blue: 0.70, alpha: 1)
        static let h6 = NSColor(red: 0.21, green: 0.45, blue: 0.75, alpha: 1)

        // Code
        static let code = NSColor(red: 0.13, green: 0.13, blue: 0.13, alpha: 1)         // Near-black (matches body)
        static let codeBackground = NSColor(red: 0.91, green: 0.91, blue: 0.91, alpha: 1) // #e8e8e8
        static let inlineCode = NSColor(red: 0.13, green: 0.13, blue: 0.13, alpha: 1)   // Near-black (matches body)

        // Accents
        static let link = NSColor(red: 0.10, green: 0.32, blue: 0.46, alpha: 1)         // Dark blue
        static let blockquote = NSColor(red: 0.27, green: 0.27, blue: 0.27, alpha: 1)   // Dark gray
        static let blockquoteBorder = NSColor(red: 0.53, green: 0.53, blue: 0.53, alpha: 1)
        static let listBullet = NSColor(red: 0.33, green: 0.33, blue: 0.33, alpha: 1)
        static let checkboxChecked = NSColor(red: 0.20, green: 0.50, blue: 0.22, alpha: 1)
        static let checkboxUnchecked = NSColor(red: 0.33, green: 0.33, blue: 0.33, alpha: 1)
        static let checkedText = NSColor(red: 0.53, green: 0.53, blue: 0.53, alpha: 0.6)
        static let divider = NSColor(red: 0.55, green: 0.55, blue: 0.55, alpha: 1)
        static let tableBorder = NSColor(red: 0.60, green: 0.60, blue: 0.60, alpha: 1)
        static let tableHeaderBackground = NSColor(red: 0.93, green: 0.93, blue: 0.93, alpha: 1)

        // Syntax highlighting - vivid for readability on white
        static let keyword = NSColor(red: 0.64, green: 0.08, blue: 0.08, alpha: 1)      // Dark red
        static let string = NSColor(red: 0.02, green: 0.32, blue: 0.65, alpha: 1)       // Dark blue
        static let comment = NSColor(red: 0.42, green: 0.45, blue: 0.49, alpha: 1)      // Medium gray
        static let number = NSColor(red: 0.60, green: 0.34, blue: 0.00, alpha: 1)       // Dark orange
        static let type = NSColor(red: 0.15, green: 0.50, blue: 0.15, alpha: 1)         // Dark green
        static let function = NSColor(red: 0.47, green: 0.37, blue: 0.15, alpha: 1)     // Dark brown
        static let property = NSColor(red: 0.44, green: 0.26, blue: 0.76, alpha: 1)     // Dark purple

        // Frontmatter
        static let frontmatter = NSColor(red: 0.33, green: 0.33, blue: 0.33, alpha: 1)
        static let frontmatterBorder = NSColor(red: 0.75, green: 0.75, blue: 0.75, alpha: 1)
        static let frontmatterKey = NSColor(red: 0.20, green: 0.20, blue: 0.33, alpha: 1)
    }

    // MARK: - Initialization

    private init(context: RenderingContext) {
        let isPDF = context == .pdf
        self.isPDF = isPDF

        // Font sizes - smaller for A4 print
        let bodySize: CGFloat = isPDF ? 13 : 18
        let monoSize: CGFloat = isPDF ? 10 : 14
        let inlineCodeSize: CGFloat = isPDF ? 12 : 16

        // Fonts - iA Writer Quattro for beautiful reading, with fallbacks
        let quattroRegular = NSFont(name: "iAWriterQuattroS-Regular", size: bodySize) ?? NSFont.systemFont(ofSize: bodySize)
        let quattroBold = NSFont(name: "iAWriterQuattroS-Bold", size: bodySize) ?? NSFont.boldSystemFont(ofSize: bodySize)
        let quattroItalic = NSFont(name: "iAWriterQuattroS-Italic", size: bodySize) ?? {
            let descriptor = quattroRegular.fontDescriptor.withSymbolicTraits(.italic)
            return NSFont(descriptor: descriptor, size: bodySize) ?? quattroRegular
        }()
        let monoRegular = NSFont(name: "iAWriterMonoS-Regular", size: monoSize) ?? NSFont.monospacedSystemFont(ofSize: monoSize, weight: .regular)
        let monoForInline = NSFont(name: "iAWriterMonoS-Regular", size: inlineCodeSize) ?? NSFont.monospacedSystemFont(ofSize: inlineCodeSize, weight: .regular)
        let monoBold = NSFont(name: "iAWriterMonoS-Bold", size: monoSize) ?? NSFont.monospacedSystemFont(ofSize: monoSize, weight: .bold)

        baseFont = quattroRegular
        monoFont = monoRegular
        inlineCodeFont = monoForInline
        boldFont = quattroBold
        italicFont = quattroItalic
        tableHeaderFont = monoBold

        // Heading fonts - clear hierarchy
        let headingSizes: [CGFloat] = isPDF ? [22, 19, 16, 14, 13, 13] : [28, 24, 20, 18, 16, 16]
        headingFonts = Dictionary(uniqueKeysWithValues: (1...6).map { level in
            let size = headingSizes[level - 1]
            return (level, NSFont(name: "iAWriterQuattroS-Bold", size: size) ?? NSFont.boldSystemFont(ofSize: size))
        })

        // Select colors based on context
        let textCol = isPDF ? PrintColors.text : Colors.text
        let h1Col = isPDF ? PrintColors.h1 : Colors.h1
        let h2Col = isPDF ? PrintColors.h2 : Colors.h2
        let h3Col = isPDF ? PrintColors.h3 : Colors.h3
        let h4Col = isPDF ? PrintColors.h4 : Colors.h4
        let h5Col = isPDF ? PrintColors.h5 : Colors.h5
        let h6Col = isPDF ? PrintColors.h6 : Colors.h6
        let codeCol = isPDF ? PrintColors.code : Colors.code
        let codeBgCol = isPDF ? PrintColors.codeBackground : Colors.codeBackground
        let inlineCodeCol = isPDF ? PrintColors.inlineCode : Colors.inlineCode
        let linkCol = isPDF ? PrintColors.link : Colors.link
        let blockquoteCol = isPDF ? PrintColors.blockquote : Colors.blockquote
        let blockquoteBorderCol = isPDF ? PrintColors.blockquoteBorder : Colors.blockquoteBorder
        let listBulletCol = isPDF ? PrintColors.listBullet : Colors.listBullet
        let checkedTextCol = isPDF ? PrintColors.checkedText : Colors.checkedText
        let dividerCol = isPDF ? PrintColors.divider : Colors.divider
        let tableBorderCol = isPDF ? PrintColors.tableBorder : Colors.tableBorder
        let tableHeaderBgCol = isPDF ? PrintColors.tableHeaderBackground : Colors.tableHeaderBackground
        let frontmatterCol = isPDF ? PrintColors.frontmatter : Colors.frontmatter
        let frontmatterBorderCol = isPDF ? PrintColors.frontmatterBorder : Colors.frontmatterBorder
        let frontmatterKeyCol = isPDF ? PrintColors.frontmatterKey : Colors.frontmatterKey

        // Store instance colors for external callers
        textColor = textCol
        inlineCodeColor = inlineCodeCol
        linkColor = linkCol
        codeBackgroundColor = codeBgCol
        checkboxCheckedColor = isPDF ? PrintColors.checkboxChecked : Colors.checkboxChecked
        checkboxUncheckedColor = isPDF ? PrintColors.checkboxUnchecked : Colors.checkboxUnchecked
        tableHeaderBackgroundColor = tableHeaderBgCol
        commentColor = isPDF ? PrintColors.comment : Colors.comment
        stringColor = isPDF ? PrintColors.string : Colors.string
        numberColor = isPDF ? PrintColors.number : Colors.number
        keywordColor = isPDF ? PrintColors.keyword : Colors.keyword
        typeColor = isPDF ? PrintColors.type : Colors.type
        functionColor = isPDF ? PrintColors.function : Colors.function
        propertyColor = isPDF ? PrintColors.property : Colors.property

        // Typography parameters - tighter for print
        let baseLineHeight: CGFloat = isPDF ? 1.45 : 1.65
        let codeLineHeight: CGFloat = isPDF ? 1.25 : 1.5
        let bqLineHeight: CGFloat = isPDF ? 1.4 : 1.6
        let listLineHeight: CGFloat = isPDF ? 1.5 : 1.8
        let headingLineHeight: CGFloat = isPDF ? 1.2 : 1.35
        let paraSpacing: CGFloat = isPDF ? 10 : 14
        let codeSpacing: CGFloat = isPDF ? 10 : 16
        let listSpacing: CGFloat = isPDF ? 7 : 10
        let thematicSpacing: CGFloat = isPDF ? 18 : 24
        let kernBase: CGFloat = isPDF ? 0.1 : 0.3

        // Paragraph styles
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

        baseParagraphStyle = makeStyle(lineHeightMultiple: baseLineHeight, paragraphSpacing: paraSpacing)
        codeBlockParagraphStyle = makeStyle(lineHeightMultiple: codeLineHeight, paragraphSpacing: codeSpacing, spacingBefore: codeSpacing)
        blockquoteParagraphStyle = makeStyle(lineHeightMultiple: bqLineHeight, paragraphSpacing: paraSpacing, spacingBefore: paraSpacing, headIndent: 12)
        listItemParagraphStyle = makeStyle(lineHeightMultiple: listLineHeight, paragraphSpacing: listSpacing)
        thematicBreakParagraphStyle = makeStyle(lineHeightMultiple: baseLineHeight, paragraphSpacing: thematicSpacing, spacingBefore: thematicSpacing)
        tableParagraphStyle = makeStyle(lineHeightMultiple: codeLineHeight)
        frontmatterParagraphStyle = makeStyle(lineHeightMultiple: isPDF ? 1.3 : 1.4, paragraphSpacing: isPDF ? 3 : 4)

        // Heading styles - more space before than after (heading belongs to what follows)
        let headingSpacings: [(CGFloat, CGFloat)] = isPDF ? [
            (24, 10), (20, 9), (17, 7), (14, 6), (12, 5), (10, 5)
        ] : [
            (32, 14), (26, 12), (22, 10), (18, 8), (16, 6), (14, 6)
        ]
        headingParagraphStyles = Dictionary(uniqueKeysWithValues: (1...6).map { level in
            let (before, after) = headingSpacings[level - 1]
            return (level, makeStyle(lineHeightMultiple: headingLineHeight, paragraphSpacing: after, spacingBefore: before))
        })

        // Attribute dictionaries
        baseAttributes = [.font: baseFont, .foregroundColor: textCol, .paragraphStyle: baseParagraphStyle, .kern: kernBase]

        let localHeadingFonts = headingFonts
        let localHeadingParagraphStyles = headingParagraphStyles
        let headingColors: [Int: NSColor] = [
            1: h1Col, 2: h2Col, 3: h3Col,
            4: h4Col, 5: h5Col, 6: h6Col
        ]
        let headingKerns: [Int: CGFloat] = isPDF
            ? [1: -0.2, 2: -0.1, 3: 0.0, 4: 0.0, 5: 0.1, 6: 0.1]
            : [1: -0.3, 2: -0.2, 3: 0.0, 4: 0.1, 5: 0.2, 6: 0.3]
        headingAttributes = Dictionary(uniqueKeysWithValues: (1...6).map { level in
            (level, [.font: localHeadingFonts[level]!, .foregroundColor: headingColors[level]!, .paragraphStyle: localHeadingParagraphStyles[level]!, .kern: headingKerns[level]!] as [NSAttributedString.Key: Any])
        })

        codeBlockAttributes = [.font: monoFont, .foregroundColor: codeCol, .backgroundColor: codeBgCol, .paragraphStyle: codeBlockParagraphStyle]
        inlineCodeAttributes = [.font: inlineCodeFont, .foregroundColor: inlineCodeCol]
        linkAttributes = [.foregroundColor: linkCol, .underlineStyle: NSUnderlineStyle.single.rawValue]
        blockquoteAttributes = [.font: italicFont, .foregroundColor: blockquoteCol, .paragraphStyle: blockquoteParagraphStyle, .kern: kernBase]
        blockquoteIndicatorAttributes = [.font: baseFont, .foregroundColor: blockquoteBorderCol]
        listBulletAttributes = [.font: baseFont, .foregroundColor: listBulletCol, .paragraphStyle: listItemParagraphStyle, .kern: kernBase]
        listItemAttributes = [.font: baseFont, .foregroundColor: textCol, .paragraphStyle: listItemParagraphStyle, .kern: kernBase]
        thematicBreakAttributes = [.font: NSFont.systemFont(ofSize: isPDF ? 11 : 14), .foregroundColor: dividerCol, .paragraphStyle: thematicBreakParagraphStyle]
        tableBorderAttributes = [.font: monoFont, .foregroundColor: tableBorderCol, .paragraphStyle: tableParagraphStyle]
        tableCellAttributes = [.font: monoFont, .foregroundColor: textCol, .paragraphStyle: tableParagraphStyle]
        tableHeaderCellAttributes = [.font: tableHeaderFont, .foregroundColor: textCol, .backgroundColor: tableHeaderBgCol, .paragraphStyle: tableParagraphStyle]

        frontmatterAttributes = [.font: monoFont, .foregroundColor: frontmatterCol, .paragraphStyle: frontmatterParagraphStyle]
        frontmatterKeyAttributes = [.font: monoFont, .foregroundColor: frontmatterKeyCol, .paragraphStyle: frontmatterParagraphStyle]
        frontmatterBorderAttributes = [.font: monoFont, .foregroundColor: frontmatterBorderCol, .paragraphStyle: frontmatterParagraphStyle]
        checkedItemAttributes = [.font: baseFont, .foregroundColor: checkedTextCol, .paragraphStyle: listItemParagraphStyle, .kern: kernBase, .strikethroughStyle: NSUnderlineStyle.single.rawValue, .strikethroughColor: checkedTextCol]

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
