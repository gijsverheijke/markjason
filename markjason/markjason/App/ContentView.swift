import SwiftUI

struct ContentView: View {
    @Environment(DocumentManager.self) private var documentManager
    private var fileTreeController = FileTreeController.shared
    @State private var columnVisibility: NavigationSplitViewVisibility = .detailOnly
    @State private var activeHelpPanel: HelpPanelContent? = nil
    @State private var searchOverlayViewModel = SearchOverlayViewModel()
    @State private var showFirstRunOnboarding = !AppSettings.shared.hasSeenOnboarding
    @State private var externalChangeService = ExternalChangeReviewService.shared

    // External file change detection state
    @State private var showExternalChangeBanner = false
    @State private var conflictDocumentId: UUID?
    @State private var pendingReloadWorkItem: DispatchWorkItem?

    var body: some View {
        @Bindable var bindableManager = documentManager

        ZStack {
            // Main content wrapped in HStack for sidepanel layout
            HStack(spacing: 0) {
                // Left: Main content (sidebar + editor)
                VStack(spacing: 0) {
                    // Tab bar - always visible at top
                    DocumentTabBar(documentManager: documentManager)

                    // Main content with sidebar
                    NavigationSplitView(columnVisibility: $columnVisibility) {
                        FileBrowserView(
                            controller: fileTreeController
                        )
                        .navigationSplitViewColumnWidth(min: 200, ideal: 250, max: 400)
                    } detail: {
                        // Cache all open document views - just toggle visibility for instant switching
                        GeometryReader { detailGeometry in
                            let horizontalMargin = max(60, (detailGeometry.size.width - Theme.maxContentWidth) / 2)

                            VStack(spacing: 0) {
                                // External change banner - shown when auto-save OFF + unsaved local edits + external change
                                if showExternalChangeBanner, let conflictId = conflictDocumentId {
                                    ExternalChangeBanner(
                                        onReload: {
                                            pendingReloadWorkItem?.cancel()
                                            pendingReloadWorkItem = nil
                                            documentManager.reloadDocumentFromDisk(id: conflictId)
                                            if let doc = documentManager.openDocuments.first(where: { $0.id == conflictId }) {
                                                externalChangeService.acceptChange(for: doc)
                                            }
                                            showExternalChangeBanner = false
                                            conflictDocumentId = nil
                                        },
                                        onKeepLocal: {
                                            // Keep local changes, update file tracking to avoid re-prompting
                                            if let doc = documentManager.openDocuments.first(where: { $0.id == conflictId }) {
                                                documentManager.updateFileTracking(for: doc)
                                                externalChangeService.keepLocalChange(for: doc)
                                            }
                                            pendingReloadWorkItem?.cancel()
                                            pendingReloadWorkItem = nil
                                            showExternalChangeBanner = false
                                            conflictDocumentId = nil
                                        }
                                    )
                                    .padding(.top, Theme.mediumPadding)
                                    .padding(.horizontal, horizontalMargin)
                                    .transition(.move(edge: .top).combined(with: .opacity))
                                }

                                ZStack {
                                    // Keep ALL document views alive in the stack
                                    ForEach(documentManager.openDocuments) { document in
                                        DocumentEditorView(document: document, isSelected: document.id == documentManager.selectedDocumentId)
                                            // NOTE: .equatable() removed - it breaks onChange(of: document.text)
                                            // because Equatable compares reference type properties that are always equal
                                            .opacity(document.id == documentManager.selectedDocumentId ? 1 : 0)
                                            .zIndex(document.id == documentManager.selectedDocumentId ? 1 : 0)
                                            .allowsHitTesting(document.id == documentManager.selectedDocumentId)
                                    }

                                    // Welcome view when no documents
                                    if documentManager.openDocuments.isEmpty {
                                        WelcomeView(onOpenFolder: {
                                            fileTreeController.openFolderPicker()
                                        }, onNewDocument: {
                                            documentManager.newDocument()
                                        })
                                    }
                                }
                            }
                            .animation(Theme.quickAnimation, value: showExternalChangeBanner)
                        } // GeometryReader
                    }
                }

                // Right: Help sidepanel (pushes content)
                if activeHelpPanel != nil {
                    HelpSidepanelView(activePanel: $activeHelpPanel)
                        .transition(.move(edge: .trailing))
                }
            }

            // CMD+K Search overlay
            if searchOverlayViewModel.isVisible {
                SearchOverlayView(viewModel: searchOverlayViewModel)
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
            }

            // Help anchor (⌘/ and ⇧⌘M hints) in bottom-right - hidden when panel is open
            if activeHelpPanel == nil && !searchOverlayViewModel.isVisible {
                HelpAnchor(
                    onKeyboardShortcuts: {
                        withAnimation(Theme.quickAnimation) {
                            activeHelpPanel = .keyboardShortcuts
                        }
                    },
                    onMarkdownHelp: {
                        withAnimation(Theme.quickAnimation) {
                            activeHelpPanel = .markdownSyntax
                        }
                    }
                )
            }

            // First-run onboarding overlay
            if showFirstRunOnboarding {
                Color.black.opacity(0.4)
                    .ignoresSafeArea()
                    .onTapGesture {
                        AppSettings.shared.hasSeenOnboarding = true
                        showFirstRunOnboarding = false
                    }

                FirstRunOnboarding(isPresented: $showFirstRunOnboarding)
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
            }

            // Unsaved changes dialog overlay
            if documentManager.unsavedChangesState.isPresented {
                Color.black.opacity(0.4)
                    .ignoresSafeArea()

                UnsavedChangesDialog(
                    state: Binding(
                        get: { documentManager.unsavedChangesState },
                        set: { documentManager.unsavedChangesState = $0 }
                    ),
                    onSave: {
                        documentManager.handleUnsavedChangesSave()
                    },
                    onDontSave: {
                        documentManager.handleUnsavedChangesDontSave()
                    },
                    onCancel: {
                        documentManager.handleUnsavedChangesCancel()
                    }
                )
                .clipShape(RoundedRectangle(cornerRadius: Theme.mediumRadius))
                .shadow(color: .black.opacity(0.3), radius: 20, x: 0, y: 10)
                .transition(.opacity.combined(with: .scale(scale: 0.98)))
            }

        }
        .animation(Theme.quickAnimation, value: showFirstRunOnboarding)
        .animation(Theme.quickAnimation, value: activeHelpPanel)
        .animation(Theme.quickAnimation, value: searchOverlayViewModel.isVisible)
        .animation(Theme.quickAnimation, value: documentManager.unsavedChangesState.isPresented)
        .background(Theme.backgroundColor)
        .sheet(isPresented: $bindableManager.fileNamingState.isPresented) {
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
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            handleDrop(providers: providers)
        }
        .onChange(of: documentManager.selectedDocumentId) { oldId, newId in
            pendingReloadWorkItem?.cancel()
            pendingReloadWorkItem = nil
            showExternalChangeBanner = false
            conflictDocumentId = nil

            // Stop watching old document
            FileWatcherService.shared.stopWatching()

            if newId != nil,
               let document = documentManager.selectedDocument {
                // Check if file changed while inactive (when switching tabs)
                if documentManager.checkFileChanged(document: document) {
                    handleExternalChange(document: document)
                }

                // Start watching new document
                FileWatcherService.shared.startWatching(document: document)
                externalChangeService.syncOpenDocuments(documentManager.openDocuments)
                externalChangeService.markSeen(for: document)
            }

            // CRITICAL: Transfer focus to the newly selected tab's editor
            // This prevents keyboard shortcuts from going to the wrong document
            if let newId = newId {
                DispatchQueue.main.async {
                    NotificationCenter.default.post(name: .focusEditor, object: newId)
                }
            }
        }
        .onChange(of: documentManager.openDocuments.compactMap { $0.url?.standardizedFileURL.path }) { _, _ in
            externalChangeService.syncOpenDocuments(documentManager.openDocuments)
        }
        .onReceive(NotificationCenter.default.publisher(for: .openDocument)) { notification in
            if let url = notification.object as? URL {
                documentManager.openDocument(at: url)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .toggleMarkdownGuide)) { _ in
            withAnimation(Theme.quickAnimation) {
                if activeHelpPanel == .markdownSyntax {
                    activeHelpPanel = nil
                } else {
                    activeHelpPanel = .markdownSyntax
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .toggleKeyboardShortcutsGuide)) { _ in
            withAnimation(Theme.quickAnimation) {
                if activeHelpPanel == .keyboardShortcuts {
                    activeHelpPanel = nil
                } else {
                    activeHelpPanel = .keyboardShortcuts
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .toggleSearchOverlay)) { _ in
            if searchOverlayViewModel.isVisible {
                searchOverlayViewModel.hide()
            } else {
                searchOverlayViewModel.show()
            }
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
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            externalChangeService.startIfNeeded()
            externalChangeService.syncOpenDocuments(documentManager.openDocuments)
            // Check for file changes when app becomes active (user switched back from another app)
            if let document = documentManager.selectedDocument {
                if documentManager.checkFileChanged(document: document) {
                    handleExternalChange(document: document)
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            // Extra safety: check for changes when the window becomes key
            if let document = documentManager.selectedDocument {
                if documentManager.checkFileChanged(document: document) {
                    handleExternalChange(document: document)
                }
            }
        }
        .onAppear {
            externalChangeService.startIfNeeded()
            externalChangeService.syncOpenDocuments(documentManager.openDocuments)
            configureExternalChangeCallbacks()

            // Start watching the initially selected document if any
            if let document = documentManager.selectedDocument {
                FileWatcherService.shared.startWatching(document: document)
                externalChangeService.markSeen(for: document)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .acceptExternalChange)) { notification in
            guard let document = documentForExternalChangeCommand(notification) else { return }
            acceptExternalChange(for: document)
        }
        .onReceive(NotificationCenter.default.publisher(for: .keepLocalExternalChange)) { notification in
            guard let document = documentForExternalChangeCommand(notification) else { return }
            keepLocalExternalChange(for: document)
        }
        .onReceive(NotificationCenter.default.publisher(for: .undoExternalChangeResolution)) { notification in
            guard let document = documentForExternalChangeCommand(notification) else { return }
            undoExternalChangeResolution(for: document)
        }
        .onReceive(NotificationCenter.default.publisher(for: .hideExternalChangeReview)) { notification in
            guard let document = documentForExternalChangeCommand(notification) else { return }
            externalChangeService.hideReview(for: document)
        }
    }

    private func configureExternalChangeCallbacks() {
        FileWatcherService.shared.onFileChanged = { documentId in
            guard let document = openDocument(id: documentId) else { return }
            handleExternalChange(document: document)
        }
    }

    private func openDocument(for url: URL) -> OpenDocument? {
        let changedPath = url.standardizedFileURL.path
        for document in documentManager.openDocuments {
            if document.url?.standardizedFileURL.path == changedPath {
                return document
            }
        }
        return nil
    }

    private func openDocument(id: UUID) -> OpenDocument? {
        for document in documentManager.openDocuments {
            if document.id == id {
                return document
            }
        }
        return nil
    }

    private func documentForExternalChangeCommand(_ notification: Notification) -> OpenDocument? {
        if let documentId = notification.object as? UUID {
            return openDocument(id: documentId)
        }
        return documentManager.selectedDocument
    }

    /// Handle external file changes based on auto-save state and local edits
    private func handleExternalChange(document: OpenDocument) {
        // Avoid stacking prompts while a conflict banner is already visible
        if showExternalChangeBanner {
            return
        }

        if externalChangeService.isTracked(url: document.url) {
            externalChangeService.recordExternalChange(for: document) { pendingChange in
                if let pendingChange {
                    applyExternalChange(pendingChange, to: document)
                }
                handleReviewAwareExternalChange(document: document)
            }
            return
        }

        // SEAMLESS RELOAD: No local edits
        if !document.hasUnsavedChanges {
            documentManager.reloadDocumentFromDisk(id: document.id)
            return
        }

        // DELAYED CONFLICT: If local edits are pending, wait for auto-save debounce.
        // If the document becomes clean, reload automatically. Otherwise show banner.
        scheduleReloadCheck(for: document)
    }

    private func handleReviewAwareExternalChange(document: OpenDocument) {
        if document.id == documentManager.selectedDocumentId {
            externalChangeService.markSeen(for: document)
        }
    }

    private func applyExternalChange(_ pendingChange: ExternalChangePendingChange, to document: OpenDocument) {
        NotificationCenter.default.post(name: .documentWillReload, object: document.id)
        document.text = pendingChange.newText
        document.originalHash = pendingChange.newText.hashValue
        document.hasUnsavedChanges = false
        if let url = document.url {
            document.documentType = DocumentType.from(url: url)
        }
        document.reloadToken = UUID()
        documentManager.updateFileTracking(for: document)
        NotificationCenter.default.post(name: .documentDidReload, object: document.id)
    }

    private func acceptExternalChange(for document: OpenDocument) {
        guard let pendingChange = externalChangeService.pendingChange(for: document) else { return }
        NotificationCenter.default.post(name: .documentWillReload, object: document.id)
        document.text = pendingChange.newText
        document.originalHash = pendingChange.newText.hashValue
        document.hasUnsavedChanges = false
        document.reloadToken = UUID()
        documentManager.updateFileTracking(for: document)
        externalChangeService.acceptChange(
            for: document,
            createUndo: true,
            undoShouldWriteImmediately: AppSettings.shared.autoSaveEnabled
        )
        NotificationCenter.default.post(name: .documentDidReload, object: document.id)
    }

    private func keepLocalExternalChange(for document: OpenDocument) {
        guard let pendingChange = externalChangeService.pendingChange(for: document) else { return }
        NotificationCenter.default.post(name: .documentWillReload, object: document.id)
        document.text = pendingChange.oldText
        document.originalHash = pendingChange.newText.hashValue
        document.hasUnsavedChanges = true
        document.reloadToken = UUID()
        externalChangeService.keepLocalChange(
            for: document,
            createUndo: true,
            undoShouldWriteImmediately: AppSettings.shared.autoSaveEnabled,
            undoRestoresCurrentDiskBaseline: !AppSettings.shared.autoSaveEnabled
        )
        NotificationCenter.default.post(name: .documentDidReload, object: document.id)
        if AppSettings.shared.autoSaveEnabled {
            documentManager.writeDocument(id: document.id, allowExternalOverwrite: true)
        }
    }

    private func undoExternalChangeResolution(for document: OpenDocument) {
        guard let undo = externalChangeService.resolutionUndo(for: document) else { return }
        NotificationCenter.default.post(name: .documentWillReload, object: document.id)
        document.url = undo.restoreURL
        document.documentType = undo.restoreDocumentType
        document.text = undo.restoreText
        document.originalHash = undo.restoredTextIsCurrentDiskBaseline ? undo.restoreText.hashValue : document.originalHash
        document.hasUnsavedChanges = !undo.restoredTextIsCurrentDiskBaseline
        document.reloadToken = UUID()
        if undo.restoredTextIsCurrentDiskBaseline {
            documentManager.updateFileTracking(for: document)
        }
        externalChangeService.clearResolutionUndo(for: document)
        NotificationCenter.default.post(name: .documentDidReload, object: document.id)

        if undo.shouldWriteImmediately {
            documentManager.writeDocument(id: document.id, allowExternalOverwrite: true)
        }
    }

    private func scheduleReloadCheck(for document: OpenDocument) {
        pendingReloadWorkItem?.cancel()

        let workItem = DispatchWorkItem { [self] in
            guard let doc = documentManager.openDocuments.first(where: { $0.id == document.id }) else { return }
            if !doc.hasUnsavedChanges {
                documentManager.reloadDocumentFromDisk(id: doc.id)
            } else {
                showExternalChangeBanner = true
                conflictDocumentId = doc.id
            }
        }
        pendingReloadWorkItem = workItem
        DispatchQueue.main.asyncAfter(
            deadline: .now() + Constants.autoSaveDebounceInterval,
            execute: workItem
        )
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
                if ext == "md" || ext == "markdown" || ext == "json" || ext == "jsonc" || ext == "env" || DocumentType.isEnvFilename(filename) {
                    DispatchQueue.main.async {
                        documentManager.openDocument(at: url)
                    }
                }
            }
        }
        return true
    }
}

struct DocumentEditorView: View {
    var document: OpenDocument
    let isSelected: Bool
    @State private var autoSaveService = AutoSaveService()
    @State private var jsonValidationViewModel = JSONValidationViewModel()
    @State private var isJSONReadMode = false
    @State private var isEnvReadMode = false
    @State private var showSaveError = false
    @State private var saveErrorMessage = ""
    @State private var externalChangeService = ExternalChangeReviewService.shared
    /// Flag to suppress auto-save during external file reload
    @State private var isReloading = false
    /// Current viewport top line for outline highlighting
    @State private var currentViewportLine: Int = 1

    // NOTE: Equatable conformance removed - it was breaking auto-save
    // The previous == implementation compared document.text, but since document
    // is a reference type, both lhs and rhs point to the same object, making
    // the comparison always return true after mutations. This caused SwiftUI
    // to skip body re-evaluation, preventing onChange(of: document.text) from firing.

    var body: some View {
        mainContent()
            .onReceive(NotificationCenter.default.publisher(for: .sharePreviewAsPDF)) { notification in
                guard let docId = notification.object as? UUID,
                      docId == document.id,
                      document.documentType == .markdown else { return }
                handleExportPDF()
            }
    }

    @ViewBuilder
    private func mainContent() -> some View {
        ZStack {
            VStack(spacing: 0) {
                // Fixed toolbar at top - non-overlapping to avoid cursor conflicts
                DocumentToolbar(
                    document: document,
                    autoSaveService: autoSaveService,
                    jsonValidationResult: jsonValidationViewModel.validationResult,
                    isJSONReadMode: $isJSONReadMode,
                    isEnvReadMode: $isEnvReadMode
                )

                if externalChangeService.pendingChange(for: document) != nil {
                    if externalChangeService.visibleReview(for: document) != nil {
                        ExternalChangeReviewBar(
                            onAcceptExternal: {
                                NotificationCenter.default.post(name: .acceptExternalChange, object: document.id)
                            },
                            onKeepLocal: {
                                NotificationCenter.default.post(name: .keepLocalExternalChange, object: document.id)
                            },
                            onDismiss: {
                                NotificationCenter.default.post(name: .hideExternalChangeReview, object: document.id)
                            }
                        )
                        .transition(.move(edge: .top).combined(with: .opacity))
                    } else {
                        ShowExternalChangesBar(
                            onShow: {
                                externalChangeService.showReview(for: document)
                                forceEditModeForExternalChangeReviewIfNeeded()
                            }
                        )
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }
                } else if let undo = externalChangeService.resolutionUndo(for: document) {
                    ExternalChangeUndoBar(
                        undo: undo,
                        onUndo: {
                            NotificationCenter.default.post(name: .undoExternalChangeResolution, object: document.id)
                        },
                        onDismiss: {
                            externalChangeService.clearResolutionUndo(for: document)
                        }
                    )
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
                
                // Editor content takes remaining space
                editorWithOutline
            }

            if document.isLoading {
                loadingOverlay
            }
        }
        .animation(Theme.quickAnimation, value: document.suggestEnvExtension)
        .animation(Theme.quickAnimation, value: externalChangeService.pendingChange(for: document)?.id)
        .animation(Theme.quickAnimation, value: externalChangeService.visibleReview(for: document)?.id)
        .background(Theme.editorBackgroundColor)
        .onChange(of: document.text) { _, newValue in
            handleTextChange(newValue)
            handleHeadingsUpdate()
        }
        .onAppear {
            if document.documentType.isJSONLike {
                jsonValidationViewModel.documentType = document.documentType
                jsonValidationViewModel.validateImmediately(document.text)
                // Restore last used mode for JSON
                isJSONReadMode = AppSettings.shared.jsonReadMode
            }
            if document.documentType == .env {
                // Restore last used mode for Env
                isEnvReadMode = AppSettings.shared.envReadMode
            }
            handleHeadingsUpdate()
            externalChangeService.markSeen(for: document)
            forceEditModeForExternalChangeReviewIfNeeded()
        }
        .onChange(of: externalChangeService.visibleReview(for: document)?.id) { _, _ in
            forceEditModeForExternalChangeReviewIfNeeded()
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
                  document.documentType.isJSONLike,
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
                  document.documentType.isJSONLike,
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
        .onReceive(NotificationCenter.default.publisher(for: .sortJSONKeys)) { notification in
            guard let docId = notification.object as? UUID,
                  docId == document.id,
                  document.documentType.isJSONLike else { return }
            
            // Sort the JSON keys — try direct sort first, then attempt repair if invalid
            if let sortedJSON = JSONSortHelper.sortKeys(in: document.text) {
                document.updateText(sortedJSON)
            } else if let repaired = JSONPasteHelper.attemptRepairJSON(text: document.text),
                      let sortedJSON = JSONSortHelper.sortKeys(in: repaired.repaired) {
                document.updateText(sortedJSON)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .documentWillReload)) { notification in
            guard let docId = notification.object as? UUID, docId == document.id else { return }
            isReloading = true
            autoSaveService.cancelPendingSave(resetState: true)
        }
        .onReceive(NotificationCenter.default.publisher(for: .documentDidReload)) { notification in
            guard let docId = notification.object as? UUID, docId == document.id else { return }
            isReloading = false
            if document.documentType.isJSONLike {
                jsonValidationViewModel.documentType = document.documentType
                jsonValidationViewModel.validateImmediately(document.text)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .autoSaveEnabled)) { _ in
            // When auto-save is toggled ON, trigger immediate save if there are unsaved changes
            if document.hasUnsavedChanges, document.url != nil {
                autoSaveService.isSaving = true
                let docRef = document
                let svcRef = autoSaveService
                // Delay slightly to allow the spinner animation to render
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    DocumentManager.shared.writeDocument(id: docRef.id) { _ in
                        svcRef.savingComplete()
                    }
                }
            }
        }
        .alert("Save Failed", isPresented: $showSaveError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(saveErrorMessage)
        }
    }

    @ViewBuilder
    private var editorWithOutline: some View {
        HStack(spacing: 0) {
            // Outline panel (leading side)
            if document.outlineVisible && document.documentType == .markdown {
                OutlinePanelView(
                    headings: document.headings,
                    currentLineNumber: currentViewportLine,
                    onClose: {
                        withAnimation(Theme.quickAnimation) {
                            document.outlineVisible = false
                            document.outlineManuallyDismissed = true
                        }
                    },
                    onHeadingTapped: { heading in
                        NotificationCenter.default.post(
                            name: .focusEditor,
                            object: document.id,
                            userInfo: [
                                "sourceLine": heading.lineNumber,
                                "placeCursorAtVisibleStart": true
                            ]
                        )
                    }
                )
                .transition(.move(edge: .leading).combined(with: .opacity))
            }

            ZStack(alignment: .topLeading) {
                editorContent

                // ENV suggestion banner at bottom - overlay within editor area
                VStack {
                    Spacer()

                    if document.suggestEnvExtension {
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
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }

                // Floating outline toggle button (top-left of editor)
                if !document.outlineVisible && document.documentType == .markdown {
                    Button {
                        NotificationCenter.default.post(name: .toggleOutline, object: nil)
                    } label: {
                        Image(systemName: "list.bullet.indent")
                            .font(.system(size: 12))
                            .foregroundColor(Theme.tertiaryTextColor)
                            .frame(width: 24, height: 24)
                            .background(
                                RoundedRectangle(cornerRadius: Theme.smallRadius)
                                    .fill(Theme.editorBackgroundColor)
                            )
                            .actionButtonHover()
                    }
                    .buttonStyle(.plain)
                    .help("Document Outline (⇧⌘O)")
                    .padding(.top, 8)
                    .padding(.leading, 8)
                    .transition(.opacity)
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .toggleOutline)) { _ in
            guard document.documentType == .markdown else { return }
            withAnimation(Theme.quickAnimation) {
                document.outlineVisible.toggle()
                document.outlineManuallyDismissed = !document.outlineVisible
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .scrollPositionChanged)) { notification in
            guard let docId = notification.object as? UUID,
                  docId == document.id,
                  let lineNumber = notification.userInfo?["lineNumber"] as? Int else { return }
            currentViewportLine = lineNumber
        }
    }

    @ViewBuilder
    private var editorContent: some View {
        let externalChangeReview = externalChangeService.visibleReview(for: document)

        switch document.documentType {
        case .markdown:
            if document.isRenderMode && externalChangeReview == nil {
                MarkdownPreviewView(
                    text: document.text,
                    documentId: document.id,
                    initialSourceLine: document.scrollSourceLine,
                    isSelected: isSelected
                )
            } else {
                // ⚠️ IMPORTANT: Keyboard shortcuts (Cmd+B/I/K) are handled in SyntaxTextView's
                // performKeyEquivalent method. Do NOT remove this or replace with a different editor.
                syntaxEditor(language: "markdown", externalChangeReview: externalChangeReview)
            }
        case .json, .jsonc:
            if isJSONReadMode && jsonValidationViewModel.isValid && externalChangeReview == nil {
                JSONReadView(
                    text: Binding(
                        get: { document.text },
                        set: { document.updateText($0) }
                    ),
                    documentId: document.id
                )
            } else {
                JSONEditorView(
                    text: Binding(
                        get: { document.text },
                        set: { document.updateText($0) }
                    ),
                    validationResult: jsonValidationViewModel.validationResult,
                    documentId: document.id,
                    language: document.documentType == .jsonc ? "jsonc" : "json",
                    reloadToken: document.reloadToken,
                    externalChangeReview: externalChangeReview,
                    initialSmartPasteAction: document.smartPasteAction,
                    initialSmartPasteChanges: document.smartPasteChanges,
                    onSmartPasteShown: {
                        document.smartPasteAction = nil
                        document.smartPasteChanges = nil
                    }
                )
            }
        case .env:
            if isEnvReadMode && externalChangeReview == nil {
                EnvReadView(text: document.text, documentId: document.id)
            } else {
                syntaxEditor(language: "bash", externalChangeReview: externalChangeReview)
            }
        }
    }

    private var loadingOverlay: some View {
        ZStack {
            Theme.editorBackgroundColor.opacity(0.85)
                .ignoresSafeArea()

            VStack(spacing: Theme.smallPadding) {
                ProgressView()
                    .progressViewStyle(.circular)
                    .scaleEffect(0.9)
                Text("Loading…")
                    .font(Theme.uiFont)
                    .foregroundColor(Theme.tertiaryTextColor)
            }
            .padding(.horizontal, Theme.largePadding)
            .padding(.vertical, Theme.mediumPadding)
            .background(
                RoundedRectangle(cornerRadius: Theme.mediumRadius)
                    .fill(Theme.secondaryBackgroundColor)
            )
        }
    }
    
    // ⚠️ IMPORTANT: This function creates the syntax-highlighted editor for markdown and env files.
    // The 'language' parameter is passed to SyntaxTextView, which uses it to:
    // 1. Apply appropriate syntax highlighting
    // 2. Enable keyboard shortcuts (Cmd+B/I/K) for markdown files only
    // The reloadToken parameter on SyntaxTextView handles external file reloads via updateNSView().
    private func syntaxEditor(language: String, externalChangeReview: ExternalChangeInlineReview? = nil) -> some View {
        // Always hide/fade for markdown Read→Edit to prevent flash at any scroll position
        let needsScrollRestore = language == "markdown"

        return EditorFindOverlay(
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
                reloadToken: document.reloadToken,
                documentId: document.id,
                additionalTopInset: topInset,
                initialScrollAnchor: needsScrollRestore ? document.scrollAnchor : nil,
                initialScrollPercentage: needsScrollRestore ? document.scrollPercentage : nil,
                externalChangeReview: externalChangeReview
            )
            .background(Theme.editorBackgroundColor)
        }
    }

    private func handleExportPDF() {
        let markdown = document.text
        guard !markdown.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            NotificationCenter.default.post(
                name: .showCopyFeedback, object: document.id,
                userInfo: ["message": "Nothing to export", "isError": true]
            )
            return
        }

        let title = document.url?.deletingPathExtension().lastPathComponent ?? "document"
        let docId = document.id

        Task {
            do {
                let tempURL = try await PDFExporter.createPDF(markdown: markdown, documentTitle: title)
                await MainActor.run {
                    guard let contentView = NSApp.keyWindow?.contentView else { return }
                    let anchor = NSRect(
                        x: contentView.bounds.midX, y: contentView.bounds.midY,
                        width: 1, height: 1
                    )
                    let picker = NSSharingServicePicker(items: [tempURL])
                    picker.show(relativeTo: anchor, of: contentView, preferredEdge: .minY)
                }
            } catch {
                await MainActor.run {
                    NotificationCenter.default.post(
                        name: .showCopyFeedback, object: docId,
                        userInfo: ["message": "Failed to create PDF", "isError": true]
                    )
                }
            }
        }
    }

    private func handleHeadingsUpdate() {
        guard document.documentType == .markdown else { return }
        document.updateHeadings()
        if AppSettings.shared.outlineAutoOpen
            && !document.outlineManuallyDismissed
            && !document.outlineVisible
            && document.headings.count >= 3
            && document.text.components(separatedBy: "\n").count >= 100 {
            document.outlineVisible = true
        }
    }

    private func forceEditModeForExternalChangeReviewIfNeeded() {
        guard externalChangeService.visibleReview(for: document) != nil else { return }
        if document.documentType == .markdown && document.isRenderMode {
            document.isRenderMode = false
            AppSettings.shared.markdownPreviewMode = false
        }
        if document.documentType == .env && isEnvReadMode {
            isEnvReadMode = false
            AppSettings.shared.envReadMode = false
        }
        if document.documentType.isJSONLike && isJSONReadMode {
            isJSONReadMode = false
            AppSettings.shared.jsonReadMode = false
        }
    }

    private func handleTextChange(_ newText: String) {
        // Suppress auto-save during external file reload
        guard !isReloading else { return }

        if externalChangeService.pendingChange(for: document) != nil {
            externalChangeService.acceptChange(for: document)
        }
        externalChangeService.clearResolutionUndo(for: document)

        if document.url != nil {
            let docRef = document
            let svcRef = autoSaveService
            autoSaveService.documentDidChange {
                DocumentManager.shared.writeDocument(id: docRef.id) { _ in
                    svcRef.savingComplete()
                }
            }
        }

        if document.documentType.isJSONLike {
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

struct ShowExternalChangesBar: View {
    let onShow: () -> Void

    var body: some View {
        HStack(spacing: Theme.smallPadding) {
            ExternalChangeWarningLED()

            Text("File externally edited")
                .font(Theme.uiFont.weight(.semibold))
                .foregroundColor(Theme.primaryTextColor)

            ExternalChangeCompactGhostAction("Review") {
                onShow()
            }
            .help("Review external changes")

            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.mediumPadding)
        .frame(height: 38)
        .background(Theme.secondaryBackgroundColor)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Theme.borderColor)
                .frame(height: 1)
        }
    }
}

struct ExternalChangeUndoBar: View {
    let undo: ExternalChangeResolutionUndo
    let onUndo: () -> Void
    let onDismiss: () -> Void

    private var title: String {
        switch undo.kind {
        case .restoreLocalAfterAccept:
            return "External changes accepted"
        case .restoreExternalAfterKeepLocal:
            return "Local version restored"
        }
    }

    var body: some View {
        HStack(spacing: Theme.smallPadding) {
            Text(title)
                .font(Theme.uiFont.weight(.medium))
                .foregroundColor(Theme.secondaryTextColor)

            ExternalChangeCompactGhostAction("Undo") {
                onUndo()
            }
            .help("Undo external change resolution")

            ExternalChangeCloseAction {
                onDismiss()
            }
            .help("Dismiss")

            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.mediumPadding)
        .frame(height: 34)
        .background(Theme.secondaryBackgroundColor.opacity(0.86))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Theme.borderColor.opacity(0.7))
                .frame(height: 1)
        }
    }
}

struct ExternalChangeReviewBar: View {
    let onAcceptExternal: () -> Void
    let onKeepLocal: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: Theme.smallPadding) {
            ExternalChangeWarningLED()

            Text("Reviewing external changes")
                .font(Theme.uiFont.weight(.semibold))
                .foregroundColor(Theme.primaryTextColor)

            ExternalChangeCompactGhostAction("Keep local") {
                onKeepLocal()
            }
            .help("Keep local changes")

            ExternalChangeCompactGhostAction("Accept external") {
                onAcceptExternal()
            }
            .help("Accept external changes")

            ExternalChangeCloseAction {
                onDismiss()
            }
            .help("Hide review")

            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.mediumPadding)
        .frame(height: 38)
        .background(Theme.secondaryBackgroundColor)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Theme.borderColor)
                .frame(height: 1)
        }
    }
}

