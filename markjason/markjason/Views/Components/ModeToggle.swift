import SwiftUI

struct ModeToggle: View {
    @Binding var isReadMode: Bool
    var onToggle: ((Bool) -> Void)?
    var accessibilityId: String = "modeToggle"

    var body: some View {
        HStack(spacing: 8) {
            // Pill toggle
            HStack(spacing: 0) {
                TogglePillButton(
                    title: "Edit",
                    isSelected: !isReadMode,
                    accessibilityId: "editModeButton"
                ) {
                    toggleMode(toReadMode: false)
                }

                TogglePillButton(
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
}

// MARK: - Toggle Pill Button (extracted to hold @State for hover)

private struct TogglePillButton: View {
    let title: String
    let isSelected: Bool
    let accessibilityId: String
    let action: () -> Void
    
    @State private var isHovering = false
    
    var body: some View {
        Button(action: action) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                .foregroundColor(textColor)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(backgroundColor)
                )
                .apolloGlow(isLit: isSelected)
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
        .onHover { hovering in
            withAnimation(Theme.quickAnimation) {
                isHovering = hovering
            }
        }
        .accessibilityIdentifier(accessibilityId)
    }
    
    private var textColor: Color {
        if isSelected {
            return Theme.backgroundColor
        } else if isHovering {
            return Theme.primaryTextColor
        } else {
            return Theme.tertiaryTextColor
        }
    }
    
    private var backgroundColor: AnyShapeStyle {
        if isSelected {
            return AnyShapeStyle(Theme.ledGradient())
        } else if isHovering {
            return AnyShapeStyle(Theme.tertiaryBackgroundColor)
        } else {
            return AnyShapeStyle(Color.clear)
        }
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
