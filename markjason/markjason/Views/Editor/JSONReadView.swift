import SwiftUI

struct JSONReadView: View {
    let text: String
    @State private var parsedJSON: JSONNode?
    @State private var parseError: String?

    var body: some View {
        ScrollView {
            if let node = parsedJSON {
                JSONNodeView(node: node, depth: 0)
                    .padding(.horizontal, Theme.largePadding * 2)
                    .padding(.top, 60) // Match editor top spacing
                    .padding(.bottom, Theme.largePadding * 2)
            } else if let error = parseError {
                Text("Parse error: \(error)")
                    .foregroundColor(Theme.errorColor)
                    .padding()
                    .padding(.top, 60)
            } else {
                ProgressView()
                    .padding()
                    .padding(.top, 60)
            }
        }
        .background(Theme.editorBackgroundColor)
        .onAppear {
            parseJSON()
        }
        .onChange(of: text) { _, _ in
            parseJSON()
        }
    }

    private func parseJSON() {
        guard let data = text.data(using: .utf8) else {
            parseError = "Invalid UTF-8"
            return
        }

        do {
            let json = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
            parsedJSON = JSONNode.from(json, key: nil)
            parseError = nil
        } catch {
            parseError = error.localizedDescription
            parsedJSON = nil
        }
    }
}

// MARK: - JSON Node Model

enum JSONNode: Identifiable {
    case object(key: String?, children: [JSONNode], id: UUID = UUID())
    case array(key: String?, children: [JSONNode], id: UUID = UUID())
    case string(key: String?, value: String, id: UUID = UUID())
    case number(key: String?, value: NSNumber, id: UUID = UUID())
    case bool(key: String?, value: Bool, id: UUID = UUID())
    case null(key: String?, id: UUID = UUID())

    var id: UUID {
        switch self {
        case .object(_, _, let id), .array(_, _, let id),
             .string(_, _, let id), .number(_, _, let id),
             .bool(_, _, let id), .null(_, let id):
            return id
        }
    }

    var key: String? {
        switch self {
        case .object(let k, _, _), .array(let k, _, _),
             .string(let k, _, _), .number(let k, _, _),
             .bool(let k, _, _), .null(let k, _):
            return k
        }
    }

    var isExpandable: Bool {
        switch self {
        case .object, .array: return true
        default: return false
        }
    }

    var childCount: Int {
        switch self {
        case .object(_, let children, _), .array(_, let children, _):
            return children.count
        default:
            return 0
        }
    }

    static func from(_ value: Any, key: String?) -> JSONNode {
        switch value {
        case let dict as [String: Any]:
            let children = dict.sorted(by: { $0.key < $1.key })
                .map { JSONNode.from($0.value, key: $0.key) }
            return .object(key: key, children: children)
        case let arr as [Any]:
            let children = arr.enumerated()
                .map { JSONNode.from($0.element, key: "[\($0.offset)]") }
            return .array(key: key, children: children)
        case let str as String:
            return .string(key: key, value: str)
        case let num as NSNumber:
            if CFGetTypeID(num) == CFBooleanGetTypeID() {
                return .bool(key: key, value: num.boolValue)
            }
            return .number(key: key, value: num)
        case is NSNull:
            return .null(key: key)
        default:
            return .string(key: key, value: String(describing: value))
        }
    }
}

// MARK: - JSON Node View

struct JSONNodeView: View {
    let node: JSONNode
    let depth: Int
    @State private var isExpanded = true

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // Header row - entire row is clickable for expandable nodes
            HStack(spacing: 6) {
                // Expand/collapse indicator
                if node.isExpandable {
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Theme.tertiaryTextColor)
                        .frame(width: 16, height: 16)
                } else {
                    Spacer().frame(width: 16)
                }

                // Key name
                if let key = node.key {
                    Text(key)
                        .font(.system(size: 15, weight: .medium, design: .monospaced))
                        .foregroundColor(Theme.jsonKeyColor)
                }

                // Value or type indicator
                valueView

                Spacer()
            }
            .padding(.vertical, 4)
            .padding(.leading, CGFloat(depth) * 20)
            .contentShape(Rectangle()) // Make entire row tappable
            .onTapGesture {
                if node.isExpandable {
                    withAnimation(Theme.quickAnimation) {
                        isExpanded.toggle()
                    }
                }
            }

            // Children (if expanded)
            if node.isExpandable && isExpanded {
                ForEach(children) { child in
                    JSONNodeView(node: child, depth: depth + 1)
                }
            }
        }
    }

    private var children: [JSONNode] {
        switch node {
        case .object(_, let children, _), .array(_, let children, _):
            return children
        default:
            return []
        }
    }

    @ViewBuilder
    private var valueView: some View {
        switch node {
        case .object(_, let children, _):
            Text("{ \(children.count) }")
                .font(.system(size: 14, design: .monospaced))
                .foregroundColor(Theme.tertiaryTextColor)
        case .array(_, let children, _):
            Text("[ \(children.count) ]")
                .font(.system(size: 14, design: .monospaced))
                .foregroundColor(Theme.tertiaryTextColor)
        case .string(_, let value, _):
            Text("\"\(value)\"")
                .font(.system(size: 15, design: .monospaced))
                .foregroundColor(Theme.jsonStringColor)
                .lineLimit(1)
        case .number(_, let value, _):
            Text(formatNumber(value))
                .font(.system(size: 15, design: .monospaced))
                .foregroundColor(Theme.jsonNumberColor)
        case .bool(_, let value, _):
            Text(value ? "true" : "false")
                .font(.system(size: 15, weight: .medium, design: .monospaced))
                .foregroundColor(Theme.jsonBoolColor)
        case .null:
            Text("null")
                .font(.system(size: 15, weight: .medium, design: .monospaced))
                .foregroundColor(Theme.jsonNullColor)
        }
    }

    private func formatNumber(_ number: NSNumber) -> String {
        if CFNumberIsFloatType(number) {
            return String(format: "%g", number.doubleValue)
        } else {
            return "\(number.intValue)"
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
