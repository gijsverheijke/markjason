import AppKit
import Markdown

/// Renders markdown tables with proper column widths and alignment.
/// Uses box-drawing characters for a polished look.
final class TableRenderer {
    static let shared = TableRenderer()

    private let pool: ResourcePool

    /// Column alignment extracted from markdown table.
    enum ColumnAlignment {
        case left
        case center
        case right
    }

    /// Represents a parsed table ready for rendering.
    struct ParsedTable {
        var headers: [String]
        var rows: [[String]]
        var alignments: [ColumnAlignment]
        var columnWidths: [Int]
    }

    private init(pool: ResourcePool = .shared) {
        self.pool = pool
    }
    
    // MARK: - Visual Width Calculation
    
    /// Calculate the visual/display width of a string in monospace terminal.
    /// Iterates grapheme clusters so composed emoji (ZWJ sequences like 👨‍👩‍👧‍👦)
    /// are correctly counted as a single 2-column glyph.
    private func visualWidth(_ text: String) -> Int {
        var width = 0

        for character in text {
            // Check grapheme cluster properties via its first scalar
            let scalars = character.unicodeScalars
            guard let first = scalars.first else { continue }

            // Composed emoji (including ZWJ sequences) — always 2 columns
            if character.unicodeScalars.count > 1 && first.properties.isEmoji {
                width += 2
            }
            // Single-scalar emoji
            else if first.properties.isEmoji && first.value > 0xFF {
                width += 2
            }
            // East Asian Wide and Fullwidth characters (CJK, etc.)
            else if isEastAsianWide(first) {
                width += 2
            }
            // Control characters
            else if first.value < 0x20 || (first.value >= 0x7F && first.value < 0xA0) {
                width += 0
            }
            // Zero-width characters (often invisible in clipboard-pasted text)
            else if isZeroWidth(first) {
                width += 0
            }
            // Default: 1 column (ASCII and most Unicode)
            else {
                width += 1
            }
        }

        return width
    }
    
    /// Check if a Unicode scalar is zero-width (invisible in rendered text).
    /// These characters are commonly introduced via clipboard paste from web pages,
    /// chat UIs, and terminals, causing table column width miscalculations.
    private func isZeroWidth(_ scalar: Unicode.Scalar) -> Bool {
        let value = scalar.value

        // Zero-width spaces and joiners
        if (0x200B...0x200D).contains(value) { return true } // ZWS, ZWNJ, ZWJ
        if value == 0xFEFF { return true } // BOM / zero-width no-break space

        // Variation selectors
        if (0xFE00...0xFE0F).contains(value) { return true }
        if (0xE0100...0xE01EF).contains(value) { return true }

        // Combining marks (nonspacing marks occupy no width)
        let category = scalar.properties.generalCategory
        if category == .nonspacingMark || category == .enclosingMark { return true }

        // Soft hyphen, word joiner, and other format characters that are invisible
        if value == 0x00AD { return true } // Soft hyphen
        if value == 0x2060 { return true } // Word joiner
        if value == 0x2061 { return true } // Function application
        if value == 0x2062 { return true } // Invisible times
        if value == 0x2063 { return true } // Invisible separator
        if value == 0x2064 { return true } // Invisible plus

        return false
    }

    /// Check if a Unicode scalar is East Asian Wide or Fullwidth
    private func isEastAsianWide(_ scalar: Unicode.Scalar) -> Bool {
        let value = scalar.value
        
        // CJK Unified Ideographs
        if (0x4E00...0x9FFF).contains(value) { return true }
        // CJK Compatibility Ideographs
        if (0xF900...0xFAFF).contains(value) { return true }
        // Hangul Syllables
        if (0xAC00...0xD7A3).contains(value) { return true }
        // CJK Unified Ideographs Extension A
        if (0x3400...0x4DBF).contains(value) { return true }
        // Fullwidth Forms
        if (0xFF01...0xFF60).contains(value) { return true }
        if (0xFFE0...0xFFE6).contains(value) { return true }
        
        // Additional East Asian ranges
        if (0x3000...0x303F).contains(value) { return true } // CJK Symbols and Punctuation
        if (0x3040...0x309F).contains(value) { return true } // Hiragana
        if (0x30A0...0x30FF).contains(value) { return true } // Katakana
        
        return false
    }
    
