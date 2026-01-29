import Foundation
import Combine

/// Result type for search items
struct SearchResult: Identifiable, Equatable {
    let id = UUID()
    let url: URL
    let isDirectory: Bool
    let isPinned: Bool
    let category: SearchResultCategory
    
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
    case recentFolders = "RECENT FOLDERS"
    case currentFolder = "CURRENT FOLDER"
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
    
    /// Show the search overlay
    func show() {
        searchText = ""
        selectedIndex = 0
        performSearch() // Show initial results (pinned + recents)
        isVisible = true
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
        } else {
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
        
        // 1. Pinned items
        let pinnedResults = store.pins.compactMap { entry -> SearchResult? in
            guard matchesQuery(entry.url.lastPathComponent, query: query) else { return nil }
            return SearchResult(
                url: entry.url,
                isDirectory: entry.isDirectory,
                isPinned: true,
                category: .pinned
            )
        }
        allResults.append(contentsOf: pinnedResults)
        
        // Collect pinned paths to avoid duplicates
        let pinnedPaths = Set(store.pins.map { $0.path })
        
        // 2. Open tabs (exclude pinned)
        let openTabPaths = Set(DocumentManager.shared.openDocuments.compactMap { $0.url?.path })
        let openTabResults = DocumentManager.shared.openDocuments
            .compactMap { doc -> SearchResult? in
                guard let url = doc.url else { return nil }
                guard !pinnedPaths.contains(url.path) else { return nil }
                guard matchesQuery(url.lastPathComponent, query: query) else { return nil }
                return SearchResult(
                    url: url,
                    isDirectory: false,
                    isPinned: false,
                    category: .openTabs
                )
            }
        allResults.append(contentsOf: openTabResults)
        
        // 3. Recent files (exclude pinned AND open tabs)
        let recentFiles = store.recents
            .filter { !$0.isDirectory && !pinnedPaths.contains($0.path) && !openTabPaths.contains($0.path) }
            .compactMap { entry -> SearchResult? in
                guard matchesQuery(entry.url.lastPathComponent, query: query) else { return nil }
                return SearchResult(
                    url: entry.url,
                    isDirectory: false,
                    isPinned: false,
                    category: .recentFiles
                )
            }
        allResults.append(contentsOf: recentFiles)
        
        // 4. Recent folders (exclude pinned)
        let recentFolders = store.recents
            .filter { $0.isDirectory && !pinnedPaths.contains($0.path) }
            .compactMap { entry -> SearchResult? in
                guard matchesQuery(entry.url.lastPathComponent, query: query) else { return nil }
                return SearchResult(
                    url: entry.url,
                    isDirectory: true,
                    isPinned: false,
                    category: .recentFolders
                )
            }
        allResults.append(contentsOf: recentFolders)
        
        // 5. Current folder contents (if folder open and not already in results)
        if let controller = FileTreeController.shared,
           let rootNode = controller.rootNode {
            let existingPaths = Set(allResults.map { $0.url.path })
            let folderResults = (rootNode.children ?? [])
                .filter { node in
                    !existingPaths.contains(node.url.path) &&
                    matchesQuery(node.name, query: query)
                }
                .map { node in
                    SearchResult(
                        url: node.url,
                        isDirectory: node.isDirectory,
                        isPinned: false,
                        category: .currentFolder
                    )
                }
            allResults.append(contentsOf: folderResults)
        }
        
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
