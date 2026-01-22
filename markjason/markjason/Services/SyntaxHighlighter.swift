import AppKit

/// Lightweight regex-based syntax highlighter (no JavaScriptCore)
class SyntaxHighlighter {
    static let shared = SyntaxHighlighter()

    private init() {}

    func highlight(code: String, language: String) -> NSAttributedString {
        switch language {
        case "json":
            return highlightJSON(code)
        case "markdown":
            return highlightMarkdown(code)
        default:
            return plainText(code)
        }
    }

    func highlightMarkdown(_ code: String) -> NSAttributedString {
        let attributed = NSMutableAttributedString(string: code)
        let fullRange = NSRange(location: 0, length: attributed.length)

        // Base attributes
        attributed.addAttribute(.font, value: monoFont, range: fullRange)
        attributed.addAttribute(.foregroundColor, value: colors.text, range: fullRange)

        // Headings: # ## ### etc
        applyPattern(#"^#{1,6}\s.*$"#, to: attributed, color: colors.heading, options: .anchorsMatchLines)

        // Bold: **text** or __text__
        applyPattern(#"\*\*[^*]+\*\*"#, to: attributed, color: colors.bold)
        applyPattern(#"__[^_]+__"#, to: attributed, color: colors.bold)

        // Italic: *text* or _text_
        applyPattern(#"(?<!\*)\*[^*]+\*(?!\*)"#, to: attributed, color: colors.italic)
        applyPattern(#"(?<!_)_[^_]+_(?!_)"#, to: attributed, color: colors.italic)

        // Code blocks: ```
        applyPattern(#"```[\s\S]*?```"#, to: attributed, color: colors.code)

        // Inline code: `code`
        applyPattern(#"`[^`]+`"#, to: attributed, color: colors.code)

        // Links: [text](url)
        applyPattern(#"\[[^\]]+\]\([^)]+\)"#, to: attributed, color: colors.link)

        // URLs
        applyPattern(#"https?://[^\s]+"#, to: attributed, color: colors.link)

        // Blockquotes: > text
        applyPattern(#"^>\s.*$"#, to: attributed, color: colors.comment, options: .anchorsMatchLines)

        // Lists: - item or * item or 1. item
        applyPattern(#"^[\s]*[-*+]\s"#, to: attributed, color: colors.keyword, options: .anchorsMatchLines)
        applyPattern(#"^[\s]*\d+\.\s"#, to: attributed, color: colors.keyword, options: .anchorsMatchLines)

        return attributed
    }

    func highlightJSON(_ code: String) -> NSAttributedString {
        let attributed = NSMutableAttributedString(string: code)
        let fullRange = NSRange(location: 0, length: attributed.length)

        // Base attributes
        attributed.addAttribute(.font, value: monoFont, range: fullRange)
        attributed.addAttribute(.foregroundColor, value: colors.text, range: fullRange)

        // Strings (keys and values): "..."
        applyPattern(#""[^"\\]*(?:\\.[^"\\]*)*""#, to: attributed, color: colors.string)

        // Keys (strings followed by :)
        applyPattern(#""[^"\\]*(?:\\.[^"\\]*)*"\s*:"#, to: attributed, color: colors.key)

        // Numbers
        applyPattern(#"\b-?\d+\.?\d*(?:[eE][+-]?\d+)?\b"#, to: attributed, color: colors.number)

        // Booleans and null
        applyPattern(#"\b(true|false|null)\b"#, to: attributed, color: colors.keyword)

        // Brackets and braces
        applyPattern(#"[\[\]{}]"#, to: attributed, color: colors.bracket)

        return attributed
    }

    private func plainText(_ code: String) -> NSAttributedString {
        return NSAttributedString(string: code, attributes: [
            .font: monoFont,
            .foregroundColor: colors.text
        ])
    }

    private func applyPattern(_ pattern: String, to attributed: NSMutableAttributedString, color: NSColor, options: NSRegularExpression.Options = []) {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else { return }
        let range = NSRange(location: 0, length: attributed.length)
        regex.enumerateMatches(in: attributed.string, options: [], range: range) { match, _, _ in
            if let matchRange = match?.range {
                attributed.addAttribute(.foregroundColor, value: color, range: matchRange)
            }
        }
    }

    // MARK: - Fonts & Colors

    private var monoFont: NSFont {
        NSFont.monospacedSystemFont(ofSize: 14, weight: .regular)
    }

    private var colors: SyntaxColors {
        SyntaxColors()
    }
}

private struct SyntaxColors {
    let text = NSColor(red: 0.88, green: 0.88, blue: 0.88, alpha: 1)      // #e0e0e0
    let comment = NSColor(red: 0.42, green: 0.45, blue: 0.49, alpha: 1)   // #6a737d
    let keyword = NSColor(red: 0.98, green: 0.47, blue: 0.51, alpha: 1)   // #f97583
    let string = NSColor(red: 0.62, green: 0.80, blue: 1.0, alpha: 1)     // #9ecbff
    let number = NSColor(red: 0.98, green: 0.74, blue: 0.24, alpha: 1)    // #fbbf24
    let key = NSColor(red: 0.38, green: 0.65, blue: 0.98, alpha: 1)       // #60a5fa
    let heading = NSColor(red: 0.38, green: 0.65, blue: 0.98, alpha: 1)   // #60a5fa
    let bold = NSColor(red: 0.88, green: 0.88, blue: 0.88, alpha: 1)      // #e0e0e0
    let italic = NSColor(red: 0.75, green: 0.52, blue: 0.98, alpha: 1)    // #c084fc
    let code = NSColor(red: 0.29, green: 0.85, blue: 0.50, alpha: 1)      // #4ade80
    let link = NSColor(red: 0.29, green: 0.62, blue: 1.0, alpha: 1)       // #4a9eff
    let bracket = NSColor(red: 0.60, green: 0.60, blue: 0.60, alpha: 1)   // #999999
}
