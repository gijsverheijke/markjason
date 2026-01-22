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

    // MARK: - Styling Constants

    private let colors = RendererColors()

    private var baseFont: NSFont {
        NSFont.systemFont(ofSize: 15, weight: .regular)
    }

    private var monoFont: NSFont {
        NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
    }

    private var baseAttributes: [NSAttributedString.Key: Any] {
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineSpacing = 4
        paragraphStyle.paragraphSpacing = 8
        return [
            .font: baseFont,
            .foregroundColor: colors.text,
            .paragraphStyle: paragraphStyle
        ]
    }

    // MARK: - Block Elements

    mutating func visitHeading(_ heading: Heading) -> () {
        let fontSize: CGFloat
        let weight: NSFont.Weight
        let topSpacing: CGFloat

        switch heading.level {
        case 1:
            fontSize = 28
            weight = .bold
            topSpacing = 24
        case 2:
            fontSize = 24
            weight = .bold
            topSpacing = 20
        case 3:
            fontSize = 20
            weight = .semibold
            topSpacing = 16
        case 4:
            fontSize = 18
            weight = .semibold
            topSpacing = 14
        case 5:
            fontSize = 16
            weight = .medium
            topSpacing = 12
        default:
            fontSize = 15
            weight = .medium
            topSpacing = 10
        }

        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.paragraphSpacingBefore = topSpacing
        paragraphStyle.paragraphSpacing = 12

        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: fontSize, weight: weight),
            .foregroundColor: colors.heading,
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

        var attrs = baseAttributes

        if isInBlockquote {
            attrs[.foregroundColor] = colors.blockquote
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

        // Add visual indicator
        let indicatorAttrs: [NSAttributedString.Key: Any] = [
            .font: baseFont,
            .foregroundColor: colors.blockquoteBorder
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
            .font: monoFont,
            .foregroundColor: colors.code,
            .backgroundColor: colors.codeBackground,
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
            .font: baseFont,
            .foregroundColor: colors.listBullet
        ]

        result.append(NSAttributedString(string: indent + bullet, attributes: bulletAttrs))

        for child in item.children {
            if let paragraph = child as? Paragraph {
                for inlineChild in paragraph.children {
                    result.append(renderInlineContent(inlineChild, baseAttributes: baseAttributes))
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
            .foregroundColor: colors.divider,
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
            let currentFont = baseAttributes[.font] as? NSFont ?? baseFont
            boldAttrs[.font] = NSFont.systemFont(ofSize: currentFont.pointSize, weight: .bold)
            for child in strong.children {
                result.append(renderInlineContent(child, baseAttributes: boldAttrs))
            }

        case let emphasis as Emphasis:
            var italicAttrs = baseAttributes
            let currentFont = baseAttributes[.font] as? NSFont ?? baseFont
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
            codeAttrs[.font] = monoFont
            codeAttrs[.foregroundColor] = colors.inlineCode
            codeAttrs[.backgroundColor] = colors.inlineCodeBackground
            result.append(NSAttributedString(string: " " + inlineCode.code + " ", attributes: codeAttrs))

        case let link as Markdown.Link:
            var linkAttrs = baseAttributes
            linkAttrs[.foregroundColor] = colors.link
            linkAttrs[.underlineStyle] = NSUnderlineStyle.single.rawValue
            if let destination = link.destination, let url = URL(string: destination) {
                linkAttrs[.link] = url
            }
            for child in link.children {
                result.append(renderInlineContent(child, baseAttributes: linkAttrs))
            }

        case let image as Markdown.Image:
            var linkAttrs = baseAttributes
            linkAttrs[.foregroundColor] = colors.link
            let altText = image.plainText.isEmpty ? "[image]" : "[\(image.plainText)]"
            result.append(NSAttributedString(string: altText, attributes: linkAttrs))

        case let softBreak as SoftBreak:
            result.append(NSAttributedString(string: " ", attributes: baseAttributes))

        case let lineBreak as LineBreak:
            result.append(NSAttributedString(string: "\n", attributes: baseAttributes))

        default:
            // For any unhandled markup, try to render children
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

    // MARK: - Skip default traversal for handled elements

    mutating func visitDocument(_ document: Document) -> () {
        for child in document.children {
            visit(child)
        }
    }
}

// MARK: - Colors

private struct RendererColors {
    let text = NSColor(red: 0.88, green: 0.88, blue: 0.88, alpha: 1)           // #e0e0e0
    let heading = NSColor(red: 0.93, green: 0.93, blue: 0.93, alpha: 1)        // #ededed (slightly brighter)
    let code = NSColor(red: 0.29, green: 0.85, blue: 0.50, alpha: 1)           // #4ade80
    let codeBackground = NSColor(red: 0.12, green: 0.12, blue: 0.12, alpha: 1) // Darker background
    let inlineCode = NSColor(red: 0.29, green: 0.85, blue: 0.50, alpha: 1)     // #4ade80
    let inlineCodeBackground = NSColor(red: 0.15, green: 0.15, blue: 0.15, alpha: 1)
    let link = NSColor(red: 0.29, green: 0.62, blue: 1.0, alpha: 1)            // #4a9eff
    let blockquote = NSColor(red: 0.60, green: 0.65, blue: 0.70, alpha: 1)     // Muted gray-blue
    let blockquoteBorder = NSColor(red: 0.40, green: 0.40, blue: 0.40, alpha: 1)
    let listBullet = NSColor(red: 0.55, green: 0.55, blue: 0.55, alpha: 1)     // #8c8c8c
    let divider = NSColor(red: 0.30, green: 0.30, blue: 0.30, alpha: 1)        // #4d4d4d
}
