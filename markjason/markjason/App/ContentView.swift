import SwiftUI

struct ContentView: View {
    @State private var documentManager = DocumentManager.shared
    @State private var fileBrowserViewModel = FileBrowserViewModel()
    @State private var selectedFileURL: URL?
    @State private var columnVisibility: NavigationSplitViewVisibility = .detailOnly
    @State private var showMarkdownGuide = false
    @State private var showKeyboardShortcutsGuide = false

    var body: some View {
        @Bindable var bindableManager = documentManager

        ZStack {
            // Main content
            VStack(spacing: 0) {
                // Tab bar - always visible
                DocumentTabBar(documentManager: documentManager)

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
                    // Cache all open document views - just toggle visibility for instant switching
                    ZStack {
                        // Keep ALL document views alive in the stack
                        ForEach(documentManager.openDocuments) { document in
                            DocumentEditorView(document: document, isSelected: document.id == documentManager.selectedDocumentId)
                                .equatable()
                                .opacity(document.id == documentManager.selectedDocumentId ? 1 : 0)
                                .zIndex(document.id == documentManager.selectedDocumentId ? 1 : 0)
                                .allowsHitTesting(document.id == documentManager.selectedDocumentId)
                        }
                        
                        // Welcome view when no documents
                        if documentManager.openDocuments.isEmpty {
                            WelcomeView(onOpenFolder: {
                                fileBrowserViewModel.openFolderPicker()
                            }, onNewDocument: {
                                documentManager.newDocument()
                            })
                        }
                    }
                }
            }

            // File naming dialog overlay
            if documentManager.fileNamingState.isPresented {
                Color.black.opacity(0.4)
                    .ignoresSafeArea()
                    .onTapGesture {
                        documentManager.cancelFileNaming()
                    }

                ArrowCursorWrapper {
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
                }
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
        .onChange(of: documentManager.selectedDocumentId) { _, newId in
            // CRITICAL: Transfer focus to the newly selected tab's editor
            // This prevents keyboard shortcuts from going to the wrong document
            if let newId = newId {
                DispatchQueue.main.async {
                    NotificationCenter.default.post(name: .focusEditor, object: newId)
                }
            }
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
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        for provider in providers {
            provider.loadItem(forTypeIdentifier: "public.file-url", options: nil) { item, error in
                guard let data = item as? Data,
                      let url = URL(dataRepresentation: data, relativeTo: nil) else {
                    return
                }

                let ext = url.pathExtension.lowercased()
                let filename = url.lastPathComponent.lowercased()
                if ext == "md" || ext == "markdown" || ext == "json" || ext == "env" || filename.hasPrefix(".env") {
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

struct DocumentEditorView: View, Equatable {
    @ObservedObject var document: OpenDocument
    let isSelected: Bool
    @State private var autoSaveService = AutoSaveService()
    @State private var jsonValidationViewModel = JSONValidationViewModel()
    @State private var isJSONReadMode = false
    @State private var isEnvReadMode = false
    @State private var isToolbarHovered = false
    @State private var isFilenameHovered = false

    static func == (lhs: DocumentEditorView, rhs: DocumentEditorView) -> Bool {
        lhs.isSelected == rhs.isSelected &&
        lhs.document.id == rhs.document.id &&
        lhs.document.text == rhs.document.text &&
        lhs.document.isRenderMode == rhs.document.isRenderMode &&
        lhs.document.url == rhs.document.url &&
        lhs.document.hasUnsavedChanges == rhs.document.hasUnsavedChanges &&
        lhs.document.suggestEnvExtension == rhs.document.suggestEnvExtension &&
        lhs.document.needsRenamePrompt == rhs.document.needsRenamePrompt
    }

    private var canRename: Bool {
        document.url != nil
    }

    private func triggerRename() {
        guard canRename else { return }
        DocumentManager.shared.startRename(document: document)
    }

    var body: some View {
        @Bindable var bindableAutoSave = autoSaveService

        ZStack {
            // Editor content - full bleed
            editorContent

            // Always-visible top bar with mode toggle and status
            VStack {
                ArrowCursorWrapper {
                    HStack(spacing: Theme.mediumPadding) {
                        // Document name - clickable to rename
                        if let url = document.url {
                            HStack(spacing: 6) {
                                Text(url.lastPathComponent)
                                    .font(Theme.uiFont)
                                    .foregroundColor(isFilenameHovered ? Theme.secondaryTextColor : Theme.tertiaryTextColor)
                                
                                // "Rename me" badge for scratchpad files - prominent in editor header
                                if document.needsRenamePrompt {
                                    HStack(spacing: 3) {
                                        Image(systemName: "pencil")
                                            .font(.system(size: 9, weight: .semibold))
                                        Text("Rename & Move")
                                            .font(.system(size: 10, weight: .semibold))
                                    }
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(
                                        RoundedRectangle(cornerRadius: 4)
                                            .fill(Theme.accentColor)
                                    )
                                }
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(
                                RoundedRectangle(cornerRadius: Theme.smallRadius)
                                    .fill(isFilenameHovered ? Theme.tertiaryBackgroundColor : Color.clear)
                            )
                            .contentShape(Rectangle())
                            .onTapGesture {
                                triggerRename()
                            }
                            .onHover { hovering in
                                isFilenameHovered = hovering
                            }
                            .help(canRename ? "Click to rename or move file" : "")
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

                        // JSON mode toggle and validity badge
                        if document.documentType == .json {
                            // Only show toggle if JSON is valid (can't render invalid JSON)
                            if jsonValidationViewModel.isValid {
                                JSONModeToggle(isReadMode: $isJSONReadMode)
                            }
                            JSONValidityBadge(result: jsonValidationViewModel.validationResult)
                        }
                        
                        // Env mode toggle
                        if document.documentType == .env {
                            EnvModeToggle(isReadMode: $isEnvReadMode)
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
                }
                
                Spacer()
                
                // ENV suggestion banner at bottom - prominent notification
                if document.suggestEnvExtension {
                    ArrowCursorWrapper {
                        EnvSuggestionBanner(
                            onAccept: {
                                acceptEnvSuggestion()
                            },
                            onDismiss: {
                                withAnimation(Theme.quickAnimation) {
                                    document.suggestEnvExtension = false
                                }
                            }
                        )
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
        .animation(Theme.quickAnimation, value: document.suggestEnvExtension)
        .background(Theme.editorBackgroundColor)
        .onChange(of: document.text) { _, newValue in
            handleTextChange(newValue)
        }
        .onAppear {
            if document.documentType == .json {
                jsonValidationViewModel.validateImmediately(document.text)
                // Restore last used mode for JSON
                isJSONReadMode = AppSettings.shared.jsonReadMode
            }
            if document.documentType == .env {
                // Restore last used mode for Env
                isEnvReadMode = AppSettings.shared.envReadMode
            }
        }
        .onChange(of: jsonValidationViewModel.isValid) { _, isValid in
            // Switch back to raw mode if JSON becomes invalid
            if !isValid && isJSONReadMode {
                isJSONReadMode = false
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .jumpToJSONError)) { notification in
            guard let docId = notification.object as? UUID,
                  docId == document.id,
                  document.documentType == .json,
                  let error = jsonValidationViewModel.validationResult.error,
                  let line = error.line else { return }

            NotificationCenter.default.post(
                name: .focusEditor,
                object: document.id,
                userInfo: [
                    "sourceLine": line,
                    "placeCursorAtVisibleStart": true
                ]
            )
        }
        .onReceive(NotificationCenter.default.publisher(for: .toggleJSONReadMode)) { notification in
            guard let docId = notification.object as? UUID,
                  docId == document.id,
                  document.documentType == .json,
                  jsonValidationViewModel.isValid else { return }

            withAnimation(Theme.quickAnimation) {
                isJSONReadMode.toggle()
                AppSettings.shared.jsonReadMode = isJSONReadMode
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .toggleEnvReadMode)) { notification in
            guard let docId = notification.object as? UUID,
                  docId == document.id,
                  document.documentType == .env else { return }

            withAnimation(Theme.quickAnimation) {
                isEnvReadMode.toggle()
                AppSettings.shared.envReadMode = isEnvReadMode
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
                    initialSourceLine: document.scrollSourceLine,
                    isSelected: isSelected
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
                .equatable()
            } else {
                // ⚠️ IMPORTANT: Keyboard shortcuts (Cmd+B/I/K) are handled in SyntaxTextView's
                // performKeyEquivalent method. Do NOT remove this or replace with a different editor.
                syntaxEditor(language: "markdown")
                    .id("markdown-editor") // View identity to prevent SwiftUI view reuse issues
            }
        case .json:
            if isJSONReadMode && jsonValidationViewModel.isValid {
                JSONReadView(text: document.text, documentId: document.id)
            } else {
                JSONEditorView(
                    text: Binding(
                        get: { document.text },
                        set: { document.updateText($0) }
                    ),
                    validationResult: jsonValidationViewModel.validationResult,
                    documentId: document.id
                )
            }
        case .env:
            if isEnvReadMode {
                EnvReadView(text: document.text, documentId: document.id)
            } else {
                syntaxEditor(language: "bash")
                    .id("env-editor") // View identity to prevent SwiftUI view reuse issues
            }
        }
    }
    
    // ⚠️ IMPORTANT: This function creates the syntax-highlighted editor for markdown and env files.
    // The 'language' parameter is passed to SyntaxTextView, which uses it to:
    // 1. Apply appropriate syntax highlighting
    // 2. Enable keyboard shortcuts (Cmd+B/I/K) for markdown files only
    // Do NOT "simplify" this by removing the language parameter or the .id() modifiers above.
    private func syntaxEditor(language: String) -> some View {
        EditorFindOverlay(
            text: Binding(
                get: { document.text },
                set: { document.updateText($0) }
            ),
            documentId: document.id
        ) { topInset in
            SyntaxTextView(
                text: Binding(
                    get: { document.text },
                    set: { document.updateText($0) }
                ),
                language: language,
                documentId: document.id,
                additionalTopInset: topInset
            )
            .background(Theme.editorBackgroundColor)
        }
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

    /// Accept the .env suggestion: rename file and update document type
    private func acceptEnvSuggestion() {
        guard let oldURL = document.url else {
            // No file yet - just change the type
            document.documentType = .env
            document.suggestEnvExtension = false
            return
        }

        // Build new URL with .env extension
        let folder = oldURL.deletingLastPathComponent()
        let nameWithoutExt = oldURL.deletingPathExtension().lastPathComponent
        let newURL = folder.appendingPathComponent("\(nameWithoutExt).env")

        // Check if file already exists
        if FileManager.default.fileExists(atPath: newURL.path) && oldURL != newURL {
            // Can't rename - file exists. Just clear the suggestion.
            document.suggestEnvExtension = false
            return
        }

        // Rename the file
        do {
            try FileManager.default.moveItem(at: oldURL, to: newURL)
            document.url = newURL
            document.documentType = .env
            document.suggestEnvExtension = false

            // Notify file browser to refresh
            NotificationCenter.default.post(name: .fileBrowserShouldRefresh, object: nil)
        } catch {
            // Failed to rename - just clear the suggestion
            print("Failed to rename file to .env: \(error)")
            document.suggestEnvExtension = false
        }
    }
}

struct WelcomeView: View {
    let onOpenFolder: () -> Void
    let onNewDocument: () -> Void

    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            // App logo
            LogoGlyph(size: 80)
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
    static let jumpToJSONError = Notification.Name("jumpToJSONError")
    static let toggleJSONReadMode = Notification.Name("toggleJSONReadMode")
    static let toggleEnvReadMode = Notification.Name("toggleEnvReadMode")
    static let showFind = Notification.Name("showFind")
    static let selectFindMatch = Notification.Name("selectFindMatch")
    static let updateFindHighlights = Notification.Name("updateFindHighlights")
}

#Preview {
    ContentView()
        .frame(width: 1000, height: 700)
}
