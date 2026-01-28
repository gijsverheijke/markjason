import SwiftUI

struct AutoSaveIndicator: View {
    let state: AutoSaveState
    @Binding var isEnabled: Bool

    @State private var isHovering: Bool = false
    @State private var isRotating: Bool = false

    /// Derives `.disabled` automatically when `isEnabled == false`
    private var effectiveState: AutoSaveState {
        isEnabled ? state : .disabled
    }

    private var isAlert: Bool {
        effectiveState == .disabled
    }

    var body: some View {
        Button {
            withAnimation(Theme.quickAnimation) {
                isEnabled.toggle()
            }
        } label: {
            HStack(spacing: 4) {
                indicatorIcon
                    .font(.system(size: isAlert ? 11 : 10))
                    .rotationEffect(.degrees(isRotating ? 360 : 0))

                if isAlert {
                    Text("AUTO-SAVE OFF")
                        .font(.system(size: 10, weight: .semibold))
                        .transition(.opacity)
                }
            }
            .foregroundColor(indicatorColor)
            .padding(.horizontal, isAlert ? 8 : 4)
            .padding(.vertical, isAlert ? 4 : 2)
            .background(
                RoundedRectangle(cornerRadius: 4)
                    .fill(isAlert
                        ? Theme.errorColor.opacity(isHovering ? 0.25 : 0.15)
                        : Color.clear)
            )
            .shadow(
                color: isAlert ? Theme.errorColor.opacity(0.3) : .clear,
                radius: 4, x: 0, y: 0
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(Theme.quickAnimation) {
                isHovering = hovering
            }
        }
        .contentShape(Rectangle())
        .onChange(of: effectiveState) { _, newState in
            if newState == .saving {
                withAnimation(.linear(duration: 1).repeatForever(autoreverses: false)) {
                    isRotating = true
                }
            } else {
                withAnimation(.default) {
                    isRotating = false
                }
            }
        }
        .accessibilityIdentifier("autoSaveIndicator")
        .accessibilityLabel(effectiveState == .disabled
            ? "Auto-save disabled. Click to enable."
            : "Auto-save \(effectiveState.displayText)")
        .help(isEnabled ? "Click to disable auto-save" : "Click to enable auto-save")
    }

    @ViewBuilder
    private var indicatorIcon: some View {
        switch effectiveState {
        case .saved:
            Image(systemName: "checkmark")
        case .saving:
            Image(systemName: "arrow.triangle.2.circlepath")
        case .unsaved:
            Image(systemName: "circle.fill")
        case .disabled:
            Image(systemName: "exclamationmark.triangle.fill")
        }
    }

    private var indicatorColor: Color {
        isAlert ? Theme.errorColor : Theme.tertiaryTextColor
    }
}

#Preview {
    VStack(spacing: 20) {
        Text("Enabled states (inconspicuous):")
            .foregroundColor(Theme.secondaryTextColor)
        HStack(spacing: 20) {
            AutoSaveIndicator(state: .saved, isEnabled: .constant(true))
            AutoSaveIndicator(state: .saving, isEnabled: .constant(true))
            AutoSaveIndicator(state: .unsaved, isEnabled: .constant(true))
        }

        Text("Disabled state (RED ALERT):")
            .foregroundColor(Theme.secondaryTextColor)
        AutoSaveIndicator(state: .disabled, isEnabled: .constant(false))
    }
    .padding()
    .background(Theme.secondaryBackgroundColor)
}
