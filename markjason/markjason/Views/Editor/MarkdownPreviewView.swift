import SwiftUI
import AppKit

struct MarkdownPreviewView: View, Equatable {
    let text: String
    var documentId: UUID?
    var initialSourceLine: Int = 0
    var isSelected: Bool = true

    @State private var renderedText: String = ""
    @State private var searchQuery: String = ""
    @State private var matchRanges: [NSRange] = []
    @State private var currentMatchIndex: Int = 0
    @State private var isFindVisible: Bool = false
    @FocusState private var isSearchFocused: Bool

    static func == (lhs: MarkdownPreviewView, rhs: MarkdownPreviewView) -> Bool {
        lhs.text == rhs.text &&
        lhs.isSelected == rhs.isSelected &&
        lhs.documentId == rhs.documentId &&
        lhs.initialSourceLine == rhs.initialSourceLine
    }

    var body: some View {
        GeometryReader { geometry in
            let horizontalMargin = max(60, (geometry.size.width - Theme.maxContentWidth) / 2)
            let topInset: CGFloat = isFindVisible ? 52 : 0

            ZStack(alignment: .top) {
                MarkdownRenderedText(
                    markdown: text,
                    documentId: documentId,
                    initialSourceLine: initialSourceLine,
                    isSelected: isSelected,
                    renderedText: $renderedText,
                    additionalTopInset: topInset
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(Theme.readModeBackgroundColor)

                if isFindVisible {
                    FindBarView(
                        searchQuery: $searchQuery,
                        matchCount: matchRanges.count,
                        currentMatchIndex: currentMatchIndex,
                        placeholder: "Find in document",
                        isSearchFocused: $isSearchFocused,
                        onSelectPrevious: { selectMatch(delta: -1) },
                        onSelectNext: { selectMatch(delta: 1) },
                        onClose: { isFindVisible = false }
                    )
                    .padding(.top, Theme.mediumPadding)
                    .padding(.horizontal, horizontalMargin)
                    .onExitCommand {
                        isFindVisible = false
                    }
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: Theme.smallRadius)
                    .stroke(Theme.readModeBorderColor, lineWidth: 1)
            )
        }
        .onChange(of: renderedText) { _, _ in updateMatches() }
        .onChange(of: searchQuery) { _, _ in updateMatches() }
        .onReceive(NotificationCenter.default.publisher(for: .showFind)) { notification in
            guard let docId = notification.object as? UUID,
                  docId == documentId else { return }
            isFindVisible = true
            isSearchFocused = true
        }
    }

    // PROTECTED: Synchronous execution is intentional — scroll restoration depends on
    // updateMatches completing before scrollToAnchor fires. Do not debounce.
    private func updateMatches() {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            matchRanges = []
            currentMatchIndex = 0
            postHighlights()
            return
        }

        let matches = findRanges(in: renderedText, query: query)
        matchRanges = matches
        currentMatchIndex = 0

        // Don't auto-select while typing to avoid stealing focus.
        postHighlights()
    }

    private func selectMatch(delta: Int) {
        guard !matchRanges.isEmpty else { return }
        let count = matchRanges.count
        currentMatchIndex = (currentMatchIndex + delta + count) % count
        postSelectMatch(matchRanges[currentMatchIndex])
        postHighlights()
    }

    private func findRanges(in text: String, query: String) -> [NSRange] {
        let source = text as NSString
        var ranges: [NSRange] = []
        var searchRange = NSRange(location: 0, length: source.length)

        while true {
            let foundRange = source.range(of: query, options: [.caseInsensitive], range: searchRange)
            if foundRange.location == NSNotFound {
                break
            }
            ranges.append(foundRange)
            let nextLocation = foundRange.location + max(foundRange.length, 1)
            if nextLocation >= source.length {
                break
            }
            searchRange = NSRange(location: nextLocation, length: source.length - nextLocation)
        }

        return ranges
    }

