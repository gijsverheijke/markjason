import UniformTypeIdentifiers

enum DocumentType: String, CaseIterable {
    case markdown
    case json
    case env

    var utType: UTType {
        switch self {
        case .markdown:
            return UTType(filenameExtension: "md") ?? .plainText
        case .json:
            return .json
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
        case .env:
            return "bash"  // Close enough for KEY=value highlighting
        }
    }

    static func from(utType: UTType?) -> DocumentType {
        guard let utType = utType else { return .markdown }

        if utType.conforms(to: .json) {
            return .json
        }
        return .markdown
    }

    static func from(fileExtension: String) -> DocumentType {
        switch fileExtension.lowercased() {
        case "json":
            return .json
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
        // Handle .env files (which have no extension but start with dot)
        if url.lastPathComponent.lowercased().hasPrefix(".env") {
            return .env
        }
        return from(fileExtension: ext)
    }

    /// Detect document type from content (used for clipboard paste)
    /// Defaults to markdown, detects JSON if valid
    static func from(content: String) -> DocumentType {
        // Size check - skip JSON detection for large content (>1MB)
        guard content.utf8.count <= 1_000_000 else { return .markdown }

        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)

        // JSON detection - must start with { or [ to be valid JSON
        if (trimmed.hasPrefix("{") || trimmed.hasPrefix("[")),
           let data = trimmed.data(using: .utf8),
           (try? JSONSerialization.jsonObject(with: data)) != nil {
            return .json
        }

        return .markdown
    }

    /// Check if content looks like an ENV file (for suggestion prompt, not auto-detection)
    /// Returns true if 2+ of the first 5 non-empty, non-comment lines match KEY=value pattern
    static func looksLikeEnv(content: String) -> Bool {
        let lines = content.components(separatedBy: .newlines).prefix(10)
        let envPattern = #"^[A-Za-z_][A-Za-z0-9_]*=.+"#
        guard let regex = try? NSRegularExpression(pattern: envPattern) else { return false }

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
