import AppKit
import Markdown

// MARK: - Source Line Attribute

extension NSAttributedString.Key {
    /// Custom attribute to store the source line number from the original markdown.
    /// Used for scroll position sync between raw and rendered views.
    static let sourceLineNumber = NSAttributedString.Key("sourceLineNumber")
}

/// High-performance Markdown renderer using Apple's swift-markdown (cmark).
/// Zero-allocation design with pre-allocated resources, proper LRU caching,
/// syntax-highlighted code blocks, and beautiful table rendering.
final class MarkdownRenderer {
    static let shared = MarkdownRenderer()

    // MARK: - Cache

    private let cache = LRUCache<Int, NSAttributedString>(capacity: 100)

    private init() {}

    // MARK: - Public API

    /// Renders markdown text to NSAttributedString.
    /// Results are cached for instant re-renders.
    func render(_ markdown: String) -> NSAttributedString {
        let hash = markdown.hashValue

        // Check cache first
        if let cached = cache.get(hash) {
            return cached
        }

        // Parse with swift-markdown (cmark under the hood - microsecond parsing)
        let document = Document(parsing: markdown)

        // Walk AST and build attributed string
        var walker = MarkdownWalker()
        walker.visit(document)
        let result = walker.copyResult()

        // Cache the result
        cache.set(hash, value: result)

        return result
    }

    /// Clears the render cache.
    func clearCache() {
        cache.clear()
    }

    /// Renders markdown text to SwiftUI AttributedString.
    func renderToAttributedString(_ markdown: String) -> AttributedString {
        AttributedString(render(markdown))
    }
}

// MARK: - AST Walker

/// Walks the Markdown AST and builds an NSAttributedString with proper styling.
private struct MarkdownWalker: MarkupWalker {
    private let pool = ResourcePool.shared
    private let builder = AttributedStringBuilder()
    private var listDepth = 0
    private var orderedListCounter = 0
    private var isInBlockquote = false

    // MARK: - Result

    func copyResult() -> NSAttributedString {
        builder.copyResult()
    }

    // MARK: - Block Elements

    mutating func visitHeading(_ heading: Heading) -> () {
        let level = min(heading.level, 6)
        let sourceLine = heading.range?.lowerBound.line ?? 0

        builder.ensureNewline()

        // Build heading content with proper attributes including source line
        var attrs = pool.headingAttributes[level] ?? pool.baseAttributes
        attrs[.sourceLineNumber] = sourceLine
        for child in heading.children {
            builder.append(renderInlineContent(child, baseAttributes: attrs))
        }
        builder.appendNewline()
    }

    mutating func visitParagraph(_ paragraph: Paragraph) -> () {
        let sourceLine = paragraph.range?.lowerBound.line ?? 0

        // Don't add leading newline inside blockquotes - the indicator is already there
        if !isInBlockquote {
            builder.ensureNewline()
        }

        var attrs = pool.baseAttributes
        attrs[.sourceLineNumber] = sourceLine

        if isInBlockquote {
            attrs = pool.blockquoteAttributes
            attrs[.sourceLineNumber] = sourceLine
        }

        for child in paragraph.children {
            builder.append(renderInlineContent(child, baseAttributes: attrs, isInBlockquote: isInBlockquote))
        }
        builder.appendNewline()
    }

    mutating func visitBlockQuote(_ blockQuote: BlockQuote) -> () {
        let sourceLine = blockQuote.range?.lowerBound.line ?? 0
        isInBlockquote = true

        builder.ensureNewline()
        var indicatorAttrs = pool.blockquoteIndicatorAttributes
        indicatorAttrs[.sourceLineNumber] = sourceLine
        builder.append(pool.blockquoteIndicator, attributes: indicatorAttrs)

        for child in blockQuote.children {
            visit(child)
        }

        isInBlockquote = false
    }

    mutating func visitCodeBlock(_ codeBlock: CodeBlock) -> () {
        let sourceLine = codeBlock.range?.lowerBound.line ?? 0

        builder.ensureNewline()

        let code = codeBlock.code.trimmingCharacters(in: .newlines)
        let language = codeBlock.language

        builder.appendCodeBlock(code, language: language, sourceLine: sourceLine)
    }

    mutating func visitUnorderedList(_ unorderedList: UnorderedList) -> () {
        listDepth += 1
        for item in unorderedList.listItems {
            visitListItem(item, ordered: false, index: 0)
        }
        listDepth -= 1

        if listDepth == 0 {
            builder.appendNewline()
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
            builder.appendNewline()
        }
    }