private struct ExternalChangeWarningLED: View {
    var body: some View {
        Circle()
            .fill(Theme.ledGradient(color: .warning, radius: 5))
            .frame(width: 10, height: 10)
            .apolloGlow(outerRadius: 6, innerRadius: 2, color: .warning)
            .padding(.trailing, 2)
    }
}

private struct ExternalChangeCompactGhostAction: View {
    let title: String
    let action: () -> Void

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(Theme.secondaryTextColor)
                .padding(.horizontal, Theme.smallPadding + 2)
                .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
        .background(Theme.tertiaryBackgroundColor)
        .cornerRadius(Theme.smallRadius)
        .overlay(
            RoundedRectangle(cornerRadius: Theme.smallRadius)
                .stroke(Theme.borderColor, lineWidth: 1)
        )
    }
}

private struct ExternalChangeCloseAction: View {
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(Theme.tertiaryTextColor)
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(
            RoundedRectangle(cornerRadius: Theme.smallRadius)
                .fill(isHovering ? Theme.tertiaryBackgroundColor : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.smallRadius)
                .stroke(Color.clear, lineWidth: 1)
        )
        .onHover { hovering in
            isHovering = hovering
        }
    }
}

struct DocumentToolbar: View {
    var document: OpenDocument
    let autoSaveService: AutoSaveService
    let jsonValidationResult: JSONValidationResult
    @Binding var isJSONReadMode: Bool
    @Binding var isEnvReadMode: Bool

