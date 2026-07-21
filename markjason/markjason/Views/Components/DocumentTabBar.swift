import SwiftUI

struct DocumentTabBar: View {
    @Bindable var documentManager: DocumentManager
    @State private var showCloseAllConfirmation = false
    @State private var visibleTabCount: Int = 0
    @State private var externalChangeService = ExternalChangeReviewService.shared

    private var hasUnsavedDocuments: Bool {
        documentManager.openDocuments.contains { $0.hasUnsavedChanges }
    }

    private var hasSavedDocuments: Bool {
        documentManager.openDocuments.contains { !$0.hasUnsavedChanges }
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
                let totalTabs = documentManager.openDocuments.count
                let tabSpacing: CGFloat = 2
                let maxTabWidth: CGFloat = 200
                let minTabWidth: CGFloat = 80
                let horizontalPadding: CGFloat = Theme.smallPadding * 2
                let availableWidth = max(0, geometry.size.width - horizontalPadding)
                let totalSpacing = CGFloat(max(totalTabs - 1, 0)) * tabSpacing
                let widthToFitAllTabs = totalTabs > 0 ? (availableWidth - totalSpacing) / CGFloat(totalTabs) : maxTabWidth
                let tabWidth = min(maxTabWidth, max(minTabWidth, widthToFitAllTabs))
                let isCompact = tabWidth <= 100
                let maxTabsWithoutOverflow = totalTabs > 0
                    ? max(1, Int((availableWidth + tabSpacing) / (tabWidth + tabSpacing)))
                    : 0
                let needsOverflow = totalTabs > maxTabsWithoutOverflow
                let overflowReserve: CGFloat = needsOverflow ? 36 : 0
                let adjustedWidth = max(0, availableWidth - overflowReserve)
                let maxVisibleTabs = totalTabs > 0
                    ? max(1, Int((adjustedWidth + tabSpacing) / (tabWidth + tabSpacing)))
                    : 0
                let visibleTabLimit = min(totalTabs, maxVisibleTabs)

                HStack(spacing: 2) {
                    ForEach(Array(documentManager.openDocuments.prefix(visibleTabLimit))) { doc in
                        DocumentTab(
                            document: doc,
                            isSelected: documentManager.selectedDocumentId == doc.id,
                            isCompact: isCompact,
                            tabWidth: tabWidth,
                            hasUnseenExternalChange: externalChangeService.hasUnseenChange(url: doc.url),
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
                    if totalTabs > visibleTabLimit {
                        OverflowBadge(
                            count: totalTabs - visibleTabLimit,
                            onTap: {
                                // Post notification to open CMD+K search
                                NotificationCenter.default.post(name: .toggleSearchOverlay, object: nil)
                            }
                        )
                    }
                }
                .padding(.horizontal, Theme.smallPadding)
                .padding(.trailing, 4) // Extra space so LED glow isn't clipped
                .frame(width: geometry.size.width, alignment: .leading)
                .clipped()
                .onAppear {
                    visibleTabCount = visibleTabLimit
                }
                .onChange(of: geometry.size.width) { _, _ in
                    visibleTabCount = visibleTabLimit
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
    var document: OpenDocument
    let isSelected: Bool
    let isCompact: Bool
    let tabWidth: CGFloat
    let hasUnseenExternalChange: Bool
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
        lhs.document.documentType == rhs.document.documentType &&
        lhs.hasUnseenExternalChange == rhs.hasUnseenExternalChange
    }

    private var canRename: Bool {
        document.url != nil
    }

    /// Color for the file type indicator dot
    private var fileTypeColor: Color {
        switch document.documentType {
        case .markdown:
            return Theme.markdownColor
        case .json, .jsonc:
            return Theme.jsonColor
        case .env:
            return Theme.envColor
        case .text:
            return Theme.textColor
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

            Spacer(minLength: 4)

            // Unsaved indicator or close button
            if hasUnseenExternalChange && !isHovering {
                Circle()
                    .fill(Theme.ledGradient(color: .warning, radius: 3))
                    .frame(width: 6, height: 6)
                    .apolloGlow(outerRadius: 4, innerRadius: 2, color: .warning)
            } else if document.hasUnsavedChanges && !isHovering {
                // Red Apollo LED for unsaved changes
                Circle()
                    .fill(Theme.ledGradient(color: .error, radius: 3))
                    .frame(width: 6, height: 6)
                    .apolloGlow(outerRadius: 4, innerRadius: 2, color: .error)
            } else if isHovering || isSelected {
                TabCloseButton(onClose: onClose)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(width: tabWidth, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Theme.smallRadius)
                .fill(isSelected ? Theme.tertiaryBackgroundColor : (isHovering ? Theme.secondaryBackgroundColor.opacity(0.5) : Color.white.opacity(0.04)))
        )
        .overlay(alignment: .bottom) {
            if isSelected {
                Rectangle()
                    .fill(fileTypeColor)
                    .frame(height: 2)
                    .shadow(color: fileTypeColor.opacity(0.8), radius: 4, x: 0, y: 0)
                    .shadow(color: fileTypeColor.opacity(0.5), radius: 8, x: 0, y: 0)
            }
        }
        .contentShape(Rectangle())
        .help(document.displayName)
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

// MARK: - Tab Close Button with Hover Effect

private struct TabCloseButton: View {
    let onClose: () -> Void
    
    @State private var isHovering = false
    
    var body: some View {
        Button {
            onClose()
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 8, weight: .medium))
                .foregroundColor(isHovering ? Theme.secondaryTextColor : Theme.tertiaryTextColor)
                .frame(width: 14, height: 14)
                .background(
                    Circle()
                        .fill(isHovering ? Theme.tertiaryBackgroundColor : Color.clear)
                )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(Theme.quickAnimation) {
                isHovering = hovering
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
