import UniformTypeIdentifiers

enum DocumentType: String, CaseIterable {
    case markdown
    case json
    case jsonc
    case env

    var usesFullFilenameInNamingUI: Bool {
        self == .env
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
        }
    }

    var isJSONLike: Bool {
        self == .json || self == .jsonc
    }

    var defaultNamingInput: String {
        usesFullFilenameInNamingUI ? ".env" : "Untitled"
    }

    func editableFilename(for url: URL) -> String {
        if usesFullFilenameInNamingUI {
            return url.lastPathComponent
        }
        return url.deletingPathExtension().lastPathComponent
    }

    func resolvedFilename(from input: String) -> String {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if usesFullFilenameInNamingUI {
            if DocumentType.isEnvFilename(trimmed) {
                return trimmed
            }
            return "\(trimmed).\(fileExtension)"
        }
        return "\(trimmed).\(fileExtension)"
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
            return .markdown
        }
    }

    static func from(url: URL) -> DocumentType {
        let ext = url.pathExtension
        if isEnvFilename(url.lastPathComponent) {
            return .env
        }
        return from(fileExtension: ext)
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
