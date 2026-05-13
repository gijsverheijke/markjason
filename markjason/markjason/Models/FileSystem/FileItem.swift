import Foundation

@Observable
class FileItem: Identifiable, Hashable {
    let id: UUID
    let url: URL
    let name: String
    let isDirectory: Bool
    let isHidden: Bool
    let fileType: DocumentType?
    
    // Pre-computed for performance - avoid recalculating
    let isSupportedFile: Bool

    var children: [FileItem]?
    var isExpanded: Bool = false
    private var childrenLoaded: Bool = false

    init(url: URL) {
        let isHidden = (try? url.resourceValues(forKeys: [.isHiddenKey]))?.isHidden ?? false

        self.id = UUID()
        self.url = url
        self.name = url.lastPathComponent
        self.isHidden = isHidden

        var isDir: ObjCBool = false
        FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir)
        self.isDirectory = isDir.boolValue

        if isDir.boolValue {
            self.fileType = nil
            self.isSupportedFile = false
        } else {
            let ext = url.pathExtension.lowercased()
            let filename = url.lastPathComponent.lowercased()
            if ext == "md" || ext == "markdown" || ext == "mdx" || ext == "mdoc" || ext == "mdown" || ext == "mkd" || ext == "mkdn" {
                self.fileType = .markdown
                self.isSupportedFile = true
            } else if ext == "json" {
                self.fileType = .json
                self.isSupportedFile = true
            } else if ext == "env" || DocumentType.isEnvFilename(filename) {
                self.fileType = .env
                self.isSupportedFile = true
            } else {
                self.fileType = nil
                self.isSupportedFile = false
            }
        }
    }

    var hasChildren: Bool {
        isDirectory
    }

    /// Load immediate children of this folder (not recursive)
    func loadChildren() {
        guard isDirectory, !childrenLoaded else { return }

        let fileManager = FileManager.default

        guard let contents = try? fileManager.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: [.isDirectoryKey, .isHiddenKey],
            options: []
        ) else {
            children = []
            childrenLoaded = true
            return
        }

        // Filter and sort children
        let items = contents
            .compactMap { url -> FileItem? in
                let item = FileItem(url: url)
                // Only include directories and supported files
                if item.isDirectory || item.isSupportedFile {
                    return item
                }
                return nil
            }
            .sorted { item1, item2 in
                // Directories first, visible items before hidden items, then alphabetically
                if item1.isDirectory != item2.isDirectory {
                    return item1.isDirectory
                }
                if item1.isHidden != item2.isHidden {
                    return !item1.isHidden
                }
                return item1.name.localizedCaseInsensitiveCompare(item2.name) == .orderedAscending
            }

        children = items
        childrenLoaded = true
    }

    func reloadChildren() {
        childrenLoaded = false
        children = nil
        loadChildren()
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    static func == (lhs: FileItem, rhs: FileItem) -> Bool {
        lhs.id == rhs.id
    }
}
