import SwiftUI

struct ModeToggle: View {
    @Binding var isRenderMode: Bool
    var documentId: UUID?
    var showShortcutHint: Bool = true

    private var document: OpenDocument? {
        guard let docId = documentId else { return nil }
        return DocumentManager.shared.openDocuments.first(where: { $0.id == docId })
    }

    var body: some View {
        HStack(spacing: 8) {
            // Pill toggle
            HStack(spacing: 0) {
                togglePill(
                    title: "Raw",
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
            
            // Keyboard shortcut hint - larger and clearer
            if showShortcutHint {
                HStack(spacing: 2) {
                    Text("⌘")
                        .font(.system(size: 12, weight: .medium))
                    Text("E")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                }
                .foregroundColor(Theme.tertiaryTextColor)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Theme.tertiaryBackgroundColor.opacity(0.3))
                )
            }
        }
        .accessibilityIdentifier("modeToggle")
    }

    private func toggleMode(toRenderMode: Bool) {
        guard isRenderMode != toRenderMode else { return }

        withAnimation(Theme.quickAnimation) {
            document?.toggleRenderMode()
        }
        
        // Show shortcut hint when user clicks instead of using ⌘E
        ShortcutHintService.shared.showHint(shortcut: "⌘E", description: "Toggle preview")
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
                        .fill(isSelected
                            ? Theme.primaryTextColor    // Bright backlit surface
                            : Color.clear
                        )
                )
                .shadow(
                    color: isSelected ? Color.white.opacity(0.15) : .clear,
                    radius: 6, x: 0, y: 0
                )
                .shadow(
                    color: isSelected ? Color.white.opacity(0.1) : .clear,
                    radius: 2, x: 0, y: 0
                )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(accessibilityId)
    }
}

#Preview {
    VStack(spacing: 20) {
        ModeToggle(isRenderMode: .constant(false), documentId: nil)
        ModeToggle(isRenderMode: .constant(true), documentId: nil)
        ModeToggle(isRenderMode: .constant(false), documentId: nil, showShortcutHint: false)
    }
    .padding()
    .background(Theme.secondaryBackgroundColor)
}
