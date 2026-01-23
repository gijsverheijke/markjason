import SwiftUI
import AppKit

/// Obsidian-style Live Preview editor for Markdown.
/// Shows rendered markdown for most content, but reveals raw syntax around the cursor.
struct LivePreviewTextView: NSViewRepresentable {
    @Binding var text: String
    let language: String
    let isEditable: Bool

    init(text: Binding<String>, language: String, isEditable: Bool = true) {
        self._text = text
        self.language = language
        self.isEditable = isEditable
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

        let textView = LivePreviewNSTextView(frame: .zero, textContainer: textContainer)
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

        textView.language = language

        // Set initial text and apply live preview
        textView.setTextWithoutNotification(text)
        textView.applyLivePreview()

        scrollView.documentView = textView
        context.coordinator.textView = textView

        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? LivePreviewNSTextView else { return }

        // Update language if needed
        if textView.language != language {
            textView.language = language
            textView.applyLivePreview()
        }

        // Only update text if it's different and not currently being edited
        if textView.currentText != text && !context.coordinator.isEditing {
            textView.setTextWithoutNotification(text)
            textView.applyLivePreview()
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, NSTextViewDelegate {
        var parent: LivePreviewTextView
        weak var textView: LivePreviewNSTextView?
        var isEditing = false

        init(_ parent: LivePreviewTextView) {
            self.parent = parent
        }

        func textDidBeginEditing(_ notification: Notification) {
            isEditing = true
        }

        func textDidEndEditing(_ notification: Notification) {
            isEditing = false
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? LivePreviewNSTextView else { return }

            // Update the binding
            let newText = textView.currentText
            if parent.text != newText {
                parent.text = newText
            }

            // Schedule live preview update
            textView.scheduleLivePreviewUpdate()
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            guard let textView = notification.object as? LivePreviewNSTextView else { return }

            // Update live preview when cursor moves
            textView.scheduleLivePreviewUpdate()
        }

        func textView(_ textView: NSTextView, shouldChangeTextIn affectedCharRange: NSRange, replacementString: String?) -> Bool {
            return parent.isEditable
        }
    }
}

// MARK: - Live Preview NSTextView

class LivePreviewNSTextView: NSTextView {
    var language: String = "markdown"

    private var livePreviewWorkItem: DispatchWorkItem?
    private var currentCursorBlockRange: NSRange?

    // MARK: - Cached Resources (static to avoid per-instance allocation)

    private static let cachedBaseFont = NSFont.systemFont(ofSize: 14, weight: .regular)
    private static let cachedMonoFont = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
    private static let cachedBoldFont = NSFont.systemFont(ofSize: 14, weight: .bold)
    private static let cachedItalicFont: NSFont = {
        NSFontManager.shared.font(
            withFamily: NSFont.systemFont(ofSize: 14).familyName ?? "System",
            traits: .italicFontMask,
            weight: 5,
            size: 14
        ) ?? NSFont.systemFont(ofSize: 14)
    }()

    var currentText: String {
        textStorage?.string ?? ""
    }

    func setTextWithoutNotification(_ newText: String) {
        let selectedRange = self.selectedRange()

        textStorage?.beginEditing()
        textStorage?.replaceCharacters(in: NSRange(location: 0, length: textStorage?.length ?? 0), with: newText)
        textStorage?.endEditing()

        let newLocation = min(selectedRange.location, newText.count)
        setSelectedRange(NSRange(location: newLocation, length: 0))
    }

    func scheduleLivePreviewUpdate() {
        livePreviewWorkItem?.cancel()

        let workItem = DispatchWorkItem { [weak self] in
            self?.applyLivePreview()
        }

        livePreviewWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05, execute: workItem)
    }

    func applyLivePreview() {
        guard let textStorage = self.textStorage else { return }

        let text = textStorage.string
        guard !text.isEmpty else { return }

        let selectedRange = self.selectedRange()
        let scrollPosition = enclosingScrollView?.documentVisibleRect.origin ?? .zero

        let cursorPosition = selectedRange.location
        let cursorBlockRange = LivePreviewRenderer.shared.findBlockRange(cursorPosition: cursorPosition, in: text)
        currentCursorBlockRange = cursorBlockRange

        textStorage.beginEditing()

        let fullRange = NSRange(location: 0, length: textStorage.length)
        textStorage.setAttributes([
            .font: Self.cachedBaseFont,
            .foregroundColor: Colors.text
        ], range: fullRange)

        let blocks = LivePreviewRenderer.shared.parseBlocks(in: text)

        for block in blocks {
            guard block.range.location + block.range.length <= textStorage.length else { continue }

            let isCursorBlock = rangesOverlap(block.range, cursorBlockRange) ||
                               (selectedRange.length > 0 && rangesOverlap(block.range, selectedRange))

            if isCursorBlock {
                applySyntaxHighlighting(to: block.range, in: textStorage)
            } else {
                applyRenderedFormatting(block: block, in: textStorage, text: text)
            }
        }

        textStorage.endEditing()

        if selectedRange.location <= text.count {
            setSelectedRange(selectedRange)
        }
        enclosingScrollView?.documentView?.scroll(scrollPosition)
    }

    // MARK: - Syntax Highlighting (for cursor block)

    private func applySyntaxHighlighting(to range: NSRange, in textStorage: NSTextStorage) {
        let text = textStorage.string
        let nsText = text as NSString
        let blockText = nsText.substring(with: range)

        // Use the existing syntax highlighter for raw mode
        let highlighted = SyntaxHighlighter.shared.highlightMarkdown(blockText)

        // Apply the attributes from the highlighted version
        highlighted.enumerateAttributes(in: NSRange(location: 0, length: highlighted.length), options: []) { attrs, attrRange, _ in
            let adjustedRange = NSRange(location: range.location + attrRange.location, length: attrRange.length)
            if adjustedRange.location + adjustedRange.length <= textStorage.length {
                textStorage.addAttributes(attrs, range: adjustedRange)
            }
        }
    }

    // MARK: - Rendered Formatting (for non-cursor blocks)

    private func applyRenderedFormatting(block: LivePreviewRenderer.BlockInfo, in textStorage: NSTextStorage, text: String) {
        let nsText = text as NSString

        switch block.type {
        case .heading:
            formatHeading(at: block.range, level: block.level, in: textStorage, text: nsText)
        case .blockquote:
            formatBlockquote(at: block.range, in: textStorage, text: nsText)
        case .codeBlock:
            formatCodeBlock(at: block.range, in: textStorage, text: nsText)
        case .listItem:
            formatListBlock(at: block.range, in: textStorage, text: nsText)
        case .paragraph:
            formatParagraph(at: block.range, in: textStorage, text: nsText)
        case .thematicBreak:
            formatThematicBreak(at: block.range, in: textStorage)
        case .unknown:
            break
        }
    }

    // MARK: - Pre-compiled Regex (static to avoid recompilation)

    private static let headingPrefixRegex = try! NSRegularExpression(pattern: #"^(#{1,6})\s+"#)
    private static let unorderedListRegex = try! NSRegularExpression(pattern: #"^(\s*)([-*+])\s+"#)
    private static let orderedListRegex = try! NSRegularExpression(pattern: #"^(\s*)(\d+\.)\s+"#)
    private static let inlineCodeRegex = try! NSRegularExpression(pattern: #"`([^`]+)`"#)
    private static let boldAsteriskRegex = try! NSRegularExpression(pattern: #"\*\*([^*]+)\*\*"#)
    private static let boldUnderscoreRegex = try! NSRegularExpression(pattern: #"__([^_]+)__"#)
    private static let italicAsteriskRegex = try! NSRegularExpression(pattern: #"(?<!\*)\*([^*]+)\*(?!\*)"#)
    private static let italicUnderscoreRegex = try! NSRegularExpression(pattern: #"(?<!_)_([^_]+)_(?!_)"#)
    private static let linkRegex = try! NSRegularExpression(pattern: #"\[([^\]]+)\]\(([^)]+)\)"#)

    // Cached heading fonts
    private static let headingFonts: [Int: NSFont] = [
        1: NSFont.systemFont(ofSize: 28, weight: .bold),
        2: NSFont.systemFont(ofSize: 24, weight: .bold),
        3: NSFont.systemFont(ofSize: 20, weight: .semibold),
        4: NSFont.systemFont(ofSize: 18, weight: .semibold),
        5: NSFont.systemFont(ofSize: 16, weight: .medium),
        6: NSFont.systemFont(ofSize: 14, weight: .medium)
    ]

    private static let hiddenAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 1),
        .foregroundColor: NSColor.clear
    ]

    // MARK: - Heading Formatting

    private func formatHeading(at range: NSRange, level: Int, in textStorage: NSTextStorage, text: NSString) {
        let blockText = text.substring(with: range)

        guard let match = Self.headingPrefixRegex.firstMatch(in: blockText, range: NSRange(location: 0, length: blockText.count)) else {
            return
        }

        let headingFont = Self.headingFonts[level] ?? Self.headingFonts[6]!

        let hashRange = NSRange(location: range.location, length: match.range.length)
        textStorage.addAttributes(Self.hiddenAttrs, range: hashRange)

        let contentStart = range.location + match.range.length
        let contentLength = range.length - match.range.length
        if contentLength > 0 && contentStart + contentLength <= textStorage.length {
            let contentRange = NSRange(location: contentStart, length: contentLength)
            textStorage.addAttributes([
                .font: headingFont,
                .foregroundColor: Colors.heading
            ], range: contentRange)

            formatInlineElements(at: contentRange, in: textStorage, text: text)
        }
    }

    // MARK: - Blockquote Formatting

    private func formatBlockquote(at range: NSRange, in textStorage: NSTextStorage, text: NSString) {
        let blockText = text.substring(with: range)
        let lines = blockText.components(separatedBy: "\n")
        var lineStart = range.location

        for line in lines {
            let lineRange = NSRange(location: lineStart, length: line.count)
            guard lineRange.location + lineRange.length <= textStorage.length else { break }

            if line.hasPrefix("> ") {
                let prefixRange = NSRange(location: lineStart, length: min(2, line.count))
                textStorage.addAttributes(Self.hiddenAttrs, range: prefixRange)

                if line.count > 2 {
                    let contentRange = NSRange(location: lineStart + 2, length: line.count - 2)
                    textStorage.addAttribute(.foregroundColor, value: Colors.blockquote, range: contentRange)
                }
            }

            lineStart += line.count + 1
        }
    }

    // MARK: - Code Block Formatting

    private func formatCodeBlock(at range: NSRange, in textStorage: NSTextStorage, text: NSString) {
        textStorage.addAttributes([
            .font: Self.cachedMonoFont,
            .foregroundColor: Colors.code,
            .backgroundColor: Colors.codeBackground
        ], range: range)
    }

    // MARK: - List Formatting

    private func formatListBlock(at range: NSRange, in textStorage: NSTextStorage, text: NSString) {
        let blockText = text.substring(with: range)
        let lines = blockText.components(separatedBy: "\n")
        var lineStart = range.location

        for line in lines {
            let lineRange = NSRange(location: lineStart, length: line.count)
            guard lineRange.location + lineRange.length <= textStorage.length else { break }

            formatListItem(line, at: lineRange, in: textStorage, text: text)
            lineStart += line.count + 1
        }
    }

    private func formatListItem(_ line: String, at range: NSRange, in textStorage: NSTextStorage, text: NSString) {
        if let match = Self.unorderedListRegex.firstMatch(in: line, range: NSRange(location: 0, length: line.count)) {
            let prefixRange = NSRange(location: range.location, length: match.range.length)
            textStorage.addAttribute(.foregroundColor, value: Colors.listBullet, range: prefixRange)

            let contentStart = range.location + match.range.length
            let contentLength = range.length - match.range.length
            if contentLength > 0 {
                formatInlineElements(at: NSRange(location: contentStart, length: contentLength), in: textStorage, text: text)
            }
            return
        }

        if let match = Self.orderedListRegex.firstMatch(in: line, range: NSRange(location: 0, length: line.count)) {
            let prefixRange = NSRange(location: range.location, length: match.range.length)
            textStorage.addAttribute(.foregroundColor, value: Colors.listBullet, range: prefixRange)

            let contentStart = range.location + match.range.length
            let contentLength = range.length - match.range.length
            if contentLength > 0 {
                formatInlineElements(at: NSRange(location: contentStart, length: contentLength), in: textStorage, text: text)
            }
        }
    }

    // MARK: - Paragraph Formatting

    private func formatParagraph(at range: NSRange, in textStorage: NSTextStorage, text: NSString) {
        formatInlineElements(at: range, in: textStorage, text: text)
    }

    // MARK: - Thematic Break Formatting

    private func formatThematicBreak(at range: NSRange, in textStorage: NSTextStorage) {
        textStorage.addAttribute(.foregroundColor, value: Colors.divider, range: range)
    }

    // MARK: - Inline Element Formatting

    private func formatInlineElements(at range: NSRange, in textStorage: NSTextStorage, text: NSString) {
        formatInlineCode(at: range, in: textStorage, text: text)
        formatBold(at: range, in: textStorage, text: text)
        formatItalic(at: range, in: textStorage, text: text)
        formatLinks(at: range, in: textStorage, text: text)
    }

    private func formatInlineCode(at range: NSRange, in textStorage: NSTextStorage, text: NSString) {
        let searchText = text.substring(with: range)
        let matches = Self.inlineCodeRegex.matches(in: searchText, range: NSRange(location: 0, length: searchText.count))

        for match in matches {
            let fullMatchRange = NSRange(location: range.location + match.range.location, length: match.range.length)
            let contentRange = NSRange(location: range.location + match.range(at: 1).location, length: match.range(at: 1).length)

            guard fullMatchRange.location + fullMatchRange.length <= textStorage.length else { continue }

            let openBacktick = NSRange(location: fullMatchRange.location, length: 1)
            let closeBacktick = NSRange(location: fullMatchRange.location + fullMatchRange.length - 1, length: 1)

            textStorage.addAttributes(Self.hiddenAttrs, range: openBacktick)
            textStorage.addAttributes(Self.hiddenAttrs, range: closeBacktick)

            textStorage.addAttributes([
                .font: Self.cachedMonoFont,
                .foregroundColor: Colors.code,
                .backgroundColor: Colors.codeBackground
            ], range: contentRange)
        }
    }

    private func formatBold(at range: NSRange, in textStorage: NSTextStorage, text: NSString) {
        let regexes = [Self.boldAsteriskRegex, Self.boldUnderscoreRegex]

        for regex in regexes {
            let searchText = text.substring(with: range)
            let matches = regex.matches(in: searchText, range: NSRange(location: 0, length: searchText.count))

            for match in matches {
                let fullMatchRange = NSRange(location: range.location + match.range.location, length: match.range.length)
                let contentRange = NSRange(location: range.location + match.range(at: 1).location, length: match.range(at: 1).length)

                guard fullMatchRange.location + fullMatchRange.length <= textStorage.length else { continue }

                let openMarker = NSRange(location: fullMatchRange.location, length: 2)
                let closeMarker = NSRange(location: fullMatchRange.location + fullMatchRange.length - 2, length: 2)

                textStorage.addAttributes(Self.hiddenAttrs, range: openMarker)
                textStorage.addAttributes(Self.hiddenAttrs, range: closeMarker)
                textStorage.addAttribute(.font, value: Self.cachedBoldFont, range: contentRange)
            }
        }
    }

    private func formatItalic(at range: NSRange, in textStorage: NSTextStorage, text: NSString) {
        let regexes = [Self.italicAsteriskRegex, Self.italicUnderscoreRegex]

        for regex in regexes {
            let searchText = text.substring(with: range)
            let matches = regex.matches(in: searchText, range: NSRange(location: 0, length: searchText.count))

            for match in matches {
                let fullMatchRange = NSRange(location: range.location + match.range.location, length: match.range.length)
                let contentRange = NSRange(location: range.location + match.range(at: 1).location, length: match.range(at: 1).length)

                guard fullMatchRange.location + fullMatchRange.length <= textStorage.length else { continue }

                let openMarker = NSRange(location: fullMatchRange.location, length: 1)
                let closeMarker = NSRange(location: fullMatchRange.location + fullMatchRange.length - 1, length: 1)

                textStorage.addAttributes(Self.hiddenAttrs, range: openMarker)
                textStorage.addAttributes(Self.hiddenAttrs, range: closeMarker)
                textStorage.addAttribute(.font, value: Self.cachedItalicFont, range: contentRange)
            }
        }
    }

    private func formatLinks(at range: NSRange, in textStorage: NSTextStorage, text: NSString) {
        let searchText = text.substring(with: range)
        let matches = Self.linkRegex.matches(in: searchText, range: NSRange(location: 0, length: searchText.count))

        for match in matches {
            let fullMatchRange = NSRange(location: range.location + match.range.location, length: match.range.length)
            let textRange = NSRange(location: range.location + match.range(at: 1).location, length: match.range(at: 1).length)
            let urlRange = NSRange(location: range.location + match.range(at: 2).location, length: match.range(at: 2).length)

            guard fullMatchRange.location + fullMatchRange.length <= textStorage.length else { continue }

            let openBracket = NSRange(location: fullMatchRange.location, length: 1)
            textStorage.addAttributes(Self.hiddenAttrs, range: openBracket)

            let linkSuffix = NSRange(location: textRange.location + textRange.length, length: fullMatchRange.length - textRange.length - 1)
            textStorage.addAttributes(Self.hiddenAttrs, range: linkSuffix)

            textStorage.addAttributes([
                .foregroundColor: Colors.link,
                .underlineStyle: NSUnderlineStyle.single.rawValue
            ], range: textRange)

            let urlString = text.substring(with: urlRange)
            if let url = URL(string: urlString) {
                textStorage.addAttribute(.link, value: url, range: textRange)
            }
        }
    }

    // MARK: - Helpers

    private func rangesOverlap(_ range1: NSRange, _ range2: NSRange) -> Bool {
        range1.location < range2.location + range2.length && range2.location < range1.location + range1.length
    }

    // MARK: - Static Colors (zero allocation)

    private enum Colors {
        static let text = NSColor(red: 0.88, green: 0.88, blue: 0.88, alpha: 1)
        static let heading = NSColor(red: 0.93, green: 0.93, blue: 0.93, alpha: 1)
        static let code = NSColor(red: 0.29, green: 0.85, blue: 0.50, alpha: 1)
        static let codeBackground = NSColor(red: 0.12, green: 0.12, blue: 0.12, alpha: 1)
        static let link = NSColor(red: 0.29, green: 0.62, blue: 1.0, alpha: 1)
        static let blockquote = NSColor(red: 0.60, green: 0.65, blue: 0.70, alpha: 1)
        static let listBullet = NSColor(red: 0.55, green: 0.55, blue: 0.55, alpha: 1)
        static let divider = NSColor(red: 0.30, green: 0.30, blue: 0.30, alpha: 1)
    }
}

#Preview {
    LivePreviewTextView(
        text: .constant("""
# Hello World

This is a **bold** and *italic* test.

Here's some `inline code` and a [link](https://example.com).

> This is a blockquote

- List item 1
- List item 2

```
code block
```
"""),
        language: "markdown"
    )
    .frame(width: 500, height: 400)
}