    @State private var isFilenameHovered = false
    @State private var showCopiedFeedback = false
    @State private var showImageCopiedFeedback = false
    @State private var showFileInfo = false

    private var canRename: Bool {
        document.url != nil
    }

    private func abbreviatePath(_ path: String) -> String {
        let realHome = "/Users/" + NSUserName()
        if path.hasPrefix(realHome) {
            return "~" + path.dropFirst(realHome.count)
        }
        return path
    }

    private func triggerRename() {
        guard canRename else { return }
        DocumentManager.shared.startRename(document: document)
    }

    private func copyFilename() {
        guard let url = document.url else { return }
        let filename = url.lastPathComponent
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(filename, forType: .string)

        // Show brief visual feedback
        withAnimation(Theme.quickAnimation) {
            showCopiedFeedback = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            withAnimation(Theme.quickAnimation) {
                showCopiedFeedback = false
            }
        }
    }

    private func showImageCopiedFeedbackBriefly() {
        withAnimation(Theme.quickAnimation) {
            showImageCopiedFeedback = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation(Theme.quickAnimation) {
                showImageCopiedFeedback = false
            }
        }
    }

    var body: some View {
        @Bindable var bindableAutoSave = autoSaveService

        HStack(spacing: Theme.mediumPadding) {
            // Document name - click to copy, double-click to rename
            if let url = document.url {
                HStack(spacing: 6) {
                    // Info icon - toggle file path display
                    Image(systemName: "info.circle")
                        .font(.system(size: 12))
                        .foregroundColor(showFileInfo ? Theme.accentColor : Theme.tertiaryTextColor)
                        .onTapGesture {
                            withAnimation(Theme.quickAnimation) {
                                showFileInfo.toggle()
                            }
                        }
                        .help("Toggle file path (⇧⌘I)")

                    // Filename and optional path info
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 4) {
                            Text(url.lastPathComponent)
                                .font(showFileInfo ? .system(size: 11, weight: .medium) : Theme.uiFont)
                                .foregroundColor(isFilenameHovered ? Theme.primaryTextColor : Theme.tertiaryTextColor)

                            // Copy icon revealed on hover
                            if isFilenameHovered {
                                Image(systemName: "doc.on.doc")
                                    .font(.system(size: 10))
                                    .foregroundColor(Theme.tertiaryTextColor)
                                    .transition(.opacity.combined(with: .scale(scale: 0.8)))
                            }
                        }
                        .animation(Theme.quickAnimation, value: isFilenameHovered)

                        // Abbreviated path shown when file info is toggled
                        if showFileInfo {
                            HStack(spacing: 4) {
                                Text(abbreviatePath(url.deletingLastPathComponent().path))
                                    .lineLimit(1)
                                    .truncationMode(.middle)

                                Text("·")

                                Text("\(TokenEstimator.format(document.estimatedTokenCount)) tokens")
                            }
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(Theme.tertiaryTextColor)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                    .animation(Theme.quickAnimation, value: showFileInfo)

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
                        .contentShape(Rectangle())
                        .onTapGesture {
                            triggerRename()
                        }
                        .help("Click to rename and move this file")
                    }

                    // "Name copied" feedback - Apollo-style backlit LED
                    if showCopiedFeedback {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .medium))
                            Text("Name copied")
                                .font(Theme.uiFont)
                            Text("⌃⌘C")
                                .font(.system(size: 11, weight: .regular, design: .rounded))
                                .opacity(0.6)
                        }
                        .foregroundColor(Theme.backgroundColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: Theme.smallRadius)
                                .fill(Theme.ledGradient(radius: 30))
                        )
                        .apolloGlow(outerRadius: 4)
                    }

                    // "Image copied" feedback - Apollo-style backlit LED
                    if showImageCopiedFeedback {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .medium))
                            Text("Image copied")
                                .font(Theme.uiFont)
                            Text("⇧⌘C")
                                .font(.system(size: 11, weight: .regular, design: .rounded))
                                .opacity(0.6)
                        }
                        .foregroundColor(Theme.backgroundColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: Theme.smallRadius)
                                .fill(Theme.ledGradient(radius: 30))
                        )
                        .apolloGlow(outerRadius: 4)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: Theme.smallRadius)
                        .fill(isFilenameHovered ? Theme.tertiaryBackgroundColor : Color.clear)
                )
                .contentShape(Rectangle())
                .onTapGesture(count: 2) {
                    triggerRename()
                }
                .onTapGesture(count: 1) {
                    copyFilename()
                }
                .onHover { hovering in
                    isFilenameHovered = hovering
                }
                .help("Click to copy filename • Double-click to rename")
            }

            Spacer()

            // Mode toggle for Markdown - ALWAYS visible
            if document.documentType == .markdown {
                ModeToggle(
                    isReadMode: Binding(
                        get: { document.isRenderMode },
                        set: { newValue in
                            guard newValue != document.isRenderMode else { return }
                            document.toggleRenderMode()
                        }
                    )
                )
            }

            // JSON mode toggle and validity badge
            if document.documentType.isJSONLike {
                // Only show toggle if JSON is valid (can't render invalid JSON)
                if jsonValidationResult.isValid {
                    ModeToggle(
                        isReadMode: $isJSONReadMode,
                        onToggle: { AppSettings.shared.jsonReadMode = $0 },
                        accessibilityId: "jsonModeToggle"
                    )
                }
                JSONValidityBadge(result: jsonValidationResult)
            }

            // Env mode toggle
            if document.documentType == .env {
                ModeToggle(
                    isReadMode: $isEnvReadMode,
                    onToggle: { AppSettings.shared.envReadMode = $0 },
                    accessibilityId: "envModeToggle"
                )
            }

            // Auto-save indicator - derives from document.hasUnsavedChanges (single source of truth)
            AutoSaveIndicator(
                hasUnsavedChanges: document.hasUnsavedChanges,
                isSaving: autoSaveService.isSaving,
                isEnabled: $bindableAutoSave.isEnabled
            )
        }
        .padding(.horizontal, Theme.largePadding)
        .padding(.vertical, Theme.mediumPadding)
        .background(Theme.editorBackgroundColor)
        .overlay(
            // Subtle bottom highlight for depth (dark mode friendly)
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [.clear, .white.opacity(0.05)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(height: 1),
            alignment: .bottom
        )
        .contentShape(Rectangle())
        .onReceive(NotificationCenter.default.publisher(for: .copyFilename)) { notification in
            guard let docId = notification.object as? UUID, docId == document.id else { return }
            copyFilename()
        }
        .onReceive(NotificationCenter.default.publisher(for: .showCopyFeedback)) { notification in
            guard let docId = notification.object as? UUID, docId == document.id else { return }
            if (notification.userInfo?["isError"] as? Bool) != true {
                showImageCopiedFeedbackBriefly()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .toggleFileInfo)) { notification in
            // Handle both targeted (from menu with doc.id) and broadcast (from keyboard shortcut) notifications
            if let docId = notification.object as? UUID {
                guard docId == document.id else { return }
            }
            // Only toggle if document has a URL (saved file)
            guard document.url != nil else { return }
            withAnimation(Theme.quickAnimation) {
                showFileInfo.toggle()
            }
        }
    }
}

