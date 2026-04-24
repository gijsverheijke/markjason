import SwiftUI

struct BridgeNotificationToast: View {
    let notification: AgentBridgeNotification
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: Theme.smallPadding) {
                Image(systemName: "sparkles")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Theme.accentColor)

                Text(notification.title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.primaryTextColor)

                Spacer()

                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .semibold))
                }
                .buttonStyle(.plain)
                .foregroundColor(Theme.tertiaryTextColor)
            }

            if !notification.body.isEmpty {
                Text(notification.body)
                    .font(Theme.uiFont)
                    .foregroundColor(Theme.secondaryTextColor)
                    .lineLimit(3)
            }

            if let path = notification.path {
                Text(URL(fileURLWithPath: path).lastPathComponent)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(Theme.tertiaryTextColor)
                    .lineLimit(1)
            }
        }
        .padding(Theme.mediumPadding)
        .frame(width: 280)
        .background(
            RoundedRectangle(cornerRadius: Theme.mediumRadius)
                .fill(Theme.secondaryBackgroundColor)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.mediumRadius)
                .stroke(Theme.borderColor, lineWidth: 1)
        )
    }
}
