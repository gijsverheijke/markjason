import SwiftUI

struct FileBrowserView: View {
    @Bindable var controller: FileTreeController
    @Bindable private var store = SidebarStore.shared

    private var isHome: Bool {
        controller.currentFolderURL == nil
    }

    var body: some View {
        VStack(spacing: 0) {
            headerView
            Divider().overlay(Theme.dividerColor)

            if isHome {
                homeView
            } else {
                folderView
            }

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
        .onReceive(NotificationCenter.default.publisher(for: .beginFolderCreation)) { _ in
            if controller.currentFolderURL != nil {
                controller.beginFolderCreation()
            } else {
                // From home view: open folder picker first, then begin creation
                controller.openFolderPickerThenCreateFolder()
            }
        }
    }

    private var headerView: some View {
        HStack(spacing: 0) {
            if isHome {
                Text("My Stuff")
                    .font(Theme.sidebarFont)
                    .foregroundColor(Theme.secondaryTextColor)
            } else if let url = controller.currentFolderURL {
                Button {
                    controller.closeFolder()
                } label: {
                    Image(systemName: "chevron.left")
                        .foregroundColor(Theme.secondaryTextColor)
                        .font(.system(size: 13, weight: .semibold))
                        .frame(width: 24, height: 24)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(Theme.secondaryBackgroundColor.opacity(0.8))
                        )
                }
                .buttonStyle(.plain)
                .help("Back to Home")
                
                Spacer().frame(width: 12) // More space between back button and name

                VStack(alignment: .leading, spacing: 2) {
                    Text(url.lastPathComponent)
                        .font(Theme.sidebarFont)
                        .foregroundColor(Theme.secondaryTextColor)
                        .lineLimit(1)
                    Text(abbreviatePath(url.path))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(Theme.tertiaryTextColor)
                        .lineLimit(1)
                }
                .help(url.path) // Full path on hover
            }

            Spacer()
        }
        .padding(.horizontal, Theme.mediumPadding)
        .padding(.vertical, Theme.mediumPadding)
        .background(
            LinearGradient(
                colors: [
                    Theme.sidebarBackgroundColor,
                    Theme.sidebarBackgroundColor.opacity(0.92)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    /// Recents filtered to exclude pinned items (no duplication)
    private var filteredRecents: [SidebarEntry] {
        let pinnedPaths = Set(store.pins.map { $0.path })
        return store.recents.filter { !pinnedPaths.contains($0.path) }
    }

    private var homeView: some View {
        ScrollView {
            LazyVStack(spacing: Theme.smallPadding) {
                // Pinned section (above recents)
                if !store.pins.isEmpty {
                    pinnedSection
                }

                // Recents section (excluding pinned items)
                if !filteredRecents.isEmpty {
                    recentsSection
                }

                if store.pins.isEmpty && filteredRecents.isEmpty {
                    emptyHomeView
                }
            }
            .padding(.horizontal, Theme.mediumPadding)
            .padding(.vertical, Theme.mediumPadding)
        }
    }

    private var pinnedSection: some View {
        Group {
            sectionHeader("Pinned")
            ForEach(store.pins) { entry in
                PinnedItemRow(
                    entry: entry,
                    onTap: { openSidebarEntry(entry) },
                    onUnpin: { store.togglePin(url: entry.url, isDirectory: entry.isDirectory) },
                    onShowInFinder: { showInFinder(entry.url) }
                )
            }
        }
    }

    private var recentsSection: some View {
        Group {
            sectionHeader("Recents")
            ForEach(filteredRecents) { entry in
                sidebarRowForEntry(entry)
            }
        }
    }

    private func showInFinder(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    private var folderView: some View {
        ScrollView {
            LazyVStack(spacing: Theme.smallPadding) {
                // Inline folder creation row (when active)
                if controller.isCreatingFolder {
                    FolderCreationRowView(
                        folderName: $controller.pendingFolderName,
                        errorMessage: controller.folderCreationError,
                        onConfirm: {
                            controller.confirmFolderCreation()
                        },
                        onCancel: {
                            controller.cancelFolderCreation()
                        }
                    )
                }

                if controller.isLoading {
                    loadingView
                } else {
                    ForEach(controller.rootNode?.children ?? [], id: \.persistentID) { node in
                        sidebarRowForURL(
                            title: node.name,
                            isDirectory: node.isDirectory,
                            url: node.url
                        )
                    }
                }
            }
            .padding(.horizontal, Theme.mediumPadding)
            .padding(.vertical, Theme.mediumPadding)
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        HStack {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(Theme.tertiaryTextColor)
                .tracking(1.2)
            Spacer()
        }
        .padding(.top, Theme.smallPadding)
        .padding(.bottom, 2)
    }

    private func sidebarRowForEntry(_ entry: SidebarEntry) -> some View {
        let url = entry.url
        return Button {
            openSidebarEntry(entry)
        } label: {
            rowLabel(title: url.lastPathComponent, isDirectory: entry.isDirectory, url: url)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(store.isPinned(url: url) ? "Unpin" : "Pin") {
                store.togglePin(url: url, isDirectory: entry.isDirectory)
            }
        }
    }

    private func sidebarRowForURL(title: String, isDirectory: Bool, url: URL) -> some View {
        Button {
            if isDirectory {
                store.addRecent(url: url, isDirectory: true)
                controller.openFolder(url)
            } else {
                store.addRecent(url: url, isDirectory: false)
                DocumentManager.shared.openDocument(at: url)
            }
        } label: {
            rowLabel(title: title, isDirectory: isDirectory, url: url)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(store.isPinned(url: url) ? "Unpin" : "Pin") {
                store.togglePin(url: url, isDirectory: isDirectory)
            }
        }
    }

    private func rowLabel(title: String, isDirectory: Bool, url: URL) -> some View {
        HStack(spacing: Theme.smallPadding) {
            Image(systemName: iconName(isDirectory: isDirectory, url: url))
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(iconColor(isDirectory: isDirectory, url: url))
                .frame(width: 16)

            Text(title)
                .font(Theme.sidebarFont)
                .foregroundColor(Theme.secondaryTextColor)
                .lineLimit(1)

            Spacer()
        }
        .padding(.vertical, 6)
        .padding(.horizontal, Theme.smallPadding)
        .background(
            RoundedRectangle(cornerRadius: Theme.smallRadius)
                .fill(Theme.sidebarBackgroundColor.opacity(0.001))
        )
    }

    private func openSidebarEntry(_ entry: SidebarEntry) {
        if let resolved = store.resolveURL(for: entry) {
            if resolved.isStale {
                store.refreshEntry(for: resolved.url, isDirectory: entry.isDirectory, originalPath: entry.path)
            }

            if entry.isDirectory {
                store.addRecent(url: resolved.url, isDirectory: true)
                controller.openFolder(resolved.url)
            } else {
                store.addRecent(url: resolved.url, isDirectory: false)
                DocumentManager.shared.openDocument(at: resolved.url)
            }
            return
        }

        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = entry.isDirectory
        panel.canChooseFiles = !entry.isDirectory
        panel.message = entry.isDirectory ? "Re-authorize folder access" : "Re-authorize file access"
        panel.prompt = "Open"
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            store.refreshEntry(for: url, isDirectory: entry.isDirectory, originalPath: entry.path)
            if entry.isDirectory {
                controller.openFolder(url)
            } else {
                DocumentManager.shared.openDocument(at: url)
            }
        }
    }

    private func iconName(isDirectory: Bool, url: URL) -> String {
        if isDirectory { return "folder" }
        let ext = url.pathExtension.lowercased()
        let filename = url.lastPathComponent.lowercased()
        if ext == "md" || ext == "markdown" { return "doc.text" }
        if ext == "json" { return "curlybraces" }
        if ext == "env" || filename.hasPrefix(".env") { return "key.fill" }
        return "doc"
    }

    private func iconColor(isDirectory: Bool, url: URL) -> Color {
        if isDirectory { return Theme.tertiaryTextColor }
        let ext = url.pathExtension.lowercased()
        let filename = url.lastPathComponent.lowercased()
        if ext == "md" || ext == "markdown" { return Theme.markdownColor.opacity(0.7) }
        if ext == "json" { return Theme.jsonColor.opacity(0.7) }
        if ext == "env" || filename.hasPrefix(".env") { return Theme.envColor.opacity(0.7) }
        return Theme.tertiaryTextColor
    }

    private var loadingView: some View {
        HStack(spacing: Theme.smallPadding) {
            ProgressView()
                .progressViewStyle(.circular)
                .scaleEffect(0.7)
            Text("Loading…")
                .font(Theme.sidebarFont)
                .foregroundColor(Theme.tertiaryTextColor)
            Spacer()
        }
        .padding(.vertical, Theme.smallPadding)
    }

    private var emptyHomeView: some View {
        VStack(spacing: Theme.mediumPadding) {
            Spacer(minLength: 16)
            Image(systemName: "tray")
                .font(.system(size: 24, weight: .ultraLight))
                .foregroundColor(Theme.tertiaryTextColor)
            Text("Open a folder or pin a file")
                .font(Theme.sidebarFont)
                .foregroundColor(Theme.tertiaryTextColor)
            Spacer(minLength: 16)
        }
        .frame(maxWidth: .infinity)
    }

    private var sidebarFooter: some View {
        HStack {
            // Logo
            HStack(spacing: 4) {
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
            
            Spacer()
            
            // Open folder button
            Button {
                controller.openFolderPicker()
            } label: {
                Image(systemName: "folder")
                    .foregroundColor(Theme.tertiaryTextColor)
                    .font(.system(size: 12))
            }
            .buttonStyle(.plain)
            .help("Open folder")
            
            // New file/folder menu
            Menu {
                Button {
                    if let folder = controller.targetFolderForNewFile {
                        DocumentManager.shared.startFileCreation(type: .markdown, folderURL: folder)
                    }
                } label: {
                    Label("New File", systemImage: "doc.badge.plus")
                }

                Button {
                    if controller.currentFolderURL != nil {
                        controller.beginFolderCreation()
                    } else {
                        controller.openFolderPickerThenCreateFolder()
                    }
                } label: {
                    Label("New Folder", systemImage: "folder.badge.plus")
                }
            } label: {
                Image(systemName: "plus")
                    .foregroundColor(Theme.tertiaryTextColor)
                    .font(.system(size: 12))
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("New file or folder")
        }
        .padding(.horizontal, Theme.mediumPadding)
        .padding(.vertical, Theme.smallPadding)
        .background(Theme.sidebarBackgroundColor)
    }
    
    // MARK: - Helpers
    
    /// Abbreviate path by replacing home directory with ~
    private func abbreviatePath(_ path: String) -> String {
        // Try multiple ways to get home directory (sandboxing can affect this)
        let possibleHomes = [
            NSHomeDirectory(),
            FileManager.default.homeDirectoryForCurrentUser.path,
            ProcessInfo.processInfo.environment["HOME"] ?? ""
        ].filter { !$0.isEmpty }
        
        for home in possibleHomes {
            let normalizedHome = home.hasSuffix("/") ? String(home.dropLast()) : home
            if path.hasPrefix(normalizedHome) {
                return "~" + path.dropFirst(normalizedHome.count)
            }
        }
        
        // Fallback: try to match /Users/username pattern
        if path.hasPrefix("/Users/") {
            let components = path.split(separator: "/", maxSplits: 3)
            if components.count >= 2 {
                // /Users/username/rest -> ~/rest
                let rest = components.dropFirst(2).joined(separator: "/")
                return rest.isEmpty ? "~" : "~/" + rest
            }
        }
        
        return path
    }
}

#Preview {
    FileBrowserView(controller: FileTreeController())
        .frame(width: 260, height: 500)
}
