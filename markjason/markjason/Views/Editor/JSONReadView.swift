import SwiftUI

// MARK: - Optimized JSON Read View

struct JSONReadView: View {
    @Binding var text: String
    var documentId: UUID?
    @State private var nodes: [FlatJSONNode] = []
    @State private var nodesById: [Int: FlatJSONNode] = [:]  // O(1) lookup
    @State private var parseError: String?
    @State private var collapsed: Set<Int> = []
    @State private var isLoading = true
    @State private var searchQuery = ""
    @State private var matchIds: [Int] = []
    @State private var matchIdSet: Set<Int> = []  // Cached for O(1) lookup
    @State private var visibleNodesCache: [FlatJSONNode] = []  // Cached visible nodes
    @State private var currentMatchIndex: Int = 0
    @State private var isFindVisible = false
    @State private var parseTask: Task<Void, Never>?
    @State private var searchWorkItem: DispatchWorkItem?
    @State private var selectedNodeId: Int?  // For breadcrumb tracking
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        GeometryReader { geometry in
            let horizontalMargin = max(60, (geometry.size.width - Theme.maxContentWidth) / 2)
            let breadcrumbHeight: CGFloat = selectedNodeId != nil ? 36 : 0
            let topInset: CGFloat = (isFindVisible ? 96 : 60) + breadcrumbHeight

            ZStack(alignment: .top) {
                if isLoading {
                    // Skeleton loading animation
                    JSONSkeletonView(horizontalMargin: horizontalMargin)
                        .transition(.opacity)
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 0) {
                                ForEach(visibleNodesCache) { node in
                                    JSONRowView(
                                        node: node,
                                        isCollapsed: collapsed.contains(node.id),
                                        isMatch: matchIdSet.contains(node.id),
                                        isCurrentMatch: node.id == currentMatchId,
                                        onToggle: { toggleNode(node.id) },
                                        onSelect: { selectedNodeId = node.id },
                                        onUpdateStringValue: { newEncodedValue in
                                            updateStringValue(at: node.pathComponents, newValue: newEncodedValue)
                                        }
                                    )
                                    .id(node.id)
                                }
                            }
                            .padding(.horizontal, horizontalMargin)
                            .padding(.top, topInset)
                            .padding(.bottom, 60)
                        }
                        .transition(.opacity)
                        .onChange(of: currentMatchId) { _, newId in
                            guard let matchId = newId else { return }
                            DispatchQueue.main.async {
                                withAnimation(Theme.quickAnimation) {
                                    proxy.scrollTo(matchId, anchor: .center)
                                }
                            }
                        }
                        .onChange(of: selectedNodeId) { _, newId in
                            guard let nodeId = newId else { return }
                            DispatchQueue.main.async {
                                withAnimation(Theme.quickAnimation) {
                                    proxy.scrollTo(nodeId, anchor: .top)
                                }
                            }
                        }
                    }
                }

                VStack(spacing: 0) {
                    if isFindVisible {
                        findBar(horizontalMargin: horizontalMargin)
                            .padding(.top, Theme.mediumPadding)
                    }
                    
                    if selectedNodeId != nil {
                        breadcrumbBar(horizontalMargin: horizontalMargin)
                            .padding(.top, isFindVisible ? Theme.smallPadding : Theme.mediumPadding)
                    }
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: Theme.smallRadius)
                    .stroke(Theme.readModeBorderColor, lineWidth: 1)
            )
        }
        .background(Theme.readModeBackgroundColor)
        .onAppear { parseJSONAsync() }
        .onChange(of: text) { _, _ in parseJSONAsync() }
        .onChange(of: searchQuery) { _, _ in scheduleSearch() }
        .onChange(of: collapsed) { _, _ in updateVisibleNodesCache() }
        .onReceive(NotificationCenter.default.publisher(for: .showFind)) { notification in
            guard let docId = notification.object as? UUID,
                  docId == documentId else { return }
            isFindVisible = true
            isSearchFocused = true
        }
    }

    private var currentMatchId: Int? {
        guard !matchIds.isEmpty,
              matchIds.indices.contains(currentMatchIndex) else { return nil }
        return matchIds[currentMatchIndex]
    }

    private func updateVisibleNodesCache() {
        visibleNodesCache = nodes.filter { node in
            // Check if any ancestor is collapsed
            for ancestorId in node.ancestorIds {
                if collapsed.contains(ancestorId) {
                    return false
                }
            }
            return true
        }
    }

    private func toggleNode(_ id: Int) {
        withAnimation(Theme.quickAnimation) {
            if collapsed.contains(id) {
                collapsed.remove(id)
            } else {
                collapsed.insert(id)
            }
        }
    }

    private func scheduleSearch() {
        // Cancel pending search
        searchWorkItem?.cancel()
        
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            matchIds = []
            matchIdSet = []
            currentMatchIndex = 0
            return
        }
        
        // Debounce: 150ms delay before searching
        let workItem = DispatchWorkItem { [query] in
            let matches = nodes.compactMap { node in
                node.matchesSearch(query) ? node.id : nil
            }
            matchIds = matches
            matchIdSet = Set(matches)
            currentMatchIndex = 0
            if let firstMatch = matches.first {
                expandAncestors(for: firstMatch)
            }
        }
        searchWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: workItem)
    }

    private func selectMatch(delta: Int) {
        guard !matchIds.isEmpty else { return }
        let count = matchIds.count
        currentMatchIndex = (currentMatchIndex + delta + count) % count
        if let matchId = currentMatchId {
            expandAncestors(for: matchId)
        }
    }

    private func expandAncestors(for nodeId: Int) {
        guard let node = nodesById[nodeId] else { return }  // O(1) lookup
        withAnimation(Theme.quickAnimation) {
            for ancestorId in node.ancestorIds {
                collapsed.remove(ancestorId)
            }
        }
    }

    @ViewBuilder
    private func findBar(horizontalMargin: CGFloat) -> some View {
        FindBarView(
            searchQuery: $searchQuery,
            matchCount: matchIds.count,
            currentMatchIndex: currentMatchIndex,
            placeholder: "Find in JSON",
            isSearchFocused: $isSearchFocused,
            onSelectPrevious: { selectMatch(delta: -1) },
            onSelectNext: { selectMatch(delta: 1) },
            onClose: { isFindVisible = false }
        )
        .padding(.horizontal, horizontalMargin)
        .onExitCommand {
            isFindVisible = false
        }
    }
    
    @ViewBuilder
    private func breadcrumbBar(horizontalMargin: CGFloat) -> some View {
        if let nodeId = selectedNodeId,
           let node = nodesById[nodeId] {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    // Root indicator
                    Button {
                        selectedNodeId = nil
                    } label: {
                        Image(systemName: "house.fill")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.tertiaryTextColor)
                    }
                    .buttonStyle(.plain)
                    
                    if !node.pathComponents.isEmpty {
                        // Build breadcrumb from path components
                        ForEach(Array(node.pathComponents.enumerated()), id: \.offset) { index, component in
                            HStack(spacing: 4) {
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 9))
                                    .foregroundColor(Theme.tertiaryTextColor)
                                
                                Button {
                                    selectBreadcrumb(at: index, in: node.pathComponents)
                                } label: {
                                    Text(component)
                                        .font(.system(size: 12, design: .monospaced))
                                        .foregroundColor(index == node.pathComponents.count - 1 
                                            ? Theme.secondaryTextColor 
                                            : Theme.tertiaryTextColor)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    
                    Spacer()
                    
                    // Close button
                    Button {
                        selectedNodeId = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundColor(Theme.tertiaryTextColor)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, Theme.mediumPadding)
                .padding(.vertical, Theme.smallPadding)
            }
            .frame(height: 30)
            .background(Theme.secondaryBackgroundColor)
            .cornerRadius(Theme.smallRadius)
            .padding(.horizontal, horizontalMargin)
        }
    }
    
    private func selectBreadcrumb(at index: Int, in pathComponents: [String]) {
        // Find the node with this path prefix
        let targetPath = Array(pathComponents.prefix(index + 1))
        if let targetNode = nodes.first(where: { $0.pathComponents == targetPath }) {
            selectedNodeId = targetNode.id
            // Ensure ancestors are expanded
            expandAncestors(for: targetNode.id)
        }
    }
    
    private func updateStringValue(at path: [String], newValue: String) {
        // Strip comments for JSONC before parsing
        let strippedText = JSONCStripper.strip(text)
        guard let data = strippedText.data(using: .utf8) else { return }
        
        do {
            // Parse JSON
            var json = try JSONSerialization.jsonObject(with: data, options: [.mutableContainers, .mutableLeaves])
            
            // Navigate to the path and update value
            guard path.count > 0 else { return }
            
            // Navigate to parent
            var current = json
            for (index, component) in path.enumerated() {
                let isLast = index == path.count - 1
                
                if let dict = current as? NSMutableDictionary {
                    if isLast {
                        // Update the value
                        dict[component] = newValue
                        break
                    } else {
                        // Navigate deeper
                        guard let next = dict[component] else { return }
                        current = next
                    }
                } else if let array = current as? NSMutableArray {
                    guard let arrayIndex = Int(component), arrayIndex < array.count else { return }
                    if isLast {
                        // Update the value
                        array[arrayIndex] = newValue
                        break
                    } else {
                        // Navigate deeper
                        current = array[arrayIndex]
                    }
                } else {
                    return
                }
            }
            
            // Re-serialize JSON with formatting
            let updatedData = try JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys])
            if let updatedText = String(data: updatedData, encoding: .utf8) {
                text = updatedText
            }
        } catch {
            print("Failed to update JSON value: \(error)")
        }
    }

    private func parseJSONAsync() {
        // Cancel any in-flight parse
        parseTask?.cancel()
        isLoading = true
        let textCopy = text
        // For JSONC, strip comments before parsing
        let strippedText = JSONCStripper.strip(textCopy)

        parseTask = Task.detached(priority: .userInitiated) {
            guard let data = strippedText.data(using: .utf8) else {
                await finishParse(nodes: [], error: "Invalid UTF-8")
                return
            }
            
            // Check cancellation before heavy work
            guard !Task.isCancelled else { return }

            do {
                let json = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
                
                // Check cancellation after parse
                guard !Task.isCancelled else { return }
                
                let parsed = FlatJSONNode.flatten(json)
                await finishParse(nodes: parsed, error: nil)
            } catch {
                guard !Task.isCancelled else { return }
                await finishParse(nodes: [], error: error.localizedDescription)
            }
        }
    }
    
    @MainActor
    private func finishParse(nodes newNodes: [FlatJSONNode], error: String?) {
        nodes = newNodes
        nodesById = Dictionary(uniqueKeysWithValues: newNodes.map { ($0.id, $0) })
        parseError = error
        updateVisibleNodesCache()
        scheduleSearch()  // Re-run search with new nodes
        withAnimation(Theme.quickAnimation) { isLoading = false }
    }
}

