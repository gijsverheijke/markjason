import SwiftUI

// MARK: - Primary Button Style

/// Primary action button with hover effect and border
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PrimaryButtonStyleView(
            isPressed: configuration.isPressed,
            label: configuration.label
        )
    }
}

private struct PrimaryButtonStyleView<Label: View>: View {
    let isPressed: Bool
    let label: Label

    @State private var isHovering = false

    var body: some View {
        label
            .font(.system(size: 14, weight: .medium))
            .foregroundColor(Theme.primaryTextColor)
            .padding(.horizontal, Theme.largePadding)
            .padding(.vertical, Theme.mediumPadding)
            .background(
                RoundedRectangle(cornerRadius: Theme.smallRadius)
                    .fill(isHovering ? Theme.tertiaryBackgroundColor : Theme.secondaryBackgroundColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.smallRadius)
                    .stroke(
                        isHovering ? Theme.primaryTextColor.opacity(0.08) : Theme.borderColor,
                        lineWidth: 1
                    )
            )
            .opacity(isPressed ? 0.85 : 1)
            .onHover { hovering in
                withAnimation(Theme.quickAnimation) {
                    isHovering = hovering
                }
            }
    }
}

// MARK: - Secondary Button Style

/// Secondary action button with subtle styling
struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .medium))
            .padding(.horizontal, Theme.largePadding)
            .padding(.vertical, Theme.mediumPadding)
            .actionButtonHover()
            .overlay(
                RoundedRectangle(cornerRadius: Theme.smallRadius)
                    .stroke(Theme.borderColor, lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

// MARK: - Destructive Button Style

/// Destructive action button with error color styling
struct DestructiveButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .medium))
            .foregroundColor(Theme.errorColor)
            .padding(.horizontal, Theme.largePadding)
            .padding(.vertical, Theme.mediumPadding)
            .background(
                RoundedRectangle(cornerRadius: Theme.smallRadius)
                    .stroke(Theme.errorColor.opacity(0.5), lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}
