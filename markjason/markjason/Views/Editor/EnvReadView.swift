import SwiftUI
import AppKit

// MARK: - Env Read View

struct EnvReadView: View {
    let text: String
    var documentId: UUID?
    
    @State private var entries: [EnvEntry] = []
    @State private var copiedId: UUID?
    @State private var searchQuery = ""
    @State private var isFindVisible = false
    @FocusState private var isSearchFocused: Bool
    
    var body: some View {
        GeometryReader { geometry in
            let horizontalMargin = max(60, (geometry.size.width - Theme.maxContentWidth) / 2)
            let topInset: CGFloat = isFindVisible ? 96 : 60
            
            ZStack(alignment: .top) {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(filteredEntries) { entry in
                            EnvRowView(
                                entry: entry,
                                isCopied: copiedId == entry.id,
                                onCopyKey: { copyToClipboard(entry.key, entryId: entry.id) },
                                onCopyValue: { copyToClipboard(entry.value, entryId: entry.id) },
                                onCopyBoth: { copyToClipboard("\(entry.key)=\(entry.value)", entryId: entry.id) }
                            )
                        }
                        
                        if filteredEntries.isEmpty && !entries.isEmpty {
                            noMatchesView
                                .padding(.top, 60)
                        }
                    }
                    .padding(.horizontal, horizontalMargin)
                    .padding(.top, topInset)
                    .padding(.bottom, 60)
                }
                
                if isFindVisible {
                    findBar(horizontalMargin: horizontalMargin)
                        .padding(.top, Theme.mediumPadding)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: Theme.smallRadius)
                    .stroke(Theme.readModeBorderColor, lineWidth: 1)
            )
        }
        .background(Theme.readModeBackgroundColor)
        .onAppear { parseEnv() }
        .onChange(of: text) { _, _ in parseEnv() }
        .onReceive(NotificationCenter.default.publisher(for: .showFind)) { notification in
            guard let docId = notification.object as? UUID,
                  docId == documentId else { return }
            isFindVisible = true
            isSearchFocused = true
        }
    }
    
    private var filteredEntries: [EnvEntry] {
        guard !searchQuery.isEmpty else { return entries }
        let query = searchQuery.lowercased()
        return entries.filter {
            $0.key.lowercased().contains(query) ||
            $0.value.lowercased().contains(query)
        }
    }
    
    private var noMatchesView: some View {
        VStack(spacing: Theme.smallPadding) {
            Text("No matches")
                .font(Theme.uiFont)
                .foregroundColor(Theme.secondaryTextColor)
            Text("No environment variables match '\(searchQuery)'")
                .font(.system(size: 12))
                .foregroundColor(Theme.tertiaryTextColor)
        }
        .frame(maxWidth: .infinity)
    }
    
    @ViewBuilder
    private func findBar(horizontalMargin: CGFloat) -> some View {
        FindBarView(
            searchQuery: $searchQuery,
            matchCount: filteredEntries.count,
            currentMatchIndex: 0,
            placeholder: "Filter variables",
            isSearchFocused: $isSearchFocused,
            onSelectPrevious: { },
            onSelectNext: { },
            onClose: { 
                isFindVisible = false
                searchQuery = ""
            }
        )
        .padding(.horizontal, horizontalMargin)
        .onExitCommand {
            isFindVisible = false
            searchQuery = ""
        }
    }
    
    private func parseEnv() {
        entries = EnvEntry.parse(text)
    }
    
    private func copyToClipboard(_ string: String, entryId: UUID) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(string, forType: .string)
        
        withAnimation(Theme.quickAnimation) {
            copiedId = entryId
        }
        
        // Reset after delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation(Theme.quickAnimation) {
                if copiedId == entryId {
                    copiedId = nil
                }
            }
        }
    }
}

// MARK: - Env Entry Model

struct EnvEntry: Identifiable {
    let id = UUID()
    let key: String
    let value: String
    let isComment: Bool
    let isExport: Bool
    let isBlankLine: Bool
    let rawLine: String
    
