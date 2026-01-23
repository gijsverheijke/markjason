import AppKit
import Markdown

/// Renders markdown tables with proper column widths and alignment.
/// Uses box-drawing characters for a polished look.
final class TableRenderer {
    static let shared = TableRenderer()

    private let pool = ResourcePool.shared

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

    private init() {}

    // MARK: - Public API

    /// Renders a markdown Table element to an attributed string.
    func render(_ table: Table, sourceLine: Int = 0) -> NSAttributedString {
        let parsed = parseTable(table)
        return renderParsedTable(parsed, sourceLine: sourceLine)
    }

    // MARK: - Parsing

    private func parseTable(_ table: Table) -> ParsedTable {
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

        // Calculate column widths (including padding)
        var columnWidths = headers.map { $0.count }
        for row in rows {
            for (index, cell) in row.enumerated() where index < columnWidths.count {
                columnWidths[index] = max(columnWidths[index], cell.count)
            }
        }

        // Add minimum width and padding
        columnWidths = columnWidths.map { max($0, 3) + 2 } // +2 for padding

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

        result.append(NSAttributedString(string: pool.tableVertical, attributes: pool.tableBorderAttributes))

        for (index, cell) in cells.enumerated() {
            let width = index < widths.count ? widths[index] : cell.count + 2
            let alignment = index < alignments.count ? alignments[index] : .left
            let paddedCell = padCell(cell, to: width, alignment: alignment)

            // Apply header background if needed
            if isHeader {
                var attrs = cellAttrs
                attrs[.backgroundColor] = ResourcePool.Colors.tableHeaderBackground
                result.append(NSAttributedString(string: paddedCell, attributes: attrs))
            } else {
                result.append(NSAttributedString(string: paddedCell, attributes: cellAttrs))
            }

            result.append(NSAttributedString(string: pool.tableVertical, attributes: pool.tableBorderAttributes))
        }

        // Pad remaining columns if row has fewer cells
        if cells.count < widths.count {
            for index in cells.count..<widths.count {
                let width = widths[index]
                let paddedCell = String(repeating: " ", count: width)
                result.append(NSAttributedString(string: paddedCell, attributes: cellAttrs))
                result.append(NSAttributedString(string: pool.tableVertical, attributes: pool.tableBorderAttributes))
            }
        }

        result.append(NSAttributedString(string: "\n", attributes: pool.tableBorderAttributes))
        return result
    }

    private func padCell(_ text: String, to width: Int, alignment: ColumnAlignment) -> String {
        let contentWidth = width - 2 // Account for padding spaces
        let textLength = text.count

        if textLength >= contentWidth {
            return " " + String(text.prefix(contentWidth)) + " "
        }

        let padding = contentWidth - textLength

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
}
