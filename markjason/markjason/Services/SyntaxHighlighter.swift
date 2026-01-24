import AppKit

/// Lightweight regex-based syntax highlighter with pre-compiled patterns.
/// Colors are warm and muted for a calm, focused writing experience.
final class SyntaxHighlighter {
    static let shared = SyntaxHighlighter()

    // MARK: - Cached Resources

    private let monoFont: NSFont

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
        // Use iA Writer Mono font
        monoFont = NSFont(name: "iAWriterMonoS-Regular", size: 15) ?? NSFont.monospacedSystemFont(ofSize: 15, weight: .regular)
        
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
        applyRegex(mdListDash, to: attributed, color: Colors.marker)
        applyRegex(mdListNumber, to: attributed, color: Colors.marker)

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

    // MARK: - Shared Colors (warm, muted - iA Writer inspired)

    private enum Colors {
        // Base text - warm off-white
        static let text = NSColor(red: 0.91, green: 0.89, blue: 0.87, alpha: 1)
        
        // Muted syntax colors - easy on eyes
        static let comment = NSColor(red: 0.50, green: 0.48, blue: 0.45, alpha: 1)      // Warm gray
        static let keyword = NSColor(red: 0.78, green: 0.60, blue: 0.58, alpha: 1)      // Muted red/brown
        static let string = NSColor(red: 0.65, green: 0.75, blue: 0.72, alpha: 1)       // Soft teal
        static let number = NSColor(red: 0.82, green: 0.72, blue: 0.55, alpha: 1)       // Warm gold
        static let key = NSColor(red: 0.60, green: 0.70, blue: 0.80, alpha: 1)          // Soft blue
        static let heading = NSColor(red: 0.93, green: 0.91, blue: 0.88, alpha: 1)      // Bright warm white
        static let bold = NSColor(red: 0.93, green: 0.91, blue: 0.88, alpha: 1)         // Same as heading
        static let italic = NSColor(red: 0.72, green: 0.68, blue: 0.78, alpha: 1)       // Soft purple
        static let code = NSColor(red: 0.70, green: 0.78, blue: 0.65, alpha: 1)         // Soft green
        static let link = NSColor(red: 0.55, green: 0.70, blue: 0.82, alpha: 1)         // Soft blue
        static let bracket = NSColor(red: 0.55, green: 0.53, blue: 0.50, alpha: 1)      // Muted gray
        static let marker = NSColor(red: 0.60, green: 0.58, blue: 0.55, alpha: 1)       // List markers
    }
}