    static func parse(_ text: String) -> [EnvEntry] {
        text.components(separatedBy: .newlines)
            .compactMap { line -> EnvEntry? in
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                
                // Blank line — preserve for visual section spacing
                if trimmed.isEmpty {
                    return EnvEntry(key: "", value: "", isComment: false, isExport: false, isBlankLine: true, rawLine: line)
                }

                // Comment line
                if trimmed.hasPrefix("#") {
                    return EnvEntry(
                        key: "",
                        value: String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces),
                        isComment: true,
                        isExport: false,
                        isBlankLine: false,
                        rawLine: line
                    )
                }
                
                // Handle export prefix
                var workingLine = trimmed
                let isExport = workingLine.hasPrefix("export ")
                if isExport {
                    workingLine = String(workingLine.dropFirst(7)).trimmingCharacters(in: .whitespaces)
                }
                
                // Parse KEY=value
                guard let equalsIndex = workingLine.firstIndex(of: "=") else {
                    return nil
                }
                
                let key = String(workingLine[..<equalsIndex]).trimmingCharacters(in: .whitespaces)
                var value = String(workingLine[workingLine.index(after: equalsIndex)...])
                
                // Remove surrounding quotes if present
                if (value.hasPrefix("\"") && value.hasSuffix("\"")) ||
                   (value.hasPrefix("'") && value.hasSuffix("'")) {
                    value = String(value.dropFirst().dropLast())
                }
                
                return EnvEntry(
                    key: key,
                    value: value,
                    isComment: false,
                    isExport: isExport,
                    isBlankLine: false,
                    rawLine: line
                )
            }
    }
}

// MARK: - Row View

struct EnvRowView: View {
    let entry: EnvEntry
    let isCopied: Bool
    let onCopyKey: () -> Void
    let onCopyValue: () -> Void
    let onCopyBoth: () -> Void
    
    @State private var isHovered = false
    @State private var isKeyHovered = false
    @State private var isValueHovered = false
    
    var body: some View {
        if entry.isBlankLine {
            blankRow
        } else if entry.isComment {
            commentRow
        } else {
            variableRow
        }
    }

    private var blankRow: some View {
        Color.clear.frame(height: 12)
    }

    private var commentRow: some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 1)
                .fill(Theme.envColor.opacity(0.45))
                .frame(width: 2, height: 15)
            Text(entry.value)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundColor(Theme.envColor.opacity(0.75))
            Spacer()
        }
        .padding(.vertical, 5)
        .padding(.horizontal, 8)
    }
    
    private var variableRow: some View {
        HStack(spacing: 0) {
            // Export badge
            if entry.isExport {
                Text("export")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundColor(Theme.envColor.opacity(0.7))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Theme.envColor.opacity(0.15))
                    )
                    .padding(.trailing, 8)
            }
            
            // Key (clickable with hover indicator)
            Button(action: onCopyKey) {
                HStack(spacing: 4) {
                    Text(entry.key)
                        .font(.system(size: 15, weight: .medium, design: .monospaced))
                        .foregroundColor(Theme.envColor)
                    if isKeyHovered {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 10))
                            .foregroundColor(Theme.envColor.opacity(0.6))
                    }
                }
                .padding(.horizontal, isKeyHovered ? 6 : 0)
                .padding(.vertical, 2)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(isKeyHovered ? Theme.envColor.opacity(0.1) : Color.clear)
                )
            }
            .buttonStyle(.plain)
            .help("Click to copy key")
            .onHover { hovering in
                withAnimation(Theme.quickAnimation) {
                    isKeyHovered = hovering
                }
            }
            
            Text("=")
                .font(.system(size: 15, design: .monospaced))
                .foregroundColor(Theme.tertiaryTextColor)
                .padding(.horizontal, 2)
            
            // Value (clickable with hover indicator)
            Button(action: onCopyValue) {
                HStack(spacing: 4) {
                    Text(entry.value)
                        .font(.system(size: 15, design: .monospaced))
                        .foregroundColor(Theme.jsonStringColor)
                        .lineLimit(1)
                    if isValueHovered {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 10))
                            .foregroundColor(Theme.jsonStringColor.opacity(0.6))
                    }
                }
                .padding(.horizontal, isValueHovered ? 6 : 0)
                .padding(.vertical, 2)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(isValueHovered ? Theme.jsonStringColor.opacity(0.1) : Color.clear)
                )
            }
            .buttonStyle(.plain)
            .help("Click to copy value")
            .onHover { hovering in
                withAnimation(Theme.quickAnimation) {
                    isValueHovered = hovering
                }
            }
            
            Spacer()
            
            // Copy feedback
            if isCopied {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .semibold))
                    Text("Copied!")
                        .font(.system(size: 11, weight: .medium))
                }
                .foregroundColor(Theme.successColor)
                .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isHovered ? Theme.tertiaryBackgroundColor.opacity(0.5) : Color.clear)
        )
        .onHover { hovering in
            withAnimation(Theme.quickAnimation) {
                isHovered = hovering
            }
        }
    }
}

#Preview {
    EnvReadView(text: """
    # Database configuration
    DATABASE_URL=postgres://localhost:5432/myapp
    DB_USER=admin
    DB_PASSWORD=supersecret123
    
    # API Keys
    export OPENAI_API_KEY=sk-1234567890abcdef
    ANTHROPIC_API_KEY=sk-ant-abc123
    
    # Feature flags
    ENABLE_DARK_MODE=true
    MAX_CONNECTIONS=100
    """)
    .frame(width: 600, height: 400)
}
