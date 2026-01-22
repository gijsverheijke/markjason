import SwiftUI
import AppKit
import Combine

@Observable
class EditorViewModel {
    var text: String = ""
    var documentType: DocumentType = .markdown
    var isPreviewMode: Bool = false
    var highlightedText: NSAttributedString = NSAttributedString()

    private var textUpdateWorkItem: DispatchWorkItem?

    init() {}

    func updateText(_ newText: String) {
        text = newText
        scheduleHighlighting()
    }

    func setDocumentType(_ type: DocumentType) {
        documentType = type
        scheduleHighlighting()
    }

    func togglePreviewMode() {
        guard documentType == .markdown else { return }
        withAnimation(Theme.defaultAnimation) {
            isPreviewMode.toggle()
        }
    }

    private func scheduleHighlighting() {
        textUpdateWorkItem?.cancel()

        let workItem = DispatchWorkItem { [weak self] in
            self?.performHighlighting()
        }

        textUpdateWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05, execute: workItem)
    }

    private func performHighlighting() {
        let highlighted = SyntaxHighlighter.shared.highlight(
            code: text,
            language: documentType.highlightrLanguage
        )
        highlightedText = highlighted
    }
}
