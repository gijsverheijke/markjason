import SwiftUI

/// Prominent banner suggesting to change file extension to .env
/// Appears at bottom of editor when content looks like environment variables
struct EnvSuggestionBanner: View {
    let onAccept: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: Theme.largePadding) {
            Image(systemName: "doc.badge.gearshape.fill")
                .font(.system(size: 24))
                .foregroundColor(Theme.envColor)

            VStack(alignment: .leading, spacing: 4) {
                Text("This looks like a .env file")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Theme.primaryTextColor)
                
                Text("Change the extension to enable syntax highlighting")
                    .font(.system(size: 13))
                    .foregroundColor(Theme.secondaryTextColor)
            }

            Spacer()

            Button("Change to .env") {
                onAccept()
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.envColor)
            .font(.system(size: 14, weight: .semibold))
            .controlSize(.large)

            Button {
                onDismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 20))
                    .foregroundColor(Theme.tertiaryTextColor)
            }
            .buttonStyle(.borderless)
            .contentShape(Rectangle())
        }
        .padding(.horizontal, Theme.largePadding * 1.5)
        .padding(.vertical, Theme.mediumPadding * 1.5)
        .background(Theme.envColor.opacity(0.15))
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
