import SwiftUI
import UniformTypeIdentifiers

struct FileBrowserView: View {
    @Bindable var viewModel: FileBrowserViewModel
    @Binding var selectedFileURL: URL?

    var body: some View {
        VStack(spacing: 0) {
            headerView

            Divider()
                .background(Theme.dividerColor)

            if viewModel.isLoading {
                loadingView
            } else if let rootItem = viewModel.rootItem {
                fileListView(rootItem)
            } else {
                emptyStateView
            }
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
            if let rootItem = viewModel.rootItem {
                Text(rootItem.name)
                    .font(Theme.sidebarFont.weight(.semibold))
                    .foregroundColor(Theme.primaryTextColor)
                    .lineLimit(1)

                Spacer()
                
                // New file menu
                Menu {
                    Button {
                        if let folder = viewModel.currentFolderURL {
                            viewModel.createFile(type: .markdown, inFolder: folder)
                        }
                    } label: {
                        Label("New Markdown File", systemImage: "doc.text")
                    }
                    
                    Button {
                        if let folder = viewModel.currentFolderURL {
                            viewModel.createFile(type: .json, inFolder: folder)
                        }
                    } label: {
                        Label("New JSON File", systemImage: "curlybraces")
                    }
                    
                    Divider()
                    
                    Button {
                        if let folder = viewModel.currentFolderURL {
                            viewModel.createFolder(inFolder: folder)
                        }
                    } label: {
                        Label("New Folder", systemImage: "folder.badge.plus")
                    }
                } label: {
                    Image(systemName: "plus")
                        .foregroundColor(Theme.accentColor)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("New file or folder")

                Button {
                    viewModel.closeFolder()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(Theme.secondaryTextColor)
                }
                .buttonStyle(.plain)
                .help("Close folder")
            } else {
                Text("Files")
                    .font(Theme.sidebarFont.weight(.semibold))
                    .foregroundColor(Theme.primaryTextColor)

                Spacer()
            }

            Button {
                viewModel.openFolderPicker()
            } label: {
                Image(systemName: "folder.badge.plus")
                    .foregroundColor(Theme.accentColor)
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
                .foregroundColor(Theme.secondaryTextColor)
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
                .font(.system(size: 40))
                .foregroundColor(Theme.tertiaryTextColor)

            Text("No folder open")
                .font(Theme.sidebarFont)
                .foregroundColor(Theme.secondaryTextColor)

            Text("Click the folder icon above to open a folder")
                .font(.system(size: 11))
                .foregroundColor(Theme.tertiaryTextColor)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Spacer()
        }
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
                        .foregroundColor(Theme.secondaryTextColor)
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

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // The row itself
            HStack(spacing: 4) {
                // Indentation
                if depth > 0 {
                    Spacer()
                        .frame(width: CGFloat(depth) * 16)
                }

                // Expand/collapse button for directories
                if item.isDirectory {
                    Button {
                        withAnimation(Theme.quickAnimation) {
                            viewModel.toggleExpanded(item)
                        }
                    } label: {
                        Image(systemName: item.isExpanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(Theme.tertiaryTextColor)
                            .frame(width: 16)
                    }
                    .buttonStyle(.plain)
                } else {
                    Spacer()
                        .frame(width: 16)
                }

                // Icon
                iconView

                // Name
                Text(item.name)
                    .font(Theme.sidebarFont)
                    .foregroundColor(Theme.primaryTextColor)
                    .lineLimit(1)

                Spacer()
            }
            .padding(.horizontal, Theme.smallPadding)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 4)
                    .fill(backgroundColor)
            )
            .contentShape(Rectangle())
            .onTapGesture {
                if item.isDirectory {
                    withAnimation(Theme.quickAnimation) {
                        viewModel.toggleExpanded(item)
                    }
                } else {
                    selectedFileURL = item.url
                }
            }
            .contextMenu {
                contextMenuContent
            }
            // Drag source for files and folders
            .draggable(item.url) {
                // Drag preview
                HStack(spacing: 4) {
                    iconView
                    Text(item.name)
                        .font(Theme.sidebarFont)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Theme.sidebarBackgroundColor)
                .cornerRadius(4)
            }
            // Drop target for folders
            .dropDestination(for: URL.self) { droppedURLs, _ in
                guard item.isDirectory, let sourceURL = droppedURLs.first else { return false }
                // Don't allow dropping onto itself or its own children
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
    
    private var backgroundColor: Color {
        if isDropTargeted {
            return Theme.accentColor.opacity(0.3)
        } else if selectedFileURL == item.url {
            return Theme.sidebarSelectedColor
        }
        return Color.clear
    }
    
    @ViewBuilder
    private var contextMenuContent: some View {
        if item.isDirectory {
            // Folder context menu
            Button {
                viewModel.createFile(type: .markdown, inFolder: item.url)
            } label: {
                Label("New Markdown File", systemImage: "doc.text")
            }
            
            Button {
                viewModel.createFile(type: .json, inFolder: item.url)
            } label: {
                Label("New JSON File", systemImage: "curlybraces")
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
            // File context menu
            Button {
                selectedFileURL = item.url
            } label: {
                Label("Open", systemImage: "doc")
            }
            
            Divider()
            
            Button {
                // Find if this document is open, or open it first then rename
                let documentManager = DocumentManager.shared
                if let existingDoc = documentManager.openDocuments.first(where: { $0.url == item.url }) {
                    documentManager.startRename(document: existingDoc)
                } else {
                    // Open the document first, then start rename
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
                .foregroundColor(Theme.secondaryTextColor)
                .font(.system(size: 13))
        } else if let fileType = item.fileType {
            Image(systemName: fileType == .markdown ? "doc.text.fill" : "curlybraces")
                .foregroundColor(fileType == .markdown ? Theme.markdownColor : Theme.jsonColor)
                .font(.system(size: 13))
        } else {
            Image(systemName: "doc.fill")
                .foregroundColor(Theme.tertiaryTextColor)
                .font(.system(size: 13))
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