    /// Word-aware line wrapping for table cells.
    /// Prefers to break at spaces; hard-breaks words that exceed the column width.
    /// Uses visualWidth() for correct CJK/emoji handling.
    private func wrapLines(_ text: String, toVisualWidth maxWidth: Int) -> [String] {
        guard maxWidth > 0 else { return [text] }
        guard visualWidth(text) > maxWidth else { return [text] }

        var lines: [String] = []
        var currentLine = ""
        var currentWidth = 0

        let words = text.components(separatedBy: " ")
        for word in words {
            let wordWidth = visualWidth(word)
            if currentLine.isEmpty {
                if wordWidth > maxWidth {
                    let broken = hardBreak(word, toVisualWidth: maxWidth)
                    lines.append(contentsOf: broken.dropLast())
                    currentLine = broken.last ?? ""
                    currentWidth = visualWidth(currentLine)
                } else {
                    currentLine = word
                    currentWidth = wordWidth
                }
            } else if currentWidth + 1 + wordWidth <= maxWidth {
                currentLine += " " + word
                currentWidth += 1 + wordWidth
            } else {
                lines.append(currentLine)
                if wordWidth > maxWidth {
                    let broken = hardBreak(word, toVisualWidth: maxWidth)
                    lines.append(contentsOf: broken.dropLast())
                    currentLine = broken.last ?? ""
                    currentWidth = visualWidth(currentLine)
                } else {
                    currentLine = word
                    currentWidth = wordWidth
                }
            }
        }

        lines.append(currentLine)
        return lines
    }

    /// Splits a single word into lines of at most maxWidth visual characters.
    private func hardBreak(_ text: String, toVisualWidth maxWidth: Int) -> [String] {
        var lines: [String] = []
        var currentLine = ""
        var currentWidth = 0

        for character in text {
            let charWidth = visualWidth(String(character))
            if currentWidth + charWidth > maxWidth && !currentLine.isEmpty {
                lines.append(currentLine)
                currentLine = String(character)
                currentWidth = charWidth
            } else {
                currentLine.append(character)
                currentWidth += charWidth
            }
        }

        if !currentLine.isEmpty || lines.isEmpty {
            lines.append(currentLine)
        }

        return lines
    }

    // MARK: - Public API

    /// Renders a markdown Table element to an attributed string.
    /// - Parameter availableCharWidth: Total character columns available in the viewport.
    ///   Used to dynamically size columns instead of using a hardcoded constant.
    func render(_ table: Table, sourceLine: Int = 0, availableCharWidth: Int = 95, pool overridePool: ResourcePool? = nil) -> NSAttributedString {
        if let overridePool, overridePool !== self.pool {
            return TableRenderer(pool: overridePool).render(table, sourceLine: sourceLine, availableCharWidth: availableCharWidth)
        }
        let parsed = parseTable(table, availableCharWidth: availableCharWidth)
        return renderParsedTable(parsed, sourceLine: sourceLine)
    }

    // MARK: - Parsing

