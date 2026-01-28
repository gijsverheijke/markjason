import SwiftUI

struct EditorFindOverlay<Content: View>: View {
    @Binding var text: String
    let documentId: UUID?
    let content: (CGFloat) -> Content

    @State private var searchQuery = ""
    @State private var matchRanges: [NSRange] = []
    @State private var currentMatchIndex = 0
    @State private var isFindVisible = false
    @State private var searchWorkItem: DispatchWorkItem?
    @FocusState private var isSearchFocused: Bool

    private var topInset: CGFloat {
        isFindVisible ? 52 : 0
    }

    var body: some View {
        GeometryReader { geometry in
            let horizontalMargin = max(60, (geometry.size.width - Theme.maxContentWidth) / 2)

            ZStack(alignment: .top) {
                content(topInset)

                if isFindVisible {
                    FindBarView(
                        searchQuery: $searchQuery,
                        matchCount: matchRanges.count,
                        currentMatchIndex: currentMatchIndex,
                        placeholder: "Find in document",
                        isSearchFocused: $isSearchFocused,
                        onSelectPrevious: { selectMatch(delta: -1) },
                        onSelectNext: { selectMatch(delta: 1) },
                        onClose: { isFindVisible = false }
                    )
                    .padding(.top, Theme.mediumPadding)
                    .padding(.horizontal, horizontalMargin)
                    .onExitCommand {
                        isFindVisible = false
                    }
                }
            }
        }
        .onChange(of: text) { _, _ in
            updateMatches()
        }
        .onChange(of: searchQuery) { _, _ in
            updateMatches()
        }
        .onReceive(NotificationCenter.default.publisher(for: .showFind)) { notification in
            guard let docId = notification.object as? UUID,
                  docId == documentId else { return }
            isFindVisible = true
            isSearchFocused = true
        }
        .onChange(of: isFindVisible) { _, visible in
            if visible {
                // Re-run search when find bar reopens with existing query
                updateMatches()
            } else {
                // Clear highlights when find bar is dismissed
                clearHighlights()
            }
        }
    }

    private func clearHighlights() {
        guard let documentId else { return }
        NotificationCenter.default.post(
            name: .updateFindHighlights,
            object: documentId,
            userInfo: [
                "ranges": [NSValue](),
                "currentIndex": 0
            ]
        )
    }

    private func updateMatches() {
        // Cancel pending search
        searchWorkItem?.cancel()
        
        // Don't apply any side effects when find bar is hidden
        guard isFindVisible else { return }
        
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            matchRanges = []
            currentMatchIndex = 0
            postHighlights()
            return
        }

        // Debounce: 150ms delay before searching
        let workItem = DispatchWorkItem { [query] in
            let matches = findRanges(in: text, query: query)
            matchRanges = matches
            currentMatchIndex = 0
            postHighlights()
            // Scroll to first match when results are found
            if let firstMatch = matches.first {
                postSelectMatch(firstMatch)
            }
        }
        searchWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: workItem)
    }

    private func selectMatch(delta: Int) {
        guard !matchRanges.isEmpty else { return }
        let count = matchRanges.count
        currentMatchIndex = (currentMatchIndex + delta + count) % count
        postSelectMatch(matchRanges[currentMatchIndex])
        postHighlights()
    }

    private func findRanges(in text: String, query: String) -> [NSRange] {
        let source = text as NSString
        var ranges: [NSRange] = []
        var searchRange = NSRange(location: 0, length: source.length)

        while true {
            let foundRange = source.range(of: query, options: [.caseInsensitive], range: searchRange)
            if foundRange.location == NSNotFound {
                break
            }
            ranges.append(foundRange)
            let nextLocation = foundRange.location + max(foundRange.length, 1)
            if nextLocation >= source.length {
                break
            }
            searchRange = NSRange(location: nextLocation, length: source.length - nextLocation)
        }

        return ranges
    }

    private func postSelectMatch(_ range: NSRange) {
        guard let documentId else { return }
        NotificationCenter.default.post(
            name: .selectFindMatch,
            object: documentId,
            userInfo: ["range": range]
        )
    }

    private func postHighlights() {
        guard let documentId else { return }
        let ranges = matchRanges.map { NSValue(range: $0) }
        NotificationCenter.default.post(
            name: .updateFindHighlights,
            object: documentId,
            userInfo: [
                "ranges": ranges,
                "currentIndex": currentMatchIndex
            ]
        )
    }
}
