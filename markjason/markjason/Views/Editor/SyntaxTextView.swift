import SwiftUI
import AppKit

struct SyntaxTextView: NSViewRepresentable {
    @Binding var text: String
    let language: String
    let reloadToken: UUID
    let isEditable: Bool
    let fontSize: CGFloat
    var documentId: UUID?
    var additionalTopInset: CGFloat = 0
    var initialScrollAnchor: (sourceLine: Int, offsetWithinLine: CGFloat)? = nil
    var initialScrollPercentage: CGFloat? = nil
    var externalChangeReview: ExternalChangeInlineReview? = nil

    init(text: Binding<String>, language: String, reloadToken: UUID = UUID(), isEditable: Bool = true, fontSize: CGFloat = AppSettings.defaultEditorFontSize, documentId: UUID? = nil, additionalTopInset: CGFloat = 0, initialScrollAnchor: (sourceLine: Int, offsetWithinLine: CGFloat)? = nil, initialScrollPercentage: CGFloat? = nil, externalChangeReview: ExternalChangeInlineReview? = nil) {
        self._text = text
        self.language = language
        self.reloadToken = reloadToken
        self.isEditable = isEditable
        self.fontSize = fontSize
        self.documentId = documentId
        self.additionalTopInset = additionalTopInset
        self.initialScrollAnchor = initialScrollAnchor
        self.initialScrollPercentage = initialScrollPercentage
        self.externalChangeReview = externalChangeReview
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = true
        scrollView.backgroundColor = Theme.editorBackgroundColor.nsColor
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

        let textView = SyntaxHighlightingTextView(frame: .zero, textContainer: textContainer)
        textView.minSize = NSSize(width: 0, height: 0)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.delegate = context.coordinator

        // Editor settings
        textView.isEditable = isEditable && externalChangeReview == nil
        textView.isSelectable = true
        textView.allowsUndo = true
        textView.isRichText = false
        textView.usesFontPanel = false
        textView.drawsBackground = true
        textView.backgroundColor = Theme.editorBackgroundColor.nsColor
        textView.insertionPointColor = Theme.cursorColor.nsColor
        textView.selectedTextAttributes = [
            .backgroundColor: Theme.selectionColor.nsColor
        ]
        
        // Generous padding - will be dynamically updated based on view width
        textView.textContainerInset = NSSize(width: 80, height: 60 + additionalTopInset)

        // Disable auto-corrections
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticTextCompletionEnabled = false
        textView.isAutomaticLinkDetectionEnabled = false
        
        // UI tests rely on a stable identifier for the editor text view.
        textView.setAccessibilityIdentifier("editorTextView")

        // Disable native find bar (custom SwiftUI find bar is used instead)
        textView.usesFindPanel = false
        textView.usesFindBar = false

        // Set typing attributes to match syntax highlighting font
        textView.editorFontSize = fontSize
        textView.typingAttributes = textView.baseAttributes

        textView.language = language

        // Set initial text (without highlighting to avoid blocking)
        textView.externalChangeReview = externalChangeReview
        textView.setTextWithoutNotification(externalChangeReview?.displayText ?? text)

        scrollView.contentView.postsBoundsChangedNotifications = true
        scrollView.documentView = textView

        // Defer syntax highlighting to allow UI to render first
        DispatchQueue.main.async {
            textView.applyHighlighting()
        }
        context.coordinator.textView = textView
        context.coordinator.scrollView = scrollView

        // Hide scrollView if we need to restore scroll position (prevents flash)
        let needsScrollRestore = initialScrollAnchor != nil
        if needsScrollRestore {
            scrollView.alphaValue = 0
            context.coordinator.needsInitialFadeIn = true
            context.coordinator.initialScrollAnchor = initialScrollAnchor
            context.coordinator.initialScrollPercentage = initialScrollPercentage

            // Schedule guaranteed fade-in with safety timeout
            // This ensures view becomes visible even if scroll restoration fails
            let fadeInWork = DispatchWorkItem { [weak coordinator = context.coordinator] in
                coordinator?.fadeInScrollView()
            }
            context.coordinator.fadeInWorkItem = fadeInWork

            // 0.5s timeout: enough for layout + scroll restoration, short enough to avoid user confusion
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: fadeInWork)
        } else {
            // No scroll restore needed - view is immediately visible
            scrollView.alphaValue = 1
            context.coordinator.needsInitialFadeIn = false
            context.coordinator.initialScrollAnchor = nil
            context.coordinator.initialScrollPercentage = nil
        }

        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? SyntaxHighlightingTextView else { return }
        context.coordinator.parent = self

        if textView.editorFontSize != fontSize {
            textView.editorFontSize = fontSize
            textView.applyHighlighting()
        }

        // Update language if needed
        if textView.language != language {
            textView.language = language
            textView.applyHighlighting()
        }

