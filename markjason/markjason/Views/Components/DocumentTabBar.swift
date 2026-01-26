import SwiftUI

struct DocumentTabBar: View {
    @Bindable var documentManager: DocumentManager
    @State private var showCloseAllConfirmation = false

    private var hasUnsavedDocuments: Bool {
        documentManager.openDocuments.contains { $0.hasUnsavedChanges }
    }

    private var hasSavedDocuments: Bool {
        documentManager.openDocuments.contains { !$0.hasUnsavedChanges }
    }

    var body: some View {
        HStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 2) {
                    ForEach(documentManager.openDocuments) { doc in
                        DocumentTab(
                            document: doc,
                            isSelected: documentManager.selectedDocumentId == doc.id,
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

                    // New tab button - subtle
                    Button {
                        documentManager.newDocument()
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(Theme.tertiaryTextColor)
                            .frame(width: 24, height: 24)
                    }
                    .buttonStyle(.plain)
                    .help("New document")

                    Spacer()
                }
                .padding(.horizontal, Theme.smallPadding)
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
            withAnimation(Theme.quickAnimation) {
                isHovering = hovering
            }
        }
        .help(label)
    }
}

struct DocumentTab: View, Equatable {
    @ObservedObject var document: OpenDocument
    let isSelected: Bool
    let onSelect: () -> Void
    let onClose: () -> Void
    let onRename: () -> Void

    @State private var isHovering = false

    static func == (lhs: DocumentTab, rhs: DocumentTab) -> Bool {
        lhs.isSelected == rhs.isSelected &&
        lhs.document.id == rhs.document.id &&
        lhs.document.displayName == rhs.document.displayName &&
        lhs.document.hasUnsavedChanges == rhs.document.hasUnsavedChanges &&
        lhs.document.needsRenamePrompt == rhs.document.needsRenamePrompt
    }

    private var canRename: Bool {
        document.url != nil
    }

    var body: some View {
        HStack(spacing: 6) {
            // Document name
            Text(document.displayName)
                .font(Theme.uiFont)
                .foregroundColor(isSelected ? Theme.primaryTextColor : Theme.secondaryTextColor)
                .lineLimit(1)
                .onTapGesture(count: 2) {
                    if canRename {
                        onRename()
                    }
                }

            // "Rename me" badge for scratchpad files
            if document.needsRenamePrompt {
                Button {
                    document.needsRenamePrompt = false
                } label: {
                    Text("Rename me")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundColor(Theme.accentColor)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(
                            RoundedRectangle(cornerRadius: 3)
                                .fill(Theme.accentColor.opacity(0.15))
                        )
                }
                .buttonStyle(.plain)
                .help("Click to dismiss, or rename the file")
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

#Preview {
    let manager = DocumentManager.shared
    manager.newDocument(type: .markdown)
    manager.newDocument(type: .json)
    return DocumentTabBar(documentManager: manager)
        .frame(width: 600)
}
