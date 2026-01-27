import SwiftUI
import UniformTypeIdentifiers

struct FileBrowserView: View {
    @Bindable var viewModel: FileBrowserViewModel
    @Binding var selectedFileURL: URL?
    var onCloseSidebar: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 0) {
            headerView

            if viewModel.isLoading {
                loadingView
            } else if let rootItem = viewModel.rootItem {
                fileListView(rootItem)
            } else {
                emptyStateView
            }
            
            // Brand footer
            sidebarFooter
        }
        .background(Theme.sidebarBackgroundColor)
        .alert("Delete \(viewModel.itemToDelete?.isDirectory == true ? "Folder" : "File")?",
               isPresented: $viewModel.showDeleteConfirmation) {
            Button("Cancel", role: .cancel) {
                viewModel.cancelDelete()
            }
            Button("Move to Trash", role: .destructive) {
                viewModel.confirmDelete()
            }
        } message: {
            if let item = viewModel.itemToDelete {
                Text("Are you sure you want to move \"\(item.name)\" to the Trash?")
            }
        }
    }

    private var headerView: some View {
        HStack {
            // Close sidebar button
            if let closeSidebar = onCloseSidebar {
                Button {
                    closeSidebar()
                } label: {
                    Image(systemName: "sidebar.left")
                        .foregroundColor(Theme.tertiaryTextColor)
                        .font(.system(size: 12))
                }
                .buttonStyle(.plain)
                .help("Hide sidebar (⌘0)")
            }
            
            if let rootItem = viewModel.rootItem {
                // Go up a level button
                if viewModel.canGoUp {
                    Button {
                        viewModel.goUpOneLevel()
                    } label: {
                        Image(systemName: "chevron.up")
                            .foregroundColor(Theme.tertiaryTextColor)
                            .font(.system(size: 10, weight: .medium))
                    }
                    .buttonStyle(.plain)
                    .help("Go up one level")
                }

                Text(rootItem.name)
                    .font(Theme.sidebarFont)
                    .foregroundColor(Theme.secondaryTextColor)
                    .lineLimit(1)

                Spacer()
                
                // New file menu
                Menu {
                    Button {
                        if let folder = viewModel.targetFolderForNewFile {
                            DocumentManager.shared.startFileCreation(type: .markdown, folderURL: folder)
                        }
                    } label: {
                        Label("New File", systemImage: "doc.badge.plus")
                    }

                    Button {
                        if let folder = viewModel.targetFolderForNewFile {
                            viewModel.createFolder(inFolder: folder)
                        }
                    } label: {
                        Label("New Folder", systemImage: "folder.badge.plus")
                    }
                } label: {
                    Image(systemName: "plus")
                        .foregroundColor(Theme.tertiaryTextColor)
                        .font(.system(size: 11))
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("New file or folder")

                Button {
                    viewModel.closeFolder()
                } label: {
                    Image(systemName: "xmark")
                        .foregroundColor(Theme.tertiaryTextColor)
                        .font(.system(size: 10))
                }
                .buttonStyle(.plain)
                .help("Close folder")
            } else {
                Text("Files")
                    .font(Theme.sidebarFont)
                    .foregroundColor(Theme.secondaryTextColor)

                Spacer()
            }

            Button {
                viewModel.openFolderPicker()
            } label: {
                Image(systemName: "folder")
                    .foregroundColor(Theme.tertiaryTextColor)
                    .font(.system(size: 11))
            }
            .buttonStyle(.plain)
            .help("Open folder")
        }
        .padding(.horizontal, Theme.mediumPadding)
        .padding(.vertical, Theme.mediumPadding)
    }

    private var loadingView: some View {
        VStack {
            Spacer()
            ProgressView()
                .progressViewStyle(.circular)
                .scaleEffect(0.8)
            Text("Loading...")
                .font(Theme.sidebarFont)
                .foregroundColor(Theme.tertiaryTextColor)
                .padding(.top, Theme.smallPadding)
            Spacer()
        }
    }

    private func fileListView(_ rootItem: FileItem) -> some View {
        RootFileListView(
            rootItem: rootItem,
            selectedFileURL: $selectedFileURL,
            viewModel: viewModel
        )
    }

    private var emptyStateView: some View {
        VStack(spacing: Theme.mediumPadding) {
            Spacer()

            Image(systemName: "folder")
                .font(.system(size: 32, weight: .ultraLight))
                .foregroundColor(Theme.tertiaryTextColor)

            Text("No folder open")
                .font(Theme.sidebarFont)
                .foregroundColor(Theme.tertiaryTextColor)

            Spacer()
        }
    }
    
    private var sidebarFooter: some View {
        HStack(spacing: 4) {
            // Logo glyph (smaller version)
            HStack(spacing: 0) {
                Text("#")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(Color(hex: "3b82f6"))
                Text("{}")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(Color(hex: "f59e0b"))
            }
            
            Text("markjason")
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(Theme.tertiaryTextColor)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.smallPadding)
        .background(Theme.sidebarBackgroundColor)
    }
}