        let oldReviewId = textView.externalChangeReview?.id
        let newReviewId = externalChangeReview?.id
        if oldReviewId != newReviewId {
            textView.externalChangeReview = externalChangeReview
            textView.isEditable = isEditable && externalChangeReview == nil
            textView.setTextWithoutNotification(externalChangeReview?.displayText ?? text)
            textView.applyHighlighting()
            textView.postAccessibilityValueChanged()
            return
        }

        textView.isEditable = isEditable && externalChangeReview == nil

        // Force refresh after an external reload, even if the editor is "editing".
        if context.coordinator.lastReloadToken != reloadToken {
            context.coordinator.lastReloadToken = reloadToken
            textView.setTextWithoutNotification(externalChangeReview?.displayText ?? text)
            textView.applyHighlighting()
            textView.postAccessibilityValueChanged()
        }

        // Only update text if it's different and not currently being edited (or force update is set)
        let visibleText = externalChangeReview?.displayText ?? text
        let textDiffers = textView.currentText != visibleText
        let shouldUpdate = textDiffers && (!context.coordinator.isEditing || context.coordinator.forceNextUpdate)
        if shouldUpdate {
            textView.setTextWithoutNotification(visibleText)
            textView.applyHighlighting()
            context.coordinator.forceNextUpdate = false
        }
        
        // Update margins based on current width for centered feel
        context.coordinator.updateMarginsForWidth(scrollView.frame.width)