// MARK: - Skeleton Loading View

struct JSONSkeletonView: View {
    let horizontalMargin: CGFloat
    @State private var isAnimating = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(0..<12, id: \.self) { i in
                HStack(spacing: 8) {
                    // Chevron placeholder
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Theme.tertiaryBackgroundColor)
                        .frame(width: 12, height: 12)

                    // Key placeholder
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Theme.tertiaryBackgroundColor)
                        .frame(width: CGFloat.random(in: 60...120), height: 14)

                    // Value placeholder
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Theme.tertiaryBackgroundColor)
                        .frame(width: CGFloat.random(in: 80...200), height: 14)

                    Spacer()
                }
                .padding(.leading, CGFloat((i % 4)) * 20) // Vary indentation
                .opacity(isAnimating ? 0.4 : 0.7)
            }
        }
        .padding(.horizontal, horizontalMargin)
        .padding(.top, 60)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) {
                isAnimating = true
            }
        }
    }
}

// MARK: - Flat Node Model (optimized for rendering)

struct FlatJSONNode: Identifiable {
    let id: Int
    let depth: Int
    let key: String?
    let display: Display
    let ancestorIds: [Int]  // Parent chain for collapse checking
    let pathComponents: [String]  // Full path from root (for breadcrumbs and copy operations)

