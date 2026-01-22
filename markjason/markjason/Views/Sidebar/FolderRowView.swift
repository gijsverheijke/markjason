import SwiftUI

struct FolderRowView: View {
    var item: FileItem
    let isExpanded: Bool

    var body: some View {
        HStack(spacing: Theme.smallPadding) {
            Image(systemName: isExpanded ? "folder.fill" : "folder")
                .foregroundColor(Theme.secondaryTextColor)
                .font(.system(size: 14))

            Text(item.name)
                .font(Theme.sidebarFont.weight(.medium))
                .foregroundColor(Theme.primaryTextColor)
                .lineLimit(1)

            Spacer()

            if let children = item.children {
                Text("\(children.count)")
                    .font(.system(size: 10))
                    .foregroundColor(Theme.tertiaryTextColor)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        Capsule()
                            .fill(Theme.tertiaryBackgroundColor)
                    )
            }
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 4) {
        // Preview with temp directory
        Text("FolderRowView Preview")
            .foregroundColor(Theme.primaryTextColor)
    }
    .padding()
    .background(Theme.sidebarBackgroundColor)
}
