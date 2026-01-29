import SwiftUI

struct DocumentTabBar: View {
    @Bindable var documentManager: DocumentManager
    @State private var showCloseAllConfirmation = false
    @State private var availableWidth: CGFloat = 0
    @State private var visibleTabCount: Int = 0

    private var hasUnsavedDocuments: Bool {
        documentManager.openDocuments.contains { $0.hasUnsavedChanges }
    }

    private var hasSavedDocuments: Bool {
        documentManager.openDocuments.contains { !$0.hasUnsavedChanges }
    }

    /// Calculate tab width based on number of tabs
    /// Shrinks from 150px → 80px as more tabs are added
    private var tabWidth: CGFloat {
        let count = documentManager.openDocuments.count
        if count <= 4 { return 150 }
        if count <= 6 { return 120 }
        if count <= 8 { return 100 }
        return 80
    }

    /// Whether tabs are in compact mode (showing only dot + truncated name)
    private var isCompact: Bool {
        tabWidth <= 100
    }

    /// Number of overflow tabs (tabs that don't fit)
    private var overflowCount: Int {
        let totalTabs = documentManager.openDocuments.count
        guard visibleTabCount > 0, visibleTabCount < totalTabs else { return 0 }
        return totalTabs - visibleTabCount
    }

    var body: some View {
        HStack(spacing: 0) {
            GeometryReader { geometry in
                let maxVisibleTabs = max(1, Int((geometry.size.width - 100) / (tabWidth + 2)))
                
                HStack(spacing: 2) {
                    ForEach(Array(documentManager.openDocuments.prefix(maxVisibleTabs))) { doc in
                        DocumentTab(
                            document: doc,
                            isSelected: documentManager.selectedDocumentId == doc.id,
                            isCompact: isCompact,
                            tabWidth: tabWidth,
                            onSelect: {
                                documentManager.selectedDocumentId = doc.id
                            },
                            onClose: {
                                documentManager.closeDocument(id: doc.id)
                            },
                            onRename: {
                                documentManager.startRename(document: doc)
                            }
                        )
                        .equatable()
                    }

                    // Overflow indicator
                    if documentManager.openDocuments.count > maxVisibleTabs {
                        OverflowBadge(
                            count: documentManager.openDocuments.count - maxVisibleTabs,
                            onTap: {
                                // Post notification to open CMD+K search
                                NotificationCenter.default.post(name: .toggleSearchOverlay, object: nil)
                            }
                        )
                    }

                    Spacer()
                }
                .padding(.horizontal, Theme.smallPadding)
                .onAppear {
                    visibleTabCount = maxVisibleTabs
                }
                .onChange(of: geometry.size.width) { _, _ in
                    visibleTabCount = maxVisibleTabs
                }
            }

            // Tab management buttons with hover reveal
            if documentManager.openDocuments.count > 1 {
                HStack(spacing: 6) {
                    // Subtle divider
                    Rectangle()
                        .fill(Theme.dividerColor)
                        .frame(width: 1, height: 16)
                        .padding(.trailing, 2)

                    // Close Saved button
                    if hasSavedDocuments {
                        TabActionButton(
                            icon: "checkmark.circle",
                            label: "Close Saved",
                            color: Theme.successColor,
                            action: {
                                documentManager.closeSavedDocuments()
                            }
                        )
                    }

                    // Close All button
                    TabActionButton(
                        icon: "xmark.circle.fill",
                        label: "Close All",
                        color: Theme.errorColor,
                        action: {
                            if hasUnsavedDocuments {
                                showCloseAllConfirmation = true
                            } else {
                                documentManager.closeAllDocuments()
                            }
                        }
                    )
                }
                .contentShape(Rectangle())
                .padding(.trailing, Theme.smallPadding)
            }
        }
        .frame(height: 32)
        .background(Theme.backgroundColor)
        .alert("Close All Documents?", isPresented: $showCloseAllConfirmation) {
            Button("Cancel", role: .cancel) { }
            Button("Close All", role: .destructive) {
                documentManager.closeAllDocuments()
            }
        } message: {
            Text("You have unsaved changes that will be lost.")
        }
    }
}

// MARK: - Tab Action Button with Hover Reveal

struct TabActionButton: View {
    let icon: String
    let label: String
    let color: Color
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 11))

                if isHovering {
                    Text(label)
                        .font(.system(size: 11))
                        .transition(.opacity.combined(with: .move(edge: .leading)))
                }
            }
            .foregroundColor(isHovering ? color : Theme.tertiaryTextColor)
            .padding(.horizontal, isHovering ? 8 : 6)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: Theme.smallRadius)
                    .fill(isHovering ? color.opacity(0.15) : Color.clear)
            )
            .frame(minWidth: 24)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            if hovering {
                NSCursor.pointingHand.push()
            } else {
                NSCursor.pop()
            }
            // Use .linear(duration: 0.1) instead of Theme.quickAnimation
            // to avoid any spring-based lag that might cause dismissal
            // issues when moving between menu items
            withAnimation(.linear(duration: 0.1)) {
                isHovering = hovering
            }
        }
        .contentShape(Rectangle())
        .help(label)
    }
}

