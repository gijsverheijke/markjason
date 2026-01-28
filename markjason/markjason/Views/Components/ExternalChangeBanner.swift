import SwiftUI

/// Banner shown when a file has been modified externally and the user has unsaved local changes
/// with auto-save disabled. User must choose to reload or keep local changes.
struct ExternalChangeBanner: View {
    let onReload: () -> Void
    let onKeepLocal: () -> Void

    var body: some View {
        HStack(spacing: Theme.mediumPadding) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 16))
                .foregroundColor(.orange)

            Text("File changed externally")
                .font(Theme.uiFont)
                .foregroundColor(Theme.primaryTextColor)

            Spacer()

            Button("Reload") {
                onReload()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            Button("Keep Local") {
                onKeepLocal()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .padding(.horizontal, Theme.largePadding)
        .padding(.vertical, Theme.smallPadding + 2)
        .background(Color.orange.opacity(0.15))
    }
}

#Preview {
    VStack(spacing: 0) {
        ExternalChangeBanner(
            onReload: { print("Reload") },
            onKeepLocal: { print("Keep Local") }
        )
        Spacer()
    }
    .frame(width: 600, height: 200)
    .background(Theme.backgroundColor)
}