    private func parseTable(_ table: Table, availableCharWidth: Int) -> ParsedTable {
        var headers: [String] = []
        var rows: [[String]] = []
        var alignments: [ColumnAlignment] = []

        // Extract headers from table head
        let head = table.head
        for cell in head.cells {
            headers.append(extractCellText(cell))
        }

        // Extract alignments
        for alignment in table.columnAlignments {
            alignments.append(convertAlignment(alignment))
        }

        // Ensure alignments array matches header count
        while alignments.count < headers.count {
            alignments.append(.left)
        }

        // Extract body rows
        let body = table.body
        for row in body.rows {
            var rowCells: [String] = []
            for cell in row.cells {
                rowCells.append(extractCellText(cell))
            }
            rows.append(rowCells)
        }

        // Calculate column widths using visual width (handles emoji, CJK, etc.)
        var columnWidths = headers.map { visualWidth($0) }
        for row in rows {
            for (index, cell) in row.enumerated() where index < columnWidths.count {
                columnWidths[index] = max(columnWidths[index], visualWidth(cell))
            }
        }

        // Apply max column width constraint (half the available width per column)
        let maxColumnWidth = availableCharWidth / 2
        columnWidths = columnWidths.map { min($0, maxColumnWidth) }

        // Add minimum width and padding first, then enforce total max
        columnWidths = columnWidths.map { max($0, 3) + 2 } // +2 for padding

        // Check total table width (including borders: columns + 1 border chars)
        let borderOverhead = columnWidths.count + 1
        let totalWidth = columnWidths.reduce(0, +) + borderOverhead
        if totalWidth > availableCharWidth {
            let minColumnWidth = 5 // 2 padding + 3 content minimum
            let availableContent = availableCharWidth - borderOverhead
            let currentContent = columnWidths.reduce(0, +)
            
            // Only scale if we can actually fit (many-column tables may exceed even at minimum)
            if availableContent > columnWidths.count * minColumnWidth {
                let scale = Double(availableContent) / Double(currentContent)
                columnWidths = columnWidths.map { max(Int(Double($0) * scale), minColumnWidth) }
                
                // Re-check: scaling + min floor can overshoot; trim largest columns if needed
                var finalTotal = columnWidths.reduce(0, +)
                while finalTotal > availableContent {
                    if let maxIdx = columnWidths.enumerated().max(by: { $0.element < $1.element })?.offset,
                       columnWidths[maxIdx] > minColumnWidth {
                        columnWidths[maxIdx] -= 1
                        finalTotal -= 1
                    } else {
                        break // All at minimum, can't shrink further
                    }
                }
            } else {
                // Too many columns — use minimum width and accept overflow
                columnWidths = columnWidths.map { _ in minColumnWidth }
            }
        }

        return ParsedTable(headers: headers, rows: rows, alignments: alignments, columnWidths: columnWidths)
    }

    private func convertAlignment(_ alignment: Table.ColumnAlignment?) -> ColumnAlignment {
        switch alignment {
        case .center: return .center
        case .right: return .right
        default: return .left
        }
    }

    private func extractCellText(_ cell: Table.Cell) -> String {
        var text = ""
        for child in cell.children {
            text += extractInlineText(child)
        }
        return text
    }

    private func extractInlineText(_ markup: Markup) -> String {
        switch markup {
        case let text as Markdown.Text:
            return text.string
        case let strong as Strong:
            return strong.children.map { self.extractInlineText($0) }.joined()
        case let emphasis as Emphasis:
            return emphasis.children.map { self.extractInlineText($0) }.joined()
        case let code as InlineCode:
            return code.code
        case let link as Markdown.Link:
            return link.children.map { self.extractInlineText($0) }.joined()
        case _ as SoftBreak:
            return " "
        default:
            if let container = markup as? any InlineContainer {
                return container.inlineChildren.map { self.extractInlineText($0) }.joined()
            }
            return ""
        }
    }

    // MARK: - Rendering

    private func renderParsedTable(_ table: ParsedTable, sourceLine: Int = 0) -> NSAttributedString {
        if pool.isPDF {
            return renderParsedTableForPDF(table, sourceLine: sourceLine)
        }

        let result = NSMutableAttributedString()

        // Top border
        result.append(renderTopBorder(widths: table.columnWidths))

        // Header row
        result.append(renderRow(cells: table.headers, widths: table.columnWidths, alignments: table.alignments, isHeader: true))

        // Header separator
        result.append(renderSeparator(widths: table.columnWidths))

        // Data rows
        for row in table.rows {
            result.append(renderRow(cells: row, widths: table.columnWidths, alignments: table.alignments, isHeader: false))
        }

        // Bottom border
        result.append(renderBottomBorder(widths: table.columnWidths))

        // Add source line number to entire table
        if result.length > 0 {
            result.addAttribute(.sourceLineNumber, value: sourceLine, range: NSRange(location: 0, length: result.length))
        }

        return result
    }