        // Defensive: ensure view is visible if it should be
        // This catches any race conditions where alphaValue got stuck at 0
        if scrollView.alphaValue < 1.0 && !context.coordinator.needsInitialFadeIn {
            scrollView.alphaValue = 1.0
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, NSTextViewDelegate, @unchecked Sendable {
        var parent: SyntaxTextView
        weak var textView: SyntaxHighlightingTextView?
        weak var scrollView: NSScrollView?
        var isEditing = false
        /// Set to true when an external reload is happening - allows text update even if isEditing
        var forceNextUpdate = false
        var lastReloadToken: UUID = UUID()
        /// Flag to trigger fade-in after scroll restoration (prevents flash when switching from Read to Edit)
        var needsInitialFadeIn: Bool = false
        /// Scroll anchor passed from ContentView for scroll restoration
        var initialScrollAnchor: (sourceLine: Int, offsetWithinLine: CGFloat)? = nil
        /// Scroll percentage fallback for scroll restoration
        var initialScrollPercentage: CGFloat? = nil
        /// Cancellable fade-in operation (prevents stale operations if view is recreated)
        var fadeInWorkItem: DispatchWorkItem?
        private var focusObserver: NSObjectProtocol?
        private var scrollCaptureObserver: NSObjectProtocol?
        private var scrollPositionObserver: NSObjectProtocol?
        private var newMarkdownObserver: NSObjectProtocol?
        private var frameObserver: NSObjectProtocol?
        private var findSelectionObserver: NSObjectProtocol?
        private var findHighlightObserver: NSObjectProtocol?
        private var reloadObserver: NSObjectProtocol?

        init(_ parent: SyntaxTextView) {
            self.parent = parent
            super.init()
            setupObservers()
        }

        deinit {
            // Cancel any pending fade-in to prevent operating on deallocated view
            fadeInWorkItem?.cancel()

            if let observer = focusObserver {
                NotificationCenter.default.removeObserver(observer)
            }
            if let observer = scrollCaptureObserver {
                NotificationCenter.default.removeObserver(observer)
            }
            if let observer = newMarkdownObserver {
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
            if let observer = reloadObserver {
                NotificationCenter.default.removeObserver(observer)
            }
            if let observer = scrollPositionObserver {
                NotificationCenter.default.removeObserver(observer)
            }
        }
        
        /// Scroll to a specific line with optional offset within the line
        func scrollToLine(_ lineNumber: Int, offset: CGFloat = 0) {
            guard let textView = textView,
                  let scrollView = scrollView,
                  let layoutManager = textView.layoutManager,
                  let textContainer = textView.textContainer else { return }
            
            let text = textView.string
            var currentLine = 1
            var lineStartIndex = text.startIndex
            
            // Find the start of the target line
            for (index, char) in text.enumerated() {
                if currentLine == lineNumber {
                    lineStartIndex = text.index(text.startIndex, offsetBy: index)
                    break
                }
                if char == "\n" {
                    currentLine += 1
                }
            }
            
            // If we didn't find the line, scroll to end
            if currentLine < lineNumber {
                lineStartIndex = text.endIndex
            }
            
            let charIndex = text.distance(from: text.startIndex, to: lineStartIndex)
            let glyphRange = layoutManager.glyphRange(forCharacterRange: NSRange(location: charIndex, length: 0), actualCharacterRange: nil)
            let lineRect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: textContainer)
            
            // Calculate scroll position with offset
            let visibleHeight = scrollView.contentView.bounds.height
            var scrollY = lineRect.origin.y - (visibleHeight * offset)
            scrollY = max(0, scrollY)
            
            // Apply the scroll
            scrollView.contentView.scroll(to: NSPoint(x: 0, y: scrollY))
            scrollView.reflectScrolledClipView(scrollView.contentView)
        }
        
        func updateMarginsForWidth(_ width: CGFloat) {
            guard let textView = textView else { return }

            // Calculate margins: 15% of width on each side, but ensure max content width of 700
            let targetContentWidth = min(Theme.maxContentWidth, width * 0.75)
            let horizontalMargin = max(60, (width - targetContentWidth) / 2)
            let verticalMargin: CGFloat = 60 + parent.additionalTopInset

            let newInset = NSSize(width: horizontalMargin, height: verticalMargin)
            if textView.textContainerInset != newInset {
                textView.textContainerInset = newInset
            }
        }

        /// Fade in the scroll view - guaranteed to execute even if needsInitialFadeIn is false
        /// This provides self-healing in case of race conditions
        /// Note: All callers are on main queue (via DispatchQueue.main or queue: .main observers)
        func fadeInScrollView() {
            guard let scrollView = scrollView else { return }

            // Cancel any pending fade-in operation
            fadeInWorkItem?.cancel()

            // Already visible - skip animation
            if scrollView.alphaValue >= 1.0 {
                needsInitialFadeIn = false
                return
            }

            // Fade in with animation
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.2
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                scrollView.animator().alphaValue = 1
            } completionHandler: { [weak self] in
                self?.needsInitialFadeIn = false
            }
        }

        private func setupObservers() {
            // Observer for frame changes to update margins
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
            
            // Observer for capturing scroll position before mode switch
            scrollCaptureObserver = NotificationCenter.default.addObserver(
                forName: .captureScrollPosition,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let self = self,
                      let documentId = notification.object as? UUID,
                      documentId == self.parent.documentId,
                      // Only capture if we're switching FROM raw mode
                      let captureMode = notification.userInfo?["captureMode"] as? String,
                      captureMode == "raw",
                      let textView = self.textView,
                      let scrollView = textView.enclosingScrollView,
                      let layoutManager = textView.layoutManager,
                      let textContainer = textView.textContainer else { return }

                let visibleRect = scrollView.documentVisibleRect
                let inset = textView.textContainerInset
                // Convert scroll position to text container coords (subtract inset)
                let topY = max(0, visibleRect.origin.y - inset.height)
                let topPoint = NSPoint(x: 0, y: topY)

                let glyphIndex = layoutManager.glyphIndex(for: topPoint, in: textContainer)
                let charIndex = layoutManager.characterIndexForGlyph(at: glyphIndex)

                let text = textView.string
                let prefix = text.prefix(min(charIndex, text.count))
                let sourceLine = prefix.filter { $0 == "\n" }.count + 1

                // Calculate sub-line offset: find the line boundaries and compute offset
                var lineStart = charIndex
                while lineStart > 0 && (text as NSString).character(at: lineStart - 1) != UInt16(UnicodeScalar("\n").value) {
                    lineStart -= 1
                }
                var lineEnd = charIndex
                while lineEnd < text.count && (text as NSString).character(at: lineEnd) != UInt16(UnicodeScalar("\n").value) {
                    lineEnd += 1
                }

                let lineRange = NSRange(location: lineStart, length: lineEnd - lineStart)
                let glyphRange = layoutManager.glyphRange(forCharacterRange: lineRange, actualCharacterRange: nil)
                let lineRect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: textContainer)

                // Calculate offset within line (0.0 = top, 1.0 = bottom)
                let offsetWithinLine: CGFloat
                if lineRect.height > 0 {
                    offsetWithinLine = min(1, max(0, (topY - lineRect.origin.y) / lineRect.height))
                } else {
                    offsetWithinLine = 0
                }

                if let document = DocumentManager.shared.openDocuments.first(where: { $0.id == documentId }) {
                    // Store percentage as fallback
                    let contentHeight = textView.bounds.height
                    let viewportHeight = visibleRect.height
                    let maxScroll = max(1, contentHeight - viewportHeight)
                    document.scrollPercentage = visibleRect.origin.y / maxScroll
                    
                    document.scrollSourceLine = sourceLine
                    document.scrollAnchor = (sourceLine: sourceLine, offsetWithinLine: offsetWithinLine)
                }
            }

            // Observer for viewport scroll position (for outline panel tracking)
            scrollPositionObserver = NotificationCenter.default.addObserver(
                forName: NSView.boundsDidChangeNotification,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let self = self,
                      let textView = self.textView,
                      let scrollView = textView.enclosingScrollView,
                      notification.object as? NSClipView === scrollView.contentView,
                      let documentId = self.parent.documentId,
                      let layoutManager = textView.layoutManager,
                      let textContainer = textView.textContainer else { return }

                guard scrollView.alphaValue >= 1.0 else { return }  // Suppress during fade-in (mode switch)

                let visibleRect = scrollView.documentVisibleRect
                let inset = textView.textContainerInset
                let topY = max(0, visibleRect.origin.y - inset.height)
                let topPoint = NSPoint(x: 0, y: topY)

                let glyphIndex = layoutManager.glyphIndex(for: topPoint, in: textContainer)
                let charIndex = layoutManager.characterIndexForGlyph(at: glyphIndex)

                let text = textView.string
                let prefix = text.prefix(min(charIndex, text.count))
                let lineNumber = prefix.filter { $0 == "\n" }.count + 1

                if lineNumber == 1 && visibleRect.origin.y > inset.height + 20 {
                    return  // Layout not ready — glyph query returned stale 0
                }

                NotificationCenter.default.post(
                    name: .scrollPositionChanged,
                    object: documentId,
                    userInfo: ["lineNumber": lineNumber]
                )
            }

            // Observer for focusing editor with optional cursor positioning
            focusObserver = NotificationCenter.default.addObserver(
                forName: .focusEditor,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let self = self,
                      let documentId = notification.object as? UUID,
                      documentId == self.parent.documentId,
                      let textView = self.textView,
                      let scrollView = textView.enclosingScrollView else { return }

                let sourceLine = notification.userInfo?["sourceLine"] as? Int
                let offsetWithinLine = notification.userInfo?["offsetWithinLine"] as? CGFloat ?? 0
                let scrollPercentage = notification.userInfo?["scrollPercentage"] as? CGFloat ?? 0
                let placeCursorAtVisibleStart = notification.userInfo?["placeCursorAtVisibleStart"] as? Bool ?? false

                textView.window?.makeFirstResponder(textView)

                // Edge case 1: Document shorter than viewport - skip scroll restore, just fade in
                let contentHeight = textView.bounds.height
                let viewportHeight = scrollView.documentVisibleRect.height
                if contentHeight <= viewportHeight {
                    fadeInWorkItem?.cancel()
                    fadeInScrollView()
                    return
                }

                let maxScrollY = contentHeight - viewportHeight

                // If source line capture failed (line 1 but we're not at top), use percentage fallback
                if let targetLine = sourceLine, targetLine == 1, scrollPercentage > 0.05 {
                    let targetY = maxScrollY * min(1, scrollPercentage)
                    textView.scroll(NSPoint(x: 0, y: targetY))
                    fadeInWorkItem?.cancel()
                    fadeInScrollView()
                    return
                }

                if let targetLine = sourceLine, targetLine > 1 {
                    let text = textView.string
                    let lines = text.components(separatedBy: "\n")

                    // Edge case 2: Target line exceeds document lines - fall back to percentage
                    if targetLine > lines.count {
                        let percentage = CGFloat(targetLine) / CGFloat(max(1, lines.count))
                        let targetY = maxScrollY * min(1, percentage)
                        textView.scroll(NSPoint(x: 0, y: targetY))
                        fadeInWorkItem?.cancel()
                        fadeInScrollView()
                        return
                    }

                    var charPos = 0
                    for i in 0..<min(targetLine - 1, lines.count) {
                        charPos += lines[i].count + 1
                    }

                    // Get the line end for full line range
                    let lineEndPos = charPos + (targetLine <= lines.count ? lines[targetLine - 1].count : 0)

                    if let layoutManager = textView.layoutManager,
                       let textContainer = textView.textContainer {
                        let lineRange = NSRange(location: charPos, length: max(1, lineEndPos - charPos))
                        let glyphRange = layoutManager.glyphRange(forCharacterRange: lineRange, actualCharacterRange: nil)

                        // Ensure layout for just this range (performance optimization)
                        layoutManager.ensureLayout(forGlyphRange: glyphRange)

                        let lineRect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: textContainer)

                        // Apply sub-line offset for pixel-accurate positioning
                        // Convert from text container coords back to scroll coords (add inset)
                        let inset = textView.textContainerInset
                        let targetY = lineRect.origin.y + (lineRect.height * offsetWithinLine) + inset.height + 1
                        textView.scroll(NSPoint(x: 0, y: targetY))

                        if placeCursorAtVisibleStart {
                            textView.setSelectedRange(NSRange(location: charPos, length: 0))
                        }

                        fadeInWorkItem?.cancel()
                        fadeInScrollView()
                    }
                } else {
                    // No scroll restoration needed, just fade in
                    fadeInWorkItem?.cancel()
                    fadeInScrollView()
                }
            }

