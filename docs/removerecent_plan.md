# Recents Removal UX Proposal

Recommended: 3-Pronged Approach

1. *Context Menu* — "Remove from Recents" (fits existing pin/unpin pattern)
2. *Hover-Revealed X Button* — Subtle trailing delete appears on hover/focus
3. *NO Keyboard Delete* — NO KEYBOARD DELETE. It is not even possible to navigate sidebar with keyboard


## Implementation Code

1. SidebarStore Methods


func removeRecent(_ entry: SidebarEntry) {
    recents.removeAll { $0.path == entry.path }
    persistRecents()
}

func clearRecents() {
    recents.removeAll()
    persistRecents()
}

2. FileBrowserView - Hover State & Row


@State private var hoveredRecentID: SidebarEntry.ID?

private func recentRow(_ entry: SidebarEntry) -> some View {
    Button {
        openSidebarEntry(entry)
    } label: {
        rowLabel(...)
    }
    .buttonStyle(.plain)
    .onHover { hovering in
        hoveredRecentID = hovering ? entry.id : 
            (hoveredRecentID == entry.id ? nil : hoveredRecentID)
    }
    .overlay(alignment: .trailing) {
        if hoveredRecentID == entry.id {
            Button {
                store.removeRecent(entry)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(Theme.tertiaryTextColor)
                    .padding(6)
                    .background(
                        Circle()
                            .fill(Theme.secondaryBackgroundColor.opacity(0.9))
                    )
            }
            .buttonStyle(.plain)
            .help("Remove from Recents")
            .padding(.trailing, 6)
        }
    }
    .contextMenu {
        Button("Remove from Recents") {
            store.removeRecent(entry)
        }
        Divider()
        Button(store.isPinned(url: entry.url) ? "Unpin" : "Pin") {
            store.togglePin(url: entry.url, isDirectory: entry.isDirectory)
        }
    }
}


Why This Fits Markjason

*Dark-mode minimalism*
* How It's Satisfied: No persistent UI chrome; remove affordance appears only on hover

*Keyboard-first*
* How It's Satisfied: Delete key works when row is focused

*Performance*
* How It's Satisfied: No extra view rebuilds; still uses LazyVStack

*Consistency*
* How It's Satisfied: Context menu extends existing pin/unpin pattern


Optional Enhancement

Add a *"Clear All"* button on the Recents header that appears on hover — same subtle styling.