    enum Display {
        case object(count: Int)
        case array(count: Int)
        case string(String)
        case number(String)
        case bool(Bool)
        case null
    }

    var isExpandable: Bool {
        switch display {
        case .object, .array: return true
        default: return false
        }
    }
    
    // MARK: - Path Generation
    
    /// RFC 6901 JSON Pointer format: /path/to/key
    var jsonPointer: String {
        guard !pathComponents.isEmpty else { return "" }
        return "/" + pathComponents.map { component in
            // Escape ~ and / per RFC 6901
            component.replacingOccurrences(of: "~", with: "~0")
                     .replacingOccurrences(of: "/", with: "~1")
        }.joined(separator: "/")
    }
    
    /// jq-style dot notation: .path.to.key
    var dotPath: String {
        guard !pathComponents.isEmpty else { return "" }
        return "." + pathComponents.map { component in
            // If component contains dots or special chars, wrap in brackets
            if component.contains(".") || component.hasPrefix("[") {
                return "[\"\(component)\"]"
            }
            return component
        }.joined(separator: ".")
    }
    
    /// JavaScript bracket notation: ["path"]["to"]["key"]
    var bracketPath: String {
        guard !pathComponents.isEmpty else { return "" }
        return pathComponents.map { component in
            "[\"\(component)\"]"
        }.joined()
    }