            // Observer for new markdown file creation
            newMarkdownObserver = NotificationCenter.default.addObserver(
                forName: .newMarkdownCreated,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let self = self,
                      let documentId = notification.object as? UUID,
                      documentId == self.parent.documentId,
                      let textView = self.textView else { return }

                DispatchQueue.main.async {
                    textView.window?.makeFirstResponder(textView)
                    let textLength = textView.string.count
                    textView.setSelectedRange(NSRange(location: textLength, length: 0))
                }
            }

            // Observer for selecting custom find matches
            findSelectionObserver = NotificationCenter.default.addObserver(
                forName: .selectFindMatch,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let self = self,
                      let documentId = notification.object as? UUID,
                      documentId == self.parent.documentId,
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
                      let documentId = notification.object as? UUID,
                      documentId == self.parent.documentId,
                      let textView = self.textView,
                      let rangeValues = notification.userInfo?["ranges"] as? [NSValue] else { return }

                let ranges = rangeValues.map { $0.rangeValue }
                let currentIndex = notification.userInfo?["currentIndex"] as? Int ?? 0
                textView.applyFindHighlights(ranges: ranges, currentIndex: currentIndex)
            }

            // Observer for external file reload - force text update even if editing
            reloadObserver = NotificationCenter.default.addObserver(
                forName: .documentDidReload,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let self = self,
                      let documentId = notification.object as? UUID,
                      documentId == self.parent.documentId else { return }

                self.forceNextUpdate = true

                // Trigger a view update
                if let textView = self.textView {
                    textView.setTextWithoutNotification(self.parent.text)
                    textView.applyHighlighting()
                    textView.postAccessibilityValueChanged()
                    self.forceNextUpdate = false
                }
            }
        }

        func textDidBeginEditing(_ notification: Notification) {
            isEditing = true
        }

        func textDidEndEditing(_ notification: Notification) {
            isEditing = false
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? SyntaxHighlightingTextView else { return }
            guard parent.externalChangeReview == nil else { return }

            let newText = textView.currentText
            if parent.text != newText {
                parent.text = newText
            }

            textView.scheduleHighlighting()
        }

        func textView(_ textView: NSTextView, shouldChangeTextIn affectedCharRange: NSRange, replacementString: String?) -> Bool {
            return parent.isEditable && parent.externalChangeReview == nil
        }
    }
}

