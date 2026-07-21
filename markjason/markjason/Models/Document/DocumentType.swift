import UniformTypeIdentifiers

enum DocumentType: String, CaseIterable {
    case markdown
    case json
    case jsonc
    case env
    /// Generic plain-text / source-code file (any extension recognized by
    /// `CodeLanguageRegistry`). Markdown, JSON, JSONC, and .env keep their
    /// dedicated cases — this case is only used for the broader "all text
    /// files and key coding languages" support layer.
    case text

    var usesFullFilenameInNamingUI: Bool {
        self == .env || self == .text
    }

    var utType: UTType {
        switch self {
        case .markdown:
            return UTType(filenameExtension: "md") ?? .plainText
        case .json:
            return .json
        case .jsonc:
            return UTType(filenameExtension: "jsonc") ?? .json
        case .env:
            return UTType(filenameExtension: "env") ?? .plainText
        case .text:
            return .plainText
        }
    }

    var displayName: String {
        switch self {
        case .markdown:
            return "Markdown"
        case .json:
            return "JSON"
        case .jsonc:
            return "JSONC"
        case .env:
            return "Env"
        case .text:
            return "Text"
        }
    }

    var fileExtension: String {
        switch self {
        case .markdown:
            return "md"
        case .json:
            return "json"
        case .jsonc:
            return "jsonc"
        case .env:
            return "env"
        case .text:
            return "txt"
        }
    }

    var highlightrLanguage: String {
        switch self {
        case .markdown:
            return "markdown"
        case .json:
            return "json"
        case .jsonc:
            return "jsonc"
        case .env:
            return "bash"
        case .text:
            return "plaintext"
        }
    }

    /// Language hint passed to the syntax highlighter. For `.text`, this resolves
    /// the URL through `CodeLanguageRegistry` to pick the best language; other
    /// cases return their fixed `highlightrLanguage`.
    func languageHint(for url: URL?) -> String {
        if self == .text, let url, let lang = CodeLanguageRegistry.language(for: url) {
            return lang.identifier
        }
        return highlightrLanguage
    }

    var isJSONLike: Bool {
        self == .json || self == .jsonc
    }

    var defaultNamingInput: String {
        switch self {
        case .env:
            return ".env"
        case .text:
            return "Untitled.txt"
        default:
            return "Untitled"
        }
    }

    func editableFilename(for url: URL) -> String {
        if usesFullFilenameInNamingUI {
            return url.lastPathComponent
        }
        return url.deletingPathExtension().lastPathComponent
    }

    func resolvedFilename(from input: String) -> String {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        switch self {
        case .env:
            if DocumentType.isEnvFilename(trimmed) {
                return trimmed
            }
            return "\(trimmed).\(fileExtension)"
        case .text:
            if CodeLanguageRegistry.isRecognizedFilename(trimmed) {
                return trimmed
            }
            let extensionValue = URL(fileURLWithPath: trimmed).pathExtension
            if extensionValue.isEmpty {
                return "\(trimmed).\(fileExtension)"
            }
            if CodeLanguageRegistry.isRecognizedExtension(extensionValue) {
                return trimmed
            }
            return "\((trimmed as NSString).deletingPathExtension).\(fileExtension)"
        default:
            return "\(trimmed).\(fileExtension)"
        }
    }