    private func postSelectMatch(_ range: NSRange) {
        guard let documentId else { return }
        NotificationCenter.default.post(
            name: .selectFindMatch,
            object: documentId,
            userInfo: ["range": range]
        )
    }

    private func postHighlights() {
        guard let documentId else { return }
        let ranges = matchRanges.map { NSValue(range: $0) }
        NotificationCenter.default.post(
            name: .updateFindHighlights,
            object: documentId,
            userInfo: [
                "ranges": ranges,
                "currentIndex": currentMatchIndex
            ]
        )
    }
}

struct MarkdownRenderedText: NSViewRepresentable {
    let markdown: String
    var documentId: UUID?
    var initialSourceLine: Int = 0
    var isSelected: Bool = true
    @Binding var renderedText: String
    var additionalTopInset: CGFloat = 0

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = true
        scrollView.backgroundColor = Theme.readModeBackgroundColor.nsColor
        scrollView.scrollerStyle = .overlay

        let contentSize = scrollView.contentSize
        let textStorage = NSTextStorage()

        let layoutManager = BlockquoteLayoutManager()
        textStorage.addLayoutManager(layoutManager)

        let textContainer = NSTextContainer(containerSize: NSSize(
            width: contentSize.width,
            height: CGFloat.greatestFiniteMagnitude
        ))
        textContainer.widthTracksTextView = true
        layoutManager.addTextContainer(textContainer)

        let textView = DoubleClickTextView(frame: .zero, textContainer: textContainer)
        textView.minSize = NSSize(width: 0, height: 0)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.isEditable = false
        textView.isSelectable = true
        textView.drawsBackground = true
        textView.backgroundColor = Theme.readModeBackgroundColor.nsColor
        
        // Generous padding - will be dynamically updated
        textView.textContainerInset = NSSize(width: 80, height: 80 + additionalTopInset)

        // Disable native find bar (custom SwiftUI find bar is used instead)
        textView.usesFindPanel = false
        textView.usesFindBar = false

        // Enable link clicking
        textView.isAutomaticLinkDetectionEnabled = false
        textView.linkTextAttributes = [
            .foregroundColor: NSColor(Theme.accentColor),
            .underlineStyle: NSUnderlineStyle.single.rawValue,
            .cursor: NSCursor.pointingHand
        ]

        // Start hidden if we need to restore scroll position
        let needsScrollRestore = initialSourceLine > 1
        if needsScrollRestore {
            scrollView.alphaValue = 0
        }

        scrollView.contentView.postsBoundsChangedNotifications = true
        scrollView.documentView = textView
        context.coordinator.textView = textView
        context.coordinator.scrollView = scrollView
        context.coordinator.documentId = documentId
        context.coordinator.initialSourceLine = initialSourceLine
        context.coordinator.needsInitialFadeIn = needsScrollRestore
        context.coordinator.additionalTopInset = additionalTopInset
        context.coordinator.renderedText = $renderedText
        context.coordinator.setupScrollCaptureObserver()
        
        // Only render if selected
        if isSelected {
            context.coordinator.scheduleRender(markdown: markdown, restoreScroll: true)
        }

        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.additionalTopInset = additionalTopInset
        context.coordinator.renderedText = $renderedText
        // Update margins based on width
        context.coordinator.updateMarginsForWidth(scrollView.frame.width)
        
