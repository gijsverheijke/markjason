import SwiftUI

struct ModeToggle: View {
    @Binding var isReadMode: Bool
    var onToggle: ((Bool) -> Void)?
    var accessibilityId: String = "modeToggle"

    var body: some View {
        HStack(spacing: 8) {
            // Pill toggle
            HStack(spacing: 0) {
                togglePill(
                    title: "Edit",
                    isSelected: !isReadMode,
                    accessibilityId: "editModeButton"
                ) {
                    toggleMode(toReadMode: false)
                }

                togglePill(
                    title: "Read",
                    isSelected: isReadMode,
                    accessibilityId: "readModeButton"
                ) {
                    toggleMode(toReadMode: true)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(Theme.tertiaryBackgroundColor.opacity(0.4))
            )

            // Keyboard shortcut hint
            Text("⌘E")
                .font(.system(size: 11, weight: .regular, design: .rounded))
                .foregroundColor(Theme.tertiaryTextColor.opacity(0.7))
        }
        .accessibilityIdentifier(accessibilityId)
    }

    private func toggleMode(toReadMode: Bool) {
        guard isReadMode != toReadMode else { return }

        withAnimation(Theme.quickAnimation) {
            isReadMode = toReadMode
            onToggle?(toReadMode)
        }
    }

    private func togglePill(
        title: String,
        isSelected: Bool,
        accessibilityId: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                .foregroundColor(
                    isSelected
                        ? Theme.backgroundColor
                        : Theme.tertiaryTextColor
                )
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(isSelected ? AnyShapeStyle(Theme.ledGradient()) : AnyShapeStyle(Color.clear))
                )
                .apolloGlow(isLit: isSelected)
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
        .accessibilityIdentifier(accessibilityId)
    }
}

#Preview {
    VStack(spacing: 20) {
        ModeToggle(isReadMode: .constant(false))
        ModeToggle(isReadMode: .constant(true))
    }
    .padding()
    .background(Theme.secondaryBackgroundColor)
}
