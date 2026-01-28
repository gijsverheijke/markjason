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
                VStack(alignment: .leading, spacing: Theme.largePadding) {
                    shortcutSection(
                        title: "File",
                        shortcuts: [
                            ShortcutItem(keys: "⌘N", description: "New file"),
                            ShortcutItem(keys: "⌘⇧N", description: "New from Clipboard"),
                            ShortcutItem(keys: "⌘S", description: "Save"),
                            ShortcutItem(keys: "⌘⇧S", description: "Save As..."),
                            ShortcutItem(keys: "⌘W", description: "Close tab"),
                            ShortcutItem(keys: "⌘⌃C", description: "Copy filename"),
                        ]
                    )
                    
                    shortcutSection(
                        title: "Tab Navigation",
                        shortcuts: [
                            ShortcutItem(keys: "⌘⇧]", description: "Next tab"),
                            ShortcutItem(keys: "⌘⇧[", description: "Previous tab"),
                            ShortcutItem(keys: "⌘1-9", description: "Switch to tab 1-9"),
                        ]
                    )
                    
                    shortcutSection(
                        title: "View",
                        shortcuts: [
                            ShortcutItem(keys: "⌘E", description: "Toggle Preview/Raw mode (Markdown)"),
                            ShortcutItem(keys: "⌘⌃S", description: "Toggle sidebar"),
                            ShortcutItem(keys: "⌘⇧R", description: "Rename current file"),
                        ]
                    )
                    
                    shortcutSection(
                        title: "Editing",
                        shortcuts: [
                            ShortcutItem(keys: "⌘Z", description: "Undo"),
                            ShortcutItem(keys: "⌘⇧Z", description: "Redo"),
                            ShortcutItem(keys: "⌘C", description: "Copy"),
                            ShortcutItem(keys: "⌘X", description: "Cut"),
                            ShortcutItem(keys: "⌘V", description: "Paste"),
                            ShortcutItem(keys: "⌘A", description: "Select All"),
                        ]
                    )
                    
                    shortcutSection(
                        title: "Markdown Editing",
                        shortcuts: [
                            ShortcutItem(keys: "⌘B", description: "Bold (**text**)"),
                            ShortcutItem(keys: "⌘I", description: "Italic (*text*)"),
                            ShortcutItem(keys: "⌘L", description: "Insert link ([text](url))"),
                            ShortcutItem(keys: "⌘⇧K", description: "Inline code (`code`)"),
                            ShortcutItem(keys: "⌘⇧C", description: "Code block (``` fences)"),
                        ]
                    )
                    
                    shortcutSection(
                        title: "Help",
                        shortcuts: [
                            ShortcutItem(keys: "⌘⇧M", description: "Markdown Syntax Guide"),
                            ShortcutItem(keys: "⌘/", description: "Keyboard Shortcuts (this guide)"),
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
        VStack(alignment: .leading, spacing: Theme.mediumPadding) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Theme.secondaryTextColor)
                .textCase(.uppercase)
                .tracking(0.5)
            
            VStack(spacing: 2) {
                ForEach(shortcuts, id: \.keys) { shortcut in
                    shortcutRow(shortcut)
                }
            }
        }
    }
    
    private func shortcutRow(_ shortcut: ShortcutItem) -> some View {
        HStack {
            Text(shortcut.description)
                .font(.system(size: 13))
                .foregroundColor(Theme.primaryTextColor)
            
            Spacer()
            
            Text(shortcut.keys)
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