        // Render if selected AND (content changed OR not rendered yet)
        if isSelected {
            if context.coordinator.lastMarkdown != markdown {
                context.coordinator.scheduleRender(markdown: markdown, restoreScroll: false)
            } else if context.coordinator.lastRenderedAt == nil {
                context.coordinator.scheduleRender(markdown: markdown, restoreScroll: true)
            }
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    class Coordinator {
        private static let pdfPageSize = NSSize(width: 595, height: 842)
        private static let pdfPageMargin: CGFloat = 62.5
        private static let pdfPrintableWidth = pdfPageSize.width - (pdfPageMargin * 2)

        weak var textView: DoubleClickTextView?
        weak var scrollView: NSScrollView?
        var documentId: UUID?
        var initialSourceLine: Int = 0
        var lastMarkdown: String = ""
        var lastRenderedAt: Date?
        var needsInitialFadeIn: Bool = false
        var additionalTopInset: CGFloat = 0
        var renderedText: Binding<String>?
        var lastAvailableCharWidth: Int = 95
        private var renderTask: Task<Void, Never>?
        private var scrollCaptureObserver: NSObjectProtocol?
        private var scrollPositionObserver: NSObjectProtocol?
        private var frameObserver: NSObjectProtocol?
        private var findSelectionObserver: NSObjectProtocol?
        private var findHighlightObserver: NSObjectProtocol?
        private var shareAsPDFObserver: NSObjectProtocol?
        private var focusEditorObserver: NSObjectProtocol?
        private var lastFindRanges: [NSRange] = []
        private var lastFindIndex: Int = 0

        deinit {
            renderTask?.cancel()
            if let observer = scrollCaptureObserver {
                NotificationCenter.default.removeObserver(observer)
            }
            if let observer = frameObserver {
                NotificationCenter.default.removeObserver(observer)
            }
            if let observer = findSelectionObserver {
                NotificationCenter.default.removeObserver(observer)
            }
            if let observer = findHighlightObserver {
                NotificationCenter.default.removeObserver(observer)
            }
            if let observer = shareAsPDFObserver {
                NotificationCenter.default.removeObserver(observer)
            }
            if let observer = scrollPositionObserver {
                NotificationCenter.default.removeObserver(observer)
            }
            if let observer = focusEditorObserver {
                NotificationCenter.default.removeObserver(observer)
            }
        }
        
        func updateMarginsForWidth(_ width: CGFloat) {
            guard let textView = textView else { return }

            // Calculate margins: crisp transition at max content width (700px)
            // Remove the width * 0.7 intermediate behavior - either wide enough or not
            let targetContentWidth = Theme.maxContentWidth
            let horizontalMargin = max(80, (width - targetContentWidth) / 2)
            // Comfortable top margin for reading
            let verticalMargin: CGFloat = 80 + additionalTopInset

            let newInset = NSSize(width: horizontalMargin, height: verticalMargin)
            if textView.textContainerInset != newInset {
                textView.textContainerInset = newInset
            }

            // Compute available character width for table rendering.
            // 14pt iAWriterMonoS-Regular measures ~8.4px per character.
            let monoCharWidth: CGFloat = 8.4
            let availablePixels = width - 2 * horizontalMargin
            let newCharWidth = max(40, Int(availablePixels / monoCharWidth))

            if abs(newCharWidth - lastAvailableCharWidth) > 2 {
                lastAvailableCharWidth = newCharWidth
                if !lastMarkdown.isEmpty {
                    scheduleRender(markdown: lastMarkdown, restoreScroll: false)
                }
            }
        }

        func setupScrollCaptureObserver() {
            // Frame observer for margin updates
            frameObserver = NotificationCenter.default.addObserver(
                forName: NSView.frameDidChangeNotification,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let self = self,
                      let scrollView = self.scrollView,
                      notification.object as? NSScrollView === scrollView else { return }
                self.updateMarginsForWidth(scrollView.frame.width)
            }
            
            scrollCaptureObserver = NotificationCenter.default.addObserver(
                forName: .captureScrollPosition,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let self = self,
                      let docId = notification.object as? UUID,
                      docId == self.documentId,
                      // Only capture if we're switching FROM read mode
                      let captureMode = notification.userInfo?["captureMode"] as? String,
                      captureMode == "read" else { return }
                
                // Get document for storing results
                guard let document = DocumentManager.shared.openDocuments.first(where: { $0.id == docId }) else { return }
                
                // Try to capture with full precision, fall back to percentage
                guard let textView = self.textView,
                      let scrollView = self.scrollView,
                      let layoutManager = textView.layoutManager,
                      let textContainer = textView.textContainer,
                      let textStorage = textView.textStorage else {
                    // Fallback: store percentage from scrollView if available
                    if let scrollView = self.scrollView {
                        let contentHeight = scrollView.documentView?.bounds.height ?? 1
                        let viewportHeight = scrollView.documentVisibleRect.height
                        let maxScroll = max(1, contentHeight - viewportHeight)
                        document.scrollPercentage = scrollView.documentVisibleRect.origin.y / maxScroll
                    }
                    return
                }

                let visibleRect = scrollView.documentVisibleRect
                let inset = textView.textContainerInset
                
                // Store percentage as fallback
                let contentHeight = textView.bounds.height
                let viewportHeight = visibleRect.height
                let maxScroll = max(1, contentHeight - viewportHeight)
                document.scrollPercentage = visibleRect.origin.y / maxScroll
                
                // Convert scroll position to text container coords (subtract inset)
                let topY = max(0, visibleRect.origin.y - inset.height)
                let topPoint = NSPoint(x: 0, y: topY)

                let glyphIndex = layoutManager.glyphIndex(for: topPoint, in: textContainer)
                let charIndex = layoutManager.characterIndexForGlyph(at: glyphIndex)

                var sourceLine = 1
                var offsetWithinLine: CGFloat = 0

                if charIndex < textStorage.length {
                    var effectiveRange = NSRange()
                    if let lineNum = textStorage.attribute(.sourceLineNumber, at: charIndex, effectiveRange: &effectiveRange) as? Int {
                        sourceLine = lineNum

                        // Calculate sub-line offset using the effective range
                        let glyphRange = layoutManager.glyphRange(forCharacterRange: effectiveRange, actualCharacterRange: nil)
                        let lineRect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: textContainer)

                        if lineRect.height > 0 {
                            offsetWithinLine = min(1, max(0, (topY - lineRect.origin.y) / lineRect.height))
                        }
                    }
                }

                document.scrollSourceLine = sourceLine
                document.scrollAnchor = (sourceLine: sourceLine, offsetWithinLine: offsetWithinLine)
            }

            // Observer for viewport scroll position (for outline panel tracking)
            scrollPositionObserver = NotificationCenter.default.addObserver(
                forName: NSView.boundsDidChangeNotification,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let self = self,
                      let textView = self.textView,
                      let scrollView = self.scrollView,
                      notification.object as? NSClipView === scrollView.contentView,
                      let documentId = self.documentId,
                      let layoutManager = textView.layoutManager,
                      let textContainer = textView.textContainer,
                      let textStorage = textView.textStorage else { return }

                guard scrollView.alphaValue >= 1.0 else { return }  // Suppress during fade-in (mode switch)

                let visibleRect = scrollView.documentVisibleRect
                let inset = textView.textContainerInset
                let topY = max(0, visibleRect.origin.y - inset.height)
                let topPoint = NSPoint(x: 0, y: topY)

                let glyphIndex = layoutManager.glyphIndex(for: topPoint, in: textContainer)
                let charIndex = layoutManager.characterIndexForGlyph(at: glyphIndex)

                var lineNumber = 1
                if charIndex < textStorage.length {
                    var effectiveRange = NSRange()
                    if let lineNum = textStorage.attribute(.sourceLineNumber, at: charIndex, effectiveRange: &effectiveRange) as? Int {
                        lineNumber = lineNum
                    }
                }

                if lineNumber == 1 && visibleRect.origin.y > inset.height + 20 {
                    return  // Layout not ready — glyph query returned stale 0
                }

                NotificationCenter.default.post(
                    name: .scrollPositionChanged,
                    object: documentId,
                    userInfo: ["lineNumber": lineNumber]
                )
            }

            // Observer for selecting custom find matches
            findSelectionObserver = NotificationCenter.default.addObserver(
                forName: .selectFindMatch,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let self = self,
                      let docId = notification.object as? UUID,
                      docId == self.documentId,
                      let range = notification.userInfo?["range"] as? NSRange,
                      let textView = self.textView else { return }

                textView.selectAndScroll(to: range)
            }

            // Observer for highlighting find matches
            findHighlightObserver = NotificationCenter.default.addObserver(
                forName: .updateFindHighlights,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let self = self,
                      let docId = notification.object as? UUID,
                      docId == self.documentId,
                      let textView = self.textView,
                      let rangeValues = notification.userInfo?["ranges"] as? [NSValue] else { return }

                let ranges = rangeValues.map { $0.rangeValue }
                let currentIndex = notification.userInfo?["currentIndex"] as? Int ?? 0
                self.lastFindRanges = ranges
                self.lastFindIndex = currentIndex
                textView.applyFindHighlights(ranges: ranges, currentIndex: currentIndex)
            }

            // Observer for Share as PDF
            shareAsPDFObserver = NotificationCenter.default.addObserver(
                forName: .sharePreviewAsPDF,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let self = self,
                      let docId = notification.object as? UUID,
                      docId == self.documentId else { return }
                self.shareAsPDF()
            }

            // Observer for heading clicks in read mode
            focusEditorObserver = NotificationCenter.default.addObserver(
                forName: .focusEditor, object: nil, queue: .main
            ) { [weak self] notification in
                guard let self = self,
                      let docId = notification.object as? UUID,
                      docId == self.documentId,
                      let sourceLine = notification.userInfo?["sourceLine"] as? Int else { return }
                let offset = notification.userInfo?["offsetWithinLine"] as? CGFloat ?? 0
                Task { @MainActor [weak self] in
                    self?.scrollToAnchor((sourceLine: sourceLine, offsetWithinLine: offset))
                }
            }
        }

        private func shareAsPDF() {
            let markdown = lastMarkdown
            guard !markdown.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                showFeedback("Nothing to share", isError: true)
                return
            }

            let documentTitle = currentDocumentTitle()

            Task { [documentTitle, markdown] in
                guard let archivedRendered = try? Self.archiveRenderedMarkdown(markdown) else {
                    await MainActor.run { [weak self] in
                        self?.showFeedback("Failed to render PDF", isError: true)
                    }
                    return
                }

                await MainActor.run { [weak self] in
                    guard let self = self else { return }
                    guard let view = self.textView,
                          view.window != nil else {
                        self.showFeedback("Preview not ready", isError: true)
                        return
                    }

                    guard let rendered = try? Self.unarchiveRenderedMarkdown(archivedRendered),
                          let tempURL = try? self.exportPDF(rendered: rendered, documentTitle: documentTitle) else {
                        self.showFeedback("Failed to create PDF", isError: true)
                        return
                    }

                    let visibleRect = view.visibleRect.isEmpty ? view.bounds : view.visibleRect
                    let anchorRect = NSRect(x: visibleRect.minX, y: visibleRect.minY, width: 1, height: 1)
                    let picker = NSSharingServicePicker(items: [tempURL])
                    picker.show(relativeTo: anchorRect, of: view, preferredEdge: .minY)
                }
            }
        }

