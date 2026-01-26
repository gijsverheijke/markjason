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
                    .font(.system(size: 10))

                if isHovering || state == .saving {
                    Text(state.displayText)
                        .font(.system(size: 11))
                        .transition(.opacity)
                }
            }
            .foregroundColor(indicatorColor)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            if hovering {
                NSCursor.arrow.push()
            } else {
                NSCursor.pop()
            }
            withAnimation(Theme.quickAnimation) {
                isHovering = hovering
            }
        }
        .contentShape(Rectangle())
        .help(isEnabled ? "Click to disable auto-save" : "Click to enable auto-save")
    }

    @ViewBuilder
    private var indicatorIcon: some View {
        switch state {
        case .saved:
            Image(systemName: "checkmark")
        case .saving:
            Image(systemName: "arrow.triangle.2.circlepath")
        case .unsaved:
            Image(systemName: "circle.fill")
        case .disabled:
            Image(systemName: "xmark")
        }
    }

    private var indicatorColor: Color {
        switch state {
        case .saved:
            return Theme.tertiaryTextColor
        case .saving:
            return Theme.secondaryTextColor
        case .unsaved:
            return Theme.secondaryTextColor
        case .disabled:
            return Theme.tertiaryTextColor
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
