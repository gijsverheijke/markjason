import Foundation
import SwiftUI

struct SidebarEntry: Codable, Identifiable, Hashable {
    let id: UUID
    let path: String
    let isDirectory: Bool
    var lastAccess: Date
    var bookmarkData: Data?

    init(url: URL, isDirectory: Bool, lastAccess: Date = Date(), bookmarkData: Data? = nil) {
        self.id = UUID()
        self.path = url.path
        self.isDirectory = isDirectory
        self.lastAccess = lastAccess
        self.bookmarkData = bookmarkData
    }

    var url: URL {
        URL(fileURLWithPath: path)
    }
}

@Observable
class SidebarStore {
    static let shared = SidebarStore()

    private let recentKey = "sidebarRecents"
    private let pinnedKey = "sidebarPins"
    private let maxRecents = 20

    private init() {}

    var recents: [SidebarEntry] {
        get { loadEntries(forKey: recentKey) }
        set { saveEntries(newValue, forKey: recentKey) }
    }

    var pins: [SidebarEntry] {
        get { loadEntries(forKey: pinnedKey) }
        set { saveEntries(newValue, forKey: pinnedKey) }
    }

    func addRecent(url: URL, isDirectory: Bool) {
        let bookmarkData = makeBookmarkData(for: url)
        var items = recents
        if let index = items.firstIndex(where: { $0.path == url.path }) {
            var existing = items.remove(at: index)
            existing.lastAccess = Date()
            existing.bookmarkData = bookmarkData ?? existing.bookmarkData
            items.insert(existing, at: 0)
        } else {
            items.insert(SidebarEntry(url: url, isDirectory: isDirectory, bookmarkData: bookmarkData), at: 0)
        }

        if items.count > maxRecents {
            items = Array(items.prefix(maxRecents))
        }

        recents = items
    }

    func togglePin(url: URL, isDirectory: Bool) {
        let bookmarkData = makeBookmarkData(for: url)
        var items = pins
        if let index = items.firstIndex(where: { $0.path == url.path }) {
            items.remove(at: index)
        } else {
            items.insert(SidebarEntry(url: url, isDirectory: isDirectory, bookmarkData: bookmarkData), at: 0)
        }
        pins = items
    }

    func isPinned(url: URL) -> Bool {
        pins.contains(where: { $0.path == url.path })
    }

    func resolveURL(for entry: SidebarEntry) -> (url: URL, isStale: Bool)? {
        guard let bookmarkData = entry.bookmarkData else { return nil }
        var isStale = false
        guard let url = try? URL(
            resolvingBookmarkData: bookmarkData,
            options: .withSecurityScope,
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        ) else {
            return nil
        }
        return (url, isStale)
    }

    func refreshEntry(for url: URL, isDirectory: Bool, originalPath: String) {
        let bookmarkData = makeBookmarkData(for: url)
        if originalPath == url.path {
            recents = recents.map { entry in
                guard entry.path == originalPath else { return entry }
                var updated = entry
                updated.bookmarkData = bookmarkData ?? updated.bookmarkData
                updated.lastAccess = Date()
                return updated
            }
            pins = pins.map { entry in
                guard entry.path == originalPath else { return entry }
                var updated = entry
                updated.bookmarkData = bookmarkData ?? updated.bookmarkData
                updated.lastAccess = Date()
                return updated
            }
        } else {
            let wasPinned = pins.contains(where: { $0.path == originalPath })
            recents.removeAll { $0.path == originalPath }
            pins.removeAll { $0.path == originalPath }
            addRecent(url: url, isDirectory: isDirectory)
            if wasPinned {
                togglePin(url: url, isDirectory: isDirectory)
            }
        }
    }

    private func loadEntries(forKey key: String) -> [SidebarEntry] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let items = try? JSONDecoder().decode([SidebarEntry].self, from: data) else {
            return []
        }
        return items
    }

    private func saveEntries(_ items: [SidebarEntry], forKey key: String) {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private func makeBookmarkData(for url: URL) -> Data? {
        let didStartAccessing = url.startAccessingSecurityScopedResource()
        defer {
            if didStartAccessing {
                url.stopAccessingSecurityScopedResource()
            }
        }
        return try? url.bookmarkData(
            options: .withSecurityScope,
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        )
    }
}
