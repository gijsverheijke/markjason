import SwiftUI

struct PinnedItemRow: View {
    let entry: SidebarEntry
    let onTap: () -> Void
    let onUnpin: () -> Void
    let onShowInFinder: () -> Void
    
    @State private var isHovering = false
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: Theme.smallPadding) {
                // Pin icon (rotated 45°)
                Image(systemName: "pin.fill")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(Theme.accentColor.opacity(0.7))
                    .rotationEffect(.degrees(45))
                    .frame(width: 16)
                
                // File/folder icon
                Image(systemName: iconName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(iconColor)
                    .frame(width: 16)
                
                // Name
                Text(entry.url.lastPathComponent)
                    .font(Theme.sidebarFont)
                    .foregroundColor(Theme.secondaryTextColor)
                    .lineLimit(1)
                
                Spacer()
                
                // Unpin X button (only on hover)
                if isHovering {
                    Button(action: onUnpin) {
                        Image(systemName: "xmark")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundColor(Theme.tertiaryTextColor)
                            .frame(width: 16, height: 16)
                            .background(
                                Circle()
                                    .fill(Theme.secondaryBackgroundColor)
                            )
                    }
                    .buttonStyle(.plain)
                    .help("Unpin")
                    .transition(.opacity.combined(with: .scale(scale: 0.8)))
                }
            }
            .padding(.vertical, 6)
            .padding(.horizontal, Theme.smallPadding)
            .background(
                RoundedRectangle(cornerRadius: Theme.smallRadius)
                    .fill(isHovering ? Theme.sidebarHoverColor : Theme.sidebarBackgroundColor.opacity(0.001))
            )
            .animation(Theme.quickAnimation, value: isHovering)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovering = hovering
        }
        .contextMenu {
            Button("Unpin") {
                onUnpin()
            }
            
            Divider()
            
            Button("Show in Finder") {
                onShowInFinder()
            }
        }
    }
    
    private var iconName: String {
        if entry.isDirectory { return "folder" }
        let ext = entry.url.pathExtension.lowercased()
        let filename = entry.url.lastPathComponent.lowercased()
        if ext == "md" || ext == "markdown" { return "doc.text" }
        if ext == "json" { return "curlybraces" }
        if ext == "env" || filename.hasPrefix(".env") { return "key.fill" }
        return "doc"
    }
    
    private var iconColor: Color {
        if entry.isDirectory { return Theme.tertiaryTextColor }
        let ext = entry.url.pathExtension.lowercased()
        let filename = entry.url.lastPathComponent.lowercased()
        if ext == "md" || ext == "markdown" { return Theme.markdownColor.opacity(0.7) }
        if ext == "json" { return Theme.jsonColor.opacity(0.7) }
        if ext == "env" || filename.hasPrefix(".env") { return Theme.envColor.opacity(0.7) }
        return Theme.tertiaryTextColor
    }
}

#Preview {
    VStack(spacing: 4) {
        PinnedItemRow(
            entry: SidebarEntry(url: URL(fileURLWithPath: "/Users/test/projects"), isDirectory: true),
            onTap: {},
            onUnpin: {},
            onShowInFinder: {}
        )
        PinnedItemRow(
            entry: SidebarEntry(url: URL(fileURLWithPath: "/Users/test/notes.md"), isDirectory: false),
            onTap: {},
            onUnpin: {},
            onShowInFinder: {}
        )
    }
    .frame(width: 260)
    .background(Theme.sidebarBackgroundColor)
}