    static func flatten(_ json: Any) -> [FlatJSONNode] {
        var result: [FlatJSONNode] = []
        var nextId = 0

        func process(_ value: Any, key: String?, depth: Int, ancestors: [Int], path: [String]) {
            let id = nextId
            nextId += 1
            
            // Build current path
            let currentPath: [String]
            if let key = key {
                currentPath = path + [key]
            } else {
                currentPath = path
            }

            switch value {
            case let dict as [String: Any]:
                result.append(FlatJSONNode(
                    id: id, depth: depth, key: key,
                    display: .object(count: dict.count),
                    ancestorIds: ancestors,
                    pathComponents: currentPath
                ))
                let newAncestors = ancestors + [id]
                for (k, v) in dict.sorted(by: { $0.key < $1.key }) {
                    process(v, key: k, depth: depth + 1, ancestors: newAncestors, path: currentPath)
                }

            case let arr as [Any]:
                result.append(FlatJSONNode(
                    id: id, depth: depth, key: key,
                    display: .array(count: arr.count),
                    ancestorIds: ancestors,
                    pathComponents: currentPath
                ))
                let newAncestors = ancestors + [id]
                for (i, v) in arr.enumerated() {
                    // For arrays, use numeric index as path component (not "[i]" format)
                    process(v, key: "\(i)", depth: depth + 1, ancestors: newAncestors, path: currentPath)
                }

            case let str as String:
                result.append(FlatJSONNode(
                    id: id, depth: depth, key: key,
                    display: .string(str),
                    ancestorIds: ancestors,
                    pathComponents: currentPath
                ))

            case let num as NSNumber:
                if CFGetTypeID(num) == CFBooleanGetTypeID() {
                    result.append(FlatJSONNode(
                        id: id, depth: depth, key: key,
                        display: .bool(num.boolValue),
                        ancestorIds: ancestors,
                        pathComponents: currentPath
                    ))
                } else {
                    let str = CFNumberIsFloatType(num)
                        ? String(format: "%g", num.doubleValue)
                        : "\(num.intValue)"
                    result.append(FlatJSONNode(
                        id: id, depth: depth, key: key,
                        display: .number(str),
                        ancestorIds: ancestors,
                        pathComponents: currentPath
                    ))
                }

            case is NSNull:
                result.append(FlatJSONNode(
                    id: id, depth: depth, key: key,
                    display: .null,
                    ancestorIds: ancestors,
                    pathComponents: currentPath
                ))

            default:
                result.append(FlatJSONNode(
                    id: id, depth: depth, key: key,
                    display: .string(String(describing: value)),
                    ancestorIds: ancestors,
                    pathComponents: currentPath
                ))
            }
        }

        process(json, key: nil, depth: 0, ancestors: [], path: [])
        return result
    }
}

extension FlatJSONNode {
    var displayString: String {
        switch display {
        case .object(let count):
            return "{ \(count) }"
        case .array(let count):
            return "[ \(count) ]"
        case .string(let value):
            return "\"\(value)\""
        case .number(let value):
            return value
        case .bool(let value):
            return value ? "true" : "false"
        case .null:
            return "null"
        }
    }

