import SwiftUI

struct ContentView: View {
    @State private var documentManager = DocumentManager.shared
    @State private var fileBrowserViewModel = FileBrowserViewModel()
    @State private var selectedFileURL: URL?
    @State private var columnVisibility: NavigationSplitViewVisibility = .detailOnly
    @State private var showMarkdownGuide = false
    @State private var showKeyboardShortcutsGuide = false
    @State private var isSidebarHovered = false

    var body: some View {
        @Bindable var bindableManager = documentManager

        ZStack {
            // Main content
            VStack(spacing: 0) {
                // Tab bar - only show when multiple documents
                if documentManager.openDocuments.count > 1 {
                    DocumentTabBar(documentManager: documentManager)
                }

                // Main content with sidebar
                NavigationSplitView(columnVisibility: $columnVisibility) {
                    FileBrowserView(
                        viewModel: fileBrowserViewModel,
                        selectedFileURL: $selectedFileURL,
                        onCloseSidebar: {
                            withAnimation(Theme.defaultAnimation) {
                                columnVisibility = .detailOnly
                            }
                        }
                    )
                    .navigationSplitViewColumnWidth(min: 200, ideal: 250, max: 400)
                } detail: {
                    if let document = documentManager.selectedDocument {
                        DocumentEditorView(document: document)
                            .id(document.id)
                    } else {
                        WelcomeView(onOpenFolder: {
                            fileBrowserViewModel.openFolderPicker()
                        }, onNewDocument: {
                            documentManager.newDocument()
                        })
                    }
                }
                .toolbar(.hidden, for: .windowToolbar)
            }

            // Sidebar open button (visible when sidebar is hidden)
            if columnVisibility == .detailOnly {
                VStack {
                    HStack {
                        Button {
                            withAnimation(Theme.defaultAnimation) {
                                columnVisibility = .all
                            }
                        } label: {
                            Image(systemName: "sidebar.left")
                                .font(.system(size: 12))
                                .foregroundColor(Theme.tertiaryTextColor)
                                .padding(8)
                                .background(
                                    Circle()
                                        .fill(Theme.secondaryBackgroundColor.opacity(0.8))
                                )
                        }
                        .buttonStyle(.plain)
                        .help("Show sidebar (⌘0)")
                        .padding(.leading, Theme.smallPadding)
                        .padding(.top, Theme.smallPadding)
                        
                        Spacer()
                    }
                    Spacer()
                }
            }

            // Sidebar hover trigger (invisible edge) - opens on hover at left edge
            HStack {
                Color.clear
                    .frame(width: 8)
                    .contentShape(Rectangle())
                    .onHover { hovering in
                        if hovering && columnVisibility == .detailOnly {
                            withAnimation(Theme.defaultAnimation) {
                                columnVisibility = .all
                            }
                        }
                    }
                Spacer()
            }

            // File naming dialog overlay
            if documentManager.fileNamingState.isPresented {
                Color.black.opacity(0.4)
                    .ignoresSafeArea()
                    .onTapGesture {
                        documentManager.cancelFileNaming()
                    }

                FileNamingDialog(
                    state: Binding(
                        get: { documentManager.fileNamingState },
                        set: { documentManager.fileNamingState = $0 }
                    ),
                    onConfirm: { filename in
                        switch documentManager.fileNamingState.mode {
                        case .create:
                            documentManager.confirmFileCreation(filename: filename)
                        case .rename:
                            documentManager.confirmRename(newFilename: filename)
                        }
                    },
                    onCancel: {
                        documentManager.cancelFileNaming()
                    }
                )
                .transition(.opacity.combined(with: .scale(scale: 0.98)))
            }

            // Markdown syntax guide overlay
            if showMarkdownGuide {
                Color.black.opacity(0.4)
                    .ignoresSafeArea()
                    .onTapGesture {
                        showMarkdownGuide = false
                    }

                MarkdownSyntaxGuideView(isPresented: $showMarkdownGuide)
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
            }

            // Keyboard shortcuts guide overlay
            if showKeyboardShortcutsGuide {
                Color.black.opacity(0.4)
                    .ignoresSafeArea()
                    .onTapGesture {
                        showKeyboardShortcutsGuide = false
                    }

                KeyboardShortcutsGuideView(isPresented: $showKeyboardShortcutsGuide)
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
            }
        }
        .animation(Theme.quickAnimation, value: documentManager.fileNamingState.isPresented)
        .animation(Theme.quickAnimation, value: showMarkdownGuide)
        .animation(Theme.quickAnimation, value: showKeyboardShortcutsGuide)
        .background(Theme.backgroundColor)
        .onChange(of: selectedFileURL) { _, newURL in
            if let url = newURL {
                documentManager.openDocument(at: url)
            }
        }
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            handleDrop(providers: providers)
        }
        .onReceive(NotificationCenter.default.publisher(for: .openDocument)) { notification in
            if let url = notification.object as? URL {
                documentManager.openDocument(at: url)
                fileBrowserViewModel.revealFile(at: url)
                selectedFileURL = url
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .toggleMarkdownGuide)) { _ in
            showMarkdownGuide.toggle()
        }
        .onReceive(NotificationCenter.default.publisher(for: .toggleKeyboardShortcutsGuide)) { _ in
            showKeyboardShortcutsGuide.toggle()
        }
        .onReceive(NotificationCenter.default.publisher(for: .toggleSidebar)) { _ in
            withAnimation(Theme.defaultAnimation) {
                columnVisibility = columnVisibility == .all ? .detailOnly : .all
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .folderOpened)) { _ in
            // Auto-open sidebar when a folder is opened
            withAnimation(Theme.defaultAnimation) {
                columnVisibility = .all
            }
        }
        .onAppear {
            // Force dark appearance for the window and maximize
            DispatchQueue.main.async {
                if let window = NSApp.windows.first {
                    window.appearance = NSAppearance(named: .darkAqua)
                    window.backgroundColor = NSColor(Theme.backgroundColor)
                    window.titlebarAppearsTransparent = true
                    window.titleVisibility = .hidden

                    // Maximize window to fill the screen
                    if let screen = window.screen ?? NSScreen.main {
                        window.setFrame(screen.visibleFrame, display: true)
                    }
                }
            }
        }
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        for provider in providers {
            provider.loadItem(forTypeIdentifier: "public.file-url", options: nil) { item, error in
                guard let data = item as? Data,
                      let url = URL(dataRepresentation: data, relativeTo: nil) else {
                    return
                }

                let ext = url.pathExtension.lowercased()
                if ext == "md" || ext == "markdown" || ext == "json" {
                    DispatchQueue.main.async {
                        documentManager.openDocument(at: url)
                        fileBrowserViewModel.revealFile(at: url)
                    }
                }
            }
        }
        return true
    }
}

