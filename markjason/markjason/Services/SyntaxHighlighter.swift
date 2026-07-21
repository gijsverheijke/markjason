import AppKit

/// Lightweight regex-based syntax highlighter with pre-compiled patterns.
/// Colors are warm and muted for a calm, focused writing experience.
/// Includes LRU cache for repeated highlighting requests.
final class SyntaxHighlighter {
    static let shared = SyntaxHighlighter()

    private static let sizedHighlightersLock = NSLock()
    private static var sizedHighlighters: [Int: SyntaxHighlighter] = [:]

    static func highlight(code: String, language: String, fontSize: CGFloat) -> NSAttributedString {
        let sizeKey = Int((fontSize * 100).rounded())
        let highlighter: SyntaxHighlighter = sizedHighlightersLock.withLock {
            if let existing = sizedHighlighters[sizeKey] {
                return existing
            }
            let created = SyntaxHighlighter(fontSize: fontSize)
            sizedHighlighters[sizeKey] = created
            return created
        }
        return highlighter.highlight(code: code, language: language)
    }

    // MARK: - Cache

    private let cache = LRUCache<Int, NSAttributedString>(capacity: 10)

    // MARK: - Cached Resources

    private let monoFont: NSFont
    private let monoBoldFont: NSFont
    private let monoItalicFont: NSFont
    
    // Scaled fonts for headers
    private let h1Font: NSFont
    private let h2Font: NSFont
    private let h3Font: NSFont
    private let h456Font: NSFont

    // Pre-compiled regex patterns for markdown
    private let mdH1: NSRegularExpression
    private let mdH2: NSRegularExpression
    private let mdH3: NSRegularExpression
    private let mdH456: NSRegularExpression
    private let mdBoldAsterisk: NSRegularExpression
    private let mdBoldUnderscore: NSRegularExpression
    private let mdItalicAsterisk: NSRegularExpression
    private let mdItalicUnderscore: NSRegularExpression
    private let mdCodeBlock: NSRegularExpression
    private let mdCodeBlockLang: NSRegularExpression
    private let mdInlineCode: NSRegularExpression
    private let mdLink: NSRegularExpression
    private let mdLinkText: NSRegularExpression
    private let mdURL: NSRegularExpression
    private let mdBlockquote: NSRegularExpression
    private let mdListDash: NSRegularExpression
    private let mdListNumber: NSRegularExpression
    private let mdHorizontalRule: NSRegularExpression  // Only *** and ___ patterns
    private let mdSetextH1Candidate: NSRegularExpression  // === lines
    private let mdSetextH2Candidate: NSRegularExpression  // --- lines
    private let mdStrikethrough: NSRegularExpression
    
    // Patterns for dimmed markers (just the syntax characters)
    private let mdH1Marker: NSRegularExpression
    private let mdH2Marker: NSRegularExpression
    private let mdH3Marker: NSRegularExpression
    private let mdH456Marker: NSRegularExpression
    private let mdBoldMarker: NSRegularExpression
    private let mdItalicMarker: NSRegularExpression
    private let mdBacktickMarker: NSRegularExpression

    // Pre-compiled regex patterns for JSON
    private let jsonString: NSRegularExpression
    private let jsonKey: NSRegularExpression
    private let jsonNumber: NSRegularExpression
    private let jsonTrue: NSRegularExpression
    private let jsonFalse: NSRegularExpression
    private let jsonNull: NSRegularExpression
    private let jsonBracket: NSRegularExpression
    private let jsonPunctuation: NSRegularExpression  // colons, commas
    
    // Pre-compiled regex patterns for applySetextAndDashHR
    private let setextFencePattern: NSRegularExpression
    private let setextListPattern: NSRegularExpression

    // Pre-compiled regex patterns for JSONC
    private let jsoncLineComment: NSRegularExpression
    private let jsoncBlockComment: NSRegularExpression

    // Pre-compiled regex patterns for .env files
    private let envComment: NSRegularExpression
    private let envExport: NSRegularExpression
    private let envKey: NSRegularExpression
    private let envEquals: NSRegularExpression
    private let envQuotedValue: NSRegularExpression
    private let envUnquotedValue: NSRegularExpression

    // Pre-compiled regex patterns for the generic code highlighter
    private let codeLineCommentSlash: NSRegularExpression  // // line comments
    private let codeLineCommentHash: NSRegularExpression   // # line comments (only when not preceded by `0x`/`\`)
    private let codeLineCommentDash: NSRegularExpression   // -- line comments (SQL, Haskell, Lua)
    private let codeBlockComment: NSRegularExpression       // /* … */ block comments
    private let codeDoubleString: NSRegularExpression       // "…" strings (no multi-line)
    private let codeSingleString: NSRegularExpression       // '…' strings
    private let codeBacktickString: NSRegularExpression     // `…` strings (Go, JS template literals)
    private let codeNumber: NSRegularExpression             // numeric literals
    private let codeKeyword: NSRegularExpression            // common keywords across languages

