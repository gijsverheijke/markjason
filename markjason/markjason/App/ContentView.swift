import SwiftUI

struct ContentView: View {
    @State private var documentManager = DocumentManager.shared
    @State private var fileBrowserViewModel = FileBrowserViewModel()
    @State private var selectedFileURL: URL?
    @State private var columnVisibility: NavigationSplitViewVisibility = .detailOnly
    @State private var showMarkdownGuide = false
    @State private var showKeyboardShortcutsGuide = false
    @State private var showFind = false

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

            // Find overlay - compact bar at top right
            if showFind, let document = documentManager.selectedDocument {
                VStack {
                    HStack {
                        Spacer()
                        FindBarView(
                            documentType: document.documentType,
                            text: document.text,
                            onJumpToLine: { line in
                                NotificationCenter.default.post(
                                    name: .focusEditor,
                                    object: document.id,
                                    userInfo: ["sourceLine": line, "placeCursorAtVisibleStart": true]
                                )
                            },
                            onDismiss: {
                                showFind = false
                            }
                        )
                        .padding(.top, 50)
                        .padding(.trailing, 20)
                    }
                    Spacer()
                }
                .transition(.opacity)
            }
        }
        .animation(Theme.quickAnimation, value: documentManager.fileNamingState.isPresented)
        .animation(Theme.quickAnimation, value: showMarkdownGuide)
        .animation(Theme.quickAnimation, value: showKeyboardShortcutsGuide)
        .animation(Theme.quickAnimation, value: showFind)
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
        .onReceive(NotificationCenter.default.publisher(for: .showFind)) { _ in
            showFind = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .hideFind)) { _ in
            showFind = false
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

struct DocumentEditorView: View, Equatable {
    @ObservedObject var document: OpenDocument
    let isSelected: Bool
    @State private var autoSaveService = AutoSaveService()
    @State private var jsonValidationViewModel = JSONValidationViewModel()
    @State private var isJSONReadMode = false
    @State private var isToolbarHovered = false

    static func == (lhs: DocumentEditorView, rhs: DocumentEditorView) -> Bool {
        lhs.isSelected == rhs.isSelected &&
        lhs.document.id == rhs.document.id &&
        lhs.document.text == rhs.document.text &&
        lhs.document.isRenderMode == rhs.document.isRenderMode &&
        lhs.document.url == rhs.document.url &&
        lhs.document.hasUnsavedChanges == rhs.document.hasUnsavedChanges
    }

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

                    // JSON mode toggle and validity badge
                    if document.documentType == .json {
                        // Only show toggle if JSON is valid (can't render invalid JSON)
                        if jsonValidationViewModel.isValid {
                            JSONModeToggle(isReadMode: $isJSONReadMode)
                        }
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
                // Restore last used mode for JSON
                isJSONReadMode = AppSettings.shared.jsonReadMode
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
                markdownEditor
            }
        case .json:
            if isJSONReadMode && jsonValidationViewModel.isValid {
                JSONReadView(text: document.text)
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
    static let jumpToJSONError = Notification.Name("jumpToJSONError")
    static let toggleJSONReadMode = Notification.Name("toggleJSONReadMode")
    static let showFind = Notification.Name("showFind")
    static let hideFind = Notification.Name("hideFind")
}

// MARK: - Find Bar View (Compact, VS Code style)

struct FindBarView: View {
    let documentType: DocumentType
    let text: String
    let onJumpToLine: (Int) -> Void
    let onDismiss: () -> Void
    
    @State private var searchQuery = ""
    @State private var matchLines: [Int] = []  // Just line numbers
    @State private var currentIndex = 0
    @FocusState private var isSearchFieldFocused: Bool
    
    var body: some View {
        HStack(spacing: 8) {
            // Search field
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(Theme.tertiaryTextColor)
                    .font(.system(size: 12))
                
                TextField(documentType == .json ? "Search keys..." : "Search...", text: $searchQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .frame(width: 150)
                    .focused($isSearchFieldFocused)
                    .onSubmit { navigateNext() }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Theme.backgroundColor.opacity(0.8))
            .clipShape(RoundedRectangle(cornerRadius: 6))
            
            // Match count
            if !searchQuery.isEmpty {
                Text(matchCountText)
                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                    .foregroundColor(matchLines.isEmpty ? Theme.errorColor : Theme.secondaryTextColor)
                    .frame(minWidth: 60)
            }
            
            // Navigation buttons
            HStack(spacing: 2) {
                Button { navigatePrevious() } label: {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 26, height: 26)
                        .foregroundColor(Theme.secondaryTextColor)
                }
                .buttonStyle(.plain)
                .disabled(matchLines.isEmpty)
                
                Button { navigateNext() } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 26, height: 26)
                        .foregroundColor(Theme.secondaryTextColor)
                }
                .buttonStyle(.plain)
                .disabled(matchLines.isEmpty)
            }
            
            // Close button
            Button { onDismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: 26, height: 26)
                    .foregroundColor(Theme.secondaryTextColor)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Theme.secondaryBackgroundColor)
        .clipShape(RoundedRectangle(cornerRadius: Theme.mediumRadius))
        .shadow(color: .black.opacity(0.4), radius: 12, y: 4)
        .onAppear { isSearchFieldFocused = true }
        .onChange(of: searchQuery) { _, newQuery in performSearch(query: newQuery) }
    }
    
    private var matchCountText: String {
        if matchLines.isEmpty { return "No results" }
        return "\(currentIndex + 1) of \(matchLines.count)"
    }
    
    private func performSearch(query: String) {
        guard !query.isEmpty else { matchLines = []; currentIndex = 0; return }
        matchLines = documentType == .json ? searchJSONKeys(query: query) : searchText(query: query)
        currentIndex = 0
        if !matchLines.isEmpty { jumpToCurrent() }
    }
    
    private func searchJSONKeys(query: String) -> [Int] {
        var lines: [Int] = []
        let lowercaseQuery = query.lowercased()
        let textLines = text.components(separatedBy: .newlines)
        
        // Search for keys containing the query
        for (index, line) in textLines.enumerated() {
            // Look for "key": pattern
            if let colonRange = line.range(of: ":") {
                let keyPart = String(line[..<colonRange.lowerBound])
                if keyPart.lowercased().contains(lowercaseQuery) {
                    lines.append(index + 1)
                }
            }
        }
        return lines
    }
    
    private func searchText(query: String) -> [Int] {
        var lines: [Int] = []
        let lowercaseQuery = query.lowercased()
        let textLines = text.components(separatedBy: .newlines)
        
        for (index, line) in textLines.enumerated() {
            if line.lowercased().contains(lowercaseQuery) {
                lines.append(index + 1)
            }
        }
        return lines
    }
    
    private func navigateNext() {
        guard !matchLines.isEmpty else { return }
        currentIndex = (currentIndex + 1) % matchLines.count
        jumpToCurrent()
    }
    
    private func navigatePrevious() {
        guard !matchLines.isEmpty else { return }
        currentIndex = currentIndex == 0 ? matchLines.count - 1 : currentIndex - 1
        jumpToCurrent()
    }
    
    private func jumpToCurrent() {
        guard currentIndex < matchLines.count else { return }
        onJumpToLine(matchLines[currentIndex])
    }
}

#Preview {
    ContentView()
        .frame(width: 1000, height: 700)
}
