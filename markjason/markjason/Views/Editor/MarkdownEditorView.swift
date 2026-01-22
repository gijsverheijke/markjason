import SwiftUI

struct MarkdownEditorView: View {
    @Binding var text: String

    var body: some View {
        SyntaxTextView(text: $text, language: "markdown")
            .background(Theme.editorBackgroundColor)
    }
}

#Preview {
    MarkdownEditorView(text: .constant("""
    # Welcome to markjason

    This is a **Markdown** editor with *syntax highlighting*.

    ## Features

    - Fast and lightweight
    - Dark mode
    - Live preview

    ## Code Example

    ```swift
    let greeting = "Hello, World!"
    print(greeting)
    ```

    > This is a blockquote

    [Link to Apple](https://apple.com)
    """))
    .frame(width: 600, height: 400)
}