    func matchesSearch(_ query: String) -> Bool {
        let haystack = [key, displayString]
            .compactMap { $0 }
            .joined(separator: " ")
        return haystack.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
    }
}

// MARK: - Row View (minimal, no state)

struct JSONRowView: View {
    let node: FlatJSONNode
    let isCollapsed: Bool
    let isMatch: Bool
    let isCurrentMatch: Bool
    let onToggle: () -> Void
    let onSelect: (() -> Void)?
    let onUpdateStringValue: ((String) -> Void)?
    
    @State private var showStringEditor = false

    var body: some View {
        HStack(spacing: 6) {
            // Chevron
            if node.isExpandable {
                Image(systemName: isCollapsed ? "chevron.right" : "chevron.down")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Theme.tertiaryTextColor)
                    .frame(width: 16, height: 16)
            } else {
                Spacer().frame(width: 16)
            }

            // Key
            if let key = node.key {
                Text(key)
                    .font(.system(size: 15, weight: .medium, design: .monospaced))
                    .foregroundColor(Theme.jsonKeyColor)
            }

            // Value
            valueText

            Spacer()
        }
        .padding(.vertical, 4)
        .padding(.leading, CGFloat(node.depth) * 20)
        .background(matchBackground)
        .contentShape(Rectangle())
        .onTapGesture {
            onSelect?()
            if node.isExpandable {
                onToggle()
            } else if case .string = node.display {
                showStringEditor = true
            }
        }
        .contextMenu {
            if !node.pathComponents.isEmpty {
                Button("Copy JSON Pointer") {
                    copyToClipboard(node.jsonPointer)
                }
                Button("Copy Dot Path") {
                    copyToClipboard(node.dotPath)
                }
                Button("Copy Bracket Path") {
                    copyToClipboard(node.bracketPath)
                }
            }
        }
        .popover(isPresented: $showStringEditor, arrowEdge: .trailing) {
            if case .string(let value) = node.display {
                MultilineStringEditor(
                    isPresented: $showStringEditor,
                    originalValue: value,
                    onCommit: { newEncodedValue in
                        onUpdateStringValue?(newEncodedValue)
                    }
                )
            }
        }
    }
    
    private func copyToClipboard(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    @ViewBuilder
    private var matchBackground: some View {
        if isCurrentMatch {
            Color(hex: "d4b57a").opacity(0.38)  // Same as markdown current match
        } else if isMatch {
            Color(hex: "d4b57a").opacity(0.22)  // Same as markdown base match
        } else {
            Color.clear
        }
    }

    @ViewBuilder
    private var valueText: some View {
        switch node.display {
        case .object(let count):
            Text("{ \(count) }")
                .font(.system(size: 14, design: .monospaced))
                .foregroundColor(Theme.tertiaryTextColor)
        case .array(let count):
            Text("[ \(count) ]")
                .font(.system(size: 14, design: .monospaced))
                .foregroundColor(Theme.tertiaryTextColor)
        case .string(let value):
            Text("\"\(value)\"")
                .font(.system(size: 15, design: .monospaced))
                .foregroundColor(Theme.jsonStringColor)
                .lineLimit(1)
        case .number(let value):
            Text(value)
                .font(.system(size: 15, design: .monospaced))
                .foregroundColor(Theme.jsonNumberColor)
        case .bool(let value):
            Text(value ? "true" : "false")
                .font(.system(size: 15, weight: .medium, design: .monospaced))
                .foregroundColor(Theme.jsonBoolColor)
        case .null:
            Text("null")
                .font(.system(size: 15, weight: .medium, design: .monospaced))
                .foregroundColor(Theme.jsonNullColor)
        }
    }
}

#Preview {
    JSONReadView(text: .constant("""
    {
        "name": "markjason",
        "version": "1.0.0",
        "features": ["markdown", "json", "syntax highlighting"],
        "settings": {
            "theme": "dark",
            "autoSave": true,
            "tabSize": 4
        },
        "count": 42,
        "enabled": true,
        "metadata": null
    }
    """))
    .frame(width: 500, height: 400)
}
