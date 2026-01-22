import SwiftUI

struct ModeToggle: View {
    @Binding var isRenderMode: Bool

    var body: some View {
        HStack(spacing: 0) {
            toggleButton(
                title: "Raw",
                icon: "chevron.left.forwardslash.chevron.right",
                isSelected: !isRenderMode
            ) {
                withAnimation(Theme.defaultAnimation) {
                    isRenderMode = false
                    AppSettings.shared.markdownPreviewMode = false
                }
            }

            toggleButton(
                title: "Render",
                icon: "eye",
                isSelected: isRenderMode
            ) {
                withAnimation(Theme.defaultAnimation) {
                    isRenderMode = true
                    AppSettings.shared.markdownPreviewMode = true
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: Theme.smallRadius)
                .fill(Theme.tertiaryBackgroundColor)
        )
    }

    private func toggleButton(
        title: String,
        icon: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10))
                Text(title)
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundColor(isSelected ? Theme.primaryTextColor : Theme.secondaryTextColor)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: Theme.smallRadius - 1)
                    .fill(isSelected ? Theme.secondaryBackgroundColor : Color.clear)
            )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    VStack(spacing: 20) {
        ModeToggle(isRenderMode: .constant(false))
        ModeToggle(isRenderMode: .constant(true))
    }
    .padding()
    .background(Theme.secondaryBackgroundColor)
}
