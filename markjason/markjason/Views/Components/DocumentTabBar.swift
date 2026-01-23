import SwiftUI

struct DocumentTabBar: View {
    @Bindable var documentManager: DocumentManager

    var body: some View {
        HStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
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

                    // New tab button
                    Button {
                        documentManager.newDocument()
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.secondaryTextColor)
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.plain)
                    .help("New document")

                    Spacer()
                }
            }

            // Tab management buttons (right side)
            if !documentManager.openDocuments.isEmpty {
                Divider()
                    .frame(height: 20)
                    .padding(.horizontal, 4)

                Menu {
                    Button {
                        documentManager.closeSavedDocuments()
                    } label: {
                        Label("Close Saved", systemImage: "doc.badge.ellipsis")
                    }
                    .disabled(!documentManager.hasSavedDocuments)

                    Button(role: .destructive) {
                        documentManager.closeAllDocuments()
                    } label: {
                        Label("Close All", systemImage: "xmark.circle")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.secondaryTextColor)
                        .frame(width: 28, height: 28)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("Tab actions")
                .padding(.trailing, 8)
            }
        }
        .frame(height: 36)
        .background(Theme.tertiaryBackgroundColor)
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
            // Document type icon
            Image(systemName: document.documentType == .markdown ? "doc.text.fill" : "curlybraces")
                .font(.system(size: 11))
                .foregroundColor(document.documentType == .markdown ? Theme.markdownColor : Theme.jsonColor)

            // Document name (double-click to rename)
            Text(document.displayName)
                .font(.system(size: 12))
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
                    .fill(Theme.accentColor)
                    .frame(width: 6, height: 6)
            } else {
                Button {
                    onClose()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundColor(Theme.tertiaryTextColor)
                        .frame(width: 16, height: 16)
                        .background(
                            Circle()
                                .fill(isHovering ? Theme.secondaryBackgroundColor : Color.clear)
                        )
                }
                .buttonStyle(.plain)
                .opacity(isHovering || isSelected ? 1 : 0)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            isSelected
                ? Theme.editorBackgroundColor
                : (isHovering ? Theme.secondaryBackgroundColor.opacity(0.5) : Color.clear)
        )
        .overlay(
            Rectangle()
                .fill(isSelected ? Theme.accentColor : Color.clear)
                .frame(height: 2),
            alignment: .bottom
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
