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
    private let maxPins = 20

    // Stored properties for observation
    var recents: [SidebarEntry] = []
    var pins: [SidebarEntry] = []

    private init() {
        // Load from UserDefaults on init
        recents = loadEntries(forKey: recentKey)
        pins = loadEntries(forKey: pinnedKey)
    }

    private func persistRecents() {
        saveEntriesAsync(recents, forKey: recentKey)
    }

    private func persistPins() {
        saveEntriesAsync(pins, forKey: pinnedKey)
    }

    func addRecent(url: URL, isDirectory: Bool) {
        addRecent(url: url, isDirectory: isDirectory, bookmarkData: makeBookmarkData(for: url))
    }

    /// Records a recent item using bookmark data already prepared off the main thread.
    /// A nil prepared bookmark deliberately stays nil rather than retrying provider access here.
    func addRecent(url: URL, isDirectory: Bool, preparedBookmarkData: Data?) {
        addRecent(url: url, isDirectory: isDirectory, bookmarkData: preparedBookmarkData)
    }

    private func addRecent(url: URL, isDirectory: Bool, bookmarkData: Data?) {
        if let index = recents.firstIndex(where: { $0.path == url.path }) {
            var existing = recents.remove(at: index)
            existing.lastAccess = Date()
            existing.bookmarkData = bookmarkData ?? existing.bookmarkData
            recents.insert(existing, at: 0)
        } else {
            recents.insert(SidebarEntry(url: url, isDirectory: isDirectory, bookmarkData: bookmarkData), at: 0)
        }

        if recents.count > maxRecents {
            recents = Array(recents.prefix(maxRecents))
        }

        persistRecents()
    }

    func removeRecent(_ entry: SidebarEntry) {
        recents.removeAll { $0.path == entry.path }
        persistRecents()
    }

    func clearRecents() {
        recents.removeAll()
        persistRecents()
    }

    func togglePin(url: URL, isDirectory: Bool) {
        if let index = pins.firstIndex(where: { $0.path == url.path }) {
            pins.remove(at: index)
        } else {
            let bookmarkData = makeBookmarkData(for: url)
            pins.insert(SidebarEntry(url: url, isDirectory: isDirectory, bookmarkData: bookmarkData), at: 0)
            if pins.count > maxPins {
                pins = Array(pins.prefix(maxPins))
            }
        }
        persistPins()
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
            persistRecents()
            persistPins()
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

    private func saveEntriesAsync(_ items: [SidebarEntry], forKey key: String) {
        let itemsToEncode = items
        DispatchQueue.global(qos: .utility).async {
            if let data = try? JSONEncoder().encode(itemsToEncode) {
                UserDefaults.standard.set(data, forKey: key)
            }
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
