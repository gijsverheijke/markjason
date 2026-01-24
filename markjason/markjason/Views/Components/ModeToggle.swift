import SwiftUI

struct ModeToggle: View {
    @Binding var isRenderMode: Bool
    var documentId: UUID?

    var body: some View {
        HStack(spacing: 4) {
            toggleButton(
                title: "Raw",
                isSelected: !isRenderMode,
                accessibilityId: "rawModeButton"
            ) {
                captureScrollAndSwitchMode(toRenderMode: false)
            }

            Text("·")
                .font(.system(size: 11))
                .foregroundColor(Theme.tertiaryTextColor)

            toggleButton(
                title: "Read",
                isSelected: isRenderMode,
                accessibilityId: "readModeButton"
            ) {
                captureScrollAndSwitchMode(toRenderMode: true)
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

    private func toggleButton(
        title: String,
        isSelected: Bool,
        accessibilityId: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(Theme.uiFont)
                .foregroundColor(isSelected ? Theme.primaryTextColor : Theme.tertiaryTextColor)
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