    private func renderTopBorder(widths: [Int]) -> NSAttributedString {
        var line = pool.tableTopLeft
        for (index, width) in widths.enumerated() {
            line += String(repeating: pool.tableHorizontal, count: width)
            if index < widths.count - 1 {
                line += pool.tableTopTee
            }
        }
        line += pool.tableTopRight + "\n"
        return NSAttributedString(string: line, attributes: pool.tableBorderAttributes)
    }

    private func renderBottomBorder(widths: [Int]) -> NSAttributedString {
        var line = pool.tableBottomLeft
        for (index, width) in widths.enumerated() {
            line += String(repeating: pool.tableHorizontal, count: width)
            if index < widths.count - 1 {
                line += pool.tableBottomTee
            }
        }
        line += pool.tableBottomRight + "\n"
        return NSAttributedString(string: line, attributes: pool.tableBorderAttributes)
    }

    private func renderSeparator(widths: [Int]) -> NSAttributedString {
        var line = pool.tableLeftTee
        for (index, width) in widths.enumerated() {
            line += String(repeating: pool.tableHorizontal, count: width)
            if index < widths.count - 1 {
                line += pool.tableCross
            }
        }
        line += pool.tableRightTee + "\n"
        return NSAttributedString(string: line, attributes: pool.tableBorderAttributes)
    }

    private func renderRow(cells: [String], widths: [Int], alignments: [ColumnAlignment], isHeader: Bool) -> NSAttributedString {
        let result = NSMutableAttributedString()
        let cellAttrs = isHeader ? pool.tableHeaderCellAttributes : pool.tableCellAttributes

        // Pre-compute wrapped lines for each cell
        let cellLines: [[String]] = cells.enumerated().map { (index, cell) in
            let columnWidth = index < widths.count ? widths[index] : cell.count + 2
            let contentWidth = max(1, columnWidth - 2)
            return wrapLines(cell, toVisualWidth: contentWidth)
        }
        let maxLines = cellLines.map { $0.count }.max() ?? 1

        for lineIndex in 0..<maxLines {
            result.append(NSAttributedString(string: pool.tableVertical, attributes: pool.tableBorderAttributes))

            for (index, _) in cells.enumerated() {
                let width = index < widths.count ? widths[index] : 3
                let alignment = index < alignments.count ? alignments[index] : .left
                let lineText = lineIndex < cellLines[index].count ? cellLines[index][lineIndex] : ""
                let paddedCell = padCell(lineText, to: width, alignment: alignment)

                if isHeader {
                    var attrs = cellAttrs
                    attrs[.backgroundColor] = pool.tableHeaderBackgroundColor
                    result.append(NSAttributedString(string: paddedCell, attributes: attrs))
                } else {
                    result.append(NSAttributedString(string: paddedCell, attributes: cellAttrs))
                }

                result.append(NSAttributedString(string: pool.tableVertical, attributes: pool.tableBorderAttributes))
            }

            // Pad remaining columns if row has fewer cells than widths
            if cells.count < widths.count {
                for index in cells.count..<widths.count {
                    let width = widths[index]
                    let paddedCell = String(repeating: " ", count: width)
                    result.append(NSAttributedString(string: paddedCell, attributes: cellAttrs))
                    result.append(NSAttributedString(string: pool.tableVertical, attributes: pool.tableBorderAttributes))
                }
            }

            result.append(NSAttributedString(string: "\n", attributes: pool.tableBorderAttributes))
        }

        return result
    }

