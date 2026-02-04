import SwiftUI

/// Banner shown when a file has been modified externally and the user has unsaved local changes
/// with auto-save disabled. User must choose to reload or keep local changes.
struct ExternalChangeBanner: View {
    let onReload: () -> Void
    let onKeepLocal: () -> Void

    var body: some View {
        HStack(spacing: Theme.mediumPadding) {
            // Amber Apollo LED indicator
            Circle()
                .fill(Theme.ledGradient(color: .warning, radius: 5))
                .frame(width: 10, height: 10)
                .apolloGlow(outerRadius: 6, innerRadius: 2, color: .warning)

            Text("File externally edited")
                .font(Theme.uiFont)
                .foregroundColor(Theme.primaryTextColor)

            Spacer()

            HStack(spacing: Theme.smallPadding) {
                Button(action: onReload) {
                    Text("Reload")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(Theme.primaryTextColor)
                        .padding(.horizontal, Theme.smallPadding + 2)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
                .background(Theme.tertiaryBackgroundColor)
                .cornerRadius(Theme.smallRadius)
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.smallRadius)
                        .stroke(Theme.borderColor, lineWidth: 1)
                )

                Button(action: onKeepLocal) {
                    Text("Keep Local")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(Theme.secondaryTextColor)
                        .padding(.horizontal, Theme.smallPadding + 2)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
                .background(Theme.tertiaryBackgroundColor)
                .cornerRadius(Theme.smallRadius)
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.smallRadius)
                        .stroke(Theme.borderColor, lineWidth: 1)
                )
            }
        }
        .padding(.horizontal, Theme.mediumPadding)
        .padding(.vertical, Theme.smallPadding)
        .background(Theme.secondaryBackgroundColor.opacity(0.97))
        .cornerRadius(Theme.mediumRadius)
        .overlay(
            RoundedRectangle(cornerRadius: Theme.mediumRadius)
                .stroke(Theme.warningColor.opacity(0.3), lineWidth: 1)
        )
    }
}

#Preview {
    VStack(spacing: 0) {
        ExternalChangeBanner(
            onReload: { print("Reload") },
            onKeepLocal: { print("Keep Local") }
        )
        .padding(.top, Theme.mediumPadding)
        .padding(.horizontal, 60)
        Spacer()
    }
    .frame(width: 600, height: 200)
    .background(Theme.backgroundColor)
}