    private init(fontSize: CGFloat = 15) {
        // Use iA Writer Mono font family
        monoFont = NSFont(name: "iAWriterMonoS-Regular", size: fontSize) ?? NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
        monoBoldFont = NSFont(name: "iAWriterMonoS-Bold", size: fontSize) ?? NSFont.monospacedSystemFont(ofSize: fontSize, weight: .bold)
        monoItalicFont = NSFont(name: "iAWriterMonoS-Italic", size: fontSize) ?? NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)

        // Preserve the existing heading hierarchy as the base font changes.
        let h1Size = fontSize * 1.6
        let h2Size = fontSize * (4.0 / 3.0)
        let h3Size = fontSize * 1.2
        let h456Size = fontSize * (16.0 / 15.0)
        h1Font = NSFont(name: "iAWriterMonoS-Bold", size: h1Size) ?? NSFont.monospacedSystemFont(ofSize: h1Size, weight: .bold)
        h2Font = NSFont(name: "iAWriterMonoS-Bold", size: h2Size) ?? NSFont.monospacedSystemFont(ofSize: h2Size, weight: .bold)
        h3Font = NSFont(name: "iAWriterMonoS-Bold", size: h3Size) ?? NSFont.monospacedSystemFont(ofSize: h3Size, weight: .bold)
        h456Font = NSFont(name: "iAWriterMonoS-Bold", size: h456Size) ?? NSFont.monospacedSystemFont(ofSize: h456Size, weight: .bold)
        
