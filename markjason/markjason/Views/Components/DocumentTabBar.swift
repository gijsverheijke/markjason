import SwiftUI

struct DocumentTabBar: View {
    @Bindable var documentManager: DocumentManager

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

            // Tab management buttons (VS Code style)
            HStack(spacing: 4) {
                // Close Saved button
                if hasSavedDocuments && documentManager.openDocuments.count > 1 {
                    Button {
                        documentManager.closeSavedDocuments()
                    } label: {
                        Image(systemName: "xmark.circle")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.tertiaryTextColor)
                    }
                    .buttonStyle(.plain)
                    .help("Close Saved")
                }

                // Close All button
                if documentManager.openDocuments.count > 1 {
                    Button {
                        documentManager.closeAllDocuments()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.tertiaryTextColor)
                    }
                    .buttonStyle(.plain)
                    .help("Close All")
                }
            }
            .padding(.trailing, Theme.smallPadding)
        }
        .frame(height: 32)
        .background(Theme.backgroundColor)
    }
}

struct DocumentTab: View {
    @ObservedObject var document: OpenDocument
    let isSelected: Bool
    let onSelect: () -> Void
    let onClose: () -> Void
    let onRename: () -> Void

    @State private var isHovering = false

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
        .onTapGesture {
            onSelect()
        }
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
