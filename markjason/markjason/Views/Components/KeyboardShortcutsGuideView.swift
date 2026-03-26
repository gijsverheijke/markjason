import SwiftUI

struct KeyboardShortcutsGuideView: View {
    @Binding var isPresented: Bool
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Image(systemName: "keyboard")
                    .font(.system(size: 20))
                    .foregroundColor(Theme.accentColor)
                
                Text("Keyboard Shortcuts")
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
                VStack(alignment: .leading, spacing: 0) {
                    // MARK: - Most Used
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
                    
                    // MARK: - Navigation
                    shortcutSection(
                        title: "Navigation",
                        shortcuts: [
                            ShortcutItem(keys: "⌘K", description: "Quick Open"),
                            ShortcutItem(keys: "⌘⇧[", description: "Previous tab"),
                            ShortcutItem(keys: "⌘⇧]", description: "Next tab"),
                            ShortcutItem(keys: "⌘1-9", description: "Switch to tab 1-9"),
                        ]
                    )
                    
                    sectionDivider()
                    
                    // MARK: - Editing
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
                        ]
                    )
                    
                    sectionDivider()
                    
                    // MARK: - JSON
                    shortcutSection(
                        title: "JSON",
                        shortcuts: [
                            ShortcutItem(keys: "⇧⌘K", description: "Sort JSON keys (A→Z)"),
                            ShortcutItem(keys: "⌥⌘J", description: "Jump to JSON error"),
                        ]
                    )
                    
                    sectionDivider()
                    
                    // MARK: - View
                    shortcutSection(
                        title: "View",
                        shortcuts: [
                            ShortcutItem(keys: "⌘F", description: "Find in file"),
                            ShortcutItem(keys: "⌘\\", description: "Toggle sidebar"),
                            ShortcutItem(keys: "⇧⌘I", description: "File info & token count"),
                            ShortcutItem(keys: "⌘⇧M", description: "Markdown Syntax Guide"),
                        ]
                    )
                    
                    sectionDivider()
                    
                    // MARK: - Files
                    shortcutSection(
                        title: "Files",
                        shortcuts: [
                            ShortcutItem(keys: "⌘O", description: "Open file"),
                            ShortcutItem(keys: "⌘S", description: "Save"),
                            ShortcutItem(keys: "⌘⇧S", description: "Save As..."),
                            ShortcutItem(keys: "⇧⌘E", description: "Export as PDF (read mode)"),
                        ]
                    )
                }
                .padding(Theme.largePadding)
            }
            
            Divider()
                .background(Theme.dividerColor)
            
            // Footer
            HStack {
                Text("⌘/")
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
        .frame(width: 420, height: 520)
        .background(Theme.secondaryBackgroundColor)
        .clipShape(RoundedRectangle(cornerRadius: Theme.largeRadius))
        .shadow(color: .black.opacity(0.4), radius: 30, x: 0, y: 15)
    }
    
    private func shortcutSection(title: String, shortcuts: [ShortcutItem]) -> some View {
        VStack(alignment: .leading, spacing: Theme.smallPadding) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(Theme.tertiaryTextColor)
                .tracking(1.2)
                .padding(.bottom, 4)
            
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
            .padding(.vertical, Theme.mediumPadding)
    }
    
    private func shortcutRow(_ shortcut: ShortcutItem) -> some View {
        HStack {
            Text(shortcut.description)
                .font(.system(size: 13))
                .foregroundColor(Theme.primaryTextColor)
            
            Spacer()
            
            Text(shortcut.keys)
                .font(.system(size: 12, design: .monospaced))
                .foregroundColor(Theme.shortcutAccentColor)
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
}

private struct ShortcutItem {
    let keys: String
    let description: String
}

#Preview {
    ZStack {
        Color.black.opacity(0.5)
        KeyboardShortcutsGuideView(isPresented: .constant(true))
    }
    .frame(width: 600, height: 700)
}
