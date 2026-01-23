import AppKit

/// Lightweight regex-based syntax highlighter with pre-compiled patterns
final class SyntaxHighlighter {
    static let shared = SyntaxHighlighter()

    // MARK: - Cached Resources

    private let monoFont = NSFont.monospacedSystemFont(ofSize: 14, weight: .regular)

    // Pre-compiled regex patterns for markdown
    private let mdHeading: NSRegularExpression
    private let mdBoldAsterisk: NSRegularExpression
    private let mdBoldUnderscore: NSRegularExpression
    private let mdItalicAsterisk: NSRegularExpression
    private let mdItalicUnderscore: NSRegularExpression
    private let mdCodeBlock: NSRegularExpression
    private let mdInlineCode: NSRegularExpression
    private let mdLink: NSRegularExpression
    private let mdURL: NSRegularExpression
    private let mdBlockquote: NSRegularExpression
    private let mdListDash: NSRegularExpression
    private let mdListNumber: NSRegularExpression

    // Pre-compiled regex patterns for JSON
    private let jsonString: NSRegularExpression
    private let jsonKey: NSRegularExpression
    private let jsonNumber: NSRegularExpression
    private let jsonKeyword: NSRegularExpression
    private let jsonBracket: NSRegularExpression

    private init() {
        // Pre-compile all markdown patterns
        mdHeading = try! NSRegularExpression(pattern: #"^#{1,6}\s.*$"#, options: .anchorsMatchLines)
        mdBoldAsterisk = try! NSRegularExpression(pattern: #"\*\*[^*]+\*\*"#)
        mdBoldUnderscore = try! NSRegularExpression(pattern: #"__[^_]+__"#)
        mdItalicAsterisk = try! NSRegularExpression(pattern: #"(?<!\*)\*[^*]+\*(?!\*)"#)
        mdItalicUnderscore = try! NSRegularExpression(pattern: #"(?<!_)_[^_]+_(?!_)"#)
        mdCodeBlock = try! NSRegularExpression(pattern: #"```[\s\S]*?```"#)
        mdInlineCode = try! NSRegularExpression(pattern: #"`[^`]+`"#)
        mdLink = try! NSRegularExpression(pattern: #"\[[^\]]+\]\([^)]+\)"#)
        mdURL = try! NSRegularExpression(pattern: #"https?://[^\s]+"#)
        mdBlockquote = try! NSRegularExpression(pattern: #"^>\s.*$"#, options: .anchorsMatchLines)
        mdListDash = try! NSRegularExpression(pattern: #"^[\s]*[-*+]\s"#, options: .anchorsMatchLines)
        mdListNumber = try! NSRegularExpression(pattern: #"^[\s]*\d+\.\s"#, options: .anchorsMatchLines)

        // Pre-compile all JSON patterns
        jsonString = try! NSRegularExpression(pattern: #""[^"\\]*(?:\\.[^"\\]*)*""#)
        jsonKey = try! NSRegularExpression(pattern: #""[^"\\]*(?:\\.[^"\\]*)*"\s*:"#)
        jsonNumber = try! NSRegularExpression(pattern: #"\b-?\d+\.?\d*(?:[eE][+-]?\d+)?\b"#)
        jsonKeyword = try! NSRegularExpression(pattern: #"\b(true|false|null)\b"#)
        jsonBracket = try! NSRegularExpression(pattern: #"[\[\]{}]"#)
    }

    func highlight(code: String, language: String) -> NSAttributedString {
        switch language {
        case "json": return highlightJSON(code)
        case "markdown": return highlightMarkdown(code)
        default: return plainText(code)
        }
    }

    func highlightMarkdown(_ code: String) -> NSAttributedString {
        let attributed = NSMutableAttributedString(string: code)
        let fullRange = NSRange(location: 0, length: attributed.length)

        attributed.addAttribute(.font, value: monoFont, range: fullRange)
        attributed.addAttribute(.foregroundColor, value: Colors.text, range: fullRange)

        applyRegex(mdHeading, to: attributed, color: Colors.heading)
        applyRegex(mdBoldAsterisk, to: attributed, color: Colors.bold)
        applyRegex(mdBoldUnderscore, to: attributed, color: Colors.bold)
        applyRegex(mdItalicAsterisk, to: attributed, color: Colors.italic)
        applyRegex(mdItalicUnderscore, to: attributed, color: Colors.italic)
        applyRegex(mdCodeBlock, to: attributed, color: Colors.code)
        applyRegex(mdInlineCode, to: attributed, color: Colors.code)
        applyRegex(mdLink, to: attributed, color: Colors.link)
        applyRegex(mdURL, to: attributed, color: Colors.link)
        applyRegex(mdBlockquote, to: attributed, color: Colors.comment)
        applyRegex(mdListDash, to: attributed, color: Colors.keyword)
        applyRegex(mdListNumber, to: attributed, color: Colors.keyword)

        return attributed
    }

    func highlightJSON(_ code: String) -> NSAttributedString {
        let attributed = NSMutableAttributedString(string: code)
        let fullRange = NSRange(location: 0, length: attributed.length)

        attributed.addAttribute(.font, value: monoFont, range: fullRange)
        attributed.addAttribute(.foregroundColor, value: Colors.text, range: fullRange)

        applyRegex(jsonString, to: attributed, color: Colors.string)
        applyRegex(jsonKey, to: attributed, color: Colors.key)
        applyRegex(jsonNumber, to: attributed, color: Colors.number)
        applyRegex(jsonKeyword, to: attributed, color: Colors.keyword)
        applyRegex(jsonBracket, to: attributed, color: Colors.bracket)

        return attributed
    }

    private func plainText(_ code: String) -> NSAttributedString {
        NSAttributedString(string: code, attributes: [
            .font: monoFont,
            .foregroundColor: Colors.text
        ])
    }

    private func applyRegex(_ regex: NSRegularExpression, to attributed: NSMutableAttributedString, color: NSColor) {
        let range = NSRange(location: 0, length: attributed.length)
        regex.enumerateMatches(in: attributed.string, range: range) { match, _, _ in
            if let matchRange = match?.range {
                attributed.addAttribute(.foregroundColor, value: color, range: matchRange)
            }
        }
    }

    // MARK: - Shared Colors (static for zero allocation)

    private enum Colors {
        static let text = NSColor(red: 0.88, green: 0.88, blue: 0.88, alpha: 1)
        static let comment = NSColor(red: 0.42, green: 0.45, blue: 0.49, alpha: 1)
        static let keyword = NSColor(red: 0.98, green: 0.47, blue: 0.51, alpha: 1)
        static let string = NSColor(red: 0.62, green: 0.80, blue: 1.0, alpha: 1)
        static let number = NSColor(red: 0.98, green: 0.74, blue: 0.24, alpha: 1)
        static let key = NSColor(red: 0.38, green: 0.65, blue: 0.98, alpha: 1)
        static let heading = NSColor(red: 0.38, green: 0.65, blue: 0.98, alpha: 1)
        static let bold = NSColor(red: 0.88, green: 0.88, blue: 0.88, alpha: 1)
        static let italic = NSColor(red: 0.75, green: 0.52, blue: 0.98, alpha: 1)
        static let code = NSColor(red: 0.29, green: 0.85, blue: 0.50, alpha: 1)
        static let link = NSColor(red: 0.29, green: 0.62, blue: 1.0, alpha: 1)
        static let bracket = NSColor(red: 0.60, green: 0.60, blue: 0.60, alpha: 1)
    }
}