        private func currentDocumentTitle() -> String {
            guard let documentId,
                  let document = DocumentManager.shared.document(byId: documentId),
                  let url = document.url else {
                return "document"
            }

            return url.deletingPathExtension().lastPathComponent
        }

        private static func archiveRenderedMarkdown(_ markdown: String) throws -> Data {
            let rendered = MarkdownRenderer.shared.renderForPDF(markdown)
            return try NSKeyedArchiver.archivedData(withRootObject: rendered, requiringSecureCoding: true)
        }

        private static func unarchiveRenderedMarkdown(_ data: Data) throws -> NSAttributedString {
            guard let rendered = try NSKeyedUnarchiver.unarchivedObject(ofClass: NSAttributedString.self, from: data) else {
                throw CocoaError(.coderReadCorrupt)
            }
            return rendered
        }

        @MainActor
        private func exportPDF(rendered: NSAttributedString, documentTitle: String) throws -> URL {
            let tempURL = makeTemporaryPDFURL(documentTitle: documentTitle)

            let printInfo = NSPrintInfo()
            printInfo.paperSize = Self.pdfPageSize
            printInfo.leftMargin = Self.pdfPageMargin
            printInfo.rightMargin = Self.pdfPageMargin
            printInfo.topMargin = Self.pdfPageMargin
            printInfo.bottomMargin = Self.pdfPageMargin
            printInfo.horizontalPagination = .fit
            printInfo.verticalPagination = .automatic
            printInfo.isHorizontallyCentered = false
            printInfo.isVerticallyCentered = false
            printInfo.jobDisposition = .save
            printInfo.dictionary()[NSPrintInfo.AttributeKey.jobSavingURL] = tempURL

            let didExport = autoreleasepool { () -> Bool in
                let offscreen = PDFTextView(frame: NSRect(x: 0, y: 0, width: Self.pdfPrintableWidth, height: 1))
                offscreen.minSize = NSSize(width: Self.pdfPrintableWidth, height: 0)
                offscreen.maxSize = NSSize(width: Self.pdfPrintableWidth, height: CGFloat.greatestFiniteMagnitude)
                offscreen.isVerticallyResizable = true
                offscreen.isHorizontallyResizable = false
                offscreen.drawsBackground = true
                offscreen.backgroundColor = .white
                offscreen.textContainerInset = .zero
                offscreen.textContainer?.containerSize = NSSize(
                    width: Self.pdfPrintableWidth,
                    height: CGFloat.greatestFiniteMagnitude
                )
                offscreen.textContainer?.widthTracksTextView = true
                offscreen.textContainer?.heightTracksTextView = false
                offscreen.textStorage?.setAttributedString(rendered)

                // Scan for code block background ranges marked by AttributedStringBuilder
                var codeBlockRanges: [(NSRange, NSColor)] = []
                let fullRange = NSRange(location: 0, length: rendered.length)
                rendered.enumerateAttribute(.codeBlockBackground, in: fullRange, options: []) { value, range, _ in
                    if let color = value as? NSColor {
                        codeBlockRanges.append((range, color))
                    }
                }
                offscreen.codeBlockRanges = codeBlockRanges

                offscreen.sizeToFit()

                let operation = NSPrintOperation(view: offscreen, printInfo: printInfo)
                operation.showsPrintPanel = false
                operation.showsProgressPanel = false
                return operation.run()
            }

            guard didExport, FileManager.default.fileExists(atPath: tempURL.path) else {
                throw CocoaError(.fileWriteUnknown)
            }

            return tempURL
        }

