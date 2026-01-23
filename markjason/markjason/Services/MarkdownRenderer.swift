import AppKit
import Markdown

/// High-performance Markdown renderer using Apple's swift-markdown (cmark).
/// Parses in microseconds and caches results for instant re-renders.
final class MarkdownRenderer {
    static let shared = MarkdownRenderer()

    // MARK: - Cache

    private var cache: [Int: NSAttributedString] = [:]
    private let cacheQueue = DispatchQueue(label: "com.markjason.markdown-cache")
    private let maxCacheSize = 50

    private init() {}

    // MARK: - Public API

    /// Renders markdown text to NSAttributedString.
    /// Results are cached for instant re-renders.
    func render(_ markdown: String) -> NSAttributedString {
        let hash = markdown.hashValue

        // Check cache first
        if let cached = cacheQueue.sync(execute: { cache[hash] }) {
            return cached
        }

        // Parse with swift-markdown (cmark under the hood - microsecond parsing)
        let document = Document(parsing: markdown)

        // Walk AST and build attributed string
        var walker = MarkdownWalker()
        walker.visit(document)
        let result = walker.result

        // Cache the result
        cacheQueue.async { [weak self] in
            guard let self = self else { return }
            if self.cache.count > self.maxCacheSize {
                self.cache.removeAll()
            }
            self.cache[hash] = result
        }

        return result
    }

    /// Clears the render cache.
    func clearCache() {
        cacheQueue.async { [weak self] in
            self?.cache.removeAll()
        }
    }

    /// Renders markdown text to SwiftUI AttributedString.
    func renderToAttributedString(_ markdown: String) -> AttributedString {
        AttributedString(render(markdown))
    }
}

// MARK: - AST Walker

/// Walks the Markdown AST and builds an NSAttributedString with proper styling.
private struct MarkdownWalker: MarkupWalker {
    private(set) var result = NSMutableAttributedString()
    private var listDepth = 0
    private var orderedListCounter = 0
    private var isInBlockquote = false

    // MARK: - Cached Static Resources

