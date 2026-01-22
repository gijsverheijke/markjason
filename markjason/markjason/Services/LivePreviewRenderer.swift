import AppKit
import Markdown

/// Fast block detection and styling for Live Preview mode using swift-markdown.
/// Parses markdown in microseconds and provides source ranges for styling.
final class LivePreviewRenderer {
    static let shared = LivePreviewRenderer()

    // MARK: - Cache

    private var blockRangeCache: [Int: [BlockInfo]] = [:]
    private let cacheQueue = DispatchQueue(label: "com.markjason.livepreview-cache")
    private let maxCacheSize = 20

    private init() {}

    // MARK: - Block Detection

    /// Information about a parsed markdown block.
    struct BlockInfo {
        let range: NSRange
        let type: BlockType
        let level: Int  // For headings
    }

    enum BlockType {
        case heading
        case paragraph
        case codeBlock
        case blockquote
        case listItem
        case thematicBreak
        case unknown
    }

    /// Parses the markdown and returns block information with source ranges.
    /// Results are cached for instant re-queries.
    func parseBlocks(in text: String) -> [BlockInfo] {
        let hash = text.hashValue

        // Check cache
        if let cached = cacheQueue.sync(execute: { blockRangeCache[hash] }) {
            return cached
        }

        // Parse with swift-markdown
        let document = Document(parsing: text)
        var blocks: [BlockInfo] = []

        // Walk the AST to collect block information
        for child in document.children {
            if let blockInfo = extractBlockInfo(from: child, in: text) {
                blocks.append(blockInfo)
            }
        }

        // Cache results
        cacheQueue.async { [weak self] in
            guard let self = self else { return }
            if self.blockRangeCache.count > self.maxCacheSize {
                self.blockRangeCache.removeAll()
            }
            self.blockRangeCache[hash] = blocks
        }

        return blocks
    }

    private func extractBlockInfo(from markup: any Markup, in text: String) -> BlockInfo? {
        guard let range = markup.range else { return nil }

        let nsRange = sourceRangeToNSRange(range, in: text)
        guard nsRange.location != NSNotFound else { return nil }

        switch markup {
        case let heading as Heading:
            return BlockInfo(range: nsRange, type: .heading, level: heading.level)
        case _ as Paragraph:
            return BlockInfo(range: nsRange, type: .paragraph, level: 0)
        case _ as CodeBlock:
            return BlockInfo(range: nsRange, type: .codeBlock, level: 0)
        case _ as BlockQuote:
            return BlockInfo(range: nsRange, type: .blockquote, level: 0)
        case _ as ThematicBreak:
            return BlockInfo(range: nsRange, type: .thematicBreak, level: 0)
        case let list as UnorderedList:
            // Return each list item separately
            return BlockInfo(range: nsRange, type: .listItem, level: 0)
        case let list as OrderedList:
            return BlockInfo(range: nsRange, type: .listItem, level: 0)
        default:
            return BlockInfo(range: nsRange, type: .unknown, level: 0)
        }
    }

    /// Converts swift-markdown SourceRange to NSRange.
    private func sourceRangeToNSRange(_ range: SourceRange, in text: String) -> NSRange {
        let lines = text.components(separatedBy: "\n")

        // Calculate start offset
        var startOffset = 0
        for i in 0..<(range.lowerBound.line - 1) {
            if i < lines.count {
                startOffset += lines[i].count + 1  // +1 for newline
            }
        }
        startOffset += range.lowerBound.column - 1

        // Calculate end offset
        var endOffset = 0
        for i in 0..<(range.upperBound.line - 1) {
            if i < lines.count {
                endOffset += lines[i].count + 1
            }
        }
        endOffset += range.upperBound.column - 1

        let location = max(0, min(startOffset, text.count))
        let length = max(0, endOffset - startOffset)

        return NSRange(location: location, length: min(length, text.count - location))
    }

    /// Finds the block range containing the cursor position.
    func findBlockRange(cursorPosition: Int, in text: String) -> NSRange {
        guard !text.isEmpty else {
            return NSRange(location: 0, length: 0)
        }

        let blocks = parseBlocks(in: text)

        // Find the block containing the cursor
        for block in blocks {
            if block.range.contains(cursorPosition) ||
               (cursorPosition == block.range.location + block.range.length) {
                return block.range
            }
        }

        // Fallback: find block by line analysis
        return findBlockRangeByLine(cursorPosition: cursorPosition, in: text)
    }

    /// Fallback block detection for edge cases.
    private func findBlockRangeByLine(cursorPosition: Int, in text: String) -> NSRange {
        let nsText = text as NSString
        let length = nsText.length

        // Clamp cursor position
        let position = max(0, min(cursorPosition, length))

        // Find line boundaries
        var lineStart = position
        while lineStart > 0 && nsText.character(at: lineStart - 1) != 10 { // \n
            lineStart -= 1
        }

        var lineEnd = position
        while lineEnd < length && nsText.character(at: lineEnd) != 10 {
            lineEnd += 1
        }

        return NSRange(location: lineStart, length: lineEnd - lineStart)
    }

    /// Clears the block range cache.
    func clearCache() {
        cacheQueue.async { [weak self] in
            self?.blockRangeCache.removeAll()
        }
    }
}

// MARK: - NSRange Extension

extension NSRange {
    func contains(_ location: Int) -> Bool {
        return location >= self.location && location < self.location + self.length
    }
}