        private func makeTemporaryPDFURL(documentTitle: String) -> URL {
            let safeTitle = sanitizedFilename(documentTitle)
            let uniqueSuffix = String(UUID().uuidString.prefix(8))
            return FileManager.default.temporaryDirectory
                .appendingPathComponent("\(safeTitle)-\(uniqueSuffix)")
                .appendingPathExtension("pdf")
        }

        private func sanitizedFilename(_ filename: String) -> String {
            let invalidCharacters = CharacterSet(charactersIn: "/:\\\n\r\t")
                .union(.controlCharacters)
            let cleaned = filename
                .components(separatedBy: invalidCharacters)
                .joined(separator: "-")
                .trimmingCharacters(in: .whitespacesAndNewlines)

            return cleaned.isEmpty ? "document" : cleaned
        }

        private func showFeedback(_ message: String, isError: Bool = false) {
            if isError {
                NSSound.beep()
            }
            NotificationCenter.default.post(
                name: .showCopyFeedback,
                object: documentId,
                userInfo: ["message": message, "isError": isError]
            )
        }

        func scheduleRender(markdown: String, restoreScroll: Bool) {
            lastMarkdown = markdown

            renderTask?.cancel()

            let charWidth = lastAvailableCharWidth
            renderTask = Task { [weak self] in
                guard !Task.isCancelled else { return }

                // Heavy rendering happens OFF main thread
                let rendered = MarkdownRenderer.shared.render(markdown, availableCharWidth: charWidth)

                guard !Task.isCancelled else { return }

                // Only UI updates on main thread
                // Note: nonisolated(unsafe) needed because NSAttributedString is non-Sendable
                nonisolated(unsafe) let sendableRendered = rendered
                await MainActor.run { [weak self] in
                    self?.applyRenderedContent(sendableRendered, restoreScroll: restoreScroll)
                }
            }
        }

