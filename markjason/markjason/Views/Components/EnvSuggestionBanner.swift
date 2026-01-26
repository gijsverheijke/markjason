import SwiftUI

/// Non-intrusive banner suggesting to change file extension to .env
/// Appears when content looks like environment variables but file is .md
struct EnvSuggestionBanner: View {
    let onAccept: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: Theme.mediumPadding) {
            Image(systemName: "doc.badge.gearshape")
                .font(.system(size: 12))
                .foregroundColor(Theme.envColor)

            Text("This looks like a .env file")
                .font(.system(size: 12))
                .foregroundColor(Theme.secondaryTextColor)

            Spacer()

            Button("Change to .env") {
                onAccept()
            }
            .buttonStyle(.borderless)
            .font(.system(size: 12, weight: .medium))
            .foregroundColor(Theme.envColor)

            Button {
                onDismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(Theme.tertiaryTextColor)
            }
            .buttonStyle(.borderless)
            .contentShape(Rectangle())
        }
        .padding(.horizontal, Theme.largePadding)
        .padding(.vertical, Theme.smallPadding)
        .background(Theme.secondaryBackgroundColor)
    }
}

#Preview {
    VStack(spacing: 0) {
        EnvSuggestionBanner(
            onAccept: { print("Accept") },
            onDismiss: { print("Dismiss") }
        )
        Spacer()
    }
    .frame(width: 600, height: 200)
    .background(Theme.backgroundColor)
}