    private func padCell(_ text: String, to width: Int, alignment: ColumnAlignment) -> String {
        let contentWidth = width - 2 // Account for padding spaces
        let textWidth = visualWidth(text)
        let padding = max(0, contentWidth - textWidth)

        switch alignment {
        case .left:
            return " " + text + String(repeating: " ", count: padding) + " "
        case .right:
            return " " + String(repeating: " ", count: padding) + text + " "
        case .center:
            let leftPad = padding / 2
            let rightPad = padding - leftPad
            return " " + String(repeating: " ", count: leftPad) + text + String(repeating: " ", count: rightPad) + " "
        }
    }

    // MARK: - PDF Table Rendering (clean horizontal-rules-only style)

    private func renderParsedTableForPDF(_ table: ParsedTable, sourceLine: Int = 0) -> NSAttributedString {
        let result = NSMutableAttributedString()

        // Top rule
        result.append(renderHorizontalRule(widths: table.columnWidths))

        // Header row
        result.append(renderPDFRow(cells: table.headers, widths: table.columnWidths, alignments: table.alignments, isHeader: true))

        // Header separator
        result.append(renderHorizontalRule(widths: table.columnWidths))

        // Data rows
        for row in table.rows {
            result.append(renderPDFRow(cells: row, widths: table.columnWidths, alignments: table.alignments, isHeader: false))
        }

        // Bottom rule
        result.append(renderHorizontalRule(widths: table.columnWidths))

        if result.length > 0 {
            result.addAttribute(.sourceLineNumber, value: sourceLine, range: NSRange(location: 0, length: result.length))
        }

        return result
    }

    private func renderHorizontalRule(widths: [Int]) -> NSAttributedString {
        let totalWidth = widths.reduce(0, +) + max(0, widths.count - 1) * 2
        let line = String(repeating: "─", count: totalWidth) + "\n"
        return NSAttributedString(string: line, attributes: pool.tableBorderAttributes)
    }

    private func renderPDFRow(cells: [String], widths: [Int], alignments: [ColumnAlignment], isHeader: Bool) -> NSAttributedString {
        let result = NSMutableAttributedString()
        let cellAttrs = isHeader ? pool.tableHeaderCellAttributes : pool.tableCellAttributes

        // Pre-compute wrapped lines for each cell
        let cellLines: [[String]] = cells.enumerated().map { (index, cell) in
            let columnWidth = index < widths.count ? widths[index] : cell.count + 2
            let contentWidth = max(1, columnWidth - 2)
            return wrapLines(cell, toVisualWidth: contentWidth)
        }
        let maxLines = cellLines.map { $0.count }.max() ?? 1

        for lineIndex in 0..<maxLines {
            for (index, _) in cells.enumerated() {
                let width = index < widths.count ? widths[index] : 3
                let alignment = index < alignments.count ? alignments[index] : .left
                let lineText = lineIndex < cellLines[index].count ? cellLines[index][lineIndex] : ""
                let paddedCell = padCell(lineText, to: width, alignment: alignment)

                // PDF: skip background color on header (causes per-line stripes in print)
                if isHeader && !pool.isPDF {
                    var attrs = cellAttrs
                    attrs[.backgroundColor] = pool.tableHeaderBackgroundColor
                    result.append(NSAttributedString(string: paddedCell, attributes: attrs))
                } else {
                    result.append(NSAttributedString(string: paddedCell, attributes: cellAttrs))
                }

                // 2-space gap between columns instead of vertical border
                if index < cells.count - 1 {
                    result.append(NSAttributedString(string: "  ", attributes: pool.tableBorderAttributes))
                }
            }

            // Pad remaining columns if row has fewer cells than widths
            if cells.count < widths.count {
                for index in cells.count..<widths.count {
                    result.append(NSAttributedString(string: "  ", attributes: pool.tableBorderAttributes))
                    let width = widths[index]
                    let paddedCell = String(repeating: " ", count: width)
                    result.append(NSAttributedString(string: paddedCell, attributes: cellAttrs))
                }
            }

            result.append(NSAttributedString(string: "\n", attributes: pool.tableBorderAttributes))
        }

        return result
    }
}
