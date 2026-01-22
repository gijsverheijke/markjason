import SwiftUI

struct FileRowView: View {
    var item: FileItem
    let isSelected: Bool

    var body: some View {
        HStack(spacing: Theme.smallPadding) {
            iconView

            Text(item.name)
                .font(Theme.sidebarFont)
                .foregroundColor(Theme.primaryTextColor)
                .lineLimit(1)

            Spacer()
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var iconView: some View {
        if item.isDirectory {
            Image(systemName: "folder.fill")
                .foregroundColor(Theme.secondaryTextColor)
                .font(.system(size: 14))
        } else if let fileType = item.fileType {
            Image(systemName: fileType == .markdown ? "doc.text.fill" : "curlybraces")
                .foregroundColor(fileType == .markdown ? Theme.markdownColor : Theme.jsonColor)
                .font(.system(size: 14))
        } else {
            Image(systemName: "doc.fill")
                .foregroundColor(Theme.tertiaryTextColor)
                .font(.system(size: 14))
        }
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 4) {
        Text("FileRowView Preview")
            .foregroundColor(Theme.primaryTextColor)
    }
    .padding()
    .background(Theme.sidebarBackgroundColor)
}