struct WelcomeView: View {
    let onOpenFolder: () -> Void
    let onNewDocument: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            // App logo
            LogoGlyph(size: 80)
                .accessibilityIdentifier("welcomeIcon")

            VStack(spacing: 8) {
                Text("markjason")
                    .font(.custom("iAWriterQuattroS-Regular", size: 22))
                    .foregroundColor(Theme.primaryTextColor)
                    .accessibilityIdentifier("welcomeTitle")

                Text("The fastest way to read specs, edit prompts, and configs")
                    .font(Theme.uiFont)
                    .foregroundColor(Theme.secondaryTextColor)
                    .accessibilityIdentifier("welcomeSubtitle")
            }

            VStack(spacing: 12) {
                Button {
                    onOpenFolder()
                } label: {
                    Text("Open Folder")
                        .font(.system(size: 14, weight: .medium))
                        .frame(width: 140)
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("Open Folder")

                Button {
                    onNewDocument()
                } label: {
                    Text("New Document")
                        .font(.system(size: 14, weight: .medium))
                        .frame(width: 140)
                }
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("New Document")
            }
            .padding(.top, 8)

            // Quick Start shortcuts section
            VStack(spacing: 12) {
                HStack {
                    Rectangle()
                        .fill(Theme.dividerColor)
                        .frame(height: 1)
                    Text("Quick Start")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(Theme.tertiaryTextColor)
                        .textCase(.uppercase)
                    Rectangle()
                        .fill(Theme.dividerColor)
                        .frame(height: 1)
                }
                .frame(width: 180)
                
                VStack(alignment: .leading, spacing: 8) {
                    QuickStartShortcut(key: "⌘E", label: "Toggle read mode")
                    QuickStartShortcut(key: "⌘⇧N", label: "New from clipboard")
                    QuickStartShortcut(key: "⌘K", label: "Quick file search")
                    QuickStartShortcut(key: "⌘/", label: "All shortcuts")
                }
            }
            .padding(.top, 24)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.editorBackgroundColor)
        .accessibilityIdentifier("welcomeView")
    }
}