    private mutating func visitListItem(_ item: ListItem, ordered: Bool, index: Int) {
        let sourceLine = item.range?.lowerBound.line ?? 0
        builder.appendListMarker(ordered: ordered, index: index, depth: listDepth, sourceLine: sourceLine)

        // Use listItemAttributes for proper list spacing (listItemParagraphStyle)
        var attrs = pool.listItemAttributes
        attrs[.sourceLineNumber] = sourceLine

        let children = Array(item.children)
        for (index, child) in children.enumerated() {
            if let paragraph = child as? Paragraph {
                for inlineChild in paragraph.children {
                    builder.append(renderInlineContent(inlineChild, baseAttributes: attrs))
                }
                // Add newline after paragraph if there are more children (e.g., nested list)
                if index < children.count - 1 {
                    builder.appendNewline()
                }
            } else {
                visit(child)
            }
        }
        builder.appendNewline()
    }

    mutating func visitThematicBreak(_ thematicBreak: ThematicBreak) -> () {
        let sourceLine = thematicBreak.range?.lowerBound.line ?? 0
        builder.appendThematicBreak(sourceLine: sourceLine)
    }

    // MARK: - Table Elements

    mutating func visitTable(_ table: Table) -> () {
        let sourceLine = table.range?.lowerBound.line ?? 0

        builder.ensureNewline()

        // Use TableRenderer for proper table rendering
        let renderedTable = TableRenderer.shared.render(table, sourceLine: sourceLine)
        builder.append(renderedTable)
    }

    // Skip individual table element visits since TableRenderer handles the whole table
    // These empty overrides prevent the walker from descending into table children
    mutating func visitTableHead(_ tableHead: Table.Head) -> () {}
    mutating func visitTableBody(_ tableBody: Table.Body) -> () {}
    mutating func visitTableRow(_ tableRow: Table.Row) -> () {}
    mutating func visitTableCell(_ tableCell: Table.Cell) -> () {}

    // MARK: - Inline Elements

    private func renderInlineContent(_ markup: Markup, baseAttributes: [NSAttributedString.Key: Any], isInBlockquote: Bool = false) -> NSAttributedString {
        let result = NSMutableAttributedString()

        switch markup {
        case let text as Markdown.Text:
            result.append(NSAttributedString(string: text.string, attributes: baseAttributes))

        case let strong as Strong:
            var boldAttrs = baseAttributes
            let currentFont = baseAttributes[.font] as? NSFont ?? pool.baseFont
            boldAttrs[.font] = pool.boldVariant(of: currentFont)
            for child in strong.children {
                result.append(renderInlineContent(child, baseAttributes: boldAttrs, isInBlockquote: isInBlockquote))
            }

        case let emphasis as Emphasis:
            var italicAttrs = baseAttributes
            let currentFont = baseAttributes[.font] as? NSFont ?? pool.baseFont
            italicAttrs[.font] = pool.italicVariant(of: currentFont)
            for child in emphasis.children {
                result.append(renderInlineContent(child, baseAttributes: italicAttrs, isInBlockquote: isInBlockquote))
            }

        case let inlineCode as InlineCode:
            var codeAttrs = baseAttributes
            codeAttrs[.font] = pool.inlineCodeFont
            codeAttrs[.foregroundColor] = ResourcePool.Colors.inlineCode
            // No background, no padding - just mono font + color
            result.append(NSAttributedString(string: inlineCode.code, attributes: codeAttrs))

        case let link as Markdown.Link:
            var linkAttrs = baseAttributes
            linkAttrs[.foregroundColor] = ResourcePool.Colors.link
            linkAttrs[.underlineStyle] = NSUnderlineStyle.single.rawValue
            if let destination = link.destination, let url = URL(string: destination) {
                linkAttrs[.link] = url
            }
            for child in link.children {
                result.append(renderInlineContent(child, baseAttributes: linkAttrs, isInBlockquote: isInBlockquote))
            }

        case let image as Markdown.Image:
            var linkAttrs = baseAttributes
            linkAttrs[.foregroundColor] = ResourcePool.Colors.link
            let altText = image.plainText.isEmpty ? "[image]" : "[\(image.plainText)]"
            result.append(NSAttributedString(string: altText, attributes: linkAttrs))

        case _ as SoftBreak:
            if isInBlockquote {
                // In blockquotes, soft breaks become newlines with the indicator
                result.append(NSAttributedString(string: "\n", attributes: baseAttributes))
                result.append(NSAttributedString(string: "│ ", attributes: pool.blockquoteIndicatorAttributes))
            } else {
                result.append(NSAttributedString(string: " ", attributes: baseAttributes))
            }

        case _ as LineBreak:
            result.append(NSAttributedString(string: "\n", attributes: baseAttributes))

        default:
            if let container = markup as? any BlockContainer {
                for child in container.blockChildren {
                    result.append(renderInlineContent(child, baseAttributes: baseAttributes, isInBlockquote: isInBlockquote))
                }
            } else if let container = markup as? any InlineContainer {
                for child in container.inlineChildren {
                    result.append(renderInlineContent(child, baseAttributes: baseAttributes, isInBlockquote: isInBlockquote))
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
}