struct DocumentEditorView: View {
    @ObservedObject var document: OpenDocument
    @State private var autoSaveService = AutoSaveService()
    @State private var jsonValidationViewModel = JSONValidationViewModel()
    @State private var isToolbarHovered = false

    var body: some View {
        @Bindable var bindableAutoSave = autoSaveService

        ZStack(alignment: .top) {
            // Editor content - full bleed
            editorContent

            // Always-visible top bar with mode toggle and status
            VStack {
                HStack(spacing: Theme.mediumPadding) {
                    // Document name (subtle)
                    if let url = document.url {
                        Text(url.lastPathComponent)
                            .font(Theme.uiFont)
                            .foregroundColor(Theme.tertiaryTextColor)
                    }

                    Spacer()

                    // Mode toggle for Markdown - ALWAYS visible
                    if document.documentType == .markdown {
                        ModeToggle(
                            isRenderMode: Binding(
                                get: { document.isRenderMode },
                                set: { document.isRenderMode = $0 }
                            ),
                            documentId: document.id
                        )
                    }

                    // JSON validity badge
                    if document.documentType == .json {
                        JSONValidityBadge(result: jsonValidationViewModel.validationResult)
                    }

                    // Auto-save indicator (shows on hover)
                    AutoSaveIndicator(state: autoSaveService.state, isEnabled: $bindableAutoSave.isEnabled)
                        .opacity(isToolbarHovered ? 1 : 0.4)
                }
                .padding(.horizontal, Theme.largePadding)
                .padding(.top, Theme.mediumPadding)
                .padding(.bottom, Theme.smallPadding)
                .background(
                    // Subtle gradient fade for readability
                    LinearGradient(
                        colors: [
                            Theme.editorBackgroundColor.opacity(0.95),
                            Theme.editorBackgroundColor.opacity(0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 80)
                    .allowsHitTesting(false),
                    alignment: .top
                )
                .contentShape(Rectangle())
                .onHover { hovering in
                    isToolbarHovered = hovering
                }
                
                Spacer()
            }
        }
        .background(Theme.editorBackgroundColor)
        .onChange(of: document.text) { _, newValue in
            handleTextChange(newValue)
        }
        .onAppear {
            if document.documentType == .json {
                jsonValidationViewModel.validateImmediately(document.text)
            }
        }
    }

    @ViewBuilder
    private var editorContent: some View {
        switch document.documentType {
        case .markdown:
            if document.isRenderMode {
                MarkdownPreviewView(
                    text: document.text,
                    documentId: document.id,
                    initialSourceLine: document.scrollSourceLine
                ) { sourceLine in
                    document.scrollSourceLine = sourceLine

                    withAnimation(Theme.defaultAnimation) {
                        document.isRenderMode = false
                        AppSettings.shared.markdownPreviewMode = false
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                        NotificationCenter.default.post(
                            name: .focusEditor,
                            object: document.id,
                            userInfo: [
                                "sourceLine": sourceLine,
                                "placeCursorAtVisibleStart": true
                            ]
                        )
                    }
                }
            } else {
                markdownEditor
            }
        case .json:
            JSONEditorView(
                text: Binding(
                    get: { document.text },
                    set: { document.updateText($0) }
                ),
                validationResult: jsonValidationViewModel.validationResult,
                documentId: document.id
            )
        }
    }

    private var markdownEditor: some View {
        SyntaxTextView(
            text: Binding(
                get: { document.text },
                set: { document.updateText($0) }
            ),
            language: "markdown",
            documentId: document.id
        )
        .background(Theme.editorBackgroundColor)
    }

    private func handleTextChange(_ newText: String) {
        if let url = document.url {
            autoSaveService.documentDidChange {
                try? newText.write(to: url, atomically: true, encoding: .utf8)
                document.hasUnsavedChanges = false
                document.originalText = newText
            }
        }

        if document.documentType == .json {
            jsonValidationViewModel.validate(newText)
        }
    }
}

struct WelcomeView: View {
    let onOpenFolder: () -> Void
    let onNewDocument: () -> Void

    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            // Minimal logo mark
            Text("mj")
                .font(.system(size: 48, weight: .light, design: .monospaced))
                .foregroundColor(Theme.tertiaryTextColor)
                .accessibilityIdentifier("welcomeIcon")

            VStack(spacing: 8) {
                Text("markjason")
                    .font(.system(size: 24, weight: .light))
                    .foregroundColor(Theme.primaryTextColor)
                    .accessibilityIdentifier("welcomeTitle")

                Text("Markdown & JSON, beautifully")
                    .font(Theme.uiFont)
                    .foregroundColor(Theme.secondaryTextColor)
                    .accessibilityIdentifier("welcomeSubtitle")
            }

            VStack(spacing: 16) {
                Button {
                    onNewDocument()
                } label: {
                    Text("New Document")
                        .font(Theme.uiFont)
                        .frame(width: 140)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accentColor.opacity(0.8))
                .accessibilityIdentifier("newDocumentButton")

                Button {
                    onOpenFolder()
                } label: {
                    Text("Open Folder")
                        .font(Theme.uiFont)
                        .frame(width: 140)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("openFolderButton")
            }
            .padding(.top, 8)

            Text("or drag files here")
                .font(.system(size: 12))
                .foregroundColor(Theme.tertiaryTextColor)
                .padding(.top, 8)
                .accessibilityIdentifier("dropHint")

            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.editorBackgroundColor)
        .accessibilityIdentifier("welcomeView")
    }
}

extension Notification.Name {
    static let openDocument = Notification.Name("openDocument")
    static let focusEditor = Notification.Name("focusEditor")
    static let newMarkdownCreated = Notification.Name("newMarkdownCreated")
    static let fileBrowserShouldRefresh = Notification.Name("fileBrowserShouldRefresh")
    static let captureScrollPosition = Notification.Name("captureScrollPosition")
    static let toggleMarkdownGuide = Notification.Name("toggleMarkdownGuide")
    static let toggleKeyboardShortcutsGuide = Notification.Name("toggleKeyboardShortcutsGuide")
    static let toggleSidebar = Notification.Name("toggleSidebar")
    static let folderOpened = Notification.Name("folderOpened")
}

#Preview {
    ContentView()
        .frame(width: 1000, height: 700)
}
