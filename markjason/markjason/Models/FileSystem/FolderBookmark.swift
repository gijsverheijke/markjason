import Foundation

struct FolderBookmark: Codable, Identifiable {
    let id: UUID
    let bookmarkData: Data
    let name: String

    init(url: URL) throws {
        self.id = UUID()
        self.name = url.lastPathComponent
        self.bookmarkData = try url.bookmarkData(
            options: .withSecurityScope,
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        )
    }

    func resolveURL() -> URL? {
        var isStale = false
        guard let url = try? URL(
            resolvingBookmarkData: bookmarkData,
            options: .withSecurityScope,
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        ) else {
            return nil
        }

        if isStale {
            // Bookmark needs to be recreated
            return nil
        }

        return url
    }
}

class FolderBookmarkStore {
    static let shared = FolderBookmarkStore()

    private let userDefaultsKey = "folderBookmarks"

    var bookmarks: [FolderBookmark] {
        get {
            guard let data = UserDefaults.standard.data(forKey: userDefaultsKey),
                  let bookmarks = try? JSONDecoder().decode([FolderBookmark].self, from: data)
            else {
                return []
            }
            return bookmarks
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                UserDefaults.standard.set(data, forKey: userDefaultsKey)
            }
        }
    }

    func addBookmark(for url: URL) throws {
        let bookmark = try FolderBookmark(url: url)
        var current = bookmarks
        current.append(bookmark)
        bookmarks = current
    }

    func removeBookmark(_ bookmark: FolderBookmark) {
        bookmarks = bookmarks.filter { $0.id != bookmark.id }
    }
}
