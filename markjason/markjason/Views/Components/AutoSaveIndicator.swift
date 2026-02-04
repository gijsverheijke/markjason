import SwiftUI

/// Indicator that shows save state based on document.hasUnsavedChanges (single source of truth).
/// No longer uses AutoSaveState enum - derives everything from document state.
struct AutoSaveIndicator: View {
    let hasUnsavedChanges: Bool
    let isSaving: Bool
    @Binding var isEnabled: Bool

    @State private var isHovering: Bool = false
    @State private var isRotating: Bool = false

    /// When auto-save is disabled, show alert styling
    private var isAlert: Bool {
        !isEnabled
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

                // Reveal label on hover (non-alert state only, alert already shows text)
                if isHovering && !isAlert {
                    Text("Auto-save")
                        .font(.system(size: 11))
                        .transition(.opacity.combined(with: .move(edge: .leading)))
                }

                if isAlert {
                    Text("AUTO-SAVE OFF")
                        .font(.system(size: 10, weight: .semibold))
                        .transition(.opacity)
                }
            }
            .foregroundColor(indicatorColor)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: Theme.smallRadius)
                    .fill(backgroundFill)
            )
            .shadow(
                color: isAlert ? Theme.errorColor.opacity(0.3) : .clear,
                radius: 4, x: 0, y: 0
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.linear(duration: 0.1)) {
                isHovering = hovering
            }
        }
        .contentShape(Rectangle())
        .onChange(of: isSaving) { _, saving in
            if saving {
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
        .accessibilityLabel(accessibilityLabel)
        .help(isEnabled ? "Click to disable auto-save" : "Click to enable auto-save")
    }

    @ViewBuilder
    private var indicatorIcon: some View {
        if !isEnabled {
            // Disabled state - red Apollo LED dot
            Circle()
                .fill(Theme.ledGradient(color: .error, radius: 5))
                .frame(width: 8, height: 8)
                .apolloGlow(outerRadius: 6, innerRadius: 2, color: .error)
        } else if isSaving {
            // Saving - spinning arrows
            Image(systemName: "arrow.triangle.2.circlepath")
        } else if hasUnsavedChanges {
            // Unsaved - Apollo-style backlit LED dot
            Circle()
                .fill(Theme.ledGradient(radius: 5))
                .frame(width: 8, height: 8)
                .apolloGlow(outerRadius: 6, innerRadius: 2)
        } else {
            // Saved - checkmark
            Image(systemName: "checkmark")
        }
    }

    private var indicatorColor: Color {
        if isAlert {
            return Theme.errorColor
        } else if isHovering {
            return Theme.primaryTextColor  // Brighten on hover
        } else {
            // LED dot handles its own color via gradient
            return Theme.tertiaryTextColor
        }
    }
    
    private var backgroundFill: Color {
        if isAlert {
            return Theme.errorColor.opacity(isHovering ? 0.25 : 0.15)
        } else if isHovering {
            // Subtle hover effect for normal (non-alert) state
            return Theme.tertiaryBackgroundColor
        } else {
            return Color.clear
        }
    }
    
    private var accessibilityLabel: String {
        if !isEnabled {
            return "Auto-save disabled. Click to enable."
        } else if isSaving {
            return "Auto-save: Saving..."
        } else if hasUnsavedChanges {
            return "Auto-save: Unsaved changes"
        } else {
            return "Auto-save: Saved"
        }
    }
}

#Preview {
    VStack(spacing: 20) {
        Text("Enabled states (derive from hasUnsavedChanges):")
            .foregroundColor(Theme.secondaryTextColor)
        HStack(spacing: 20) {
            AutoSaveIndicator(hasUnsavedChanges: false, isSaving: false, isEnabled: .constant(true))
            AutoSaveIndicator(hasUnsavedChanges: false, isSaving: true, isEnabled: .constant(true))
            AutoSaveIndicator(hasUnsavedChanges: true, isSaving: false, isEnabled: .constant(true))
        }

        Text("Disabled state (RED ALERT):")
            .foregroundColor(Theme.secondaryTextColor)
        AutoSaveIndicator(hasUnsavedChanges: false, isSaving: false, isEnabled: .constant(false))
    }
    .padding()
    .background(Theme.secondaryBackgroundColor)
}
