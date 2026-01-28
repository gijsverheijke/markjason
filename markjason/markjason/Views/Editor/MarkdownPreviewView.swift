import SwiftUI
import AppKit

struct MarkdownPreviewView: View, Equatable {
    let text: String
    var documentId: UUID?
    var initialSourceLine: Int = 0
    var isSelected: Bool = true
    /// Callback when double-clicking to edit. Passes source line number.
    var onDoubleClick: ((Int) -> Void)? = nil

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
                    onDoubleClick: onDoubleClick,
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
    var onDoubleClick: ((Int) -> Void)? = nil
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

        let layoutManager = NSLayoutManager()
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
        textView.onDoubleClick = onDoubleClick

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
        weak var textView: DoubleClickTextView?
        weak var scrollView: NSScrollView?
        var documentId: UUID?
        var initialSourceLine: Int = 0
        var lastMarkdown: String = ""
        var lastRenderedAt: Date?
        var needsInitialFadeIn: Bool = false
        var additionalTopInset: CGFloat = 0
        var renderedText: Binding<String>?
        private var renderTask: Task<Void, Never>?
        private var scrollCaptureObserver: NSObjectProtocol?
        private var frameObserver: NSObjectProtocol?
        private var findSelectionObserver: NSObjectProtocol?
        private var findHighlightObserver: NSObjectProtocol?

        deinit {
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
                      let textView = self.textView,
                      let scrollView = self.scrollView,
                      let layoutManager = textView.layoutManager,
                      let textContainer = textView.textContainer,
                      let textStorage = textView.textStorage else { return }

                let visibleRect = scrollView.documentVisibleRect
                let topPoint = NSPoint(x: textView.textContainerInset.width, y: visibleRect.origin.y + textView.textContainerInset.height)
                let glyphIndex = layoutManager.glyphIndex(for: topPoint, in: textContainer)
                let charIndex = layoutManager.characterIndexForGlyph(at: glyphIndex)

                var sourceLine = 1
                if charIndex < textStorage.length {
                    if let lineNum = textStorage.attribute(.sourceLineNumber, at: charIndex, effectiveRange: nil) as? Int {
                        sourceLine = lineNum
                    }
                }

                if let document = DocumentManager.shared.openDocuments.first(where: { $0.id == docId }) {
                    document.scrollSourceLine = sourceLine
                }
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
                textView.applyFindHighlights(ranges: ranges, currentIndex: currentIndex)
            }
        }

        func scheduleRender(markdown: String, restoreScroll: Bool) {
            lastMarkdown = markdown

            renderTask?.cancel()

            renderTask = Task { [weak self] in
                // Small yield to let tab switch complete first
                try? await Task.sleep(nanoseconds: 10_000_000)  // 10ms
                
                guard !Task.isCancelled else { return }
                
                // Heavy rendering happens OFF main thread
                let rendered = MarkdownRenderer.shared.render(markdown)
                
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
                let targetLine: Int
                if let docId = documentId,
                   let document = DocumentManager.shared.openDocuments.first(where: { $0.id == docId }) {
                    targetLine = document.scrollSourceLine
                } else {
                    targetLine = initialSourceLine
                }

                if targetLine > 1 {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
                        self?.scrollToSourceLine(targetLine)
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
        private func scrollToSourceLine(_ targetLine: Int) {
            guard let textView = textView,
                  let textStorage = textView.textStorage,
                  let layoutManager = textView.layoutManager,
                  let textContainer = textView.textContainer else { return }

            var foundCharIndex: Int? = nil
            textStorage.enumerateAttribute(.sourceLineNumber, in: NSRange(location: 0, length: textStorage.length), options: []) { value, range, stop in
                if let lineNum = value as? Int, lineNum >= targetLine {
                    foundCharIndex = range.location
                    stop.pointee = true
                }
            }

            if let charIndex = foundCharIndex {
                let glyphRange = layoutManager.glyphRange(forCharacterRange: NSRange(location: charIndex, length: 1), actualCharacterRange: nil)
                let lineRect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: textContainer)
                let scrollPoint = NSPoint(x: 0, y: lineRect.origin.y)
                textView.scroll(scrollPoint)
            }
        }
    }
}

/// Custom NSTextView that detects double-clicks to switch to edit mode
class DoubleClickTextView: NSTextView {
    var onDoubleClick: ((Int) -> Void)?
    private let textFinder = NSTextFinder()

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 {
            var sourceLine = 1
            if let scrollView = enclosingScrollView,
               let layoutManager = self.layoutManager,
               let textContainer = self.textContainer,
               let textStorage = self.textStorage {
                let visibleRect = scrollView.documentVisibleRect
                let topPoint = NSPoint(x: textContainerInset.width, y: visibleRect.origin.y + textContainerInset.height)
                let glyphIndex = layoutManager.glyphIndex(for: topPoint, in: textContainer)
                let charIndex = layoutManager.characterIndexForGlyph(at: glyphIndex)

                if charIndex < textStorage.length {
                    if let lineNum = textStorage.attribute(.sourceLineNumber, at: charIndex, effectiveRange: nil) as? Int {
                        sourceLine = lineNum
                    }
                }
            }

            onDoubleClick?(sourceLine)
        } else {
            super.mouseDown(with: event)
        }
    }

    func configureFindBar(container: NSScrollView) {
        textFinder.client = self
        textFinder.findBarContainer = container
        textFinder.isIncrementalSearchingEnabled = true
    }

    func showFindBar() {
        textFinder.performAction(.showFindInterface)
    }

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
