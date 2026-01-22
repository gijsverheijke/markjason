import UniformTypeIdentifiers

enum DocumentType: String, CaseIterable {
    case markdown
    case json

    var utType: UTType {
        switch self {
        case .markdown:
            return UTType(filenameExtension: "md") ?? .plainText
        case .json:
            return .json
        }
    }

    var displayName: String {
        switch self {
        case .markdown:
            return "Markdown"
        case .json:
            return "JSON"
        }
    }

    var fileExtension: String {
        switch self {
        case .markdown:
            return "md"
        case .json:
            return "json"
        }
    }

    var highlightrLanguage: String {
        switch self {
        case .markdown:
            return "markdown"
        case .json:
            return "json"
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
        default:
            return .markdown
        }
    }

    static func from(url: URL) -> DocumentType {
        return from(fileExtension: url.pathExtension)
    }
}
