import Foundation
import Combine

/// Result type for search items
struct SearchResult: Identifiable, Equatable {
    let id = UUID()
    let url: URL
    let isDirectory: Bool
    let isPinned: Bool
    let category: SearchResultCategory
    /// Reference to sidebar entry for bookmark resolution (nil for open tabs)
    let sidebarEntry: SidebarEntry?

    var name: String {
        url.lastPathComponent
    }

    var displayPath: String {
        let path = url.deletingLastPathComponent().path
        if let homeDir = FileManager.default.homeDirectoryForCurrentUser.path as String? {
            if path.hasPrefix(homeDir) {
                return "~" + path.dropFirst(homeDir.count)
            }
        }
        return path
    }

    static func == (lhs: SearchResult, rhs: SearchResult) -> Bool {
        lhs.url == rhs.url && lhs.isPinned == rhs.isPinned && lhs.category == rhs.category
    }
}

enum SearchResultCategory: String, CaseIterable {
    case pinned = "PINNED"
    case openTabs = "OPEN TABS"
    case recentFiles = "RECENT FILES"
}

/// ViewModel for the CMD+K search overlay
@Observable
class SearchOverlayViewModel {
    var searchText: String = "" {
        didSet {
            scheduleSearch()
        }
    }

    var results: [SearchResult] = []
    var selectedIndex: Int = 0
    var isVisible: Bool = false

    private var searchWorkItem: DispatchWorkItem?
    private let debounceInterval: TimeInterval = 0.1 // 100ms
    private let maxResults = 20

    // Cached sets for O(1) lookups - rebuilt when overlay is shown
    private var cachedPinnedPaths: Set<String> = []
    private var cachedOpenTabPaths: Set<String> = []
    
    /// Show the search overlay
    func show() {
        searchText = ""
        selectedIndex = 0
        rebuildCaches() // Rebuild caches when overlay opens
        performSearch() // Show initial results (pinned + recents)
        isVisible = true
    }

    /// Rebuild cached sets for efficient lookups
    private func rebuildCaches() {
        let store = SidebarStore.shared
        cachedPinnedPaths = Set(store.pins.map { $0.path })
        cachedOpenTabPaths = Set(DocumentManager.shared.openDocuments.compactMap { $0.url?.path })
    }
    
    /// Hide the search overlay
    func hide() {
        isVisible = false
        searchText = ""
        results = []
        selectedIndex = 0
    }
    
    /// Move selection up
    func selectPrevious() {
        guard !results.isEmpty else { return }
        selectedIndex = (selectedIndex - 1 + results.count) % results.count
    }
    
    /// Move selection down
    func selectNext() {
        guard !results.isEmpty else { return }
        selectedIndex = (selectedIndex + 1) % results.count
    }
    
    /// Get the currently selected result
    var selectedResult: SearchResult? {
        guard selectedIndex >= 0 && selectedIndex < results.count else { return nil }
        return results[selectedIndex]
    }
    
    /// Open the selected result
    func openSelected() {
        guard let result = selectedResult else { return }
        openResult(result)
    }
    
    /// Open a specific result
    func openResult(_ result: SearchResult) {
        if result.isDirectory {
            FileTreeController.shared?.openFolder(result.url)
            hide()
            return
        }

        // For files with bookmark data (pinned/recent), resolve the bookmark first
        // This ensures security-scoped access works properly
        if let entry = result.sidebarEntry, let resolved = SidebarStore.shared.resolveURL(for: entry) {
            if resolved.isStale {
                SidebarStore.shared.refreshEntry(for: resolved.url, isDirectory: false, originalPath: entry.path)
            }
            NotificationCenter.default.post(name: .openDocument, object: resolved.url)
        } else {
            // Open tabs don't need bookmark resolution
            NotificationCenter.default.post(name: .openDocument, object: result.url)
        }

        hide()
    }
    
    // MARK: - Private Search Logic
    
    private func scheduleSearch() {
        searchWorkItem?.cancel()
        
        let workItem = DispatchWorkItem { [weak self] in
            self?.performSearch()
        }
        searchWorkItem = workItem
        
        DispatchQueue.main.asyncAfter(deadline: .now() + debounceInterval, execute: workItem)
    }
    
    private func performSearch() {
        let query = searchText.trimmingCharacters(in: .whitespaces).lowercased()
        var allResults: [SearchResult] = []

        let store = SidebarStore.shared

        // 1. Pinned items (files only)
        let pinnedResults = store.pins
            .filter { !$0.isDirectory }
            .compactMap { entry -> SearchResult? in
                guard matchesQuery(entry.url.lastPathComponent, query: query) else { return nil }
                return SearchResult(
                    url: entry.url,
                    isDirectory: false,
                    isPinned: true,
                    category: .pinned,
                    sidebarEntry: entry
                )
            }
        allResults.append(contentsOf: pinnedResults)

        // 2. Open tabs (exclude pinned) - use cached sets for O(1) lookups
        let openTabResults = DocumentManager.shared.openDocuments
            .compactMap { doc -> SearchResult? in
                guard let url = doc.url else { return nil }
                guard !cachedPinnedPaths.contains(url.path) else { return nil }
                guard matchesQuery(url.lastPathComponent, query: query) else { return nil }
                return SearchResult(
                    url: url,
                    isDirectory: false,
                    isPinned: false,
                    category: .openTabs,
                    sidebarEntry: nil  // No bookmark needed - file is already open
                )
            }
        allResults.append(contentsOf: openTabResults)

        // 3. Recent files (exclude pinned AND open tabs) - use cached sets
        let recentFiles = store.recents
            .filter { !$0.isDirectory && !cachedPinnedPaths.contains($0.path) && !cachedOpenTabPaths.contains($0.path) }
            .compactMap { entry -> SearchResult? in
                guard matchesQuery(entry.url.lastPathComponent, query: query) else { return nil }
                return SearchResult(
                    url: entry.url,
                    isDirectory: false,
                    isPinned: false,
                    category: .recentFiles,
                    sidebarEntry: entry
                )
            }
        allResults.append(contentsOf: recentFiles)

        // Limit results
        results = Array(allResults.prefix(maxResults))

        // Reset selection if out of bounds
        if selectedIndex >= results.count {
            selectedIndex = max(0, results.count - 1)
        }
    }
    
    /// Fuzzy match: case-insensitive contains
    private func matchesQuery(_ name: String, query: String) -> Bool {
        guard !query.isEmpty else { return true }
        return name.lowercased().contains(query)
    }
}
