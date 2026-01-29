import SwiftUI

struct EnvModeToggle: View {
    @Binding var isReadMode: Bool

    var body: some View {
        HStack(spacing: 0) {
            togglePill(title: "Raw", isSelected: !isReadMode) {
                withAnimation(Theme.quickAnimation) {
                    isReadMode = false
                    AppSettings.shared.envReadMode = false
                }
            }

            togglePill(title: "Read", isSelected: isReadMode) {
                withAnimation(Theme.quickAnimation) {
                    isReadMode = true
                    AppSettings.shared.envReadMode = true
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(Theme.tertiaryBackgroundColor.opacity(0.5))
        )
        .accessibilityIdentifier("envModeToggle")
    }

    private func togglePill(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: isSelected ? .medium : .regular))
                .foregroundColor(isSelected ? Theme.primaryTextColor : Theme.secondaryTextColor)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 5)
                        .fill(isSelected ? Theme.tertiaryBackgroundColor : Color.clear)
                )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    VStack(spacing: 20) {
        EnvModeToggle(isReadMode: .constant(false))
        EnvModeToggle(isReadMode: .constant(true))
    }
    .padding()
    .background(Theme.secondaryBackgroundColor)
}
