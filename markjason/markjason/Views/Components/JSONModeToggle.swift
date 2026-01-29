import SwiftUI

struct JSONModeToggle: View {
    @Binding var isReadMode: Bool

    var body: some View {
        HStack(spacing: 8) {
            // Pill toggle
            HStack(spacing: 0) {
                togglePill(title: "Edit", isSelected: !isReadMode) {
                    withAnimation(Theme.quickAnimation) {
                        isReadMode = false
                        AppSettings.shared.jsonReadMode = false
                    }
                }

                togglePill(title: "Read", isSelected: isReadMode) {
                    withAnimation(Theme.quickAnimation) {
                        isReadMode = true
                        AppSettings.shared.jsonReadMode = true
                    }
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
        .accessibilityIdentifier("jsonModeToggle")
    }

    private func togglePill(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title.uppercased())  // Apollo uppercase style
                .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                .foregroundColor(
                    isSelected
                        ? Theme.backgroundColor  // Dark text when lit
                        : Theme.tertiaryTextColor       // Muted when off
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
    }
}

#Preview {
    VStack(spacing: 20) {
        JSONModeToggle(isReadMode: .constant(false))
        JSONModeToggle(isReadMode: .constant(true))
    }
    .padding()
    .background(Theme.secondaryBackgroundColor)
}
