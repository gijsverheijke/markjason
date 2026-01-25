## Scope

Focus: performance and simplicity of `JSONReadView` relative to the app goals in `markjason.md`.

```9:19:markjason.md
Therefore, we need to build a SIMPLE, FAST and lighweight MacOs app to handle just these tasks. 

## User stories
- As a user I want this app to open super fast and consume litte memory, because otherwise I might as well use my IDE
```

## Performance findings

1) **Repeated visibility filtering on every render**
- `visibleNodes` recomputes by scanning all nodes and all ancestor chains on every body evaluation; this scales as `O(n * depth)` and will trigger often (scroll, state changes, match highlight, collapse toggles).
```84:94:markjason/markjason/Views/Editor/JSONReadView.swift
    private var visibleNodes: [FlatJSONNode] {
        nodes.filter { node in
            // Check if any ancestor is collapsed
            for ancestorId in node.ancestorIds {
                if collapsed.contains(ancestorId) {
                    return false
                }
            }
            return true
        }
    }
```
- Suggestion: precompute visible node IDs when `collapsed` changes (e.g., keep a cached `[FlatJSONNode]` or `[Int: Bool]` in state or a view model). This moves the cost to explicit state changes rather than every render.

2) **Search matches recomputed on every keystroke without debounce**
- `updateMatches()` scans all nodes each time `searchQuery` changes, which can be heavy for large JSON inputs.
```69:122:markjason/markjason/Views/Editor/JSONReadView.swift
        .onChange(of: searchQuery) { _, _ in updateMatches() }
    }
...
    private func updateMatches() {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            matchIds = []
            matchIdSet = []
            currentMatchIndex = 0
            return
        }

        matchIds = nodes.compactMap { node in
            node.matchesSearch(query) ? node.id : nil
        }
        matchIdSet = Set(matchIds)
        currentMatchIndex = 0
        if let firstMatch = matchIds.first {
            expandAncestors(for: firstMatch)
        }
    }
```
- Suggestion: add a small debounce (e.g., 150–250ms) to reduce repeated full scans. Alternatively, pre-index searchable text or incrementally filter when query grows.

3) **Async parse has no cancellation or coalescing**
- `parseJSONAsync()` runs on every `text` change with no cancellation, so rapid updates can overlap and deliver stale results.
```67:225:markjason/markjason/Views/Editor/JSONReadView.swift
        .onAppear { parseJSONAsync() }
        .onChange(of: text) { _, _ in parseJSONAsync() }
...
    private func parseJSONAsync() {
        isLoading = true
        let textCopy = text

        DispatchQueue.global(qos: .userInitiated).async {
            guard let data = textCopy.data(using: .utf8) else {
                DispatchQueue.main.async {
                    parseError = "Invalid UTF-8"
                    nodes = []
                    withAnimation(Theme.quickAnimation) { isLoading = false }
                }
                return
            }

            do {
                let json = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
                let parsed = FlatJSONNode.flatten(json)
                DispatchQueue.main.async {
                    nodes = parsed
                    parseError = nil
                    updateMatches()
                    withAnimation(Theme.quickAnimation) { isLoading = false }
                }
            } catch {
                DispatchQueue.main.async {
                    parseError = error.localizedDescription
                    nodes = []
                    updateMatches()
                    withAnimation(Theme.quickAnimation) { isLoading = false }
                }
            }
        }
    }
```
- Suggestion: coalesce or cancel in-flight work (e.g., `Task` with cancellation or store a `DispatchWorkItem` and cancel on new input). Also consider a short debounce on `text` changes if this view is fed by live edits.

4) **Linear lookups by id during match navigation**
- `expandAncestors` searches `nodes` linearly for every match selection.
```134:140:markjason/markjason/Views/Editor/JSONReadView.swift
    private func expandAncestors(for nodeId: Int) {
        guard let node = nodes.first(where: { $0.id == nodeId }) else { return }
        withAnimation(Theme.quickAnimation) {
            for ancestorId in node.ancestorIds {
                collapsed.remove(ancestorId)
            }
        }
    }
```
- Suggestion: maintain `[Int: FlatJSONNode]` or `[Int: Int]` index mapping after parse to avoid repeated scans.

5) **Memory footprint of `ancestorIds` on every node**
- Each `FlatJSONNode` carries a full ancestor chain which can be large for deep JSON; this multiplies memory use and costs in `visibleNodes`.
```272:309:markjason/markjason/Views/Editor/JSONReadView.swift
struct FlatJSONNode: Identifiable {
    let id: Int
    let depth: Int
    let key: String?
    let display: Display
    let ancestorIds: [Int]  // Parent chain for collapse checking
```
- Suggestion: consider storing only `parentId` and compute visibility using a cached `isCollapsedAncestor` map, or derive ancestor chains on demand for the subset that needs expansion.

## Simplicity findings

1) **Duplicate completion logic in parsing**
- Two nearly identical `DispatchQueue.main.async` blocks update `nodes`, `parseError`, `updateMatches()`, and `isLoading`.
```198:223:markjason/markjason/Views/Editor/JSONReadView.swift
        DispatchQueue.global(qos: .userInitiated).async {
            guard let data = textCopy.data(using: .utf8) else {
                DispatchQueue.main.async {
                    parseError = "Invalid UTF-8"
                    nodes = []
                    withAnimation(Theme.quickAnimation) { isLoading = false }
                }
                return
            }

            do {
                let json = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
                let parsed = FlatJSONNode.flatten(json)
                DispatchQueue.main.async {
                    nodes = parsed
                    parseError = nil
                    updateMatches()
                    withAnimation(Theme.quickAnimation) { isLoading = false }
                }
            } catch {
                DispatchQueue.main.async {
                    parseError = error.localizedDescription
                    nodes = []
                    updateMatches()
                    withAnimation(Theme.quickAnimation) { isLoading = false }
                }
            }
        }
```
- Suggestion: extract a single `finishParse(nodes:error:)` helper to reduce duplication and make state transitions more predictable.

2) **Separate `matchIds` and `matchIdSet`**
- Both are maintained manually and can drift if future edits miss one update.
```13:22:markjason/markjason/Views/Editor/JSONReadView.swift
    @State private var matchIds: [Int] = []
    @State private var matchIdSet: Set<Int> = []
```
- Suggestion: store only `[Int]` and derive `Set` with a computed property. This simplifies state and reduces update surface area.

3) **State handling for find bar is spread across view logic**
- Search UI visibility, selection logic, and query updates are coupled inside `JSONReadView`, making it harder to test or reason about incremental changes.
```60:193:markjason/markjason/Views/Editor/JSONReadView.swift
                if isFindVisible {
                    findBar(horizontalMargin: horizontalMargin)
                        .padding(.top, Theme.mediumPadding)
                }
...
    @ViewBuilder
    private func findBar(horizontalMargin: CGFloat) -> some View {
        HStack(spacing: Theme.smallPadding) {
            TextField("Find", text: $searchQuery)
                .textFieldStyle(.roundedBorder)
                .font(Theme.uiFont)
                .focused($isSearchFocused)
                .onSubmit { selectMatch(delta: 1) }
```
- Suggestion: move search state + behavior into a small view model or `FindState` struct to reduce view complexity.

## Quick wins aligned with “simple + fast”

- Add cancellation/debounce to parsing and search to prevent redundant work.
- Cache visibility / node lookup maps after parse to cut repeated linear scans.
- Collapse duplicate logic in `parseJSONAsync` to improve readability and reduce maintenance risk.