        @MainActor
        private func applyRenderedContent(_ rendered: NSAttributedString, restoreScroll: Bool) {
            guard let textView = textView else { return }

            let currentScrollPosition = textView.enclosingScrollView?.documentVisibleRect.origin ?? .zero

            textView.textStorage?.setAttributedString(rendered)
            lastRenderedAt = Date()
            if renderedText?.wrappedValue != rendered.string {
                renderedText?.wrappedValue = rendered.string
            }

            if restoreScroll {
                let anchor: (sourceLine: Int, offsetWithinLine: CGFloat)
                if let docId = documentId,
                   let document = DocumentManager.shared.openDocuments.first(where: { $0.id == docId }) {
                    anchor = document.scrollAnchor
                } else {
                    anchor = (sourceLine: initialSourceLine, offsetWithinLine: 0)
                }

                if anchor.sourceLine > 1 {
                    // PROTECTED: This async dispatch must fire AFTER all synchronous layout work
                    // (including updateMatches) to preserve scroll position on mode switch.
                    DispatchQueue.main.async { [weak self] in
                        self?.scrollToAnchor(anchor)
                        self?.fadeInIfNeeded()
                    }
                } else {
                    fadeInIfNeeded()
                }
            } else {
                textView.enclosingScrollView?.documentView?.scroll(currentScrollPosition)
            }
        }

