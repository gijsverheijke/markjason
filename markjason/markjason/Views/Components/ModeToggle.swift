import SwiftUI

struct ModeToggle: View {
    @Binding var isRenderMode: Bool
    var documentId: UUID?

    private var document: OpenDocument? {
        guard let docId = documentId else { return nil }
        return DocumentManager.shared.openDocuments.first(where: { $0.id == docId })
    }

    var body: some View {
        HStack(spacing: 8) {
            // Pill toggle
            HStack(spacing: 0) {
                togglePill(
                    title: "Edit",
                    isSelected: !isRenderMode,
                    accessibilityId: "rawModeButton"
                ) {
                    toggleMode(toRenderMode: false)
                }

                togglePill(
                    title: "Read",
                    isSelected: isRenderMode,
                    accessibilityId: "readModeButton"
                ) {
                    toggleMode(toRenderMode: true)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(Theme.tertiaryBackgroundColor.opacity(0.4))
            )
            
            // Keyboard shortcut hint
            Text("⌘E")
                .font(.system(size: 11, weight: .regular, design: .rounded))
                .foregroundColor(Theme.tertiaryTextColor.opacity(0.7))
        }
        .accessibilityIdentifier("modeToggle")
    }

    private func toggleMode(toRenderMode: Bool) {
        guard isRenderMode != toRenderMode else { return }

        withAnimation(Theme.quickAnimation) {
            document?.toggleRenderMode()
        }
    }

    private func togglePill(
        title: String,
        isSelected: Bool,
        accessibilityId: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title.uppercased())  // Apollo uppercase style
                .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                .foregroundColor(
                    isSelected
                        ? Theme.backgroundColor  // Dark text when lit
                        : Theme.tertiaryTextColor       // Muted when off
                )
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(isSelected ? AnyShapeStyle(Theme.ledGradient()) : AnyShapeStyle(Color.clear))
                )
                .apolloGlow(isLit: isSelected)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(accessibilityId)
    }
}

#Preview {
    VStack(spacing: 20) {
        ModeToggle(isRenderMode: .constant(false), documentId: nil)
        ModeToggle(isRenderMode: .constant(true), documentId: nil)
    }
    .padding()
    .background(Theme.secondaryBackgroundColor)
}