struct QuickStartShortcut: View {
    let key: String
    let label: String
    
    var body: some View {
        HStack(spacing: 12) {
            Text(key)
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundColor(Theme.shortcutAccentColor)
                .frame(width: 50, alignment: .trailing)
            
            Text(label)
                .font(.system(size: 12))
                .foregroundColor(Theme.tertiaryTextColor)
        }
    }
}

struct HelpAnchor: View {
    let onKeyboardShortcuts: () -> Void
    let onMarkdownHelp: () -> Void
    @State private var isHoveringMarkdown = false
    @State private var isHoveringKeyboard = false

    var body: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    // Markdown help button
                    Button(action: onMarkdownHelp) {
                        Text("⇧⌘M")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundColor(isHoveringMarkdown ? Theme.primaryTextColor : Theme.tertiaryTextColor.opacity(0.6))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: Theme.smallRadius)
                                    .fill(isHoveringMarkdown ? Theme.tertiaryBackgroundColor : Color.clear)
                            )
                    }
                    .buttonStyle(.plain)
                    .onHover { hovering in
                        withAnimation(Theme.quickAnimation) {
                            isHoveringMarkdown = hovering
                        }
                    }
                    .help("Markdown help")

                    // Keyboard shortcuts button
                    Button(action: onKeyboardShortcuts) {
                        Text("⌘/")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundColor(isHoveringKeyboard ? Theme.primaryTextColor : Theme.tertiaryTextColor.opacity(0.6))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: Theme.smallRadius)
                                    .fill(isHoveringKeyboard ? Theme.tertiaryBackgroundColor : Color.clear)
                            )
                    }
                    .buttonStyle(.plain)
                    .onHover { hovering in
                        withAnimation(Theme.quickAnimation) {
                            isHoveringKeyboard = hovering
                        }
                    }
                    .help("Keyboard shortcuts")

                    // Logo branding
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
                            .foregroundColor(Theme.tertiaryTextColor.opacity(0.6))
                    }
                    .padding(.top, 4)
                }
            }
            .padding(.trailing, 16)
            .padding(.bottom, 16)
        }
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
    // External file change detection
    static let documentWillReload = Notification.Name("documentWillReload")
    static let documentDidReload = Notification.Name("documentDidReload")
    // Copy filename
    static let copyFilename = Notification.Name("copyFilename")
    // Sidebar folder creation
    static let beginFolderCreation = Notification.Name("beginFolderCreation")
    // CMD+K search overlay
    static let toggleSearchOverlay = Notification.Name("toggleSearchOverlay")
    // Share as PDF
    static let sharePreviewAsPDF = Notification.Name("sharePreviewAsPDF")
    static let showCopyFeedback = Notification.Name("showCopyFeedback")
    // File info toggle
    static let toggleFileInfo = Notification.Name("toggleFileInfo")
    // Sort JSON keys
    static let sortJSONKeys = Notification.Name("sortJSONKeys")
    // Smart JSON paste
    static let smartJSONPaste = Notification.Name("smartJSONPaste")
    // Document outline
    static let toggleOutline = Notification.Name("toggleOutline")
    static let cursorPositionChanged = Notification.Name("cursorPositionChanged")
    static let scrollPositionChanged = Notification.Name("scrollPositionChanged")
    // External change review
    static let acceptExternalChange = Notification.Name("acceptExternalChange")
    static let keepLocalExternalChange = Notification.Name("keepLocalExternalChange")
    static let undoExternalChangeResolution = Notification.Name("undoExternalChangeResolution")
    static let hideExternalChangeReview = Notification.Name("hideExternalChangeReview")
}

#Preview {
    ContentView()
        .frame(width: 1000, height: 700)
        .environment(DocumentManager.shared)
}
