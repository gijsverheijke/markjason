import SwiftUI
import AppKit

struct MarkdownPreviewView: View {
    let text: String

    var body: some View {
        MarkdownRenderedText(markdown: text)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Theme.editorBackgroundColor)
    }
}

struct MarkdownRenderedText: NSViewRepresentable {
    let markdown: String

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

        let textView = NSTextView(frame: .zero, textContainer: textContainer)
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

        // Enable link clicking
        textView.isAutomaticLinkDetectionEnabled = false
        textView.linkTextAttributes = [
            .foregroundColor: NSColor(Theme.accentColor),
            .underlineStyle: NSUnderlineStyle.single.rawValue,
            .cursor: NSCursor.pointingHand
        ]

        scrollView.documentView = textView
        context.coordinator.textView = textView
        context.coordinator.scheduleRender(markdown: markdown)

        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        // Only update if content changed
        if context.coordinator.lastMarkdown != markdown {
            context.coordinator.scheduleRender(markdown: markdown)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    class Coordinator {
        weak var textView: NSTextView?
        var lastMarkdown: String = ""
        private var renderTask: Task<Void, Never>?

        /// Schedule a render with 100ms debounce for smooth typing.
        func scheduleRender(markdown: String) {
            lastMarkdown = markdown

            // Cancel any pending render
            renderTask?.cancel()

            // Schedule new render with debounce
            renderTask = Task { @MainActor [weak self] in
                // 100ms debounce - balances responsiveness with performance
                try? await Task.sleep(nanoseconds: 100_000_000)

                guard !Task.isCancelled else { return }
                self?.performRender(markdown: markdown)
            }
        }

        @MainActor
        private func performRender(markdown: String) {
            guard let textView = textView else { return }

            // Use the new swift-markdown based renderer (cmark - microsecond parsing)
            let rendered = MarkdownRenderer.shared.render(markdown)

            // Preserve scroll position
            let scrollPosition = textView.enclosingScrollView?.documentVisibleRect.origin ?? .zero

            textView.textStorage?.setAttributedString(rendered)

            // Restore scroll position
            textView.enclosingScrollView?.documentView?.scroll(scrollPosition)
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
