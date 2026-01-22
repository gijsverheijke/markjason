import SwiftUI

struct AutoSaveIndicator: View {
    let state: AutoSaveState
    @Binding var isEnabled: Bool

    @State private var isHovering: Bool = false

    var body: some View {
        Button {
            withAnimation(Theme.quickAnimation) {
                isEnabled.toggle()
            }
        } label: {
            HStack(spacing: 4) {
                indicatorIcon
                    .font(.system(size: 12))

                if isHovering || state == .saving || state == .unsaved {
                    Text(state.displayText)
                        .font(.system(size: 11, weight: .medium))
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
            }
            .foregroundColor(indicatorColor)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: Theme.smallRadius)
                    .fill(indicatorColor.opacity(0.1))
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(Theme.quickAnimation) {
                isHovering = hovering
            }
        }
        .help(isEnabled ? "Click to disable auto-save" : "Click to enable auto-save")
    }

    @ViewBuilder
    private var indicatorIcon: some View {
        switch state {
        case .saved:
            Image(systemName: "checkmark.circle.fill")
        case .saving:
            Image(systemName: "arrow.triangle.2.circlepath")
                .rotationEffect(.degrees(isHovering ? 360 : 0))
                .animation(.linear(duration: 1).repeatForever(autoreverses: false), value: state == .saving)
        case .unsaved:
            Image(systemName: "circle")
        case .disabled:
            Image(systemName: "xmark.circle")
        }
    }

    private var indicatorColor: Color {
        switch state {
        case .saved:
            return Theme.successColor
        case .saving:
            return Theme.warningColor
        case .unsaved:
            return Theme.warningColor
        case .disabled:
            return Theme.secondaryTextColor
        }
    }
}

#Preview {
    HStack(spacing: 20) {
        AutoSaveIndicator(state: .saved, isEnabled: .constant(true))
        AutoSaveIndicator(state: .saving, isEnabled: .constant(true))
        AutoSaveIndicator(state: .unsaved, isEnabled: .constant(true))
        AutoSaveIndicator(state: .disabled, isEnabled: .constant(false))
    }
    .padding()
    .background(Theme.secondaryBackgroundColor)
}