        @MainActor
        private func fadeInIfNeeded() {
            guard needsInitialFadeIn, let scrollView = scrollView else { return }
            needsInitialFadeIn = false

            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.2
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                scrollView.animator().alphaValue = 1
            }
        }

        @MainActor
        private func scrollToAnchor(_ anchor: (sourceLine: Int, offsetWithinLine: CGFloat)) {
            guard let textView = textView,
                  let scrollView = scrollView,
                  let textStorage = textView.textStorage,
                  let layoutManager = textView.layoutManager,
                  let textContainer = textView.textContainer else { return }

            // Edge case 1: Document shorter than viewport - skip restore, stay at top
            let contentHeight = textView.bounds.height
            let viewportHeight = scrollView.documentVisibleRect.height
            if contentHeight <= viewportHeight {
                return
            }

            // Find element for source line - early exit on first match
            var targetRange: NSRange?
            var maxLineNum: Int = 0
            let fullRange = NSRange(location: 0, length: textStorage.length)
            textStorage.enumerateAttribute(.sourceLineNumber, in: fullRange, options: []) { value, range, stop in
                if let lineNum = value as? Int {
                    maxLineNum = max(maxLineNum, lineNum)
                    if lineNum >= anchor.sourceLine {
                        targetRange = range
                        stop.pointee = true  // EARLY EXIT - O(1) to O(n) depending on position
                    }
                }
            }

            // Edge case 2: Source line not found - fall back to percentage-based scroll
            guard let range = targetRange else {
                if maxLineNum > 0 {
                    // Fallback: estimate position based on percentage
                    let percentage = CGFloat(anchor.sourceLine) / CGFloat(maxLineNum)
                    let maxScrollY = contentHeight - viewportHeight
                    let targetY = maxScrollY * min(1, percentage)
                    textView.scroll(NSPoint(x: 0, y: targetY))
                }
                return
            }

            // Ensure layout only for the target range, not entire document
            let glyphRange = layoutManager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            layoutManager.ensureLayout(forGlyphRange: glyphRange)

            let lineRect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: textContainer)

            // Apply sub-line offset for pixel-accurate positioning
            // Convert from text container coords back to scroll coords (add inset)
            let inset = textView.textContainerInset
            let targetY = lineRect.origin.y + (lineRect.height * anchor.offsetWithinLine) + inset.height + 1
            textView.scroll(NSPoint(x: 0, y: targetY))
        }
    }
}

