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
                            SyntaxItem(syntax: "# Heading 1"),
                            SyntaxItem(syntax: "## Heading 2"),
                            SyntaxItem(syntax: "### Heading 3"),
                        ]
                    )
                    
                    syntaxSection(
                        title: "Text Formatting",
                        items: [
                            SyntaxItem(syntax: "**bold**", shortcut: "⌘B"),
                            SyntaxItem(syntax: "*italic*", shortcut: "⌘I"),
                            SyntaxItem(syntax: "<u>underline</u>", shortcut: "⌘U"),
                            SyntaxItem(syntax: "~~strikethrough~~", shortcut: "⇧⌘X"),
                            SyntaxItem(syntax: "`inline code`", shortcut: "⇧⌘C"),
                        ]
                    )
                    
                    syntaxSection(
                        title: "Links & Images",
                        items: [
                            SyntaxItem(syntax: "[text](url)", shortcut: "⌘L"),
                            SyntaxItem(syntax: "![alt](image.png)"),
                        ]
                    )
                    
                    syntaxSection(
                        title: "Lists",
                        items: [
                            SyntaxItem(syntax: "- item"),
                            SyntaxItem(syntax: "1. numbered"),
                            SyntaxItem(syntax: "- [ ] task"),
                        ]
                    )
                    
                    syntaxSection(
                        title: "Other",
                        items: [
                            SyntaxItem(syntax: "> blockquote"),
                            SyntaxItem(syntax: "```code block```", shortcut: "⌥⇧⌘C"),
                            SyntaxItem(syntax: "---"),
                            SyntaxItem(syntax: "| table | row |"),
                        ]
                    )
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
        .frame(width: 380, height: 520)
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
        HStack(spacing: Theme.mediumPadding) {
            // Syntax
            Text(item.syntax.replacingOccurrences(of: "\\n", with: "\n"))
                .font(.system(size: 13, design: .monospaced))
                .foregroundColor(Theme.primaryTextColor)
                .frame(maxWidth: .infinity, alignment: .leading)
            
            // Shortcut (if available)
            if let shortcut = item.shortcut {
                Text(shortcut)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(Theme.shortcutAccentColor)
            }
        }
        .padding(Theme.mediumPadding)
        .background(
            RoundedRectangle(cornerRadius: Theme.smallRadius)
                .fill(Theme.backgroundColor)
        )
    }
    
}

private struct SyntaxItem {
    let syntax: String
    var shortcut: String? = nil
}

#Preview {
    ZStack {
        Color.black.opacity(0.5)
        MarkdownSyntaxGuideView(isPresented: .constant(true))
    }
    .frame(width: 700, height: 700)
}