/// Separate view to observe the root FileItem's children
struct RootFileListView: View {
    var rootItem: FileItem
    @Binding var selectedFileURL: URL?
    var viewModel: FileBrowserViewModel

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if let children = rootItem.children {
                    ForEach(children) { item in
                        FileTreeRow(
                            item: item,
                            selectedFileURL: $selectedFileURL,
                            viewModel: viewModel,
                            depth: 0
                        )
                    }
                } else {
                    Text("Loading...")
                        .font(Theme.sidebarFont)
                        .foregroundColor(Theme.tertiaryTextColor)
                        .padding()
                }
            }
            .padding(.vertical, Theme.smallPadding)
        }
    }
}

struct FileTreeRow: View {
    var item: FileItem
    @Binding var selectedFileURL: URL?
    var viewModel: FileBrowserViewModel
    let depth: Int
    
    @State private var isDropTargeted: Bool = false
    @State private var isHovering: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // The row itself
            HStack(spacing: 4) {
                // Indentation
                if depth > 0 {
                    Spacer()
                        .frame(width: CGFloat(depth) * 14)
                }

                // Expand/collapse button for directories
                if item.isDirectory {
                    Button {
                        withAnimation(Theme.quickAnimation) {
                            viewModel.toggleExpanded(item)
                        }
                    } label: {
                        Image(systemName: item.isExpanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundColor(Theme.tertiaryTextColor)
                            .frame(width: 14)
                    }
                    .buttonStyle(.plain)
                } else {
                    Spacer()
                        .frame(width: 14)
                }

                // Icon
                iconView

                // Name
                Text(item.name)
                    .font(Theme.sidebarFont)
                    .foregroundColor(isSelected ? Theme.primaryTextColor : Theme.secondaryTextColor)
                    .lineLimit(1)

                Spacer()
            }
            .padding(.horizontal, Theme.smallPadding)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: Theme.smallRadius)
                    .fill(backgroundColor)
            )
            .contentShape(Rectangle())
            .onTapGesture {
                if item.isDirectory {
                    viewModel.selectedFolderURL = item.url
                    withAnimation(Theme.quickAnimation) {
                        viewModel.toggleExpanded(item)
                    }
                } else {
                    viewModel.selectedFolderURL = item.url.deletingLastPathComponent()
                    selectedFileURL = item.url
                }
            }
            .onHover { hovering in
                isHovering = hovering
            }
            .contextMenu {
                contextMenuContent
            }
            .draggable(item.url) {
                HStack(spacing: 4) {
                    iconView
                    Text(item.name)
                        .font(Theme.sidebarFont)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Theme.secondaryBackgroundColor)
                .cornerRadius(Theme.smallRadius)
            }
            .dropDestination(for: URL.self) { droppedURLs, _ in
                guard item.isDirectory, let sourceURL = droppedURLs.first else { return false }
                if sourceURL == item.url || item.url.path.hasPrefix(sourceURL.path) {
                    return false
                }
                viewModel.moveItem(from: sourceURL, to: item.url)
                return true
            } isTargeted: { targeted in
                if item.isDirectory {
                    isDropTargeted = targeted
                }
            }

            // Children (if expanded)
            if item.isDirectory && item.isExpanded, let children = item.children {
                ForEach(children) { child in
                    FileTreeRow(
                        item: child,
                        selectedFileURL: $selectedFileURL,
                        viewModel: viewModel,
                        depth: depth + 1
                    )
                }
            }
        }
    }
    
    private var isSelected: Bool {
        selectedFileURL == item.url
    }
    
    private var backgroundColor: Color {
        if isDropTargeted {
            return Theme.accentColor.opacity(0.2)
        } else if isSelected {
            return Theme.sidebarSelectedColor
        } else if isHovering {
            return Theme.sidebarHoverColor
        }
        return Color.clear
    }
    
    @ViewBuilder
    private var contextMenuContent: some View {
        if item.isDirectory {
            Button {
                DocumentManager.shared.startFileCreation(type: .markdown, folderURL: item.url)
            } label: {
                Label("New File", systemImage: "doc.badge.plus")
            }
            
            Button {
                viewModel.createFolder(inFolder: item.url)
            } label: {
                Label("New Folder", systemImage: "folder.badge.plus")
            }
            
            Divider()
            
            Button {
                NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: item.url.path)
            } label: {
                Label("Show in Finder", systemImage: "folder")
            }
            
            Divider()
            
            Button(role: .destructive) {
                viewModel.requestDelete(item: item)
            } label: {
                Label("Move to Trash", systemImage: "trash")
            }
        } else if item.fileType != nil {
            Button {
                selectedFileURL = item.url
            } label: {
                Label("Open", systemImage: "doc")
            }
            
            Divider()
            
            Button {
                let documentManager = DocumentManager.shared
                if let existingDoc = documentManager.openDocuments.first(where: { $0.url == item.url }) {
                    documentManager.startRename(document: existingDoc)
                } else {
                    documentManager.openDocument(at: item.url)
                    if let doc = documentManager.openDocuments.first(where: { $0.url == item.url }) {
                        documentManager.startRename(document: doc)
                    }
                }
            } label: {
                Label("Rename...", systemImage: "pencil")
            }
            
            Button {
                NSWorkspace.shared.activateFileViewerSelecting([item.url])
            } label: {
                Label("Show in Finder", systemImage: "folder")
            }
            
            Divider()
            
            Button(role: .destructive) {
                viewModel.requestDelete(item: item)
            } label: {
                Label("Move to Trash", systemImage: "trash")
            }
        }
    }

    @ViewBuilder
    private var iconView: some View {
        if item.isDirectory {
            Image(systemName: item.isExpanded ? "folder.fill" : "folder")
                .foregroundColor(Theme.tertiaryTextColor)
                .font(.system(size: 12))
        } else if let fileType = item.fileType {
            Image(systemName: iconName(for: fileType))
                .foregroundColor(iconColor(for: fileType))
                .font(.system(size: 12))
        } else {
            Image(systemName: "doc")
                .foregroundColor(Theme.tertiaryTextColor)
                .font(.system(size: 12))
        }
    }
    
    private func iconName(for type: DocumentType) -> String {
        switch type {
        case .markdown: return "doc.text"
        case .json: return "curlybraces"
        case .env: return "key.fill"
        }
    }
    
    private func iconColor(for type: DocumentType) -> Color {
        switch type {
        case .markdown: return Theme.markdownColor.opacity(0.7)
        case .json: return Theme.jsonColor.opacity(0.7)
        case .env: return Theme.envColor.opacity(0.7)
        }
    }
}

#Preview {
    FileBrowserView(
        viewModel: FileBrowserViewModel(),
        selectedFileURL: .constant(nil)
    )
    .frame(width: 250, height: 400)
}
