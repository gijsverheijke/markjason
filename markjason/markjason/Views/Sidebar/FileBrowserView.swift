import SwiftUI
import UniformTypeIdentifiers

struct FileBrowserView: View {
    @Bindable var controller: FileTreeController
    @Binding var selectedFileURL: URL?
    var onCloseSidebar: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 0) {
            headerView

            if controller.isLoading {
                loadingView
            } else if controller.rootNode != nil {
                OutlineViewWrapper(
                    controller: controller,
                    selectedFileURL: $selectedFileURL
                )
            } else {
                emptyStateView
            }

            // Brand footer
            sidebarFooter
        }
        .background(Theme.sidebarBackgroundColor)
        .alert("Delete \(controller.nodeToDelete?.isDirectory == true ? "Folder" : "File")?",
               isPresented: $controller.showDeleteConfirmation) {
            Button("Cancel", role: .cancel) {
                controller.cancelDelete()
            }
            Button("Move to Trash", role: .destructive) {
                controller.confirmDelete()
            }
        } message: {
            if let node = controller.nodeToDelete {
                Text("Are you sure you want to move \"\(node.name)\" to the Trash?")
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

            if let rootNode = controller.rootNode {
                // Go up a level button
                if controller.canGoUp {
                    Button {
                        controller.goUpOneLevel()
                    } label: {
                        Image(systemName: "chevron.up")
                            .foregroundColor(Theme.tertiaryTextColor)
                            .font(.system(size: 10, weight: .medium))
                    }
                    .buttonStyle(.plain)
                    .help("Go up one level")
                }

                Text(rootNode.name)
                    .font(Theme.sidebarFont)
                    .foregroundColor(Theme.secondaryTextColor)
                    .lineLimit(1)

                Spacer()

                // New file menu
                Menu {
                    Button {
                        if let folder = controller.targetFolderForNewFile {
                            DocumentManager.shared.startFileCreation(type: .markdown, folderURL: folder)
                        }
                    } label: {
                        Label("New File", systemImage: "doc.badge.plus")
                    }

                    Button {
                        if let folder = controller.targetFolderForNewFile {
                            controller.createFolder(inFolder: folder)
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
                    controller.closeFolder()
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
                controller.openFolderPicker()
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

#Preview {
    FileBrowserView(
        controller: FileTreeController(),
        selectedFileURL: .constant(nil)
    )
    .frame(width: 250, height: 400)
}
