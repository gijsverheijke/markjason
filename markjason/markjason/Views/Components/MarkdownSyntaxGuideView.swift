import SwiftUI

struct MarkdownSyntaxGuideView: View {
    @Binding var isPresented: Bool
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Image(systemName: "text.badge.checkmark")
                    .font(.system(size: 20))
                    .foregroundColor(Theme.markdownColor)
                
                Text("Markdown Syntax Guide")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(Theme.primaryTextColor)
                
                Spacer()
                
                Button {
                    isPresented = false
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundColor(Theme.tertiaryTextColor)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.escape, modifiers: [])
            }
            .padding(Theme.largePadding)
            .background(Theme.tertiaryBackgroundColor)
            
            Divider()
                .background(Theme.dividerColor)
            
            // Content
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.largePadding) {
                    syntaxSection(
                        title: "Headings",
                        items: [
                            SyntaxItem(syntax: "# Heading 1", rendered: "Heading 1", style: .heading1),
                            SyntaxItem(syntax: "## Heading 2", rendered: "Heading 2", style: .heading2),
                            SyntaxItem(syntax: "### Heading 3", rendered: "Heading 3", style: .heading3),
                        ]
                    )
                    
                    syntaxSection(
                        title: "Text Formatting",
                        items: [
                            SyntaxItem(syntax: "**bold text**", rendered: "bold text", style: .bold),
                            SyntaxItem(syntax: "*italic text*", rendered: "italic text", style: .italic),
                            SyntaxItem(syntax: "~~strikethrough~~", rendered: "strikethrough", style: .strikethrough),
                            SyntaxItem(syntax: "`inline code`", rendered: "inline code", style: .inlineCode),
                        ]
                    )
                    
                    syntaxSection(
                        title: "Links & Images",
                        items: [
                            SyntaxItem(syntax: "[link text](url)", rendered: "link text", style: .link),
                            SyntaxItem(syntax: "![alt text](image.png)", rendered: "🖼 alt text", style: .image),
                        ]
                    )
                    
                    syntaxSection(
                        title: "Lists",
                        items: [
                            SyntaxItem(syntax: "- item 1\\n- item 2\\n- item 3", rendered: "• item 1\n• item 2\n• item 3", style: .list),
                            SyntaxItem(syntax: "1. first\\n2. second\\n3. third", rendered: "1. first\n2. second\n3. third", style: .list),
                            SyntaxItem(syntax: "- [ ] task\\n- [x] done", rendered: "☐ task\n☑ done", style: .list),
                        ]
                    )
                    
                    syntaxSection(
                        title: "Blockquotes",
                        items: [
                            SyntaxItem(syntax: "> This is a quote", rendered: "This is a quote", style: .blockquote),
                        ]
                    )
                    
                    syntaxSection(
                        title: "Code Blocks",
                        items: [
                            SyntaxItem(syntax: "```swift\\nlet x = 1\\n```", rendered: "let x = 1", style: .codeBlock),
                        ]
                    )
                    
                    syntaxSection(
                        title: "Tables",
                        items: [
                            SyntaxItem(
                                syntax: "| Col 1 | Col 2 |\\n|-------|-------|\\n| A     | B     |",
                                rendered: "Col 1 │ Col 2\n──────┼──────\n  A   │   B",
                                style: .table
                            ),
                        ]
                    )
                    
                    syntaxSection(
                        title: "Horizontal Rule",
                        items: [
                            SyntaxItem(syntax: "---", rendered: "───────────────", style: .rule),
                        ]
                    )
                    
                    // Keyboard Shortcuts section
                    VStack(alignment: .leading, spacing: Theme.mediumPadding) {
                        Text("Formatting Shortcuts")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.secondaryTextColor)
                            .textCase(.uppercase)
                            .tracking(0.5)
                        
                        VStack(spacing: Theme.smallPadding) {
                            shortcutRow(keys: "⌘B", description: "Bold")
                            shortcutRow(keys: "⌘I", description: "Italic")
                            shortcutRow(keys: "⌘U", description: "Underline")
                            shortcutRow(keys: "⇧⌘X", description: "Strikethrough")
                            shortcutRow(keys: "⌘L", description: "Link")
                            shortcutRow(keys: "⇧⌘C", description: "Inline code")
                            shortcutRow(keys: "⌥⇧⌘C", description: "Code block")
                        }
                    }
                }
                .padding(Theme.largePadding)
            }
            
            Divider()
                .background(Theme.dividerColor)
            
            // Footer
            HStack {
                Text("⌘⇧M")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(Theme.tertiaryTextColor)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Theme.tertiaryBackgroundColor)
                    )
                
                Text("to toggle this guide")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.tertiaryTextColor)
                
                Spacer()
                
                Button("Close") {
                    isPresented = false
                }
                .buttonStyle(SecondaryButtonStyle())
            }
            .padding(Theme.mediumPadding)
            .background(Theme.tertiaryBackgroundColor)
        }
        .frame(width: 580, height: 600)
        .background(Theme.secondaryBackgroundColor)
        .clipShape(RoundedRectangle(cornerRadius: Theme.largeRadius))
        .shadow(color: .black.opacity(0.4), radius: 30, x: 0, y: 15)
    }
    
    private func syntaxSection(title: String, items: [SyntaxItem]) -> some View {
        VStack(alignment: .leading, spacing: Theme.mediumPadding) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Theme.secondaryTextColor)
                .textCase(.uppercase)
                .tracking(0.5)
            
            VStack(spacing: Theme.smallPadding) {
                ForEach(items, id: \.syntax) { item in
                    syntaxRow(item)
                }
            }
        }
    }
    
    private func syntaxRow(_ item: SyntaxItem) -> some View {
        HStack(alignment: .top, spacing: Theme.mediumPadding) {
            // Syntax column
            Text(item.syntax.replacingOccurrences(of: "\\n", with: "\n"))
                .font(.system(size: 13, design: .monospaced))
                .foregroundColor(Theme.markdownColor)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Theme.mediumPadding)
                .background(
                    RoundedRectangle(cornerRadius: Theme.smallRadius)
                        .fill(Theme.backgroundColor)
                )
            
            // Arrow
            Image(systemName: "arrow.right")
                .font(.system(size: 12))
                .foregroundColor(Theme.tertiaryTextColor)
                .padding(.top, Theme.mediumPadding + 2)
            
            // Rendered column
            renderedText(item)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Theme.mediumPadding)
                .background(
                    RoundedRectangle(cornerRadius: Theme.smallRadius)
                        .fill(Theme.backgroundColor)
                )
        }
    }
    
    private func shortcutRow(keys: String, description: String) -> some View {
        HStack {
            Text(description)
                .font(.system(size: 13))
                .foregroundColor(Theme.primaryTextColor)
            
            Spacer()
            
            Text(keys)
                .font(.system(size: 12, design: .monospaced))
                .foregroundColor(Theme.accentColor)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Theme.tertiaryBackgroundColor)
                )
        }
        .padding(.vertical, 4)
        .padding(.horizontal, Theme.mediumPadding)
        .background(
            RoundedRectangle(cornerRadius: Theme.smallRadius)
                .fill(Theme.backgroundColor)
        )
    }
    
    @ViewBuilder
    private func renderedText(_ item: SyntaxItem) -> some View {
        switch item.style {
        case .heading1:
            Text(item.rendered)
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(Theme.primaryTextColor)
        case .heading2:
            Text(item.rendered)
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(Theme.primaryTextColor)
        case .heading3:
            Text(item.rendered)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(Theme.primaryTextColor)
        case .bold:
            Text(item.rendered)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(Theme.primaryTextColor)
        case .italic:
            Text(item.rendered)
                .font(.system(size: 13).italic())
                .foregroundColor(Theme.primaryTextColor)
        case .strikethrough:
            Text(item.rendered)
                .font(.system(size: 13))
                .strikethrough()
                .foregroundColor(Theme.primaryTextColor)
        case .inlineCode:
            Text(item.rendered)
                .font(.system(size: 12, design: .monospaced))
                .foregroundColor(Theme.accentColor)
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
                .background(
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Theme.tertiaryBackgroundColor)
                )
        case .link:
            Text(item.rendered)
                .font(.system(size: 13))
                .foregroundColor(Theme.accentColor)
                .underline()
        case .image:
            Text(item.rendered)
                .font(.system(size: 13))
                .foregroundColor(Theme.secondaryTextColor)
        case .list:
            Text(item.rendered)
                .font(.system(size: 13))
                .foregroundColor(Theme.primaryTextColor)
                .lineSpacing(2)
        case .blockquote:
            HStack(spacing: Theme.smallPadding) {
                Rectangle()
                    .fill(Theme.tertiaryTextColor)
                    .frame(width: 3)
                Text(item.rendered)
                    .font(.system(size: 13).italic())
                    .foregroundColor(Theme.secondaryTextColor)
            }
        case .codeBlock:
            Text(item.rendered)
                .font(.system(size: 12, design: .monospaced))
                .foregroundColor(Theme.primaryTextColor)
                .padding(Theme.smallPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: Theme.smallRadius)
                        .fill(Theme.tertiaryBackgroundColor)
                )
        case .table:
            Text(item.rendered)
                .font(.system(size: 12, design: .monospaced))
                .foregroundColor(Theme.primaryTextColor)
        case .rule:
            Text(item.rendered)
                .font(.system(size: 13, design: .monospaced))
                .foregroundColor(Theme.tertiaryTextColor)
        }
    }
}

private struct SyntaxItem {
    let syntax: String
    let rendered: String
    let style: RenderedStyle
    
    enum RenderedStyle {
        case heading1, heading2, heading3
        case bold, italic, strikethrough, inlineCode
        case link, image
        case list
        case blockquote
        case codeBlock
        case table
        case rule
    }
}

#Preview {
    ZStack {
        Color.black.opacity(0.5)
        MarkdownSyntaxGuideView(isPresented: .constant(true))
    }
    .frame(width: 700, height: 700)
}