class SyntaxHighlightingTextView: NSTextView {
    var language: String = "markdown"
    var externalChangeReview: ExternalChangeInlineReview?
    var editorFontSize: CGFloat = AppSettings.defaultEditorFontSize

    private var highlightWorkItem: DispatchWorkItem?

    // Base attributes with generous line height
    var baseFont: NSFont {
        NSFont(name: "iAWriterMonoS-Regular", size: editorFontSize)
            ?? NSFont.monospacedSystemFont(ofSize: editorFontSize, weight: .regular)
    }

    var boldFont: NSFont {
        NSFont(name: "iAWriterMonoS-Bold", size: editorFontSize)
            ?? NSFont.monospacedSystemFont(ofSize: editorFontSize, weight: .bold)
    }
    static let baseTextColor = NSColor(red: 0.91, green: 0.89, blue: 0.87, alpha: 1) // Warm off-white
    
    static let baseParagraphStyle: NSParagraphStyle = {
        let style = NSMutableParagraphStyle()
        style.lineHeightMultiple = 1.7  // Generous line height for readability
        style.paragraphSpacing = 8
        return style.copy() as! NSParagraphStyle
    }()
    
    var baseAttributes: [NSAttributedString.Key: Any] {
        [
            .font: baseFont,
            .foregroundColor: Self.baseTextColor,
            .paragraphStyle: Self.baseParagraphStyle
        ]
    }

    var currentText: String {
        return textStorage?.string ?? ""
    }

    // MARK: - Markdown Editing Shortcuts
    // ⚠️ IMPORTANT: Do not remove or "simplify" these keyboard shortcuts!
    // They are essential user functionality (Cmd+B = bold, Cmd+I = italic, etc.)
    // This code handles markdown formatting shortcuts at the NSTextView level.
    // The Format menu is disabled in MarkjasonApp.swift to prevent conflicts.
    // See git commits 1f88d63 and 0944b77 for when these were fixed.

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        // CRITICAL: Only handle shortcuts if this view is the actual first responder
        // This prevents hidden/inactive editors from receiving keyboard events
        // when multiple document views are kept alive in a ZStack
        guard self.window?.firstResponder == self else {
            return super.performKeyEquivalent(with: event)
        }

        // Only check the modifiers we care about (ignore capsLock, numericPad, function, etc.)
        // This is critical - without this filter, shortcuts break when capsLock is on.
        let allFlags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        let key = event.charactersIgnoringModifiers?.lowercased() ?? ""

        // Cmd+Shift+I → Toggle File Info (applies to all file types)
        if allFlags == [.command, .shift] && key == "i" {
            NotificationCenter.default.post(name: .toggleFileInfo, object: nil)
            return true
        }

        // Only handle remaining shortcuts for markdown files
        guard language == "markdown" else {
            return super.performKeyEquivalent(with: event)
        }

        // Renamed to 'flags' for remaining markdown shortcuts
        let flags = allFlags

        // ⚠️ CRITICAL: These keyboard shortcuts MUST be handled here.
        // Do not move them to SwiftUI .keyboardShortcut() - they won't work with NSTextView focus.
        
        // Cmd+B → Bold (**text**)
        if flags == .command && key == "b" {
            insertMarkdownSyntax(prefix: "**", suffix: "**")
            return true
        }

        // Cmd+I → Italic (*text*)
        if flags == .command && key == "i" {
            insertMarkdownSyntax(prefix: "*", suffix: "*")
            return true
        }

