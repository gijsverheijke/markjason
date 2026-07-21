import SwiftUI

/// Centralized file type detection for consistent icon display across the app.
/// Used by: SearchResultRow, FileBrowserView, PinnedItemRow, RecentItemRow
enum FileTypeHelper {
    /// Returns the appropriate SF Symbol name for a file or directory
    static func iconName(for url: URL, isDirectory: Bool) -> String {
        if isDirectory { return "folder" }

        let ext = url.pathExtension.lowercased()
        let filename = url.lastPathComponent.lowercased()

        switch ext {
        case "md", "markdown", "mdx", "mdoc", "mdown", "mkd", "mkdn":
            return "doc.text"
        case "json", "jsonc":
            return "curlybraces"
        case "env":
            return "key.fill"
        default:
            if DocumentType.isEnvFilename(filename) {
                return "key.fill"
            }
            if CodeLanguageRegistry.isRecognized(url: url) {
                return "chevron.left.forwardslash.chevron.right"
            }
            return "doc"
        }
    }

    /// Returns the appropriate SF Symbol name with .fill suffix for file icons
    static func iconNameFilled(for url: URL, isDirectory: Bool) -> String {
        if isDirectory { return "folder.fill" }

        let ext = url.pathExtension.lowercased()
        let filename = url.lastPathComponent.lowercased()

        switch ext {
        case "md", "markdown", "mdx", "mdoc", "mdown", "mkd", "mkdn":
            return "doc.text.fill"
        case "json", "jsonc":
            return "curlybraces"
        case "env":
            return "key.fill"
        default:
            if DocumentType.isEnvFilename(filename) {
                return "key.fill"
            }
            if CodeLanguageRegistry.isRecognized(url: url) {
                return "chevron.left.forwardslash.chevron.right"
            }
            return "doc.fill"
        }
    }

    /// Returns the appropriate color for a file or directory icon
    /// - Parameters:
    ///   - url: The file URL
    ///   - isDirectory: Whether it's a directory
    ///   - opacity: Optional opacity to apply (default 1.0)
    static func iconColor(for url: URL, isDirectory: Bool, opacity: CGFloat = 1.0) -> Color {
        if isDirectory {
            return opacity < 1.0 ? Theme.tertiaryTextColor : Theme.secondaryTextColor
        }

        let ext = url.pathExtension.lowercased()
        let filename = url.lastPathComponent.lowercased()

        let baseColor: Color
        switch ext {
        case "md", "markdown", "mdx", "mdoc", "mdown", "mkd", "mkdn":
            baseColor = Theme.markdownColor
        case "json", "jsonc":
            baseColor = Theme.jsonColor
        case "env":
            baseColor = Theme.envColor
        default:
            if DocumentType.isEnvFilename(filename) {
                baseColor = Theme.envColor
            } else if CodeLanguageRegistry.isRecognized(url: url) {
                baseColor = Theme.textColor
            } else {
                return opacity < 1.0 ? Theme.tertiaryTextColor : Theme.secondaryTextColor
            }
        }

        return opacity < 1.0 ? baseColor.opacity(opacity) : baseColor
    }
}
