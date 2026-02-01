import SwiftUI

/// Individual row for a search result
struct SearchResultRow: View {
    let result: SearchResult
    let isSelected: Bool
    let onSelect: () -> Void
    
    var body: some View {
        HStack(spacing: 10) {
            // Icon
            icon
                .frame(width: 16, height: 16)
            
            // Name
            Text(result.name)
                .font(Theme.sidebarFont)
                .foregroundColor(Theme.primaryTextColor)
                .lineLimit(1)
            
            // Open tab indicator
            if result.category == .openTabs {
                Circle()
                    .fill(Theme.accentColor)
                    .frame(width: 6, height: 6)
            }
            
            Spacer()
            
            // Path
            Text(result.displayPath)
                .font(.system(size: 11))
                .foregroundColor(Theme.tertiaryTextColor)
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: Theme.smallRadius)
                .fill(isSelected ? Theme.tertiaryBackgroundColor : Color.clear)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            onSelect()
        }
    }
    
    @ViewBuilder
    private var icon: some View {
        if result.isPinned {
            Image(systemName: "pin.fill")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(Theme.accentColor)
                .rotationEffect(.degrees(45))
        } else if result.isDirectory {
            Image(systemName: "folder.fill")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(Theme.secondaryTextColor)
        } else {
            fileIcon
        }
    }
    
    @ViewBuilder
    private var fileIcon: some View {
        let ext = result.url.pathExtension.lowercased()
        let filename = result.url.lastPathComponent.lowercased()
        
        if ext == "md" || ext == "markdown" {
            Image(systemName: "doc.text.fill")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(Theme.markdownColor)
        } else if ext == "json" {
            Image(systemName: "curlybraces")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(Theme.jsonColor)
        } else if ext == "env" || filename.hasPrefix(".env") {
            Image(systemName: "key.fill")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(Theme.envColor)
        } else {
            Image(systemName: "doc.fill")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(Theme.secondaryTextColor)
        }
    }
}

#Preview {
    VStack(spacing: 0) {
        SearchResultRow(
            result: SearchResult(
                url: URL(fileURLWithPath: "/Users/test/projects/README.md"),
                isDirectory: false,
                isPinned: true,
                category: .pinned,
                sidebarEntry: nil
            ),
            isSelected: true,
            onSelect: {}
        )
        SearchResultRow(
            result: SearchResult(
                url: URL(fileURLWithPath: "/Users/test/Documents/notes.md"),
                isDirectory: false,
                isPinned: false,
                category: .recentFiles,
                sidebarEntry: nil
            ),
            isSelected: false,
            onSelect: {}
        )
        SearchResultRow(
            result: SearchResult(
                url: URL(fileURLWithPath: "/Users/test/projects/config.json"),
                isDirectory: false,
                isPinned: false,
                category: .openTabs,
                sidebarEntry: nil
            ),
            isSelected: false,
            onSelect: {}
        )
    }
    .padding()
    .background(Theme.backgroundColor)
}
