import SwiftUI
import AppKit

struct MarkdownPreviewView: View {
    let text: String
    var documentId: UUID?
    var initialScrollPercent: CGFloat = 0
    /// Callback when double-clicking to edit. Passes scroll percentage (0-1).
    var onDoubleClick: ((CGFloat) -> Void)? = nil

    var body: some View {
        MarkdownRenderedText(
            markdown: text,
            documentId: documentId,
            initialScrollPercent: initialScrollPercent,
            onDoubleClick: onDoubleClick
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.editorBackgroundColor)
    }
}

struct MarkdownRenderedText: NSViewRepresentable {
    let markdown: String
    var documentId: UUID?
    var initialScrollPercent: CGFloat = 0
    var onDoubleClick: ((CGFloat) -> Void)? = nil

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

        let textView = DoubleClickTextView(frame: .zero, textContainer: textContainer)
        textView.minSize = NSSize(width: 0, height: 0)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.isEditable = false
        textView.isSelectable = true
        textView.drawsBackground = true
        textView.backgroundColor = Theme.editorBackgroundColor.nsColor
        textView.textContainerInset = NSSize(width: 20, height: 20)
        textView.onDoubleClick = onDoubleClick

        // Enable link clicking
        textView.isAutomaticLinkDetectionEnabled = false
        textView.linkTextAttributes = [
            .foregroundColor: NSColor(Theme.accentColor),
            .underlineStyle: NSUnderlineStyle.single.rawValue,
            .cursor: NSCursor.pointingHand
        ]

        scrollView.documentView = textView
        context.coordinator.textView = textView
        context.coordinator.scrollView = scrollView
        context.coordinator.documentId = documentId
        context.coordinator.initialScrollPercent = initialScrollPercent
        context.coordinator.setupScrollCaptureObserver()
        context.coordinator.scheduleRender(markdown: markdown, restoreScroll: true)

        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        // Only update if content changed
        if context.coordinator.lastMarkdown != markdown {
            context.coordinator.scheduleRender(markdown: markdown, restoreScroll: false)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    class Coordinator {
        weak var textView: NSTextView?
        weak var scrollView: NSScrollView?
        var documentId: UUID?
        var initialScrollPercent: CGFloat = 0
        var lastMarkdown: String = ""
        private var renderTask: Task<Void, Never>?
        private var scrollCaptureObserver: NSObjectProtocol?

        deinit {
            if let observer = scrollCaptureObserver {
                NotificationCenter.default.removeObserver(observer)
            }
        }

        func setupScrollCaptureObserver() {
            scrollCaptureObserver = NotificationCenter.default.addObserver(
                forName: .captureScrollPosition,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let self = self,
                      let docId = notification.object as? UUID,
                      docId == self.documentId,
                      let scrollView = self.scrollView,
                      let documentView = scrollView.documentView else { return }

                // Calculate and store scroll percentage
                let contentHeight = documentView.frame.height
                let visibleHeight = scrollView.contentView.bounds.height
                let scrollableHeight = contentHeight - visibleHeight

                var scrollPercent: CGFloat = 0
                if scrollableHeight > 0 {
                    let currentScroll = scrollView.documentVisibleRect.origin.y
                    scrollPercent = currentScroll / scrollableHeight
                }

                // Store on document via DocumentManager
                if let document = DocumentManager.shared.openDocuments.first(where: { $0.id == docId }) {
                    document.scrollPercentage = scrollPercent
                }
            }
        }

        /// Schedule a render with 100ms debounce for smooth typing.
        func scheduleRender(markdown: String, restoreScroll: Bool) {
            lastMarkdown = markdown

            // Cancel any pending render
            renderTask?.cancel()

            // Schedule new render with debounce
            renderTask = Task { @MainActor [weak self] in
                // 100ms debounce - balances responsiveness with performance
                try? await Task.sleep(nanoseconds: 100_000_000)

                guard !Task.isCancelled else { return }
                self?.performRender(markdown: markdown, restoreScroll: restoreScroll)
            }
        }

        @MainActor
        private func performRender(markdown: String, restoreScroll: Bool) {
            guard let textView = textView else { return }

            // Use the new swift-markdown based renderer (cmark - microsecond parsing)
            let rendered = MarkdownRenderer.shared.render(markdown)

            // Preserve current scroll position for normal updates
            let currentScrollPosition = textView.enclosingScrollView?.documentVisibleRect.origin ?? .zero

            textView.textStorage?.setAttributedString(rendered)

            // Restore scroll position
            if restoreScroll {
                // Read scroll percentage from document (more reliable than passed-in value)
                let scrollPercent: CGFloat
                if let docId = documentId,
                   let document = DocumentManager.shared.openDocuments.first(where: { $0.id == docId }) {
                    scrollPercent = document.scrollPercentage
                } else {
                    scrollPercent = initialScrollPercent
                }

                if scrollPercent > 0 {
                    // Delay to allow layout to complete
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                        guard let self = self,
                              let scrollView = self.scrollView,
                              let documentView = scrollView.documentView else { return }

                        let contentHeight = documentView.frame.height
                        let visibleHeight = scrollView.contentView.bounds.height
                        let scrollableHeight = contentHeight - visibleHeight

                        if scrollableHeight > 0 {
                            let targetY = scrollPercent * scrollableHeight
                            documentView.scroll(NSPoint(x: 0, y: targetY))
                        }
                    }
                }
            } else {
                // Restore to previous position for content updates
                textView.enclosingScrollView?.documentView?.scroll(currentScrollPosition)
            }
        }
    }
}

/// Custom NSTextView that detects double-clicks to switch to edit mode
class DoubleClickTextView: NSTextView {
    var onDoubleClick: ((CGFloat) -> Void)?

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 {
            // Calculate scroll percentage (0-1)
            var scrollPercent: CGFloat = 0
            if let scrollView = enclosingScrollView,
               let documentView = scrollView.documentView {
                let contentHeight = documentView.frame.height
                let visibleHeight = scrollView.contentView.bounds.height
                let scrollableHeight = contentHeight - visibleHeight
                if scrollableHeight > 0 {
                    let currentScroll = scrollView.documentVisibleRect.origin.y
                    scrollPercent = currentScroll / scrollableHeight
                }
            }

            // Double-click: switch to raw/edit mode with scroll position
            onDoubleClick?(scrollPercent)
        } else {
            // Single click: normal text selection behavior
            super.mouseDown(with: event)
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