/// NSTextView subclass that draws code block backgrounds as continuous rectangles.
/// Used only for PDF export — NSTextBlock.backgroundColor and .backgroundColor both
/// fail to render in NSPrintOperation output.
class PDFTextView: NSTextView {
    var codeBlockRanges: [(NSRange, NSColor)] = []

    override func drawPageBorder(with borderSize: NSSize) {
        let footerY: CGFloat = 20
        let iconSize: CGFloat = 14
        let leftMargin: CGFloat = 62.5

        if let appIcon = NSImage(named: "AppIcon") {
            let iconRect = NSRect(x: leftMargin, y: footerY - iconSize + 2, width: iconSize, height: iconSize)
            appIcon.draw(in: iconRect, from: .zero, operation: .sourceOver, fraction: 0.5)
        }

        let footerText = "Created with markjason"
        let footerAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 8.5, weight: .regular),
            .foregroundColor: NSColor(red: 0.55, green: 0.55, blue: 0.55, alpha: 1)
        ]
        let textPoint = NSPoint(x: leftMargin + iconSize + 4, y: footerY - 10)
        footerText.draw(at: textPoint, withAttributes: footerAttrs)
    }

    override func draw(_ rect: NSRect) {
        guard let layoutManager = self.layoutManager,
              let textContainer = self.textContainer else {
            super.draw(rect)
            return
        }
        for (range, color) in codeBlockRanges {
            let glyphRange = layoutManager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            let boundingRect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: textContainer)
            let bgRect = NSRect(
                x: 0,
                y: boundingRect.origin.y - 6,
                width: textContainer.containerSize.width,
                height: boundingRect.size.height + 12
            )
            color.setFill()
            bgRect.fill()
        }
        super.draw(rect)
    }
}

/// Custom NSTextView subclass with double-click link handling and find highlighting
class DoubleClickTextView: NSTextView {
    func selectAndScroll(to range: NSRange) {
        guard range.location != NSNotFound,
              range.location + range.length <= (textStorage?.length ?? 0) else { return }
        setSelectedRange(range)
        scrollRangeToVisible(range)
    }

    func applyFindHighlights(ranges: [NSRange], currentIndex: Int) {
        guard let layoutManager = layoutManager,
              let textStorage = textStorage else { return }

        let fullRange = NSRange(location: 0, length: textStorage.length)
        layoutManager.removeTemporaryAttribute(.backgroundColor, forCharacterRange: fullRange)

        guard !ranges.isEmpty else { return }

        let baseColor = Theme.warningColor.nsColor.withAlphaComponent(0.22)
        let currentColor = Theme.warningColor.nsColor.withAlphaComponent(0.38)

        for (index, range) in ranges.enumerated() {
            guard range.location != NSNotFound,
                  range.location + range.length <= textStorage.length else { continue }
            let color = (index == currentIndex) ? currentColor : baseColor
            layoutManager.addTemporaryAttribute(.backgroundColor, value: color, forCharacterRange: range)
        }
    }
}

#Preview {
    MarkdownPreviewView(text: """
    # Welcome to markjason

    This is a **Markdown** editor with *syntax highlighting*.

    ## Features

    - Fast and lightweight
    - Dark mode
    - Live preview

    ### Code Example

    ```swift
    let greeting = "Hello, World!"
    print(greeting)
    ```

    Here is some `inline code` in a sentence.

    > This is a blockquote that spans
    > multiple lines of text.

    ---

    [Link to Apple](https://apple.com)

    1. First item
    2. Second item
    3. Third item
    """)
    .frame(width: 600, height: 600)
}
