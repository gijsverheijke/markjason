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

            // Find overlay
            if showFind, let document = documentManager.selectedDocument {
                VStack {
                    FindOverlayView(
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
                    .padding(.top, 60)
                    
                    Spacer()
                }
                .transition(.move(edge: .top).combined(with: .opacity))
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

// MARK: - Find Result

struct FindResult: Identifiable, Equatable {
    let id = UUID()
    let displayText: String
    let matchRange: Range<String.Index>?
    let line: Int?
    let keyPath: String?
    
    static func == (lhs: FindResult, rhs: FindResult) -> Bool {
        lhs.id == rhs.id
    }
}

// MARK: - Find Overlay View

struct FindOverlayView: View {
    let documentType: DocumentType
    let text: String
    let onJumpToLine: (Int) -> Void
    let onDismiss: () -> Void
    
    @State private var searchQuery = ""
    @State private var results: [FindResult] = []
    @State private var selectedIndex = 0
    @FocusState private var isSearchFieldFocused: Bool
    
    var body: some View {
        VStack(spacing: 0) {
            // Search field
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(Theme.secondaryTextColor)
                    .font(.system(size: 14))
                
                TextField(placeholder, text: $searchQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .focused($isSearchFieldFocused)
                    .onSubmit {
                        jumpToSelected()
                    }
                
                if !searchQuery.isEmpty {
                    Text(matchCountText)
                        .font(.system(size: 12))
                        .foregroundColor(Theme.tertiaryTextColor)
                    
                    Button {
                        searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(Theme.tertiaryTextColor)
                            .font(.system(size: 14))
                    }
                    .buttonStyle(.plain)
                }
                
                if results.count > 1 {
                    HStack(spacing: 4) {
                        Button { navigatePrevious() } label: {
                            Image(systemName: "chevron.up")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(Theme.secondaryTextColor)
                                .frame(width: 24, height: 24)
                        }
                        .buttonStyle(.plain)
                        
                        Button { navigateNext() } label: {
                            Image(systemName: "chevron.down")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(Theme.secondaryTextColor)
                                .frame(width: 24, height: 24)
                        }
                        .buttonStyle(.plain)
                    }
                }
                
                Button { onDismiss() } label: {
                    Text("Done")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(Theme.secondaryTextColor)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Theme.secondaryBackgroundColor)
            
            if !searchQuery.isEmpty && !results.isEmpty {
                Divider().background(Theme.dividerColor)
                
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(results.enumerated()), id: \.element.id) { index, result in
                                FindResultRow(result: result, isSelected: index == selectedIndex, documentType: documentType)
                                    .id(index)
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        selectedIndex = index
                                        jumpToSelected()
                                    }
                            }
                        }
                    }
                    .frame(maxHeight: 200)
                    .background(Theme.secondaryBackgroundColor)
                    .onChange(of: selectedIndex) { _, newIndex in
                        withAnimation(.easeOut(duration: 0.15)) {
                            proxy.scrollTo(newIndex, anchor: .center)
                        }
                    }
                }
            }
        }
        .background(Theme.secondaryBackgroundColor)
        .clipShape(RoundedRectangle(cornerRadius: Theme.mediumRadius))
        .shadow(color: .black.opacity(0.3), radius: 20, y: 10)
        .frame(width: 500)
        .onAppear { isSearchFieldFocused = true }
        .onChange(of: searchQuery) { _, newQuery in performSearch(query: newQuery) }
    }
    
    private var placeholder: String {
        documentType == .json ? "Search keys..." : "Search text..."
    }
    
    private var matchCountText: String {
        if results.isEmpty { return "No matches" }
        else if results.count == 1 { return "1 match" }
        else { return "\(selectedIndex + 1) of \(results.count)" }
    }
    
    private func performSearch(query: String) {
        guard !query.isEmpty else { results = []; selectedIndex = 0; return }
        results = documentType == .json ? searchJSONKeys(query: query) : searchText(query: query)
        selectedIndex = 0
        if !results.isEmpty { jumpToSelected() }
    }
    
    private func searchJSONKeys(query: String) -> [FindResult] {
        var foundResults: [FindResult] = []
        let lowercaseQuery = query.lowercased()
        guard let data = text.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) else { return [] }
        let lines = text.components(separatedBy: .newlines)
        
        func searchObject(_ obj: Any, path: String, depth: Int) {
            guard depth < 50 else { return }
            if let dict = obj as? [String: Any] {
                for (key, value) in dict {
                    let newPath = path.isEmpty ? key : "\(path).\(key)"
                    if key.lowercased().contains(lowercaseQuery) || newPath.lowercased().contains(lowercaseQuery) {
                        let lineNum = findLineForKey(key: key, inLines: lines, afterLine: foundResults.last?.line ?? 0)
                        foundResults.append(FindResult(displayText: newPath, matchRange: nil, line: lineNum, keyPath: newPath))
                    }
                    searchObject(value, path: newPath, depth: depth + 1)
                }
            } else if let array = obj as? [Any] {
                for (index, value) in array.enumerated() {
                    searchObject(value, path: "\(path)[\(index)]", depth: depth + 1)
                }
            }
        }
        searchObject(json, path: "", depth: 0)
        return foundResults
    }
    
    private func findLineForKey(key: String, inLines lines: [String], afterLine: Int) -> Int {
        let pattern = "\"\(key)\""
        for (index, line) in lines.enumerated() where index >= afterLine {
            if line.contains(pattern) && line.contains(":") { return index + 1 }
        }
        for (index, line) in lines.enumerated() {
            if line.contains(pattern) && line.contains(":") { return index + 1 }
        }
        return 1
    }
    
    private func searchText(query: String) -> [FindResult] {
        var foundResults: [FindResult] = []
        let lowercaseText = text.lowercased()
        let lowercaseQuery = query.lowercased()
        let lines = text.components(separatedBy: .newlines)
        var searchStart = lowercaseText.startIndex
        
        while let range = lowercaseText.range(of: lowercaseQuery, range: searchStart..<lowercaseText.endIndex) {
            let prefixToMatch = String(text[text.startIndex..<range.lowerBound])
            let lineNumber = prefixToMatch.components(separatedBy: .newlines).count
            let contextLine = lineNumber <= lines.count ? lines[lineNumber - 1] : ""
            let trimmedContext = contextLine.trimmingCharacters(in: .whitespaces)
            let displayContext = trimmedContext.count > 60 ? String(trimmedContext.prefix(60)) + "..." : trimmedContext
            foundResults.append(FindResult(displayText: displayContext, matchRange: range, line: lineNumber, keyPath: nil))
            searchStart = range.upperBound
        }
        return foundResults
    }
    
    private func navigateNext() {
        guard !results.isEmpty else { return }
        selectedIndex = (selectedIndex + 1) % results.count
        jumpToSelected()
    }
    
    private func navigatePrevious() {
        guard !results.isEmpty else { return }
        selectedIndex = selectedIndex == 0 ? results.count - 1 : selectedIndex - 1
        jumpToSelected()
    }
    
    private func jumpToSelected() {
        guard selectedIndex < results.count, let line = results[selectedIndex].line else { return }
        onJumpToLine(line)
    }
}

struct FindResultRow: View {
    let result: FindResult
    let isSelected: Bool
    let documentType: DocumentType
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: documentType == .json ? "key" : "text.alignleft")
                .font(.system(size: 11))
                .foregroundColor(Theme.tertiaryTextColor)
                .frame(width: 16)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(result.displayText)
                    .font(.system(size: 13, design: documentType == .json ? .monospaced : .default))
                    .foregroundColor(isSelected ? Theme.primaryTextColor : Theme.secondaryTextColor)
                    .lineLimit(1)
                
                if let line = result.line {
                    Text("Line \(line)")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.tertiaryTextColor)
                }
            }
            
            Spacer()
            
            if isSelected {
                Image(systemName: "return")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.tertiaryTextColor)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(isSelected ? Theme.accentColor.opacity(0.15) : Color.clear)
    }
}

#Preview {
    ContentView()
        .frame(width: 1000, height: 700)
}
