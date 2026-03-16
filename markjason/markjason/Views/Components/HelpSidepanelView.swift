import SwiftUI

/// Enum representing which help panel content is currently displayed
enum HelpPanelContent: Equatable {
    case markdownSyntax
    case keyboardShortcuts
}

/// Right-side help panel that allows users to reference guides while editing
struct HelpSidepanelView: View {
    @Binding var activePanel: HelpPanelContent?

    var body: some View {
        VStack(spacing: 0) {
            // Header with tabs and close button
            header

            Divider()
                .background(Theme.dividerColor)

            // Content area
            contentArea

            Divider()
                .background(Theme.dividerColor)

            // Footer with branding
            footer
        }
        .frame(width: 320)
        .background(Theme.secondaryBackgroundColor)
        .clipShape(
            UnevenRoundedRectangle(
                topLeadingRadius: Theme.largeRadius,
                bottomLeadingRadius: Theme.largeRadius,
                bottomTrailingRadius: 0,
                topTrailingRadius: 0
            )
        )
        .overlay(
            // Left edge divider
            Rectangle()
                .fill(Theme.dividerColor)
                .frame(width: 1),
            alignment: .leading
        )
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: Theme.mediumPadding) {
            // Tab buttons
            tabButton(for: .markdownSyntax, title: "Markdown", icon: "text.badge.checkmark")
            tabButton(for: .keyboardShortcuts, title: "Shortcuts", icon: "keyboard")

            Spacer()

            // Close button with hover effect
            Button {
                withAnimation(Theme.quickAnimation) {
                    activePanel = nil
                }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 18))
                    .padding(4)
                    .actionButtonHover()
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.escape, modifiers: [])
        }
        .padding(.horizontal, Theme.mediumPadding)
        .padding(.vertical, Theme.mediumPadding)
        .background(Theme.tertiaryBackgroundColor)
    }

    private func tabButton(for content: HelpPanelContent, title: String, icon: String) -> some View {
        let isSelected = activePanel == content

        return Button {
            withAnimation(Theme.quickAnimation) {
                activePanel = content
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 12))
                Text(title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
            }
            .foregroundColor(isSelected ? Theme.primaryTextColor : Theme.secondaryTextColor)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: Theme.smallRadius)
                    .fill(isSelected ? Theme.secondaryBackgroundColor : Color.clear)
            )
            .overlay(
                // DSKY phosphor green glowing underline for selected tab
                VStack {
                    Spacer()
                    if isSelected {
                        Rectangle()
                            .fill(Theme.dskyGreenBrightColor)
                            .frame(height: 2)
                            .shadow(color: Theme.dskyGreenGlowColor.opacity(0.8), radius: 4, x: 0, y: 0)
                            .shadow(color: Theme.dskyGreenGlowColor.opacity(0.5), radius: 8, x: 0, y: 0)
                            .offset(y: 4)
                    }
                }
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Content Area

    @ViewBuilder
    private var contentArea: some View {
        ScrollView {
            Group {
                switch activePanel {
                case .markdownSyntax:
                    MarkdownSyntaxContent()
                case .keyboardShortcuts:
                    KeyboardShortcutsContent()
                case .none:
                    EmptyView()
                }
            }
            .transition(.opacity)
        }
    }

    // MARK: - Footer

    private var footer: some View {
        HStack {
            // Shortcut hint
            if let panel = activePanel {
                let shortcutKey = panel == .markdownSyntax ? "⌘⇧M" : "⌘/"
                Text(shortcutKey)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(Theme.tertiaryTextColor)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Theme.tertiaryBackgroundColor)
                    )

                Text("to toggle")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.tertiaryTextColor)
            }

            Spacer()

            // Logo branding
            HStack(spacing: 4) {
                HStack(spacing: 0) {
                    Text("#")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(Color(hex: "3b82f6"))
                    Text("{}")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(Color(hex: "f59e0b"))
                }
                Text("markjason")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(Theme.tertiaryTextColor.opacity(0.6))
            }
        }
        .padding(.horizontal, Theme.mediumPadding)
        .padding(.vertical, Theme.smallPadding)
        .background(Theme.tertiaryBackgroundColor)
    }
}

// MARK: - Markdown Syntax Content (extracted from MarkdownSyntaxGuideView)

struct MarkdownSyntaxContent: View {
    var body: some View {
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
        .padding(Theme.mediumPadding)
    }

