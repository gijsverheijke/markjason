import AppKit
import Markdown

/// Fast block detection for Live Preview mode using swift-markdown.
final class LivePreviewRenderer {
    static let shared = LivePreviewRenderer()

    // MARK: - Cache

    private var blockRangeCache: [Int: [BlockInfo]] = [:]
    private let cacheQueue = DispatchQueue(label: "com.markjason.livepreview-cache")
    private let maxCacheSize = 20

    private init() {}

    // MARK: - Block Detection

    struct BlockInfo {
        let range: NSRange
        let type: BlockType
        let level: Int
    }

    enum BlockType {
        case heading, paragraph, codeBlock, blockquote, listItem, thematicBreak, unknown
    }

    func parseBlocks(in text: String) -> [BlockInfo] {
        let hash = text.hashValue

        if let cached = cacheQueue.sync(execute: { blockRangeCache[hash] }) {
            return cached
        }

        // Build line offset table once for O(1) line lookups
        let lineOffsets = buildLineOffsets(text)
        let document = Document(parsing: text)
        var blocks: [BlockInfo] = []

        for child in document.children {
            if let blockInfo = extractBlockInfo(from: child, lineOffsets: lineOffsets, textLength: text.count) {
                blocks.append(blockInfo)
            }
        }

        cacheQueue.async { [weak self] in
            guard let self else { return }
            if self.blockRangeCache.count > self.maxCacheSize {
                self.blockRangeCache.removeAll()
            }
            self.blockRangeCache[hash] = blocks
        }

        return blocks
    }

    /// Builds array of character offsets for each line start (O(n) once, enables O(1) lookups)
    private func buildLineOffsets(_ text: String) -> [Int] {
        var offsets = [0]
        var offset = 0
        for char in text {
            offset += 1
            if char == "\n" {
                offsets.append(offset)
            }
        }
        return offsets
    }

    private func extractBlockInfo(from markup: any Markup, lineOffsets: [Int], textLength: Int) -> BlockInfo? {
        guard let range = markup.range else { return nil }

        let nsRange = sourceRangeToNSRange(range, lineOffsets: lineOffsets, textLength: textLength)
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
        case _ as UnorderedList, _ as OrderedList:
            return BlockInfo(range: nsRange, type: .listItem, level: 0)
        default:
            return BlockInfo(range: nsRange, type: .unknown, level: 0)
        }
    }

    /// O(1) conversion using pre-computed line offsets
    private func sourceRangeToNSRange(_ range: SourceRange, lineOffsets: [Int], textLength: Int) -> NSRange {
        let startLine = range.lowerBound.line - 1
        let endLine = range.upperBound.line - 1

        let startOffset: Int
        if startLine < lineOffsets.count {
            startOffset = lineOffsets[startLine] + range.lowerBound.column - 1
        } else {
            startOffset = textLength
        }

        let endOffset: Int
        if endLine < lineOffsets.count {
            endOffset = lineOffsets[endLine] + range.upperBound.column - 1
        } else {
            endOffset = textLength
        }

        let location = max(0, min(startOffset, textLength))
        let length = max(0, min(endOffset - startOffset, textLength - location))

        return NSRange(location: location, length: length)
    }

    func findBlockRange(cursorPosition: Int, in text: String) -> NSRange {
        guard !text.isEmpty else { return NSRange(location: 0, length: 0) }

        let blocks = parseBlocks(in: text)

        for block in blocks {
            if block.range.contains(cursorPosition) ||
               cursorPosition == block.range.location + block.range.length {
                return block.range
            }
        }

        return findBlockRangeByLine(cursorPosition: cursorPosition, in: text)
    }

    private func findBlockRangeByLine(cursorPosition: Int, in text: String) -> NSRange {
        let nsText = text as NSString
        let length = nsText.length
        let position = max(0, min(cursorPosition, length))

        var lineStart = position
        while lineStart > 0 && nsText.character(at: lineStart - 1) != 10 {
            lineStart -= 1
        }

        var lineEnd = position
        while lineEnd < length && nsText.character(at: lineEnd) != 10 {
            lineEnd += 1
        }

        return NSRange(location: lineStart, length: lineEnd - lineStart)
    }

    func clearCache() {
        cacheQueue.async { [weak self] in
            self?.blockRangeCache.removeAll()
        }
    }
}

extension NSRange {
    func contains(_ location: Int) -> Bool {
        location >= self.location && location < self.location + self.length
    }
}
