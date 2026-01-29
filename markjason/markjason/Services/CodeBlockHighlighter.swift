import AppKit

/// Language-aware syntax highlighter for code blocks.
/// Uses pre-compiled regex patterns for fast, allocation-efficient highlighting.
/// Includes LRU cache for repeated code blocks.
final class CodeBlockHighlighter {
    static let shared = CodeBlockHighlighter()

    private let pool = ResourcePool.shared
    
    // Cache for highlighted code blocks (hash of code+language -> result)
    private let cache = LRUCache<Int, NSAttributedString>(capacity: 15)

    // MARK: - Language Rules

    private struct LanguageRules {
        let keywords: NSRegularExpression?
        let types: NSRegularExpression?
        let strings: NSRegularExpression?
        let comments: NSRegularExpression?
        let numbers: NSRegularExpression?
        let functions: NSRegularExpression?
        let properties: NSRegularExpression?
    }

    private var rules: [String: LanguageRules] = [:]

    // MARK: - Shared Patterns

    private let doubleQuoteString = try! NSRegularExpression(pattern: #""(?:[^"\\]|\\.)*""#)
    private let singleQuoteString = try! NSRegularExpression(pattern: #"'(?:[^'\\]|\\.)*'"#)
    private let backtickString = try! NSRegularExpression(pattern: #"`(?:[^`\\]|\\.)*`"#)
    private let tripleQuoteString = try! NSRegularExpression(pattern: #""{3}[\s\S]*?"{3}"#)
    private let slashComment = try! NSRegularExpression(pattern: #"//.*$"#, options: .anchorsMatchLines)
    private let hashComment = try! NSRegularExpression(pattern: #"#.*$"#, options: .anchorsMatchLines)
    private let multiLineComment = try! NSRegularExpression(pattern: #"/\*[\s\S]*?\*/"#)
    private let numberPattern = try! NSRegularExpression(pattern: #"\b-?\d+\.?\d*(?:[eE][+-]?\d+)?\b"#)
    private let functionCall = try! NSRegularExpression(pattern: #"\b([a-zA-Z_][a-zA-Z0-9_]*)\s*\("#)

    // MARK: - Initialization

    private init() {
        setupLanguages()
    }

    private func setupLanguages() {
        // Swift
        rules["swift"] = LanguageRules(
            keywords: regex(#"\b(func|let|var|class|struct|enum|protocol|extension|import|return|if|else|guard|switch|case|default|for|while|repeat|break|continue|in|where|try|catch|throw|throws|async|await|actor|some|any|typealias|init|deinit|static|final|override|mutating|lazy|weak|unowned|private|internal|public|open|inout|defer|do|as|is|self|Self|super|nil|true|false)\b"#),
            types: regex(#"\b(String|Int|Double|Float|Bool|Array|Dictionary|Set|Optional|Result|Error|Void|Any|Never|Data|Date|URL|UUID|CGFloat|NSObject)\b"#),
            strings: doubleQuoteString, comments: slashComment, numbers: numberPattern,
            functions: functionCall, properties: regex(#"\.\s*([a-zA-Z_][a-zA-Z0-9_]*)"#)
        )

        // JavaScript/TypeScript
        let jsRules = LanguageRules(
            keywords: regex(#"\b(function|const|let|var|class|extends|import|export|default|from|return|if|else|switch|case|break|continue|for|while|do|try|catch|throw|finally|async|await|yield|new|delete|typeof|instanceof|in|of|this|super|null|undefined|true|false|static|get|set|constructor)\b"#),
            types: regex(#"\b(Array|Object|String|Number|Boolean|Function|Symbol|BigInt|Map|Set|Promise|Date|RegExp|Error|JSON|Math|console)\b"#),
            strings: doubleQuoteString, comments: slashComment, numbers: numberPattern,
            functions: functionCall, properties: nil
        )
        rules["javascript"] = jsRules
        rules["js"] = jsRules
        rules["typescript"] = jsRules
        rules["ts"] = jsRules

        // Python
        let pyRules = LanguageRules(
            keywords: regex(#"\b(def|class|import|from|as|return|if|elif|else|for|while|break|continue|pass|raise|try|except|finally|with|yield|lambda|and|or|not|in|is|True|False|None|global|nonlocal|async|await|match|case)\b"#),
            types: regex(#"\b(int|str|float|bool|list|dict|set|tuple|bytes|type|object|Exception|range|enumerate|zip|map|filter|print|len|open|self|cls)\b"#),
            strings: doubleQuoteString, comments: hashComment, numbers: numberPattern,
            functions: functionCall, properties: nil
        )
        rules["python"] = pyRules
        rules["py"] = pyRules

        // JSON
        rules["json"] = LanguageRules(
            keywords: regex(#"\b(true|false|null)\b"#),
            types: nil, strings: doubleQuoteString, comments: nil, numbers: numberPattern,
            functions: nil, properties: nil
        )

        // Rust
        let rustRules = LanguageRules(
            keywords: regex(#"\b(fn|let|mut|const|static|struct|enum|trait|impl|type|use|mod|pub|crate|self|Self|super|return|if|else|match|loop|while|for|in|break|continue|move|ref|where|async|await|dyn|unsafe|extern|true|false|as)\b"#),
            types: regex(#"\b(i8|i16|i32|i64|i128|isize|u8|u16|u32|u64|u128|usize|f32|f64|bool|char|str|String|Vec|Option|Result|Box|Rc|Arc|HashMap|HashSet)\b"#),
            strings: doubleQuoteString, comments: slashComment, numbers: numberPattern,
            functions: functionCall, properties: nil
        )
        rules["rust"] = rustRules
        rules["rs"] = rustRules

        // Go
        let goRules = LanguageRules(
            keywords: regex(#"\b(func|var|const|type|struct|interface|map|chan|package|import|return|if|else|switch|case|default|for|range|break|continue|go|select|defer|fallthrough|true|false|nil|iota)\b"#),
            types: regex(#"\b(int|int8|int16|int32|int64|uint|uint8|uint16|uint32|uint64|float32|float64|complex64|complex128|bool|byte|rune|string|error|any)\b"#),
            strings: doubleQuoteString, comments: slashComment, numbers: numberPattern,
            functions: functionCall, properties: nil
        )
        rules["go"] = goRules
        rules["golang"] = goRules

        // Shell/Bash
        let shRules = LanguageRules(
            keywords: regex(#"\b(if|then|else|elif|fi|case|esac|for|while|until|do|done|in|function|return|exit|break|continue|export|local|true|false)\b"#),
            types: regex(#"\b(echo|cd|pwd|ls|cat|grep|sed|awk|find|xargs|sort|uniq|wc|head|tail|cut|tr|chmod|mkdir|rm|cp|mv|touch|test|read|eval|exec|set)\b"#),
            strings: doubleQuoteString, comments: hashComment, numbers: numberPattern,
            functions: nil, properties: nil
        )
        rules["shell"] = shRules
        rules["bash"] = shRules
        rules["sh"] = shRules
        rules["zsh"] = shRules

        // SQL
        rules["sql"] = LanguageRules(
            keywords: regex(#"\b(?i)(SELECT|FROM|WHERE|JOIN|LEFT|RIGHT|INNER|OUTER|ON|AND|OR|NOT|IN|EXISTS|BETWEEN|LIKE|IS|NULL|TRUE|FALSE|ORDER|BY|GROUP|HAVING|LIMIT|OFFSET|INSERT|INTO|VALUES|UPDATE|SET|DELETE|CREATE|TABLE|INDEX|VIEW|DROP|ALTER|ADD|COLUMN|PRIMARY|KEY|FOREIGN|UNIQUE|DEFAULT|UNION|ALL|DISTINCT|AS|CASE|WHEN|THEN|ELSE|END|ASC|DESC|COUNT|SUM|AVG|MIN|MAX)\b"#),
            types: regex(#"\b(?i)(INT|INTEGER|BIGINT|SMALLINT|DECIMAL|NUMERIC|FLOAT|DOUBLE|CHAR|VARCHAR|TEXT|DATE|TIME|DATETIME|TIMESTAMP|BOOLEAN|BLOB|BINARY)\b"#),
            strings: singleQuoteString,
            comments: try! NSRegularExpression(pattern: #"--.*$"#, options: .anchorsMatchLines),
            numbers: numberPattern, functions: functionCall, properties: nil
        )

        // HTML/XML
        let htmlRules = LanguageRules(
            keywords: regex(#"</?[a-zA-Z][a-zA-Z0-9]*"#),
            types: regex(#"\s([a-zA-Z][a-zA-Z0-9-]*)="#),
            strings: doubleQuoteString,
            comments: try! NSRegularExpression(pattern: #"<!--[\s\S]*?-->"#),
            numbers: nil, functions: nil, properties: nil
        )
        rules["html"] = htmlRules
        rules["xml"] = htmlRules

        // CSS
        rules["css"] = LanguageRules(
            keywords: regex(#"\b(important|inherit|initial|unset|none|auto|block|inline|flex|grid|absolute|relative|fixed|sticky|hidden|visible|solid|dashed|dotted|transparent)\b"#),
            types: nil, strings: doubleQuoteString, comments: multiLineComment,
            numbers: try! NSRegularExpression(pattern: #"-?\d+\.?\d*(px|em|rem|%|vh|vw|deg|s|ms)?\b"#),
            functions: functionCall, properties: regex(#"([a-z-]+)\s*:"#)
        )
    }

    private func regex(_ pattern: String) -> NSRegularExpression? {
        try? NSRegularExpression(pattern: pattern)
    }

    // MARK: - Highlighting

    func highlight(code: String, language: String?) -> NSAttributedString {
        // Check cache first
        var hasher = Hasher()
        hasher.combine(code)
        hasher.combine(language)
        let cacheKey = hasher.finalize()
        
        if let cached = cache.get(cacheKey) {
            return cached
        }
        
        let attributed = NSMutableAttributedString(string: code)
        let fullRange = NSRange(location: 0, length: attributed.length)

        attributed.addAttribute(.font, value: pool.monoFont, range: fullRange)
        attributed.addAttribute(.foregroundColor, value: ResourcePool.Colors.text, range: fullRange)

        guard let lang = language?.lowercased(), let langRules = rules[lang] else {
            cache.set(cacheKey, value: attributed)
            return attributed
        }

        var highlighted: [NSRange] = []

        // Apply in precedence order: comments > strings > numbers > keywords > types > functions > properties
        if let pattern = langRules.comments {
            apply(pattern, to: attributed, color: ResourcePool.Colors.comment, tracked: &highlighted)
        }

        // Multi-line comments for C-style languages
        if ["swift", "javascript", "js", "typescript", "ts", "rust", "rs", "go", "golang"].contains(lang) {
            apply(multiLineComment, to: attributed, color: ResourcePool.Colors.comment, tracked: &highlighted)
        }

        if let pattern = langRules.strings {
            apply(pattern, to: attributed, color: ResourcePool.Colors.string, tracked: &highlighted)
        }

        // Additional string patterns for specific languages
        if ["javascript", "js", "typescript", "ts", "python", "py"].contains(lang) {
            apply(singleQuoteString, to: attributed, color: ResourcePool.Colors.string, tracked: &highlighted)
        }
        if ["javascript", "js", "typescript", "ts"].contains(lang) {
            apply(backtickString, to: attributed, color: ResourcePool.Colors.string, tracked: &highlighted)
        }
        if ["python", "py"].contains(lang) {
            apply(tripleQuoteString, to: attributed, color: ResourcePool.Colors.string, tracked: &highlighted)
        }

        if let pattern = langRules.numbers {
            apply(pattern, to: attributed, color: ResourcePool.Colors.number, tracked: &highlighted)
        }

        if let pattern = langRules.keywords {
            apply(pattern, to: attributed, color: ResourcePool.Colors.keyword, tracked: &highlighted)
        }

        if let pattern = langRules.types {
            apply(pattern, to: attributed, color: ResourcePool.Colors.type, tracked: &highlighted)
        }

        if let pattern = langRules.functions {
            applyCapture(pattern, to: attributed, color: ResourcePool.Colors.function, tracked: &highlighted)
        }

        if let pattern = langRules.properties {
            applyCapture(pattern, to: attributed, color: ResourcePool.Colors.property, tracked: &highlighted)
        }

        // Cache the result
        cache.set(cacheKey, value: attributed)
        return attributed
    }

    // MARK: - Pattern Application

    private func apply(_ regex: NSRegularExpression, to attributed: NSMutableAttributedString, color: NSColor, tracked: inout [NSRange]) {
        let range = NSRange(location: 0, length: attributed.length)
        regex.enumerateMatches(in: attributed.string, range: range) { match, _, _ in
            guard let r = match?.range, !overlaps(r, tracked) else { return }
            attributed.addAttribute(.foregroundColor, value: color, range: r)
            tracked.append(r)
        }
    }

    private func applyCapture(_ regex: NSRegularExpression, to attributed: NSMutableAttributedString, color: NSColor, tracked: inout [NSRange]) {
        let range = NSRange(location: 0, length: attributed.length)
        regex.enumerateMatches(in: attributed.string, range: range) { match, _, _ in
            guard let match = match, match.numberOfRanges > 1 else { return }
            let r = match.range(at: 1)
            guard r.location != NSNotFound, !overlaps(r, tracked) else { return }
            attributed.addAttribute(.foregroundColor, value: color, range: r)
            tracked.append(r)
        }
    }

    private func overlaps(_ range: NSRange, _ ranges: [NSRange]) -> Bool {
        ranges.contains { NSIntersectionRange(range, $0).length > 0 }
    }

    /// Clears the highlighting cache.
    func clearCache() {
        cache.clear()
    }
}
