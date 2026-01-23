import SwiftUI
import AppKit

struct SyntaxTextView: NSViewRepresentable {
    @Binding var text: String
    let language: String
    let isEditable: Bool
    var documentId: UUID?

    init(text: Binding<String>, language: String, isEditable: Bool = true, documentId: UUID? = nil) {
        self._text = text
        self.language = language
        self.isEditable = isEditable
        self.documentId = documentId
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = true
        scrollView.backgroundColor = Theme.editorBackgroundColor.nsColor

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
        textView.isEditable = isEditable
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
        textView.textContainerInset = NSSize(width: 16, height: 16)

        // Disable auto-corrections
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticTextCompletionEnabled = false
        textView.isAutomaticLinkDetectionEnabled = false

        // Set typing attributes to match syntax highlighting font
        // This ensures text appears in the correct font immediately while typing
        textView.typingAttributes = SyntaxHighlightingTextView.baseAttributes

        textView.language = language

        // Set initial text
        textView.setTextWithoutNotification(text)
        textView.applyHighlighting()

        scrollView.documentView = textView
        context.coordinator.textView = textView

        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? SyntaxHighlightingTextView else { return }

        // Update language if needed
        if textView.language != language {
            textView.language = language
            textView.applyHighlighting()
        }

        // Only update text if it's different and not currently being edited
        if textView.currentText != text && !context.coordinator.isEditing {
            textView.setTextWithoutNotification(text)
            textView.applyHighlighting()
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, NSTextViewDelegate {
        var parent: SyntaxTextView
        weak var textView: SyntaxHighlightingTextView?
        var isEditing = false
        private var focusObserver: NSObjectProtocol?
        private var scrollCaptureObserver: NSObjectProtocol?
        private var newMarkdownObserver: NSObjectProtocol?

        init(_ parent: SyntaxTextView) {
            self.parent = parent
            super.init()
            setupObservers()
        }

        deinit {
            if let observer = focusObserver {
                NotificationCenter.default.removeObserver(observer)
            }
            if let observer = scrollCaptureObserver {
                NotificationCenter.default.removeObserver(observer)
            }
            if let observer = newMarkdownObserver {
                NotificationCenter.default.removeObserver(observer)
            }
        }

        private func setupObservers() {
            // Observer for capturing scroll position before mode switch
            scrollCaptureObserver = NotificationCenter.default.addObserver(
                forName: .captureScrollPosition,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let self = self,
                      let documentId = notification.object as? UUID,
                      documentId == self.parent.documentId,
                      let textView = self.textView,
                      let scrollView = textView.enclosingScrollView,
                      let layoutManager = textView.layoutManager,
                      let textContainer = textView.textContainer else { return }

                // Find the character at the top of the visible area
                let visibleRect = scrollView.documentVisibleRect
                let topPoint = NSPoint(x: textView.textContainerInset.width, y: visibleRect.origin.y + textView.textContainerInset.height)
                let glyphIndex = layoutManager.glyphIndex(for: topPoint, in: textContainer)
                let charIndex = layoutManager.characterIndexForGlyph(at: glyphIndex)

                // Count newlines before charIndex to get source line number
                let text = textView.string
                let prefix = text.prefix(min(charIndex, text.count))
                let sourceLine = prefix.filter { $0 == "\n" }.count + 1  // 1-based line number

                // Store on document via DocumentManager
                if let document = DocumentManager.shared.openDocuments.first(where: { $0.id == documentId }) {
                    document.scrollSourceLine = sourceLine
                }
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
                      let textView = self.textView else { return }

                // Get source line and options from userInfo
                let sourceLine = notification.userInfo?["sourceLine"] as? Int
                let placeCursorAtVisibleStart = notification.userInfo?["placeCursorAtVisibleStart"] as? Bool ?? false

                // Make the text view first responder and restore scroll position by line
                DispatchQueue.main.async {
                    textView.window?.makeFirstResponder(textView)

                    // Restore scroll position by source line number
                    if let targetLine = sourceLine, targetLine > 0 {
                        let text = textView.string
                        let lines = text.components(separatedBy: "\n")

                        // Find character position of target line (1-based)
                        var charPos = 0
                        for i in 0..<min(targetLine - 1, lines.count) {
                            charPos += lines[i].count + 1 // +1 for newline
                        }

                        // Get rect for this position and scroll to it
                        if let layoutManager = textView.layoutManager,
                           let textContainer = textView.textContainer {
                            let glyphRange = layoutManager.glyphRange(forCharacterRange: NSRange(location: charPos, length: 1), actualCharacterRange: nil)
                            let lineRect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: textContainer)

                            // Scroll so the line is at the top
                            let scrollPoint = NSPoint(x: 0, y: lineRect.origin.y)
                            textView.scroll(scrollPoint)

                            // Place cursor at start of this line if requested
                            if placeCursorAtVisibleStart {
                                textView.setSelectedRange(NSRange(location: charPos, length: 0))
                            }
                        }
                    }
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

                // Make first responder and position cursor at character 2 (after "# ")
                DispatchQueue.main.async {
                    textView.window?.makeFirstResponder(textView)
                    // Position cursor at the end (after "# ")
                    let textLength = textView.string.count
                    textView.setSelectedRange(NSRange(location: textLength, length: 0))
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

            // Update the binding
            let newText = textView.currentText
            if parent.text != newText {
                parent.text = newText
            }

            // Schedule highlighting
            textView.scheduleHighlighting()
        }

        func textView(_ textView: NSTextView, shouldChangeTextIn affectedCharRange: NSRange, replacementString: String?) -> Bool {
            return parent.isEditable
        }
    }
}

class SyntaxHighlightingTextView: NSTextView {
    var language: String = "markdown"

    private var highlightWorkItem: DispatchWorkItem?

    // Base attributes that match the typing attributes and syntax highlighter
    static let baseFont = NSFont.monospacedSystemFont(ofSize: 14, weight: .regular)
    static let baseTextColor = NSColor(red: 0.88, green: 0.88, blue: 0.88, alpha: 1)
    static let baseAttributes: [NSAttributedString.Key: Any] = [
        .font: baseFont,
        .foregroundColor: baseTextColor
    ]

    // Get the current plain text without triggering any updates
    var currentText: String {
        return textStorage?.string ?? ""
    }

    // MARK: - Markdown Editing Shortcuts

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        // Only handle markdown shortcuts for markdown files
        guard language == "markdown" else {
            return super.performKeyEquivalent(with: event)
        }

        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let key = event.charactersIgnoringModifiers?.lowercased() ?? ""

        // Cmd+B → Bold
        if flags == .command && key == "b" {
            insertMarkdownSyntax(prefix: "**", suffix: "**")
            return true
        }

        // Cmd+I → Italic
        if flags == .command && key == "i" {
            insertMarkdownSyntax(prefix: "*", suffix: "*")
            return true
        }

        // Cmd+K → Link
        if flags == .command && key == "k" {
            insertLinkSyntax()
            return true
        }

        // Cmd+Shift+K → Inline Code
        if flags == [.command, .shift] && key == "k" {
            insertMarkdownSyntax(prefix: "`", suffix: "`")
            return true
        }

        // Cmd+Shift+C → Code Block
        if flags == [.command, .shift] && key == "c" {
            insertCodeBlock()
            return true
        }

        return super.performKeyEquivalent(with: event)
    }

    /// Wraps selection with prefix/suffix, or inserts with cursor in middle if no selection
    private func insertMarkdownSyntax(prefix: String, suffix: String) {
        guard let textStorage = self.textStorage else { return }

        let selectedRange = self.selectedRange()
        let selectedText = (textStorage.string as NSString).substring(with: selectedRange)

        undoManager?.beginUndoGrouping()

        if selectedRange.length > 0 {
            // Wrap selection: **selected**
            let replacement = prefix + selectedText + suffix
            if shouldChangeText(in: selectedRange, replacementString: replacement) {
                textStorage.replaceCharacters(in: selectedRange, with: replacement)
                didChangeText()
                // Position cursor after the wrapped text
                let newCursorPos = selectedRange.location + replacement.count
                setSelectedRange(NSRange(location: newCursorPos, length: 0))
            }
        } else {
            // No selection: insert **|** with cursor in middle
            let insertion = prefix + suffix
            if shouldChangeText(in: selectedRange, replacementString: insertion) {
                textStorage.replaceCharacters(in: selectedRange, with: insertion)
                didChangeText()
                // Position cursor between prefix and suffix
                let cursorPos = selectedRange.location + prefix.count
                setSelectedRange(NSRange(location: cursorPos, length: 0))
            }
        }

        undoManager?.endUndoGrouping()
        scheduleHighlighting()
    }

    /// Inserts link syntax: [selection](|) or [](|)
    private func insertLinkSyntax() {
        guard let textStorage = self.textStorage else { return }

        let selectedRange = self.selectedRange()
        let selectedText = (textStorage.string as NSString).substring(with: selectedRange)

        undoManager?.beginUndoGrouping()

        if selectedRange.length > 0 {
            // Wrap selection as link text: [selection](|)
            let replacement = "[" + selectedText + "]()"
            if shouldChangeText(in: selectedRange, replacementString: replacement) {
                textStorage.replaceCharacters(in: selectedRange, with: replacement)
                didChangeText()
                // Position cursor inside the parentheses for URL entry
                let cursorPos = selectedRange.location + selectedText.count + 3 // after "[text]("
                setSelectedRange(NSRange(location: cursorPos, length: 0))
            }
        } else {
            // No selection: insert [](|) with cursor in URL position
            let insertion = "[]()"
            if shouldChangeText(in: selectedRange, replacementString: insertion) {
                textStorage.replaceCharacters(in: selectedRange, with: insertion)
                didChangeText()
                // Position cursor inside brackets for link text
                let cursorPos = selectedRange.location + 1 // after "["
                setSelectedRange(NSRange(location: cursorPos, length: 0))
            }
        }

        undoManager?.endUndoGrouping()
        scheduleHighlighting()
    }

    /// Inserts a fenced code block with cursor inside
    private func insertCodeBlock() {
        guard let textStorage = self.textStorage else { return }

        let selectedRange = self.selectedRange()
        let text = textStorage.string

        undoManager?.beginUndoGrouping()

        // Determine if we need newlines before/after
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
            // Position cursor on the empty line inside the code block
            let cursorPos = selectedRange.location + (needsNewlineBefore ? 1 : 0) + 4 // after "```\n"
            setSelectedRange(NSRange(location: cursorPos, length: 0))
        }

        undoManager?.endUndoGrouping()
        scheduleHighlighting()
    }

    // Set text without triggering delegate notifications
    func setTextWithoutNotification(_ newText: String) {
        let selectedRange = self.selectedRange()

        // Create attributed string with base font/color so text displays correctly immediately
        let attributed = NSAttributedString(string: newText, attributes: Self.baseAttributes)

        // Clear and set new text with attributes
        textStorage?.beginEditing()
        textStorage?.replaceCharacters(in: NSRange(location: 0, length: textStorage?.length ?? 0), with: attributed)
        textStorage?.endEditing()

        // Restore cursor position
        let newLocation = min(selectedRange.location, newText.count)
        setSelectedRange(NSRange(location: newLocation, length: 0))
    }

    func scheduleHighlighting() {
        highlightWorkItem?.cancel()

        let workItem = DispatchWorkItem { [weak self] in
            self?.applyHighlighting()
        }

        highlightWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: workItem)
    }

    func applyHighlighting() {
        guard let textStorage = self.textStorage else { return }

        let text = textStorage.string
        guard !text.isEmpty else {
            // Even for empty text, ensure typing attributes are set
            self.typingAttributes = Self.baseAttributes
            return
        }

        // Save state
        let selectedRange = self.selectedRange()
        let scrollPosition = enclosingScrollView?.documentVisibleRect.origin ?? .zero

        // Get highlighted attributed string from shared highlighter
        let highlighted = SyntaxHighlighter.shared.highlight(code: text, language: language)

        // Apply highlighting
        textStorage.beginEditing()

        let fullRange = NSRange(location: 0, length: textStorage.length)
        textStorage.setAttributes([:], range: fullRange)

        highlighted.enumerateAttributes(in: NSRange(location: 0, length: highlighted.length), options: []) { attrs, range, _ in
            if range.location + range.length <= textStorage.length {
                textStorage.addAttributes(attrs, range: range)
            }
        }

        textStorage.endEditing()

        // Ensure typing attributes remain consistent after highlighting
        self.typingAttributes = Self.baseAttributes

        // Restore state
        if selectedRange.location <= text.count {
            setSelectedRange(selectedRange)
        }
        enclosingScrollView?.documentView?.scroll(scrollPosition)
    }
}

#Preview {
    SyntaxTextView(
        text: .constant("# Hello World\n\nThis is a **test**."),
        language: "markdown"
    )
    .frame(width: 500, height: 300)
}