    func validateNamingInput(_ input: String) -> String? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return "Filename cannot be empty"
        }

        if trimmed == "." || trimmed == ".." {
            return "Filename is not valid"
        }

        let invalidChars = CharacterSet(charactersIn: "/\\:*?\"<>|")
        if trimmed.unicodeScalars.contains(where: { invalidChars.contains($0) }) {
            return "Filename contains invalid characters"
        }

        if !usesFullFilenameInNamingUI && trimmed.hasPrefix(".") {
            return "Filename cannot start with a dot"
        }

        return nil
    }

    static func isEnvFilename(_ filename: String) -> Bool {
        let lowercase = filename.lowercased()
        return lowercase == ".env"
            || lowercase.hasPrefix(".env.")
            || lowercase.hasSuffix(".env")
    }

    static func from(utType: UTType?) -> DocumentType {
        guard let utType = utType else { return .markdown }

        if utType.identifier == "sh.markjason.env" {
            return .env
        }

        if utType.identifier == "net.daringfireball.markdown" || utType.identifier == "sh.markjason.mdx" {
            return .markdown
        }

        if utType.conforms(to: .json) {
            // Check if it's specifically a JSONC type
            if utType.identifier == "sh.markjason.jsonc" {
                return .jsonc
            }
            return .json
        }
        
        // Check for JSONC UTType
        if utType.identifier == "sh.markjason.jsonc" {
            return .jsonc
        }

        if utType.conforms(to: .sourceCode) || utType.conforms(to: .text) || utType.conforms(to: .plainText) {
            return .text
        }
        
        return .markdown
    }

    static func from(fileExtension: String) -> DocumentType {
        switch fileExtension.lowercased() {
        case "json":
            return .json
        case "jsonc":
            return .jsonc
        case "md", "markdown", "mdx", "mdoc", "mdown", "mkd", "mkdn":
            return .markdown
        case "env":
            return .env
        default:
            if CodeLanguageRegistry.isRecognizedExtension(fileExtension) {
                return .text
            }
            return .markdown
        }
    }

    static func from(url: URL) -> DocumentType {
        openableType(for: url) ?? .markdown
    }

    /// Returns the supported document type for a URL, or nil when markjason
    /// should not offer/open the file.
    static func openableType(for url: URL) -> DocumentType? {
        let filename = url.lastPathComponent.lowercased()
        if isEnvFilename(filename) { return .env }
        let ext = url.pathExtension.lowercased()
        switch ext {
        case "md", "markdown", "mdx", "mdoc", "mdown", "mkd", "mkdn",
             "json", "jsonc", "env":
            return from(fileExtension: ext)
        default:
            break
        }
        return CodeLanguageRegistry.language(for: url) == nil ? nil : .text
    }

    /// Returns true if the URL is one of the file types markjason can open
    /// (Markdown, JSON, JSONC, .env, or any text/code file recognized by
    /// `CodeLanguageRegistry`).
    static func isOpenable(url: URL) -> Bool {
        openableType(for: url) != nil
    }

    /// Classifies content after it has been read successfully. Known extensions keep
    /// their established behavior; files with unknown extensions become JSON when
    /// their contents are valid JSON, and plain text otherwise.
    static func typeForOpenedContent(at url: URL, text: String) -> DocumentType {
        if let knownType = openableType(for: url) {
            return knownType
        }

        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty,
           let data = trimmed.data(using: .utf8),
           (try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])) != nil {
            return .json
        }

        return .text
    }

    /// Strictly decodes the ordinary text formats markjason edits. UTF-8 alone is
    /// not enough to identify text because control-byte binary payloads can also be
    /// valid UTF-8; allow only the control characters used in normal text files.
    static func decodeOpenedText(from data: Data) -> String? {
        guard let text = String(data: data, encoding: .utf8) else { return nil }

        let containsBinaryControlCharacter = text.unicodeScalars.contains { scalar in
            guard scalar.properties.generalCategory == .control else { return false }
            return scalar.value != 0x09 && scalar.value != 0x0A && scalar.value != 0x0D
        }
        return containsBinaryControlCharacter ? nil : text
    }

    /// Detect document type from content (used for clipboard paste)
    /// Defaults to markdown, detects JSON/JSONC if valid
    static func from(content: String) -> DocumentType {
        guard content.utf8.count <= 1_000_000 else { return .markdown }

        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)

        if (trimmed.hasPrefix("{") || trimmed.hasPrefix("[")) {
            if let data = trimmed.data(using: .utf8),
               (try? JSONSerialization.jsonObject(with: data)) != nil {
                return .json
            }
            let stripped = JSONCStripper.strip(trimmed)
            if let data = stripped.data(using: .utf8),
               (try? JSONSerialization.jsonObject(with: data)) != nil {
                return .jsonc
            }
        }

        return .markdown
    }

    private static let envLineRegex = try! NSRegularExpression(pattern: #"^[A-Za-z_][A-Za-z0-9_]*=.+"#)

    /// Check if content looks like an ENV file (for suggestion prompt, not auto-detection)
    /// Returns true if 2+ of the first 5 non-empty, non-comment lines match KEY=value pattern
    static func looksLikeEnv(content: String) -> Bool {
        let lines = content.components(separatedBy: .newlines).prefix(10)
        let regex = envLineRegex

        var envLineCount = 0
        var checkedLines = 0

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            // Skip empty lines and comments
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }

            checkedLines += 1
            let range = NSRange(trimmed.startIndex..., in: trimmed)
            if regex.firstMatch(in: trimmed, range: range) != nil {
                envLineCount += 1
            }

            // Only check first 5 non-empty, non-comment lines
            if checkedLines >= 5 { break }
        }

        // If 2+ of first 5 lines match KEY=value pattern, suggest .env
        return envLineCount >= 2
    }
}