struct DocumentTab: View, Equatable {
    @ObservedObject var document: OpenDocument
    let isSelected: Bool
    let isCompact: Bool
    let tabWidth: CGFloat
    let onSelect: () -> Void
    let onClose: () -> Void
    let onRename: () -> Void

    @State private var isHovering = false

    static func == (lhs: DocumentTab, rhs: DocumentTab) -> Bool {
        lhs.isSelected == rhs.isSelected &&
        lhs.isCompact == rhs.isCompact &&
        lhs.tabWidth == rhs.tabWidth &&
        lhs.document.id == rhs.document.id &&
        lhs.document.displayName == rhs.document.displayName &&
        lhs.document.hasUnsavedChanges == rhs.document.hasUnsavedChanges &&
        lhs.document.documentType == rhs.document.documentType
    }

    private var canRename: Bool {
        document.url != nil
    }

    /// Color for the file type indicator dot
    private var fileTypeColor: Color {
        switch document.documentType {
        case .markdown:
            return Theme.markdownColor
        case .json:
            return Theme.jsonColor
        case .env:
            return Theme.envColor
        }
    }

    /// Split filename into base name and extension for colored display
    private var fileNameParts: (baseName: String, extension: String?) {
        let name = document.displayName
        guard let dotIndex = name.lastIndex(of: ".") else {
            return (name, nil)
        }
        let baseName = String(name[..<dotIndex])
        let ext = String(name[dotIndex...])  // includes the dot
        return (baseName, ext)
    }

    var body: some View {
        HStack(spacing: 6) {
            // File type indicator dot (prominent)
            Circle()
                .fill(fileTypeColor.opacity(isSelected ? 1.0 : 0.7))
                .frame(width: 6, height: 6)

            // Document name with colored extension
            HStack(spacing: 0) {
                let parts = fileNameParts
                Text(parts.baseName)
                    .font(Theme.uiFont)
                    .foregroundColor(isSelected ? Theme.primaryTextColor : Theme.secondaryTextColor)
                if let ext = parts.extension {
                    Text(ext)
                        .font(Theme.uiFont)
                        .foregroundColor(fileTypeColor)
                }
            }
            .lineLimit(1)
            .onTapGesture(count: 2) {
                if canRename {
                    onRename()
                }
            }

            // Unsaved indicator or close button
            if document.hasUnsavedChanges && !isHovering {
                Circle()
                    .fill(Theme.secondaryTextColor)
                    .frame(width: 5, height: 5)
            } else if isHovering || isSelected {
                Button {
                    onClose()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 8, weight: .medium))
                        .foregroundColor(Theme.tertiaryTextColor)
                        .frame(width: 14, height: 14)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: Theme.smallRadius)
                .fill(isSelected ? Theme.secondaryBackgroundColor : (isHovering ? Theme.secondaryBackgroundColor.opacity(0.5) : Color.clear))
        )
        .contentShape(Rectangle())
        .simultaneousGesture(
            TapGesture()
                .onEnded { _ in
                    onSelect()
                }
        )
        .onHover { hovering in
            if hovering {
                NSCursor.pointingHand.push()
            } else {
                NSCursor.pop()
            }
            isHovering = hovering
        }
        .frame(width: tabWidth)
        .help(document.displayName) // Tooltip with full filename on hover
        .contextMenu {
            if canRename {
                Button("Rename...") {
                    onRename()
                }
            }

            Divider()

            Button("Close") {
                onClose()
            }
        }
    }
}

// MARK: - Overflow Badge

struct OverflowBadge: View {
    let count: Int
    let onTap: () -> Void
    
    @State private var isHovering = false
    
    var body: some View {
        Button(action: onTap) {
            Text("+\(count)")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(isHovering ? Theme.accentColor : Theme.secondaryTextColor)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: Theme.smallRadius)
                        .fill(isHovering ? Theme.accentColor.opacity(0.15) : Theme.secondaryBackgroundColor)
                )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovering = hovering
        }
        .help("⌘K to see all \(count + 1) tabs")
    }
}

#Preview {
    let manager = DocumentManager.shared
    manager.newDocument(type: .markdown)
    manager.newDocument(type: .json)
    return DocumentTabBar(documentManager: manager)
        .frame(width: 600)
}
