import AppKit

/// Language-aware syntax highlighter for code blocks.
/// Uses pre-compiled regex patterns for fast, allocation-efficient highlighting.
final class CodeBlockHighlighter {
    static let shared = CodeBlockHighlighter()

    private let pool = ResourcePool.shared

    // MARK: - Language Definitions

    private struct LanguageRules {
        let keywords: NSRegularExpression?
        let types: NSRegularExpression?
        let strings: NSRegularExpression?
        let comments: NSRegularExpression?
        let numbers: NSRegularExpression?
        let functions: NSRegularExpression?
        let properties: NSRegularExpression?
    }

    private var languageRules: [String: LanguageRules] = [:]

    // MARK: - Shared Patterns

    private let doubleQuoteString: NSRegularExpression
    private let singleQuoteString: NSRegularExpression
    private let backtickString: NSRegularExpression
    private let tripleDoubleQuoteString: NSRegularExpression
    private let singleLineComment: NSRegularExpression
    private let hashComment: NSRegularExpression
    private let multiLineComment: NSRegularExpression
    private let numberPattern: NSRegularExpression
    private let functionCall: NSRegularExpression

    // MARK: - Initialization

    private init() {
        // Compile shared patterns
        doubleQuoteString = try! NSRegularExpression(pattern: #""(?:[^"\\]|\\.)*""#)
        singleQuoteString = try! NSRegularExpression(pattern: #"'(?:[^'\\]|\\.)*'"#)
        backtickString = try! NSRegularExpression(pattern: #"`(?:[^`\\]|\\.)*`"#)
        tripleDoubleQuoteString = try! NSRegularExpression(pattern: #""{3}[\s\S]*?"{3}"#)
        singleLineComment = try! NSRegularExpression(pattern: #"//.*$"#, options: .anchorsMatchLines)
        hashComment = try! NSRegularExpression(pattern: #"#.*$"#, options: .anchorsMatchLines)
        multiLineComment = try! NSRegularExpression(pattern: #"/\*[\s\S]*?\*/"#)
        numberPattern = try! NSRegularExpression(pattern: #"\b-?\d+\.?\d*(?:[eE][+-]?\d+)?\b"#)
        functionCall = try! NSRegularExpression(pattern: #"\b([a-zA-Z_][a-zA-Z0-9_]*)\s*\("#)

        // Initialize language rules
        setupSwiftRules()
        setupJavaScriptRules()
        setupPythonRules()
        setupJSONRules()
        setupRustRules()
        setupGoRules()
        setupShellRules()
        setupSQLRules()
        setupHTMLRules()
        setupCSSRules()
    }

    // MARK: - Language Setup

    private func setupSwiftRules() {
        let keywords = try! NSRegularExpression(
            pattern: #"\b(func|let|var|class|struct|enum|protocol|extension|import|return|if|else|guard|switch|case|default|for|while|repeat|break|continue|in|where|try|catch|throw|throws|rethrows|async|await|actor|nonisolated|isolated|some|any|typealias|associatedtype|init|deinit|subscript|static|final|override|mutating|nonmutating|lazy|weak|unowned|fileprivate|private|internal|public|open|inout|convenience|required|optional|dynamic|prefix|postfix|infix|operator|precedencegroup|get|set|willSet|didSet|defer|do|as|is|self|Self|super|nil|true|false|Type|Protocol)\b"#
        )
        let types = try! NSRegularExpression(
            pattern: #"\b(String|Int|Double|Float|Bool|Array|Dictionary|Set|Optional|Result|Error|Void|Any|AnyObject|Never|Character|Data|Date|URL|UUID|CGFloat|CGPoint|CGSize|CGRect|NSObject|NSString|NSArray|NSDictionary)\b"#
        )
        let properties = try! NSRegularExpression(
            pattern: #"\.\s*([a-zA-Z_][a-zA-Z0-9_]*)"#
        )

        languageRules["swift"] = LanguageRules(
            keywords: keywords,
            types: types,
            strings: doubleQuoteString,
            comments: singleLineComment,
            numbers: numberPattern,
            functions: functionCall,
            properties: properties
        )
    }

    private func setupJavaScriptRules() {
        let keywords = try! NSRegularExpression(
            pattern: #"\b(function|const|let|var|class|extends|import|export|default|from|return|if|else|switch|case|break|continue|for|while|do|try|catch|throw|finally|async|await|yield|new|delete|typeof|instanceof|in|of|this|super|null|undefined|true|false|NaN|Infinity|static|get|set|constructor)\b"#
        )
        let types = try! NSRegularExpression(
            pattern: #"\b(Array|Object|String|Number|Boolean|Function|Symbol|BigInt|Map|Set|WeakMap|WeakSet|Promise|Proxy|Reflect|Date|RegExp|Error|JSON|Math|console)\b"#
        )

        languageRules["javascript"] = LanguageRules(
            keywords: keywords,
            types: types,
            strings: doubleQuoteString,
            comments: singleLineComment,
            numbers: numberPattern,
            functions: functionCall,
            properties: nil
        )
        languageRules["js"] = languageRules["javascript"]
        languageRules["typescript"] = languageRules["javascript"]
        languageRules["ts"] = languageRules["javascript"]
    }

    private func setupPythonRules() {
        let keywords = try! NSRegularExpression(
            pattern: #"\b(def|class|import|from|as|return|if|elif|else|for|while|break|continue|pass|raise|try|except|finally|with|yield|lambda|and|or|not|in|is|True|False|None|global|nonlocal|assert|del|async|await|match|case)\b"#
        )
        let types = try! NSRegularExpression(
            pattern: #"\b(int|str|float|bool|list|dict|set|tuple|bytes|bytearray|type|object|Exception|range|enumerate|zip|map|filter|print|len|open|self|cls)\b"#
        )

        languageRules["python"] = LanguageRules(
            keywords: keywords,
            types: types,
            strings: doubleQuoteString,
            comments: hashComment,
            numbers: numberPattern,
            functions: functionCall,
            properties: nil
        )
        languageRules["py"] = languageRules["python"]
    }

    private func setupJSONRules() {
        let keywords = try! NSRegularExpression(pattern: #"\b(true|false|null)\b"#)

        languageRules["json"] = LanguageRules(
            keywords: keywords,
            types: nil,
            strings: doubleQuoteString,
            comments: nil,
            numbers: numberPattern,
            functions: nil,
            properties: nil
        )
    }

    private func setupRustRules() {
        let keywords = try! NSRegularExpression(
            pattern: #"\b(fn|let|mut|const|static|struct|enum|trait|impl|type|use|mod|pub|crate|self|Self|super|return|if|else|match|loop|while|for|in|break|continue|move|ref|where|async|await|dyn|unsafe|extern|true|false|as|box)\b"#
        )
        let types = try! NSRegularExpression(
            pattern: #"\b(i8|i16|i32|i64|i128|isize|u8|u16|u32|u64|u128|usize|f32|f64|bool|char|str|String|Vec|Option|Result|Box|Rc|Arc|Cell|RefCell|Mutex|HashMap|HashSet|BTreeMap|BTreeSet)\b"#
        )

        languageRules["rust"] = LanguageRules(
            keywords: keywords,
            types: types,
            strings: doubleQuoteString,
            comments: singleLineComment,
            numbers: numberPattern,
            functions: functionCall,
            properties: nil
        )
        languageRules["rs"] = languageRules["rust"]
    }

    private func setupGoRules() {
        let keywords = try! NSRegularExpression(
            pattern: #"\b(func|var|const|type|struct|interface|map|chan|package|import|return|if|else|switch|case|default|for|range|break|continue|go|select|defer|fallthrough|goto|true|false|nil|iota)\b"#
        )
        let types = try! NSRegularExpression(
            pattern: #"\b(int|int8|int16|int32|int64|uint|uint8|uint16|uint32|uint64|uintptr|float32|float64|complex64|complex128|bool|byte|rune|string|error|any)\b"#
        )

        languageRules["go"] = LanguageRules(
            keywords: keywords,
            types: types,
            strings: doubleQuoteString,
            comments: singleLineComment,
            numbers: numberPattern,
            functions: functionCall,
            properties: nil
        )
        languageRules["golang"] = languageRules["go"]
    }

    private func setupShellRules() {
        let keywords = try! NSRegularExpression(
            pattern: #"\b(if|then|else|elif|fi|case|esac|for|while|until|do|done|in|function|return|exit|break|continue|export|local|readonly|declare|typeset|unset|shift|source|alias|true|false)\b"#
        )
        let builtins = try! NSRegularExpression(
            pattern: #"\b(echo|cd|pwd|ls|cat|grep|sed|awk|find|xargs|sort|uniq|wc|head|tail|cut|tr|chmod|chown|mkdir|rm|cp|mv|ln|touch|test|read|eval|exec|set)\b"#
        )

        languageRules["shell"] = LanguageRules(
            keywords: keywords,
            types: builtins,
            strings: doubleQuoteString,
            comments: hashComment,
            numbers: numberPattern,
            functions: nil,
            properties: nil
        )
        languageRules["bash"] = languageRules["shell"]
        languageRules["sh"] = languageRules["shell"]
        languageRules["zsh"] = languageRules["shell"]
    }

    private func setupSQLRules() {
        let keywords = try! NSRegularExpression(
            pattern: #"\b(?i)(SELECT|FROM|WHERE|JOIN|LEFT|RIGHT|INNER|OUTER|ON|AND|OR|NOT|IN|EXISTS|BETWEEN|LIKE|IS|NULL|TRUE|FALSE|ORDER|BY|GROUP|HAVING|LIMIT|OFFSET|INSERT|INTO|VALUES|UPDATE|SET|DELETE|CREATE|TABLE|INDEX|VIEW|DROP|ALTER|ADD|COLUMN|PRIMARY|KEY|FOREIGN|REFERENCES|UNIQUE|DEFAULT|CONSTRAINT|CHECK|CASCADE|UNION|ALL|DISTINCT|AS|CASE|WHEN|THEN|ELSE|END|ASC|DESC|COUNT|SUM|AVG|MIN|MAX|COALESCE|CAST|CONVERT)\b"#
        )
        let types = try! NSRegularExpression(
            pattern: #"\b(?i)(INT|INTEGER|BIGINT|SMALLINT|TINYINT|DECIMAL|NUMERIC|FLOAT|REAL|DOUBLE|CHAR|VARCHAR|TEXT|NCHAR|NVARCHAR|NTEXT|DATE|TIME|DATETIME|TIMESTAMP|BOOLEAN|BLOB|BINARY|VARBINARY)\b"#
        )

        languageRules["sql"] = LanguageRules(
            keywords: keywords,
            types: types,
            strings: singleQuoteString,
            comments: try! NSRegularExpression(pattern: #"--.*$"#, options: .anchorsMatchLines),
            numbers: numberPattern,
            functions: functionCall,
            properties: nil
        )
    }

    private func setupHTMLRules() {
        let tags = try! NSRegularExpression(pattern: #"</?[a-zA-Z][a-zA-Z0-9]*"#)
        let attributes = try! NSRegularExpression(pattern: #"\s([a-zA-Z][a-zA-Z0-9-]*)="#)

        languageRules["html"] = LanguageRules(
            keywords: tags,
            types: attributes,
            strings: doubleQuoteString,
            comments: try! NSRegularExpression(pattern: #"<!--[\s\S]*?-->"#),
            numbers: nil,
            functions: nil,
            properties: nil
        )
        languageRules["xml"] = languageRules["html"]
    }

    private func setupCSSRules() {
        let keywords = try! NSRegularExpression(
            pattern: #"\b(important|inherit|initial|unset|none|auto|block|inline|flex|grid|absolute|relative|fixed|sticky|hidden|visible|solid|dashed|dotted|transparent)\b"#
        )
        let properties = try! NSRegularExpression(
            pattern: #"([a-z-]+)\s*:"#
        )

        languageRules["css"] = LanguageRules(
            keywords: keywords,
            types: nil,
            strings: doubleQuoteString,
            comments: multiLineComment,
            numbers: try! NSRegularExpression(pattern: #"-?\d+\.?\d*(px|em|rem|%|vh|vw|deg|s|ms)?\b"#),
            functions: functionCall,
            properties: properties
        )
    }

    // MARK: - Highlighting

    /// Highlights code with language-specific syntax coloring.
    func highlight(code: String, language: String?) -> NSAttributedString {
        let attributed = NSMutableAttributedString(string: code)
        let fullRange = NSRange(location: 0, length: attributed.length)

        // Base styling
        attributed.addAttribute(.font, value: pool.monoFont, range: fullRange)
        attributed.addAttribute(.foregroundColor, value: ResourcePool.Colors.text, range: fullRange)

        // Get language rules
        guard let lang = language?.lowercased(),
              let rules = languageRules[lang] else {
            return attributed
        }

        // Track which ranges are already highlighted (for proper precedence)
        var highlightedRanges: [NSRange] = []

        // Apply highlighting in order of precedence
        // 1. Comments (highest precedence - nothing should override comments)
        if let comments = rules.comments {
            applyPattern(comments, to: attributed, color: ResourcePool.Colors.comment, tracked: &highlightedRanges)
        }

        // Also check for multiline comments in languages that have both
        if lang == "swift" || lang == "javascript" || lang == "js" || lang == "typescript" || lang == "ts" ||
           lang == "rust" || lang == "rs" || lang == "go" || lang == "golang" {
            applyPattern(multiLineComment, to: attributed, color: ResourcePool.Colors.comment, tracked: &highlightedRanges)
        }

        // 2. Strings (second highest - nothing except comments should override)
        if let strings = rules.strings {
            applyPattern(strings, to: attributed, color: ResourcePool.Colors.string, tracked: &highlightedRanges)
        }

        // Also check for single quote strings in JS/Python
        if lang == "javascript" || lang == "js" || lang == "typescript" || lang == "ts" || lang == "python" || lang == "py" {
            applyPattern(singleQuoteString, to: attributed, color: ResourcePool.Colors.string, tracked: &highlightedRanges)
        }

        // Template strings for JS
        if lang == "javascript" || lang == "js" || lang == "typescript" || lang == "ts" {
            applyPattern(backtickString, to: attributed, color: ResourcePool.Colors.string, tracked: &highlightedRanges)
        }

        // Triple-quoted strings for Python
        if lang == "python" || lang == "py" {
            applyPattern(tripleDoubleQuoteString, to: attributed, color: ResourcePool.Colors.string, tracked: &highlightedRanges)
        }

        // 3. Numbers
        if let numbers = rules.numbers {
            applyPattern(numbers, to: attributed, color: ResourcePool.Colors.number, tracked: &highlightedRanges)
        }

        // 4. Keywords
        if let keywords = rules.keywords {
            applyPattern(keywords, to: attributed, color: ResourcePool.Colors.keyword, tracked: &highlightedRanges)
        }

        // 5. Types
        if let types = rules.types {
            applyPattern(types, to: attributed, color: ResourcePool.Colors.type, tracked: &highlightedRanges)
        }

        // 6. Functions
        if let functions = rules.functions {
            applyFunctionPattern(functions, to: attributed, color: ResourcePool.Colors.function, tracked: &highlightedRanges)
        }

        // 7. Properties
        if let properties = rules.properties {
            applyPropertyPattern(properties, to: attributed, color: ResourcePool.Colors.property, tracked: &highlightedRanges)
        }

        return attributed
    }

    // MARK: - Pattern Application

    private func applyPattern(_ regex: NSRegularExpression,
                              to attributed: NSMutableAttributedString,
                              color: NSColor,
                              tracked: inout [NSRange]) {
        let range = NSRange(location: 0, length: attributed.length)
        regex.enumerateMatches(in: attributed.string, range: range) { match, _, _ in
            guard let matchRange = match?.range else { return }
            if !isOverlapping(matchRange, with: tracked) {
                attributed.addAttribute(.foregroundColor, value: color, range: matchRange)
                tracked.append(matchRange)
            }
        }
    }

    private func applyFunctionPattern(_ regex: NSRegularExpression,
                                      to attributed: NSMutableAttributedString,
                                      color: NSColor,
                                      tracked: inout [NSRange]) {
        let range = NSRange(location: 0, length: attributed.length)
        regex.enumerateMatches(in: attributed.string, range: range) { match, _, _ in
            // Capture group 1 is the function name (before the parenthesis)
            guard let match = match, match.numberOfRanges > 1 else { return }
            let nameRange = match.range(at: 1)
            if nameRange.location != NSNotFound && !isOverlapping(nameRange, with: tracked) {
                attributed.addAttribute(.foregroundColor, value: color, range: nameRange)
                tracked.append(nameRange)
            }
        }
    }

    private func applyPropertyPattern(_ regex: NSRegularExpression,
                                      to attributed: NSMutableAttributedString,
                                      color: NSColor,
                                      tracked: inout [NSRange]) {
        let range = NSRange(location: 0, length: attributed.length)
        regex.enumerateMatches(in: attributed.string, range: range) { match, _, _ in
            // Capture group 1 is the property name
            guard let match = match, match.numberOfRanges > 1 else { return }
            let nameRange = match.range(at: 1)
            if nameRange.location != NSNotFound && !isOverlapping(nameRange, with: tracked) {
                attributed.addAttribute(.foregroundColor, value: color, range: nameRange)
                tracked.append(nameRange)
            }
        }
    }

    private func isOverlapping(_ range: NSRange, with ranges: [NSRange]) -> Bool {
        for existing in ranges {
            if NSIntersectionRange(range, existing).length > 0 {
                return true
            }
        }
        return false
    }
}
