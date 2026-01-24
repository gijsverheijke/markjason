import SwiftUI

struct ContentView: View {
    @State private var documentManager = DocumentManager.shared
    @State private var fileBrowserViewModel = FileBrowserViewModel()
    @State private var selectedFileURL: URL?
    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @State private var showMarkdownGuide = false
    @State private var showKeyboardShortcutsGuide = false

    var body: some View {
        @Bindable var bindableManager = documentManager

        ZStack {
            VStack(spacing: 0) {
                // Tab bar
                if !documentManager.openDocuments.isEmpty {
                    DocumentTabBar(documentManager: documentManager)
                    Divider()
                        .background(Theme.dividerColor)
                }

                // Main content
                NavigationSplitView(columnVisibility: $columnVisibility) {
                    FileBrowserView(viewModel: fileBrowserViewModel, selectedFileURL: $selectedFileURL)
                        .navigationSplitViewColumnWidth(min: 200, ideal: 250, max: 400)
                } detail: {
                    if let document = documentManager.selectedDocument {
                        DocumentEditorView(document: document)
                            .id(document.id) // Force view recreation on document change to prevent race conditions
                    } else {
                        WelcomeView(onOpenFolder: {
                            fileBrowserViewModel.openFolderPicker()
                        }, onNewDocument: {
                            documentManager.newDocument()
                        })
                    }
                }
                .toolbarBackground(Theme.secondaryBackgroundColor, for: .windowToolbar)
                .toolbarBackground(.visible, for: .windowToolbar)
            }

            // File naming dialog overlay
            if documentManager.fileNamingState.isPresented {
                Color.black.opacity(0.5)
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
                .transition(.opacity.combined(with: .scale(scale: 0.95)))
            }

            // Markdown syntax guide overlay
            if showMarkdownGuide {
                Color.black.opacity(0.5)
                    .ignoresSafeArea()
                    .onTapGesture {
                        showMarkdownGuide = false
                    }

                MarkdownSyntaxGuideView(isPresented: $showMarkdownGuide)
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
            }

            // Keyboard shortcuts guide overlay
            if showKeyboardShortcutsGuide {
                Color.black.opacity(0.5)
                    .ignoresSafeArea()
                    .onTapGesture {
                        showKeyboardShortcutsGuide = false
                    }

                KeyboardShortcutsGuideView(isPresented: $showKeyboardShortcutsGuide)
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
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
        .onAppear {
            // Force dark appearance for the window and maximize
            DispatchQueue.main.async {
                if let window = NSApp.windows.first {
                    window.appearance = NSAppearance(named: .darkAqua)
                    window.backgroundColor = NSColor(Theme.backgroundColor)
                    window.titlebarAppearsTransparent = true
                    window.titleVisibility = .visible

                    // Maximize window to fill the screen (but stay in windowed mode)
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

    var body: some View {
        @Bindable var bindableAutoSave = autoSaveService

        VStack(spacing: 0) {
            // Toolbar
            DocumentToolbarView(
                document: document,
                autoSaveState: autoSaveService.state,
                autoSaveEnabled: $bindableAutoSave.isEnabled,
                validationResult: document.documentType == .json ? jsonValidationViewModel.validationResult : nil
            )

            Divider()
                .background(Theme.dividerColor)

            // Editor content - always show the editor to allow typing
            // Empty state hints are shown as overlay in the editor
            editorContent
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
                // Read mode: Rendered markdown, read-only, selectable
                // Double-click anywhere to switch to raw/edit mode
                MarkdownPreviewView(
                    text: document.text,
                    documentId: document.id,
                    initialSourceLine: document.scrollSourceLine
                ) { sourceLine in
                    // Store source line before switching
                    document.scrollSourceLine = sourceLine

                    withAnimation(Theme.defaultAnimation) {
                        document.isRenderMode = false
                        AppSettings.shared.markdownPreviewMode = false
                    }
                    // Delay notification to allow SyntaxTextView to be created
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
                // Raw mode: Full syntax visible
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
        // Trigger auto-save
        if let url = document.url {
            autoSaveService.documentDidChange {
                try? newText.write(to: url, atomically: true, encoding: .utf8)
                document.hasUnsavedChanges = false
                document.originalText = newText
            }
        }

        // Validate JSON
        if document.documentType == .json {
            jsonValidationViewModel.validate(newText)
        }
    }
}

struct DocumentToolbarView: View {
    @ObservedObject var document: OpenDocument
    let autoSaveState: AutoSaveState
    @Binding var autoSaveEnabled: Bool
    let validationResult: JSONValidationResult?

    var body: some View {
        HStack(spacing: Theme.mediumPadding) {
            // Document type badge
            documentTypeBadge

            Spacer()

            // Mode toggle for Markdown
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
            if document.documentType == .json, let result = validationResult {
                JSONValidityBadge(result: result)
            }

            // Auto-save indicator
            AutoSaveIndicator(state: autoSaveState, isEnabled: $autoSaveEnabled)
        }
        .padding(.horizontal, Theme.mediumPadding)
        .padding(.vertical, Theme.smallPadding)
        .background(Theme.secondaryBackgroundColor)
    }

    private var documentTypeBadge: some View {
        Text(document.documentType.displayName)
            .font(.system(size: 11, weight: .medium))
            .foregroundColor(document.documentType == .markdown ? Theme.markdownColor : Theme.jsonColor)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: Theme.smallRadius)
                    .fill((document.documentType == .markdown ? Theme.markdownColor : Theme.jsonColor).opacity(0.15))
            )
    }
}

struct WelcomeView: View {
    let onOpenFolder: () -> Void
    let onNewDocument: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "doc.text")
                .font(.system(size: 64, weight: .ultraLight))
                .foregroundColor(Theme.tertiaryTextColor)
                .accessibilityIdentifier("welcomeIcon")

            Text("markjason")
                .font(.system(size: 28, weight: .medium))
                .foregroundColor(Theme.primaryTextColor)
                .accessibilityIdentifier("welcomeTitle")

            Text("Lightweight Markdown & JSON editor")
                .font(.system(size: 14))
                .foregroundColor(Theme.secondaryTextColor)
                .accessibilityIdentifier("welcomeSubtitle")

            VStack(spacing: 12) {
                Button {
                    onNewDocument()
                } label: {
                    HStack {
                        Image(systemName: "plus")
                        Text("New Document")
                    }
                    .frame(width: 160)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accentColor)
                .accessibilityIdentifier("newDocumentButton")

                Button {
                    onOpenFolder()
                } label: {
                    HStack {
                        Image(systemName: "folder")
                        Text("Open Folder")
                    }
                    .frame(width: 160)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("openFolderButton")
            }
            .padding(.top, 8)

            Text("Or drag files here")
                .font(.system(size: 12))
                .foregroundColor(Theme.tertiaryTextColor)
                .padding(.top, 4)
                .accessibilityIdentifier("dropHint")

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
}

#Preview {
    ContentView()
        .frame(width: 1000, height: 700)
}
