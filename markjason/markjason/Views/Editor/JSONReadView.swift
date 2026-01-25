import SwiftUI

// MARK: - Optimized JSON Read View

struct JSONReadView: View {
    let text: String
    @State private var nodes: [FlatJSONNode] = []
    @State private var parseError: String?
    @State private var collapsed: Set<Int> = []
    @State private var isLoading = true

    var body: some View {
        GeometryReader { geometry in
            let horizontalMargin = max(60, (geometry.size.width - Theme.maxContentWidth) / 2)

            ZStack {
                if isLoading {
                    // Skeleton loading animation
                    JSONSkeletonView(horizontalMargin: horizontalMargin)
                        .transition(.opacity)
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(visibleNodes) { node in
                                JSONRowView(
                                    node: node,
                                    isCollapsed: collapsed.contains(node.id),
                                    onToggle: { toggleNode(node.id) }
                                )
                            }
                        }
                        .padding(.horizontal, horizontalMargin)
                        .padding(.top, 60)
                        .padding(.bottom, 60)
                    }
                    .transition(.opacity)
                }
            }
        }
        .background(Theme.editorBackgroundColor)
        .onAppear { parseJSONAsync() }
        .onChange(of: text) { _, _ in parseJSONAsync() }
    }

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

    private func toggleNode(_ id: Int) {
        withAnimation(Theme.quickAnimation) {
            if collapsed.contains(id) {
                collapsed.remove(id)
            } else {
                collapsed.insert(id)
            }
        }
    }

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
                    withAnimation(Theme.quickAnimation) { isLoading = false }
                }
            } catch {
                DispatchQueue.main.async {
                    parseError = error.localizedDescription
                    nodes = []
                    withAnimation(Theme.quickAnimation) { isLoading = false }
                }
            }
        }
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

    static func flatten(_ json: Any) -> [FlatJSONNode] {
        var result: [FlatJSONNode] = []
        var nextId = 0

        func process(_ value: Any, key: String?, depth: Int, ancestors: [Int]) {
            let id = nextId
            nextId += 1

            switch value {
            case let dict as [String: Any]:
                result.append(FlatJSONNode(
                    id: id, depth: depth, key: key,
                    display: .object(count: dict.count),
                    ancestorIds: ancestors
                ))
                let newAncestors = ancestors + [id]
                for (k, v) in dict.sorted(by: { $0.key < $1.key }) {
                    process(v, key: k, depth: depth + 1, ancestors: newAncestors)
                }

            case let arr as [Any]:
                result.append(FlatJSONNode(
                    id: id, depth: depth, key: key,
                    display: .array(count: arr.count),
                    ancestorIds: ancestors
                ))
                let newAncestors = ancestors + [id]
                for (i, v) in arr.enumerated() {
                    process(v, key: "[\(i)]", depth: depth + 1, ancestors: newAncestors)
                }

            case let str as String:
                result.append(FlatJSONNode(
                    id: id, depth: depth, key: key,
                    display: .string(str),
                    ancestorIds: ancestors
                ))

            case let num as NSNumber:
                if CFGetTypeID(num) == CFBooleanGetTypeID() {
                    result.append(FlatJSONNode(
                        id: id, depth: depth, key: key,
                        display: .bool(num.boolValue),
                        ancestorIds: ancestors
                    ))
                } else {
                    let str = CFNumberIsFloatType(num)
                        ? String(format: "%g", num.doubleValue)
                        : "\(num.intValue)"
                    result.append(FlatJSONNode(
                        id: id, depth: depth, key: key,
                        display: .number(str),
                        ancestorIds: ancestors
                    ))
                }

            case is NSNull:
                result.append(FlatJSONNode(
                    id: id, depth: depth, key: key,
                    display: .null,
                    ancestorIds: ancestors
                ))

            default:
                result.append(FlatJSONNode(
                    id: id, depth: depth, key: key,
                    display: .string(String(describing: value)),
                    ancestorIds: ancestors
                ))
            }
        }

        process(json, key: nil, depth: 0, ancestors: [])
        return result
    }
}

// MARK: - Row View (minimal, no state)

struct JSONRowView: View {
    let node: FlatJSONNode
    let isCollapsed: Bool
    let onToggle: () -> Void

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
        .contentShape(Rectangle())
        .onTapGesture {
            if node.isExpandable {
                onToggle()
            }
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
    JSONReadView(text: """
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
    """)
    .frame(width: 500, height: 400)
}