        // Cmd+L → Link ([text](url))
        if flags == .command && key == "l" {
            insertLinkSyntax()
            return true
        }

        // Cmd+Option+Shift+C → Code Block (```...```)
        if flags == [.command, .option, .shift] && key == "c" {
            insertCodeBlock()
            return true
        }

        // Cmd+Shift+C → Inline Code (`code`)
        if flags == [.command, .shift] && key == "c" {
            insertMarkdownSyntax(prefix: "`", suffix: "`")
            return true
        }

        // Cmd+U → Underline (<u>text</u>)
        if flags == .command && key == "u" {
            insertMarkdownSyntax(prefix: "<u>", suffix: "</u>")
            return true
        }

        // Cmd+Shift+X → Strikethrough (~~text~~)
        if flags == [.command, .shift] && key == "x" {
            insertMarkdownSyntax(prefix: "~~", suffix: "~~")
            return true
        }

        // Ctrl+Down → Jump to next heading
        if flags == .control && event.keyCode == 125 {
            jumpToHeading(direction: .next)
            return true
        }

        // Ctrl+Up → Jump to previous heading
        if flags == .control && event.keyCode == 126 {
            jumpToHeading(direction: .previous)
            return true
        }

        return super.performKeyEquivalent(with: event)
    }

    private enum HeadingDirection { case next, previous }

    private func jumpToHeading(direction: HeadingDirection) {
        guard let headings = DocumentManager.shared.selectedDocument?.headings,
              !headings.isEmpty else { return }

        let cursorLocation = selectedRange().location
        let text = (textStorage?.string ?? "") as NSString
        let prefix = text.substring(to: min(cursorLocation, text.length))
        let currentLine = prefix.components(separatedBy: "\n").count

        let targetHeading: HeadingItem?
        switch direction {
        case .next:
            targetHeading = headings.first { $0.lineNumber > currentLine }
        case .previous:
            targetHeading = headings.last { $0.lineNumber < currentLine }
        }

        guard let heading = targetHeading else { return }

        NotificationCenter.default.post(
            name: .focusEditor,
            object: DocumentManager.shared.selectedDocumentId,
            userInfo: [
                "sourceLine": heading.lineNumber,
                "placeCursorAtVisibleStart": true
            ]
        )
    }

    private func insertMarkdownSyntax(prefix: String, suffix: String) {
        guard let textStorage = self.textStorage else { return }

        let selectedRange = self.selectedRange()
        let selectedText = (textStorage.string as NSString).substring(with: selectedRange)

        undoManager?.beginUndoGrouping()

        if selectedRange.length > 0 {
            let replacement = prefix + selectedText + suffix
            if shouldChangeText(in: selectedRange, replacementString: replacement) {
                textStorage.replaceCharacters(in: selectedRange, with: replacement)
                didChangeText()
                let newCursorPos = selectedRange.location + replacement.count
                setSelectedRange(NSRange(location: newCursorPos, length: 0))
            }
        } else {
            let insertion = prefix + suffix
            if shouldChangeText(in: selectedRange, replacementString: insertion) {
                textStorage.replaceCharacters(in: selectedRange, with: insertion)
                didChangeText()
                let cursorPos = selectedRange.location + prefix.count
                setSelectedRange(NSRange(location: cursorPos, length: 0))
            }
        }

        undoManager?.endUndoGrouping()
        scheduleHighlighting()
    }

    private func insertLinkSyntax() {
        guard let textStorage = self.textStorage else { return }

        let selectedRange = self.selectedRange()
        let selectedText = (textStorage.string as NSString).substring(with: selectedRange)

        undoManager?.beginUndoGrouping()

        if selectedRange.length > 0 {
            let replacement = "[" + selectedText + "]()"
            if shouldChangeText(in: selectedRange, replacementString: replacement) {
                textStorage.replaceCharacters(in: selectedRange, with: replacement)
                didChangeText()
                let cursorPos = selectedRange.location + selectedText.count + 3
                setSelectedRange(NSRange(location: cursorPos, length: 0))
            }
        } else {
            let insertion = "[]()"
            if shouldChangeText(in: selectedRange, replacementString: insertion) {
                textStorage.replaceCharacters(in: selectedRange, with: insertion)
                didChangeText()
                let cursorPos = selectedRange.location + 1
                setSelectedRange(NSRange(location: cursorPos, length: 0))
            }
        }

        undoManager?.endUndoGrouping()
        scheduleHighlighting()
    }

    private func insertCodeBlock() {
        guard let textStorage = self.textStorage else { return }

        let selectedRange = self.selectedRange()
        let text = textStorage.string

        undoManager?.beginUndoGrouping()

        let needsNewlineBefore = selectedRange.location > 0 && 
            !(text as NSString).substring(with: NSRange(location: selectedRange.location - 1, length: 1)).hasSuffix("\n")
        
        var insertion = ""
        if needsNewlineBefore {
            insertion += "\n"
        }
        insertion += "```\n\n```"

        if shouldChangeText(in: selectedRange, replacementString: insertion) {
            textStorage.replaceCharacters(in: selectedRange, with: insertion)
            didChangeText()
            let cursorPos = selectedRange.location + (needsNewlineBefore ? 1 : 0) + 4
            setSelectedRange(NSRange(location: cursorPos, length: 0))
        }

        undoManager?.endUndoGrouping()
        scheduleHighlighting()
    }

    func setTextWithoutNotification(_ newText: String) {
        let selectedRange = self.selectedRange()

        let attributed = NSAttributedString(string: newText, attributes: baseAttributes)

        textStorage?.beginEditing()
        textStorage?.replaceCharacters(in: NSRange(location: 0, length: textStorage?.length ?? 0), with: attributed)
        textStorage?.endEditing()

        let newLocation = min(selectedRange.location, newText.count)
        setSelectedRange(NSRange(location: newLocation, length: 0))
    }

    func postAccessibilityValueChanged() {
        NSAccessibility.post(element: self, notification: .valueChanged)
    }

    func selectAndScroll(to range: NSRange) {
        guard range.location != NSNotFound,
              range.location + range.length <= (textStorage?.length ?? 0) else { return }
        // Don't use setSelectedRange - the system selection background overrides our
        // yellow find highlight. Instead, just scroll to show the match and place
        // the cursor at the start (no selection, so no grey overlay).
        setSelectedRange(NSRange(location: range.location, length: 0))
        scrollRangeToVisible(range)
    }

    func applyFindHighlights(ranges: [NSRange], currentIndex: Int) {
        guard let layoutManager = layoutManager,
              let textStorage = textStorage else { return }

        // Store for re-application after syntax highlighting
        findHighlightRanges = ranges
        findHighlightCurrentIndex = currentIndex

        let fullRange = NSRange(location: 0, length: textStorage.length)
        layoutManager.removeTemporaryAttribute(.backgroundColor, forCharacterRange: fullRange)

        guard !ranges.isEmpty else { return }

        // Saturated yellow for find highlights - visible against dark background
        let highlightYellow = Theme.findHighlightColor.nsColor
        let baseColor = highlightYellow.withAlphaComponent(Theme.findHighlightAlpha)
        let currentColor = highlightYellow.withAlphaComponent(Theme.findCurrentHighlightAlpha)

        for (index, range) in ranges.enumerated() {
            guard range.location != NSNotFound,
                  range.location + range.length <= textStorage.length else { continue }
            let color = (index == currentIndex) ? currentColor : baseColor
            layoutManager.addTemporaryAttribute(.backgroundColor, value: color, forCharacterRange: range)
        }
    }

    func applyExternalChangeReviewStyles() {
        guard let review = externalChangeReview,
              let textStorage = textStorage,
              !review.lineRoles.isEmpty else { return }

        let fullText = textStorage.string as NSString
        var location = 0

        for role in review.lineRoles {
            guard location < fullText.length else { break }

            var lineEnd = location
            while lineEnd < fullText.length && fullText.character(at: lineEnd) != 10 {
                lineEnd += 1
            }

            let includesNewline = lineEnd < fullText.length
            let range = NSRange(
                location: location,
                length: max(0, lineEnd - location + (includesNewline ? 1 : 0))
            )

            switch role {
            case .unchanged:
                break
            case .deleted:
                textStorage.addAttributes([
                    .foregroundColor: Theme.errorColor.nsColor.withAlphaComponent(0.9),
                    .backgroundColor: Theme.errorColor.nsColor.withAlphaComponent(0.16)
                ], range: range)
                applyExternalChangePrefixStyle(in: range)
            case .inserted:
                textStorage.addAttributes([
                    .foregroundColor: Theme.successColor.nsColor.withAlphaComponent(0.95),
                    .backgroundColor: Theme.successColor.nsColor.withAlphaComponent(0.14)
                ], range: range)
                applyExternalChangePrefixStyle(in: range)
            }

            location = range.location + range.length
        }
    }

    private func applyExternalChangePrefixStyle(in lineRange: NSRange) {
        guard let textStorage = textStorage,
              lineRange.length >= 2 else { return }
        textStorage.addAttributes([
            .font: boldFont
        ], range: NSRange(location: lineRange.location, length: 2))
    }

    func scheduleHighlighting() {
        highlightWorkItem?.cancel()

        let workItem = DispatchWorkItem { [weak self] in
            self?.applyHighlighting()
        }

        highlightWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: workItem)
    }

    /// Stored find highlight state for re-application after syntax highlighting
    private var findHighlightRanges: [NSRange] = []
    private var findHighlightCurrentIndex: Int = 0

    func applyHighlighting() {
        guard let textStorage = self.textStorage else { return }

        let text = textStorage.string
        guard !text.isEmpty else {
            self.typingAttributes = baseAttributes
            return
        }

        let selectedRange = self.selectedRange()
        let scrollPosition = enclosingScrollView?.documentVisibleRect.origin ?? .zero

        let highlighted = SyntaxHighlighter.highlight(code: text, language: language, fontSize: editorFontSize)

        textStorage.beginEditing()

        let fullRange = NSRange(location: 0, length: textStorage.length)
        textStorage.setAttributes([:], range: fullRange)

        highlighted.enumerateAttributes(in: NSRange(location: 0, length: highlighted.length), options: []) { attrs, range, _ in
            if range.location + range.length <= textStorage.length {
                // Merge with base paragraph style to preserve line height
                var mergedAttrs = attrs
                mergedAttrs[.paragraphStyle] = Self.baseParagraphStyle
                textStorage.addAttributes(mergedAttrs, range: range)
            }
        }

        textStorage.endEditing()

        self.typingAttributes = baseAttributes

        if selectedRange.location <= text.count {
            setSelectedRange(selectedRange)
        }
        enclosingScrollView?.documentView?.scroll(scrollPosition)

        // Re-apply find highlights that were wiped by syntax highlighting
        if !findHighlightRanges.isEmpty {
            applyFindHighlights(ranges: findHighlightRanges, currentIndex: findHighlightCurrentIndex)
        }

        if externalChangeReview != nil {
            applyExternalChangeReviewStyles()
        }
    }
    
    // MARK: - Smart Paste for JSON
    
    override func paste(_ sender: Any?) {
        // Only intercept paste for JSON documents
        guard language == "json" || language == "jsonc" else {
            super.paste(sender)
            return
        }
        
        // Get clipboard content
        let pasteboard = NSPasteboard.general
        guard let clipboardText = pasteboard.string(forType: .string) else {
            super.paste(sender)
            return
        }
        
        // Try to detect and format JSON
        if let result = JSONPasteHelper.detectAndFormatJSON(text: clipboardText) {
            if result.wasModified {
                // Replace with formatted JSON
                let selectedRange = self.selectedRange()
                if shouldChangeText(in: selectedRange, replacementString: result.formatted) {
                    undoManager?.beginUndoGrouping()
                    textStorage?.replaceCharacters(in: selectedRange, with: result.formatted)
                    didChangeText()
                    undoManager?.endUndoGrouping()
                    scheduleHighlighting()
                    
                    // Show banner notification
                    NotificationCenter.default.post(
                        name: .smartJSONPaste,
                        object: nil,
                        userInfo: ["action": "formatted"]
                    )
                    return
                }
            }
            // Valid JSON but no formatting needed - paste normally
            super.paste(sender)
            return
        }
        
        // Try to repair broken JSON
        if let result = JSONPasteHelper.attemptRepairJSON(text: clipboardText) {
            // Show repair confirmation - paste the repaired JSON
            let selectedRange = self.selectedRange()
            if shouldChangeText(in: selectedRange, replacementString: result.repaired) {
                undoManager?.beginUndoGrouping()
                textStorage?.replaceCharacters(in: selectedRange, with: result.repaired)
                didChangeText()
                undoManager?.endUndoGrouping()
                scheduleHighlighting()
                
                // Show banner notification with repair details
                NotificationCenter.default.post(
                    name: .smartJSONPaste,
                    object: nil,
                    userInfo: [
                        "action": "repaired",
                        "changes": result.changes
                    ]
                )
                return
            }
        }
        
        // Not JSON or couldn't repair - paste normally
        super.paste(sender)
    }
    
    // MARK: - Auto-close quotes for .env files
    
    override func insertText(_ string: Any, replacementRange: NSRange) {
        guard let insertString = string as? String else {
            super.insertText(string, replacementRange: replacementRange)
            return
        }
        
        // Auto-close quotes for env and json files
        if (language == "env" || language == "bash" || language == "json" || language == "jsonc") && 
           (insertString == "\"" || insertString == "'") {
            let selectedRange = self.selectedRange()
            
            // Check if there's selected text to wrap
            if selectedRange.length > 0, let textStorage = self.textStorage {
                let selectedText = (textStorage.string as NSString).substring(with: selectedRange)
                let wrapped = insertString + selectedText + insertString
                
                undoManager?.beginUndoGrouping()
                if shouldChangeText(in: selectedRange, replacementString: wrapped) {
                    textStorage.replaceCharacters(in: selectedRange, with: wrapped)
                    didChangeText()
                    // Select the wrapped content
                    setSelectedRange(NSRange(location: selectedRange.location + 1, length: selectedText.count))
                }
                undoManager?.endUndoGrouping()
                scheduleHighlighting()
                return
            }
            
            // No selection - auto-close and position cursor between quotes
            let pair = insertString + insertString
            super.insertText(pair, replacementRange: replacementRange)
            
            // Move cursor between the quotes
            let newCursorPos = self.selectedRange().location - 1
            setSelectedRange(NSRange(location: newCursorPos, length: 0))
            return
        }
        
        super.insertText(string, replacementRange: replacementRange)
    }
}

#Preview {
    SyntaxTextView(
        text: .constant("# Hello World\n\nThis is a **test**."),
        language: "markdown"
    )
    .frame(width: 500, height: 300)
}