    private static let baseFont = NSFont.systemFont(ofSize: 15, weight: .regular)
    private static let monoFont = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)

    private static let baseParagraphStyle: NSParagraphStyle = {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 4
        style.paragraphSpacing = 8
        return style
    }()

    private static let baseAttributes: [NSAttributedString.Key: Any] = [
        .font: baseFont,
        .foregroundColor: Colors.text,
        .paragraphStyle: baseParagraphStyle
    ]

    private static let headingFonts: [Int: NSFont] = [
        1: NSFont.systemFont(ofSize: 28, weight: .bold),
        2: NSFont.systemFont(ofSize: 24, weight: .bold),
        3: NSFont.systemFont(ofSize: 20, weight: .semibold),
        4: NSFont.systemFont(ofSize: 18, weight: .semibold),
        5: NSFont.systemFont(ofSize: 16, weight: .medium),
        6: NSFont.systemFont(ofSize: 15, weight: .medium)
    ]

    private static let headingSpacings: [Int: (top: CGFloat, bottom: CGFloat)] = [
        1: (24, 12), 2: (20, 12), 3: (16, 12), 4: (14, 12), 5: (12, 12), 6: (10, 12)
    ]

    // MARK: - Block Elements

    mutating func visitHeading(_ heading: Heading) -> () {
        let level = min(heading.level, 6)
        let spacing = Self.headingSpacings[level] ?? (10, 12)

        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.paragraphSpacingBefore = spacing.top
        paragraphStyle.paragraphSpacing = spacing.bottom

        let attrs: [NSAttributedString.Key: Any] = [
            .font: Self.headingFonts[level] ?? Self.baseFont,
            .foregroundColor: Colors.heading,
            .paragraphStyle: paragraphStyle
        ]

        let headingText = NSMutableAttributedString()
        for child in heading.children {
            headingText.append(renderInlineContent(child, baseAttributes: attrs))
        }

        if result.length > 0 && !result.string.hasSuffix("\n") {
            result.append(NSAttributedString(string: "\n"))
        }
        result.append(headingText)
        result.append(NSAttributedString(string: "\n"))
    }

    mutating func visitParagraph(_ paragraph: Paragraph) -> () {
        if result.length > 0 && !result.string.hasSuffix("\n") {
            result.append(NSAttributedString(string: "\n"))
        }

        var attrs = Self.baseAttributes

        if isInBlockquote {
            attrs[.foregroundColor] = Colors.blockquote
            let paragraphStyle = NSMutableParagraphStyle()
            paragraphStyle.headIndent = 20
            paragraphStyle.firstLineHeadIndent = 20
            paragraphStyle.paragraphSpacing = 4
            attrs[.paragraphStyle] = paragraphStyle
        }

        for child in paragraph.children {
            result.append(renderInlineContent(child, baseAttributes: attrs))
        }
        result.append(NSAttributedString(string: "\n"))
    }

    mutating func visitBlockQuote(_ blockQuote: BlockQuote) -> () {
        isInBlockquote = true

        if result.length > 0 && !result.string.hasSuffix("\n") {
            result.append(NSAttributedString(string: "\n"))
        }

        let indicatorAttrs: [NSAttributedString.Key: Any] = [
            .font: Self.baseFont,
            .foregroundColor: Colors.blockquoteBorder
        ]
        result.append(NSAttributedString(string: "│ ", attributes: indicatorAttrs))

        for child in blockQuote.children {
            visit(child)
        }

        isInBlockquote = false
    }

    mutating func visitCodeBlock(_ codeBlock: CodeBlock) -> () {
        if result.length > 0 && !result.string.hasSuffix("\n") {
            result.append(NSAttributedString(string: "\n"))
        }

        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.paragraphSpacingBefore = 12
        paragraphStyle.paragraphSpacing = 12
        paragraphStyle.headIndent = 12
        paragraphStyle.firstLineHeadIndent = 12
        paragraphStyle.tailIndent = -12

        let attrs: [NSAttributedString.Key: Any] = [
            .font: Self.monoFont,
            .foregroundColor: Colors.code,
            .backgroundColor: Colors.codeBackground,
            .paragraphStyle: paragraphStyle
        ]

        let code = codeBlock.code.trimmingCharacters(in: .newlines)
        result.append(NSAttributedString(string: code + "\n", attributes: attrs))
    }

    mutating func visitUnorderedList(_ unorderedList: UnorderedList) -> () {
        listDepth += 1
        for item in unorderedList.listItems {
            visitListItem(item, ordered: false, index: 0)
        }
        listDepth -= 1

        if listDepth == 0 {
            result.append(NSAttributedString(string: "\n"))
        }
    }

    mutating func visitOrderedList(_ orderedList: OrderedList) -> () {
        listDepth += 1
        orderedListCounter = 0
        for item in orderedList.listItems {
            orderedListCounter += 1
            visitListItem(item, ordered: true, index: orderedListCounter)
        }
        listDepth -= 1

        if listDepth == 0 {
            result.append(NSAttributedString(string: "\n"))
        }
    }

    private mutating func visitListItem(_ item: ListItem, ordered: Bool, index: Int) {
        let indent = String(repeating: "  ", count: listDepth - 1)
        let bullet = ordered ? "\(index). " : "• "

        let bulletAttrs: [NSAttributedString.Key: Any] = [
            .font: Self.baseFont,
            .foregroundColor: Colors.listBullet
        ]

        result.append(NSAttributedString(string: indent + bullet, attributes: bulletAttrs))

        for child in item.children {
            if let paragraph = child as? Paragraph {
                for inlineChild in paragraph.children {
                    result.append(renderInlineContent(inlineChild, baseAttributes: Self.baseAttributes))
                }
            } else {
                visit(child)
            }
        }
        result.append(NSAttributedString(string: "\n"))
    }

    mutating func visitThematicBreak(_ thematicBreak: ThematicBreak) -> () {
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.paragraphSpacingBefore = 12
        paragraphStyle.paragraphSpacing = 12

        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 8),
            .foregroundColor: Colors.divider,
            .paragraphStyle: paragraphStyle
        ]

        if result.length > 0 && !result.string.hasSuffix("\n") {
            result.append(NSAttributedString(string: "\n"))
        }
        result.append(NSAttributedString(string: "────────────────────────────────\n", attributes: attrs))
    }

    // MARK: - Inline Elements

    private func renderInlineContent(_ markup: Markup, baseAttributes: [NSAttributedString.Key: Any]) -> NSAttributedString {
        let result = NSMutableAttributedString()

        switch markup {
        case let text as Markdown.Text:
            result.append(NSAttributedString(string: text.string, attributes: baseAttributes))

        case let strong as Strong:
            var boldAttrs = baseAttributes
            let currentFont = baseAttributes[.font] as? NSFont ?? Self.baseFont
            boldAttrs[.font] = NSFont.systemFont(ofSize: currentFont.pointSize, weight: .bold)
            for child in strong.children {
                result.append(renderInlineContent(child, baseAttributes: boldAttrs))
            }

        case let emphasis as Emphasis:
            var italicAttrs = baseAttributes
            let currentFont = baseAttributes[.font] as? NSFont ?? Self.baseFont
            if let italicFont = NSFontManager.shared.font(
                withFamily: currentFont.familyName ?? "System",
                traits: .italicFontMask,
                weight: 5,
                size: currentFont.pointSize
            ) {
                italicAttrs[.font] = italicFont
            }
            for child in emphasis.children {
                result.append(renderInlineContent(child, baseAttributes: italicAttrs))
            }

        case let inlineCode as InlineCode:
            var codeAttrs = baseAttributes
            codeAttrs[.font] = Self.monoFont
            codeAttrs[.foregroundColor] = Colors.inlineCode
            codeAttrs[.backgroundColor] = Colors.inlineCodeBackground
            result.append(NSAttributedString(string: " " + inlineCode.code + " ", attributes: codeAttrs))

        case let link as Markdown.Link:
            var linkAttrs = baseAttributes
            linkAttrs[.foregroundColor] = Colors.link
            linkAttrs[.underlineStyle] = NSUnderlineStyle.single.rawValue
            if let destination = link.destination, let url = URL(string: destination) {
                linkAttrs[.link] = url
            }
            for child in link.children {
                result.append(renderInlineContent(child, baseAttributes: linkAttrs))
            }

        case let image as Markdown.Image:
            var linkAttrs = baseAttributes
            linkAttrs[.foregroundColor] = Colors.link
            let altText = image.plainText.isEmpty ? "[image]" : "[\(image.plainText)]"
            result.append(NSAttributedString(string: altText, attributes: linkAttrs))

        case _ as SoftBreak:
            result.append(NSAttributedString(string: " ", attributes: baseAttributes))

        case _ as LineBreak:
            result.append(NSAttributedString(string: "\n", attributes: baseAttributes))

        default:
            if let container = markup as? any BlockContainer {
                for child in container.blockChildren {
                    result.append(renderInlineContent(child, baseAttributes: baseAttributes))
                }
            } else if let container = markup as? any InlineContainer {
                for child in container.inlineChildren {
                    result.append(renderInlineContent(child, baseAttributes: baseAttributes))
                }
            }
        }

        return result
    }

    mutating func visitDocument(_ document: Document) -> () {
        for child in document.children {
            visit(child)
        }
    }

    // MARK: - Static Colors (zero allocation)

    private enum Colors {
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
    }
}
