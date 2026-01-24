import SwiftUI

struct ModeToggle: View {
    @Binding var isRenderMode: Bool
    var documentId: UUID?
    var showShortcutHint: Bool = true

    var body: some View {
        HStack(spacing: 8) {
            // Pill toggle
            HStack(spacing: 0) {
                togglePill(
                    title: "Raw",
                    isSelected: !isRenderMode,
                    accessibilityId: "rawModeButton"
                ) {
                    captureScrollAndSwitchMode(toRenderMode: false)
                }
                
                togglePill(
                    title: "Read",
                    isSelected: isRenderMode,
                    accessibilityId: "readModeButton"
                ) {
                    captureScrollAndSwitchMode(toRenderMode: true)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Theme.tertiaryBackgroundColor.opacity(0.5))
            )
            
            // Keyboard shortcut hint
            if showShortcutHint {
                Text("⌘E")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundColor(Theme.tertiaryTextColor)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(Theme.tertiaryTextColor.opacity(0.3), lineWidth: 1)
                    )
            }
        }
        .accessibilityIdentifier("modeToggle")
    }

    private func captureScrollAndSwitchMode(toRenderMode: Bool) {
        guard isRenderMode != toRenderMode else { return }

        if let docId = documentId {
            NotificationCenter.default.post(name: .captureScrollPosition, object: docId)
        }

        withAnimation(Theme.quickAnimation) {
            isRenderMode = toRenderMode
            AppSettings.shared.markdownPreviewMode = toRenderMode
        }

        if !toRenderMode, let docId = documentId {
            let sourceLine = DocumentManager.shared.openDocuments
                .first(where: { $0.id == docId })?.scrollSourceLine ?? 0

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                NotificationCenter.default.post(
                    name: .focusEditor,
                    object: docId,
                    userInfo: ["sourceLine": sourceLine]
                )
            }
        }
    }

    private func togglePill(
        title: String,
        isSelected: Bool,
        accessibilityId: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: isSelected ? .medium : .regular))
                .foregroundColor(isSelected ? Theme.primaryTextColor : Theme.secondaryTextColor)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 5)
                        .fill(isSelected ? Theme.tertiaryBackgroundColor : Color.clear)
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