        // Pre-compile all markdown patterns (more specific heading patterns)
        mdH1 = try! NSRegularExpression(pattern: #"^#\s+.*$"#, options: .anchorsMatchLines)
        mdH2 = try! NSRegularExpression(pattern: #"^##\s+.*$"#, options: .anchorsMatchLines)
        mdH3 = try! NSRegularExpression(pattern: #"^###\s+.*$"#, options: .anchorsMatchLines)
        mdH456 = try! NSRegularExpression(pattern: #"^#{4,6}\s+.*$"#, options: .anchorsMatchLines)
        mdBoldAsterisk = try! NSRegularExpression(pattern: #"\*\*[^*]+\*\*"#)
        mdBoldUnderscore = try! NSRegularExpression(pattern: #"__[^_]+__"#)
        mdItalicAsterisk = try! NSRegularExpression(pattern: #"(?<!\*)\*[^*\n]+\*(?!\*)"#)
        mdItalicUnderscore = try! NSRegularExpression(pattern: #"(?<!_)_[^_\n]+_(?!_)"#)
        mdCodeBlock = try! NSRegularExpression(pattern: #"```[\s\S]*?```"#)
        mdCodeBlockLang = try! NSRegularExpression(pattern: #"^```\w*$"#, options: .anchorsMatchLines)
        mdInlineCode = try! NSRegularExpression(pattern: #"`[^`\n]+`"#)
        mdLink = try! NSRegularExpression(pattern: #"\[[^\]]+\]\([^)]+\)"#)
        mdLinkText = try! NSRegularExpression(pattern: #"\[[^\]]+\]"#)
        mdURL = try! NSRegularExpression(pattern: #"https?://[^\s\)]+"#)
        mdBlockquote = try! NSRegularExpression(pattern: #"^>\s.*$"#, options: .anchorsMatchLines)
        mdListDash = try! NSRegularExpression(pattern: #"^[\s]*[-*+]\s"#, options: .anchorsMatchLines)
        mdListNumber = try! NSRegularExpression(pattern: #"^[\s]*\d+\.\s"#, options: .anchorsMatchLines)
        mdHorizontalRule = try! NSRegularExpression(pattern: #"^[\s]*[*_][\s]*[*_][\s]*[*_][\s*_]*$"#, options: .anchorsMatchLines)
        mdSetextH1Candidate = try! NSRegularExpression(pattern: #"^[ \t]{0,3}[=]{3,}[ \t]*$"#, options: .anchorsMatchLines)
        mdSetextH2Candidate = try! NSRegularExpression(pattern: #"^[ \t]{0,3}[-]{3,}[ \t]*$"#, options: .anchorsMatchLines)
        mdStrikethrough = try! NSRegularExpression(pattern: #"~~[^~]+~~"#)
        
        // Patterns for dimmed markers (just the syntax characters, not content)
        mdH1Marker = try! NSRegularExpression(pattern: #"^#(?=\s)"#, options: .anchorsMatchLines)
        mdH2Marker = try! NSRegularExpression(pattern: #"^##(?=\s)"#, options: .anchorsMatchLines)
        mdH3Marker = try! NSRegularExpression(pattern: #"^###(?=\s)"#, options: .anchorsMatchLines)
        mdH456Marker = try! NSRegularExpression(pattern: #"^#{4,6}(?=\s)"#, options: .anchorsMatchLines)
        mdBoldMarker = try! NSRegularExpression(pattern: #"\*\*|\b__"#)
        mdItalicMarker = try! NSRegularExpression(pattern: #"(?<!\*)\*(?!\*)|\b_(?!_)"#)
        mdBacktickMarker = try! NSRegularExpression(pattern: #"`"#)

        // Pre-compile all JSON patterns
        jsonString = try! NSRegularExpression(pattern: #""[^"\\]*(?:\\.[^"\\]*)*""#)
        jsonKey = try! NSRegularExpression(pattern: #""[^"\\]*(?:\\.[^"\\]*)*"\s*:"#)
        jsonNumber = try! NSRegularExpression(pattern: #"\b-?\d+\.?\d*(?:[eE][+-]?\d+)?\b"#)
        jsonTrue = try! NSRegularExpression(pattern: #"\btrue\b"#)
        jsonFalse = try! NSRegularExpression(pattern: #"\bfalse\b"#)
        jsonNull = try! NSRegularExpression(pattern: #"\bnull\b"#)
        jsonBracket = try! NSRegularExpression(pattern: #"[\[\]{}]"#)
        jsonPunctuation = try! NSRegularExpression(pattern: #"[:,]"#)
        
        // Pre-compile setext/dash-HR helper patterns
        setextFencePattern = try! NSRegularExpression(pattern: #"^[\s]{0,3}(`{3,}|~{3,})"#)
        setextListPattern = try! NSRegularExpression(pattern: #"^[\s]*(?:[-*+]|\d+\.)\s"#)

        // Pre-compile JSONC comment patterns
        jsoncLineComment = try! NSRegularExpression(pattern: #"//.*$"#, options: .anchorsMatchLines)
        jsoncBlockComment = try! NSRegularExpression(pattern: #"/\*[\s\S]*?\*/"#)

        // Pre-compile all .env patterns
        envComment = try! NSRegularExpression(pattern: #"^#.*$"#, options: .anchorsMatchLines)
        envExport = try! NSRegularExpression(pattern: #"^export\s+"#, options: [.anchorsMatchLines, .caseInsensitive])
        envKey = try! NSRegularExpression(pattern: #"^(?:export\s+)?([A-Za-z_][A-Za-z0-9_]*)(?==)"#, options: .anchorsMatchLines)
        envEquals = try! NSRegularExpression(pattern: #"="#)
        envQuotedValue = try! NSRegularExpression(pattern: #"=(["\']).*?\1$"#, options: .anchorsMatchLines)
        envUnquotedValue = try! NSRegularExpression(pattern: #"=([^"'\s#][^\n#]*)$"#, options: .anchorsMatchLines)

        // Pre-compile generic code patterns (broad cross-language heuristics — won't be
        // perfect for any single language but provides useful color cues for most).
        codeLineCommentSlash = try! NSRegularExpression(pattern: #"//[^\n]*"#)
        codeLineCommentHash = try! NSRegularExpression(pattern: #"(?<![A-Za-z0-9_])#[^\n]*"#)
        codeLineCommentDash = try! NSRegularExpression(pattern: #"--[^\n]*"#)
        codeBlockComment = try! NSRegularExpression(pattern: #"/\*[\s\S]*?\*/"#)
        codeDoubleString = try! NSRegularExpression(pattern: #""(?:\\.|[^"\\\n])*""#)
        codeSingleString = try! NSRegularExpression(pattern: #"'(?:\\.|[^'\\\n])*'"#)
        codeBacktickString = try! NSRegularExpression(pattern: #"`[^`\n]*`"#)
        codeNumber = try! NSRegularExpression(pattern: #"\b-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?\b"#)
        // Broad keyword set drawn from common imperative / functional / scripting languages.
        // We intentionally include duplicates across languages — the highlighter is a hint,
        // not a parser.
        let keywords = [
            "abstract", "and", "as", "assert", "async", "await", "begin", "boolean", "break",
            "case", "catch", "class", "const", "continue", "def", "default", "defer", "delete",
            "do", "double", "echo", "elif", "else", "elseif", "end", "enum", "except", "extends",
            "extern", "false", "final", "finally", "float", "fn", "for", "foreach", "from", "func",
            "function", "global", "goto", "if", "impl", "implements", "import", "in", "include",
            "init", "instanceof", "int", "interface", "is", "lambda", "let", "long", "match",
            "module", "mut", "namespace", "new", "nil", "none", "not", "null", "object", "or",
            "package", "pass", "print", "private", "protected", "protocol", "public", "raise",
            "readonly", "ref", "require", "return", "self", "set", "short", "sizeof", "static",
            "struct", "subclass", "super", "switch", "synchronized", "template", "then", "this",
            "throw", "throws", "trait", "true", "try", "type", "typealias", "typedef", "typeof",
            "undefined", "union", "unless", "until", "use", "using", "val", "var", "virtual",
            "void", "volatile", "when", "where", "while", "with", "yield"
        ]
        let pattern = "\\b(?:" + keywords.joined(separator: "|") + ")\\b"
        codeKeyword = try! NSRegularExpression(pattern: pattern)
    }

    func highlight(code: String, language: String) -> NSAttributedString {
        // Check cache first
        var hasher = Hasher()
        hasher.combine(code)
        hasher.combine(language)
        let cacheKey = hasher.finalize()
        
        if let cached = cache.get(cacheKey) {
            return cached
        }
        
        let result: NSAttributedString
        switch language {
        case "json": result = highlightJSON(code)
        case "jsonc": result = highlightJSONC(code)
        case "markdown": result = highlightMarkdown(code)
        case "env", "bash": result = highlightEnv(code)
        case "plaintext", "text", "log", "diff", "csv", "rst", "org", "adoc", "tex", "bibtex":
            // Pure text formats — no highlighting, just monospace.
            result = plainText(code)
        default:
            // Anything else recognized as a code language gets the generic highlighter.
            result = highlightCode(code, language: language)
        }
        
        cache.set(cacheKey, value: result)
        return result
    }

    func highlightMarkdown(_ code: String) -> NSAttributedString {
        let attributed = NSMutableAttributedString(string: code)
        let fullRange = NSRange(location: 0, length: attributed.length)

        // Base styling
        attributed.addAttribute(.font, value: monoFont, range: fullRange)
        attributed.addAttribute(.foregroundColor, value: Colors.text, range: fullRange)

        // Code blocks first (these should override other patterns inside them)
        applyRegex(mdCodeBlock, to: attributed, color: Colors.code, backgroundColor: Colors.codeBackground)
        applyRegex(mdCodeBlockLang, to: attributed, color: Colors.codeFence)
        
        // Inline code
        applyRegex(mdInlineCode, to: attributed, color: Colors.code, backgroundColor: Colors.codeBackground)
        // Dim the backticks
        applyRegex(mdBacktickMarker, to: attributed, color: Colors.dimmedMarker)

        // Headings with scaled font sizes (H1=24pt, H2=20pt, H3=18pt, H4-6=16pt)
        applyHeadingRegex(mdH1, to: attributed, color: Colors.h1, font: h1Font)
        applyHeadingRegex(mdH2, to: attributed, color: Colors.h2, font: h2Font)
        applyHeadingRegex(mdH3, to: attributed, color: Colors.h3, font: h3Font)
        applyHeadingRegex(mdH456, to: attributed, color: Colors.h456, font: h456Font)
        
        // Dim the heading markers (###)
        applyRegex(mdH1Marker, to: attributed, color: Colors.dimmedMarker)
        applyRegex(mdH2Marker, to: attributed, color: Colors.dimmedMarker)
        applyRegex(mdH3Marker, to: attributed, color: Colors.dimmedMarker)
        applyRegex(mdH456Marker, to: attributed, color: Colors.dimmedMarker)

        // Bold with font
        applyRegexWithFont(mdBoldAsterisk, to: attributed, color: Colors.bold, font: monoBoldFont)
        applyRegexWithFont(mdBoldUnderscore, to: attributed, color: Colors.bold, font: monoBoldFont)
        
        // Italic with font
        applyRegexWithFont(mdItalicAsterisk, to: attributed, color: Colors.italic, font: monoItalicFont)
        applyRegexWithFont(mdItalicUnderscore, to: attributed, color: Colors.italic, font: monoItalicFont)
        
        // Dim bold/italic markers (**, *, _, __)
        applyRegex(mdBoldMarker, to: attributed, color: Colors.dimmedMarker)
        applyRegex(mdItalicMarker, to: attributed, color: Colors.dimmedMarker)
        
        // Strikethrough
        applyStrikethrough(mdStrikethrough, to: attributed)
        
        // Links
        applyRegex(mdLink, to: attributed, color: Colors.link)
        applyRegex(mdURL, to: attributed, color: Colors.url)
        
        // Block elements
        applyRegex(mdBlockquote, to: attributed, color: Colors.blockquote)
        applyRegex(mdListDash, to: attributed, color: Colors.marker)
        applyRegex(mdListNumber, to: attributed, color: Colors.marker)
        applyRegex(mdHorizontalRule, to: attributed, color: Colors.horizontalRule)
        applySetextAndDashHR(to: attributed)

        return attributed
    }

    func highlightJSON(_ code: String) -> NSAttributedString {
        let attributed = NSMutableAttributedString(string: code)
        let fullRange = NSRange(location: 0, length: attributed.length)

        attributed.addAttribute(.font, value: monoFont, range: fullRange)
        attributed.addAttribute(.foregroundColor, value: Colors.text, range: fullRange)

        // String values (green)
        applyRegex(jsonString, to: attributed, color: Colors.jsonString)
        
        // Keys (blue, bold) - applied after strings to override
        applyRegexWithFont(jsonKey, to: attributed, color: Colors.jsonKey, font: monoBoldFont)
        
        // Numbers (gold)
        applyRegex(jsonNumber, to: attributed, color: Colors.jsonNumber)
        
        // Boolean/null with distinct colors
        applyRegex(jsonTrue, to: attributed, color: Colors.jsonTrue)
        applyRegex(jsonFalse, to: attributed, color: Colors.jsonFalse)
        applyRegex(jsonNull, to: attributed, color: Colors.jsonNull)
        
        // Structural elements (dimmed)
        applyRegex(jsonBracket, to: attributed, color: Colors.jsonBracket)
        applyRegex(jsonPunctuation, to: attributed, color: Colors.jsonPunctuation)

        return attributed
    }

    func highlightJSONC(_ code: String) -> NSAttributedString {
        let attributed = NSMutableAttributedString(string: code)
        let fullRange = NSRange(location: 0, length: attributed.length)

        attributed.addAttribute(.font, value: monoFont, range: fullRange)
        attributed.addAttribute(.foregroundColor, value: Colors.text, range: fullRange)

        // Comments first (so they override other patterns inside them)
        // Line comments: // ...
        applyRegex(jsoncLineComment, to: attributed, color: Colors.jsoncComment)
        // Block comments: /* ... */
        applyRegex(jsoncBlockComment, to: attributed, color: Colors.jsoncComment)

        // Same JSON token patterns, but we need to skip ranges inside comments
        // Since comments are applied first and override, re-applying JSON patterns
        // won't affect comment ranges (they'll just fail to match across comment boundaries)
        applyRegex(jsonString, to: attributed, color: Colors.jsonString)
        applyRegexWithFont(jsonKey, to: attributed, color: Colors.jsonKey, font: monoBoldFont)
        applyRegex(jsonNumber, to: attributed, color: Colors.jsonNumber)
        applyRegex(jsonTrue, to: attributed, color: Colors.jsonTrue)
        applyRegex(jsonFalse, to: attributed, color: Colors.jsonFalse)
        applyRegex(jsonNull, to: attributed, color: Colors.jsonNull)
        applyRegex(jsonBracket, to: attributed, color: Colors.jsonBracket)
        applyRegex(jsonPunctuation, to: attributed, color: Colors.jsonPunctuation)

        return attributed
    }

    func highlightEnv(_ code: String) -> NSAttributedString {
        let attributed = NSMutableAttributedString(string: code)
        let fullRange = NSRange(location: 0, length: attributed.length)

        attributed.addAttribute(.font, value: monoFont, range: fullRange)
        attributed.addAttribute(.foregroundColor, value: Colors.text, range: fullRange)

        // Comments - blue like markdown headings
        applyRegex(envComment, to: attributed, color: Colors.envComment)
        
        // Export keyword - dimmed
        applyRegex(envExport, to: attributed, color: Colors.envExport)
        
        // Keys - purple (env color)
        applyEnvKeys(to: attributed)
        
        // Equals sign - dimmed
        applyRegex(envEquals, to: attributed, color: Colors.envEquals)
        
        // Quoted values - green like JSON strings
        applyEnvValues(to: attributed)

        return attributed
    }
    
    private func applyEnvKeys(to attributed: NSMutableAttributedString) {
        let range = NSRange(location: 0, length: attributed.length)
        envKey.enumerateMatches(in: attributed.string, range: range) { match, _, _ in
            guard let match = match else { return }
            // Capture group 1 is just the key name (without optional "export " prefix)
            let keyRange = match.range(at: 1)
            guard keyRange.location != NSNotFound else { return }
            attributed.addAttribute(.foregroundColor, value: Colors.envKey, range: keyRange)
            attributed.addAttribute(.font, value: monoBoldFont, range: keyRange)
        }
    }
    
    private func applyEnvValues(to attributed: NSMutableAttributedString) {
        let range = NSRange(location: 0, length: attributed.length)
        let string = attributed.string
        
        // Handle quoted values
        envQuotedValue.enumerateMatches(in: string, range: range) { match, _, _ in
            guard let match = match else { return }
            let fullRange = match.range
            // Skip the = sign, color the rest (including quotes)
            if fullRange.length > 1 {
                let valueRange = NSRange(location: fullRange.location + 1, length: fullRange.length - 1)
                attributed.addAttribute(.foregroundColor, value: Colors.envValue, range: valueRange)
            }
        }
        
        // Handle unquoted values
        envUnquotedValue.enumerateMatches(in: string, range: range) { match, _, _ in
            guard let match = match else { return }
            let fullRange = match.range
            // Skip the = sign, color the rest
            if fullRange.length > 1 {
                let valueRange = NSRange(location: fullRange.location + 1, length: fullRange.length - 1)
                attributed.addAttribute(.foregroundColor, value: Colors.envValue, range: valueRange)
            }
        }
    }

    /// Context-aware handling of `---` and `===` lines.
    /// If preceded by paragraph text → setext heading; otherwise `---` → HR, `===` → ignored.
    private func applySetextAndDashHR(to attributed: NSMutableAttributedString) {
        let string = attributed.string
        let lines = string.components(separatedBy: "\n")
        
        // Build fenced code block state per line
        var inFence = [Bool]()
        var fenced = false
        for line in lines {
            let lineRange = NSRange(location: 0, length: (line as NSString).length)
            if setextFencePattern.firstMatch(in: line, range: lineRange) != nil {
                fenced.toggle()
            }
            inFence.append(fenced)
        }

        // Helper: check if a line looks like paragraph text (potential setext heading content)
        func isParagraphText(_ line: String) -> Bool {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { return false }
            if trimmed.hasPrefix("#") { return false }
            if trimmed.hasPrefix(">") { return false }
            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") { return false }
            // List markers
            if setextListPattern.firstMatch(in: line, range: NSRange(location: 0, length: (line as NSString).length)) != nil {
                return false
            }
            return true
        }
        
        // Process each candidate regex (=== for H1, --- for H2)
        let candidates: [(NSRegularExpression, NSColor, NSFont, NSColor, Bool)] = [
            (mdSetextH1Candidate, Colors.h1, h1Font, Colors.dimmedMarker, false),  // === never an HR
            (mdSetextH2Candidate, Colors.h2, h2Font, Colors.dimmedMarker, true),   // --- can be HR
        ]
        
        var lineOffset = 0  // character offset for each line start
        // Pre-compute line start offsets
        var lineStarts = [Int]()
        var offset = 0
        for (i, line) in lines.enumerated() {
            lineStarts.append(offset)
            offset += (line as NSString).length + (i < lines.count - 1 ? 1 : 0) // +1 for \n
        }
        
        for (regex, headingColor, headingFont, markerColor, canBeHR) in candidates {
            let fullRange = NSRange(location: 0, length: attributed.length)
            regex.enumerateMatches(in: string, range: fullRange) { match, _, _ in
                guard let matchRange = match?.range else { return }
                
                // Find which line this match is on
                var lineIndex = -1
                for (i, start) in lineStarts.enumerated() {
                    let lineLen = (lines[i] as NSString).length
                    if matchRange.location >= start && matchRange.location < start + lineLen + 1 {
                        lineIndex = i
                        break
                    }
                }
                guard lineIndex >= 0 else { return }
                
                // Skip if inside fenced code block
                if inFence[lineIndex] { return }
                
                // Check previous line
                let hasPrevParagraph = lineIndex > 0 && !inFence[lineIndex - 1] && isParagraphText(lines[lineIndex - 1])
                
                if hasPrevParagraph {
                    // Setext heading: style the marker line as dimmed, previous line as heading
                    attributed.addAttribute(.foregroundColor, value: markerColor, range: matchRange)
                    
                    let prevStart = lineStarts[lineIndex - 1]
                    let prevLen = (lines[lineIndex - 1] as NSString).length
                    let prevRange = NSRange(location: prevStart, length: prevLen)
                    attributed.addAttribute(.foregroundColor, value: headingColor, range: prevRange)
                    attributed.addAttribute(.font, value: headingFont, range: prevRange)
                } else if canBeHR {
                    // Standalone --- with blank/no previous line → HR
                    attributed.addAttribute(.foregroundColor, value: Colors.horizontalRule, range: matchRange)
                }
                // === with no previous paragraph → just leave as plain text
            }
        }
    }
    
    private func plainText(_ code: String) -> NSAttributedString {
        NSAttributedString(string: code, attributes: [
            .font: monoFont,
            .foregroundColor: Colors.text
        ])
    }

    /// Generic regex-based code highlighter for languages without a dedicated
    /// per-language pass. Highlights common cross-language constructs: comments,
    /// strings, numbers, and a broad set of keywords. Comments and strings are
    /// applied last so they paint over any keyword/number matches inside them.
    func highlightCode(_ code: String, language: String = "") -> NSAttributedString {
        let attributed = NSMutableAttributedString(string: code)
        let fullRange = NSRange(location: 0, length: attributed.length)

        attributed.addAttribute(.font, value: monoFont, range: fullRange)
        attributed.addAttribute(.foregroundColor, value: Colors.text, range: fullRange)

        // Keywords and numbers first so subsequent passes can override.
        applyRegexWithFont(codeKeyword, to: attributed, color: Colors.keyword, font: monoBoldFont)
        applyRegex(codeNumber, to: attributed, color: Colors.number)

        applyCodeStringsAndComments(code, language: language, to: attributed)

        return attributed
    }

    /// Applies strings and comments in lexical order. The earliest token owns an
    /// overlapping range, so `//` inside a quoted URL remains a string while a
    /// quote inside a real comment remains part of that comment.
    private func applyCodeStringsAndComments(_ code: String, language: String, to attributed: NSMutableAttributedString) {
        struct Token {
            let range: NSRange
            let color: NSColor
        }

        var tokens: [Token] = []
        func collect(_ regex: NSRegularExpression, color: NSColor) {
            let range = NSRange(location: 0, length: attributed.length)
            regex.enumerateMatches(in: code, range: range) { match, _, _ in
                if let matchRange = match?.range {
                    tokens.append(Token(range: matchRange, color: color))
                }
            }
        }

        collect(codeDoubleString, color: Colors.string)
        collect(codeSingleString, color: Colors.string)
        collect(codeBacktickString, color: Colors.string)

        let slashLanguages: Set<String> = ["", "javascript", "typescript", "swift", "objectivec", "go", "rust", "java", "kotlin", "scala", "groovy", "dart", "csharp", "cpp", "c", "zig", "php", "scss", "less", "vue", "svelte"]
        let hashLanguages: Set<String> = ["python", "ruby", "shell", "powershell", "perl", "yaml", "toml", "ini", "dockerfile", "makefile", "cmake", "r", "julia", "nim", "crystal", "nginx"]
        let dashLanguages: Set<String> = ["sql", "haskell", "lua"]
        let blockLanguages: Set<String> = ["", "html", "xml", "css", "scss", "less", "vue", "svelte", "javascript", "typescript", "swift", "objectivec", "go", "rust", "java", "kotlin", "scala", "groovy", "dart", "csharp", "cpp", "c", "zig", "php", "sql", "solidity"]

        if slashLanguages.contains(language) { collect(codeLineCommentSlash, color: Colors.comment) }
        if hashLanguages.contains(language) { collect(codeLineCommentHash, color: Colors.comment) }
        if dashLanguages.contains(language) { collect(codeLineCommentDash, color: Colors.comment) }
        if blockLanguages.contains(language) { collect(codeBlockComment, color: Colors.comment) }

        tokens.sort {
            if $0.range.location == $1.range.location { return $0.range.length > $1.range.length }
            return $0.range.location < $1.range.location
        }

        var claimedEnd = 0
        for token in tokens where token.range.location >= claimedEnd {
            attributed.addAttribute(.foregroundColor, value: token.color, range: token.range)
            claimedEnd = NSMaxRange(token.range)
        }
    }

    private func applyRegex(_ regex: NSRegularExpression, to attributed: NSMutableAttributedString, color: NSColor, backgroundColor: NSColor? = nil) {
        let range = NSRange(location: 0, length: attributed.length)
        regex.enumerateMatches(in: attributed.string, range: range) { match, _, _ in
            if let matchRange = match?.range {
                attributed.addAttribute(.foregroundColor, value: color, range: matchRange)
                if let bgColor = backgroundColor {
                    attributed.addAttribute(.backgroundColor, value: bgColor, range: matchRange)
                }
            }
        }
    }
    
    private func applyRegexWithFont(_ regex: NSRegularExpression, to attributed: NSMutableAttributedString, color: NSColor, font: NSFont) {
        let range = NSRange(location: 0, length: attributed.length)
        regex.enumerateMatches(in: attributed.string, range: range) { match, _, _ in
            if let matchRange = match?.range {
                attributed.addAttribute(.foregroundColor, value: color, range: matchRange)
                attributed.addAttribute(.font, value: font, range: matchRange)
            }
        }
    }
    
    private func applyHeadingRegex(_ regex: NSRegularExpression, to attributed: NSMutableAttributedString, color: NSColor, font: NSFont) {
        let range = NSRange(location: 0, length: attributed.length)
        regex.enumerateMatches(in: attributed.string, range: range) { match, _, _ in
            if let matchRange = match?.range {
                attributed.addAttribute(.foregroundColor, value: color, range: matchRange)
                attributed.addAttribute(.font, value: font, range: matchRange)
            }
        }
    }
    
    private func applyStrikethrough(_ regex: NSRegularExpression, to attributed: NSMutableAttributedString) {
        let range = NSRange(location: 0, length: attributed.length)
        regex.enumerateMatches(in: attributed.string, range: range) { match, _, _ in
            if let matchRange = match?.range {
                attributed.addAttribute(.foregroundColor, value: Colors.strikethrough, range: matchRange)
                attributed.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: matchRange)
            }
        }
    }

    // MARK: - Shared Colors (warm palette from BRAND.md, iA Writer inspired)
    // Using warm, muted tones that are easy on the eyes while providing clear differentiation

    private enum Colors {
        // Base text - warm off-white (primary text from BRAND.md)
        static let text = NSColor(red: 0.91, green: 0.89, blue: 0.87, alpha: 1)  // #e8e4df
        
        // Dimmed markers (###, **, *, `) - 50% opacity of text
        static let dimmedMarker = NSColor(red: 0.91, green: 0.89, blue: 0.87, alpha: 0.4)
        
        // Headings - BLUE colors (familiar, expected)
        static let h1 = NSColor(red: 0.45, green: 0.65, blue: 0.90, alpha: 1)       // Bright blue - prominent
        static let h2 = NSColor(red: 0.50, green: 0.68, blue: 0.85, alpha: 1)       // Medium blue
        static let h3 = NSColor(red: 0.55, green: 0.70, blue: 0.80, alpha: 1)       // Soft blue
        static let h456 = NSColor(red: 0.58, green: 0.70, blue: 0.78, alpha: 1)     // Muted blue
        
        // Emphasis
        static let bold = NSColor(red: 0.96, green: 0.94, blue: 0.91, alpha: 1)     // Bright warm white
        static let italic = NSColor(red: 0.72, green: 0.70, blue: 0.80, alpha: 1)   // Soft lavender
        static let strikethrough = NSColor(red: 0.50, green: 0.48, blue: 0.45, alpha: 1) // Warm gray
        
        // Code - soft green family (from BRAND.md success color palette)
        static let code = NSColor(red: 0.55, green: 0.72, blue: 0.55, alpha: 1)     // Muted green #7fb87f adjusted
        static let codeBackground = NSColor(red: 0.12, green: 0.11, blue: 0.10, alpha: 0.6) // Subtle dark overlay
        static let codeFence = NSColor(red: 0.45, green: 0.43, blue: 0.40, alpha: 1) // Dim fence markers
        
        // Links - soft blue (from BRAND.md accent color)
        static let link = NSColor(red: 0.55, green: 0.70, blue: 0.85, alpha: 1)     // Soft blue #6b9fcc adjusted
        static let url = NSColor(red: 0.50, green: 0.62, blue: 0.75, alpha: 1)      // Slightly dimmer for raw URLs
        
        // Block elements
        static let blockquote = NSColor(red: 0.60, green: 0.58, blue: 0.55, alpha: 1) // Warm muted
        static let marker = NSColor(red: 0.70, green: 0.55, blue: 0.50, alpha: 1)     // Warm rust for bullets
        static let horizontalRule = NSColor(red: 0.45, green: 0.43, blue: 0.40, alpha: 1)
        
        // JSON colors - distinct colors for each type
        static let jsonKey = NSColor(red: 0.55, green: 0.70, blue: 0.85, alpha: 1)      // Blue (prominent)
        static let jsonString = NSColor(red: 0.55, green: 0.72, blue: 0.55, alpha: 1)   // Green
        static let jsonNumber = NSColor(red: 0.82, green: 0.72, blue: 0.55, alpha: 1)   // Warm gold
        static let jsonTrue = NSColor(red: 0.55, green: 0.78, blue: 0.65, alpha: 1)     // Teal-green (positive)
        static let jsonFalse = NSColor(red: 0.78, green: 0.55, blue: 0.55, alpha: 1)    // Muted red (negative)
        static let jsonNull = NSColor(red: 0.60, green: 0.55, blue: 0.65, alpha: 1)     // Muted purple (empty)
        static let jsonBracket = NSColor(red: 0.50, green: 0.48, blue: 0.45, alpha: 0.7) // Dimmed brackets
        static let jsonPunctuation = NSColor(red: 0.50, green: 0.48, blue: 0.45, alpha: 0.5) // Very dimmed : and ,
        
        // JSONC colors
        static let jsoncComment = NSColor(red: 0.50, green: 0.55, blue: 0.45, alpha: 1)  // Muted olive-green

        // Env file colors
        static let envComment = NSColor(red: 0.45, green: 0.65, blue: 0.90, alpha: 1)  // Blue like markdown headings
        static let envKey = NSColor(red: 0.65, green: 0.55, blue: 0.98, alpha: 1)      // Purple (env color)
        static let envValue = NSColor(red: 0.55, green: 0.72, blue: 0.55, alpha: 1)    // Green like JSON strings
        static let envEquals = NSColor(red: 0.50, green: 0.48, blue: 0.45, alpha: 0.6) // Dimmed
        static let envExport = NSColor(red: 0.65, green: 0.55, blue: 0.98, alpha: 0.6) // Dimmed purple
        
        // Legacy (keeping for compatibility)
        static let comment = NSColor(red: 0.50, green: 0.48, blue: 0.45, alpha: 1)
        static let keyword = NSColor(red: 0.78, green: 0.60, blue: 0.58, alpha: 1)
        static let string = NSColor(red: 0.55, green: 0.72, blue: 0.55, alpha: 1)
        static let number = NSColor(red: 0.82, green: 0.72, blue: 0.55, alpha: 1)
        static let key = NSColor(red: 0.55, green: 0.70, blue: 0.85, alpha: 1)
        static let bracket = NSColor(red: 0.55, green: 0.53, blue: 0.50, alpha: 1)
    }

    /// Clears the highlighting cache.
    func clearCache() {
        cache.clear()
    }
}
