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

    @State private var isBackButtonHovering = false
    
    private var headerView: some View {
        HStack(spacing: 0) {
            if isHome {
                Text("Library")
                    .font(Theme.sidebarFont)
                    .foregroundColor(Theme.secondaryTextColor)
            } else if let url = controller.currentFolderURL {
                Button {
                    controller.closeFolder()
                } label: {
                    Image(systemName: "chevron.left")
                        .foregroundColor(isBackButtonHovering ? Theme.primaryTextColor : Theme.secondaryTextColor)
                        .font(.system(size: 13, weight: .semibold))
                        .frame(width: 24, height: 24)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(isBackButtonHovering ? Theme.tertiaryBackgroundColor : Theme.secondaryBackgroundColor.opacity(0.8))
                        )
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    withAnimation(Theme.quickAnimation) {
                        isBackButtonHovering = hovering
                    }
                }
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
            sectionHeader("Pinned", shortcutHint: "⌘D")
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

    private func sectionHeader(_ title: String, shortcutHint: String? = nil) -> some View {
        HStack {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(Theme.tertiaryTextColor)
                .tracking(1.2)

            if let hint = shortcutHint {
                Text(hint)
                    .font(.system(size: 11, weight: .regular, design: .rounded))
                    .foregroundColor(Theme.tertiaryTextColor.opacity(0.7))
            }

            Spacer()
        }
        .padding(.top, Theme.smallPadding)
        .padding(.bottom, 2)
    }

    private func sidebarRowForEntry(_ entry: SidebarEntry) -> some View {
        let url = entry.url
        return RecentItemRow(
            entry: entry,
            onTap: { openSidebarEntry(entry) },
            onRemove: { store.removeRecent(entry) },
            onPinToggle: { store.togglePin(url: url, isDirectory: entry.isDirectory) },
            isPinned: store.isPinned(url: url)
        )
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

    @State private var isOpenFolderHovering = false
    @State private var isPlusMenuHovering = false
    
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
                    .foregroundColor(isOpenFolderHovering ? Theme.primaryTextColor : Theme.tertiaryTextColor.opacity(0.6))
                    .font(.system(size: 12))
                    .padding(4)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.smallRadius)
                            .fill(isOpenFolderHovering ? Theme.tertiaryBackgroundColor : Color.clear)
                    )
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                withAnimation(Theme.quickAnimation) {
                    isOpenFolderHovering = hovering
                }
            }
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
                    .foregroundColor(isPlusMenuHovering ? Theme.primaryTextColor : Theme.tertiaryTextColor.opacity(0.6))
                    .font(.system(size: 12))
                    .padding(4)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.smallRadius)
                            .fill(isPlusMenuHovering ? Theme.tertiaryBackgroundColor : Color.clear)
                    )
                    .contentShape(Rectangle())
                    .onHover { hovering in
                        withAnimation(Theme.quickAnimation) {
                            isPlusMenuHovering = hovering
                        }
                    }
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
    /// Note: Uses NSUserName() instead of NSHomeDirectory() because sandboxed apps
    /// have their home directory set to the container path, not /Users/username
    private func abbreviatePath(_ path: String) -> String {
        let realHome = "/Users/" + NSUserName()
        if path.hasPrefix(realHome) {
            return "~" + path.dropFirst(realHome.count)
        }
        return path
    }
}

#Preview {
    FileBrowserView(controller: FileTreeController())
        .frame(width: 260, height: 500)
}

private struct RecentItemRow: View {
    let entry: SidebarEntry
    let onTap: () -> Void
    let onRemove: () -> Void
    let onPinToggle: () -> Void
    let isPinned: Bool

    @State private var isHovering = false

    var body: some View {
        HStack(spacing: Theme.smallPadding) {
            Image(systemName: iconName)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(iconColor)
                .frame(width: 16)

            Text(entry.url.lastPathComponent)
                .font(Theme.sidebarFont)
                .foregroundColor(Theme.secondaryTextColor)
                .lineLimit(1)

            Spacer()

            if isHovering {
                Button(action: onRemove) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(Theme.tertiaryTextColor)
                        .frame(width: 16, height: 16)
                        .background(
                            Circle()
                                .fill(Theme.secondaryBackgroundColor)
                        )
                }
                .buttonStyle(.plain)
                .help("Remove from Recents")
                .transition(.opacity.combined(with: .scale(scale: 0.8)))
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, Theme.smallPadding)
        .background(
            RoundedRectangle(cornerRadius: Theme.smallRadius)
                .fill(isHovering ? Theme.sidebarHoverColor : Theme.sidebarBackgroundColor.opacity(0.001))
        )
        .contentShape(Rectangle())
        .onTapGesture {
            onTap()
        }
        .onHover { hovering in
            withAnimation(Theme.quickAnimation) {
                isHovering = hovering
            }
        }
        .contextMenu {
            Button("Remove from Recents") {
                onRemove()
            }
            Divider()
            Button(isPinned ? "Unpin" : "Pin") {
                onPinToggle()
            }
        }
    }

    private var iconName: String {
        if entry.isDirectory { return "folder" }
        let ext = entry.url.pathExtension.lowercased()
        let filename = entry.url.lastPathComponent.lowercased()
        if ext == "md" || ext == "markdown" { return "doc.text" }
        if ext == "json" { return "curlybraces" }
        if ext == "env" || filename.hasPrefix(".env") { return "key.fill" }
        return "doc"
    }

    private var iconColor: Color {
        if entry.isDirectory { return Theme.tertiaryTextColor }
        let ext = entry.url.pathExtension.lowercased()
        let filename = entry.url.lastPathComponent.lowercased()
        if ext == "md" || ext == "markdown" { return Theme.markdownColor.opacity(0.7) }
        if ext == "json" { return Theme.jsonColor.opacity(0.7) }
        if ext == "env" || filename.hasPrefix(".env") { return Theme.envColor.opacity(0.7) }
        return Theme.tertiaryTextColor
    }
}
