import SwiftUI

struct DefaultAppPromptView: View {
    @Binding var isPresented: Bool
    let onSetDefault: () -> Void

    var body: some View {
        VStack(spacing: Theme.largePadding) {
            // Icon
            Image(systemName: "doc.badge.gearshape")
                .font(.system(size: 48))
                .foregroundColor(Theme.accentColor)

            // Title
            Text("Set as Default App?")
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(Theme.primaryTextColor)

            // Description
            Text("Would you like to set markjason as your default app for opening Markdown and JSON files?")
                .font(.system(size: 14))
                .foregroundColor(Theme.secondaryTextColor)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            // File types
            HStack(spacing: Theme.largePadding) {
                fileTypeBadge(type: .markdown)
                fileTypeBadge(type: .json)
            }
            .padding(.vertical, Theme.mediumPadding)

            // Buttons
            HStack(spacing: Theme.mediumPadding) {
                Button("Not Now") {
                    isPresented = false
                }
                .buttonStyle(SecondaryButtonStyle())

                Button("Set as Default") {
                    onSetDefault()
                    isPresented = false
                }
                .buttonStyle(PrimaryButtonStyle())
            }
        }
        .padding(Theme.largePadding * 2)
        .background(
            RoundedRectangle(cornerRadius: Theme.largeRadius)
                .fill(Theme.secondaryBackgroundColor)
        )
        .shadow(color: .black.opacity(0.3), radius: 20, x: 0, y: 10)
    }

    private func fileTypeBadge(type: DocumentType) -> some View {
        HStack(spacing: Theme.smallPadding) {
            Image(systemName: type == .markdown ? "doc.text.fill" : "curlybraces")
                .foregroundColor(type == .markdown ? Theme.markdownColor : Theme.jsonColor)

            Text(".\(type.fileExtension)")
                .font(.system(size: 14, weight: .medium, design: .monospaced))
                .foregroundColor(Theme.primaryTextColor)
        }
        .padding(.horizontal, Theme.mediumPadding)
        .padding(.vertical, Theme.smallPadding)
        .background(
            RoundedRectangle(cornerRadius: Theme.smallRadius)
                .fill(Theme.tertiaryBackgroundColor)
        )
    }
}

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

#Preview {
    ZStack {
        Color.black.opacity(0.5)
        DefaultAppPromptView(
            isPresented: .constant(true),
            onSetDefault: {}
        )
    }
    .frame(width: 500, height: 400)
}