    private func syntaxSection(title: String, items: [SyntaxItem]) -> some View {
        VStack(alignment: .leading, spacing: Theme.smallPadding) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(Theme.secondaryTextColor)
                .textCase(.uppercase)
                .tracking(0.5)

            VStack(spacing: 4) {
                ForEach(items, id: \.syntax) { item in
                    syntaxRow(item)
                }
            }
        }
    }

    private func syntaxRow(_ item: SyntaxItem) -> some View {
        HStack(spacing: Theme.smallPadding) {
            Text(item.syntax.replacingOccurrences(of: "\\n", with: "\n"))
                .font(.system(size: 12, design: .monospaced))
                .foregroundColor(Theme.primaryTextColor)
                .frame(maxWidth: .infinity, alignment: .leading)

            if let shortcut = item.shortcut {
                Text(shortcut)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(Theme.shortcutAccentColor)
            }
        }
        .padding(Theme.smallPadding)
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

// MARK: - Keyboard Shortcuts Content (extracted from KeyboardShortcutsGuideView)

struct KeyboardShortcutsContent: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Most Used
            shortcutSection(
                title: "Most Used",
                shortcuts: [
                    ShortcutItem(keys: "⌘E", description: "Toggle Preview/Raw mode"),
                    ShortcutItem(keys: "⌘N", description: "New file"),
                    ShortcutItem(keys: "⌘⇧N", description: "New from Clipboard"),
                    ShortcutItem(keys: "⌘W", description: "Close tab"),
                    ShortcutItem(keys: "⌘/", description: "Keyboard Shortcuts"),
                ]
            )

            sectionDivider()

            // Navigation
            shortcutSection(
                title: "Navigation",
                shortcuts: [
                    ShortcutItem(keys: "⌘K", description: "Quick Open"),
                    ShortcutItem(keys: "⇧⌘O", description: "Document Outline"),
                    ShortcutItem(keys: "⌃↑", description: "Previous heading"),
                    ShortcutItem(keys: "⌃↓", description: "Next heading"),
                    ShortcutItem(keys: "⌘⇧[", description: "Previous tab"),
                    ShortcutItem(keys: "⌘⇧]", description: "Next tab"),
                    ShortcutItem(keys: "⌘1-9", description: "Switch to tab 1-9"),
                ]
            )

            sectionDivider()

            // Editing
            shortcutSection(
                title: "Editing",
                shortcuts: [
                    ShortcutItem(keys: "⌘B", description: "Bold (**text**)"),
                    ShortcutItem(keys: "⌘I", description: "Italic (*text*)"),
                    ShortcutItem(keys: "⌘U", description: "Underline"),
                    ShortcutItem(keys: "⇧⌘X", description: "Strikethrough"),
                    ShortcutItem(keys: "⌘L", description: "Insert link"),
                    ShortcutItem(keys: "⇧⌘C", description: "Inline code (`code`)"),
                    ShortcutItem(keys: "⌥⇧⌘C", description: "Code block"),
                    ShortcutItem(keys: "⌥⌘J", description: "Jump to JSON error"),
                ]
            )

            sectionDivider()

            // View
            shortcutSection(
                title: "View",
                shortcuts: [
                    ShortcutItem(keys: "⌘F", description: "Find in file"),
                    ShortcutItem(keys: "⌘\\", description: "Toggle sidebar"),
                    ShortcutItem(keys: "⇧⌘I", description: "File info & token count"),
                    ShortcutItem(keys: "⌘⇧M", description: "Markdown Syntax Guide"),
                    ShortcutItem(keys: "⇧⌘C", description: "Copy as Image (read mode)"),
                ]
            )

            sectionDivider()

            // Files
            shortcutSection(
                title: "Files",
                shortcuts: [
                    ShortcutItem(keys: "⌘O", description: "Open file"),
                    ShortcutItem(keys: "⌘S", description: "Save"),
                    ShortcutItem(keys: "⌘⇧S", description: "Save As..."),
                ]
            )
        }
        .padding(Theme.mediumPadding)
    }

    private func shortcutSection(title: String, shortcuts: [ShortcutItem]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(Theme.tertiaryTextColor)
                .tracking(1.2)
                .padding(.bottom, 2)

            VStack(spacing: 2) {
                ForEach(shortcuts, id: \.keys) { shortcut in
                    shortcutRow(shortcut)
                }
            }
        }
    }

    private func sectionDivider() -> some View {
        Divider()
            .background(Theme.dividerColor)
            .padding(.vertical, Theme.smallPadding)
    }

    private func shortcutRow(_ shortcut: ShortcutItem) -> some View {
        HStack {
            Text(shortcut.description)
                .font(.system(size: 12))
                .foregroundColor(Theme.primaryTextColor)

            Spacer()

            Text(shortcut.keys)
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(Theme.shortcutAccentColor)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Theme.tertiaryBackgroundColor)
                )
        }
        .padding(.vertical, 3)
        .padding(.horizontal, Theme.smallPadding)
        .background(
            RoundedRectangle(cornerRadius: Theme.smallRadius)
                .fill(Theme.backgroundColor)
        )
    }
}

private struct ShortcutItem {
    let keys: String
    let description: String
}

#Preview("Sidepanel - Markdown") {
    HStack(spacing: 0) {
        Color(hex: "1c1a17")
            .frame(width: 500)
        HelpSidepanelView(activePanel: .constant(.markdownSyntax))
    }
    .frame(height: 600)
}

#Preview("Sidepanel - Shortcuts") {
    HStack(spacing: 0) {
        Color(hex: "1c1a17")
            .frame(width: 500)
        HelpSidepanelView(activePanel: .constant(.keyboardShortcuts))
    }
    .frame(height: 600)
}
