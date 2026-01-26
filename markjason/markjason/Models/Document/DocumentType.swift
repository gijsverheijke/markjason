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
        case "md", "markdown":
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
}
