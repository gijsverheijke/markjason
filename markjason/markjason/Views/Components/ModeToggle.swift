import SwiftUI

struct ModeToggle: View {
    @Binding var isRenderMode: Bool
    var documentId: UUID?

    var body: some View {
        HStack(spacing: 0) {
            toggleButton(
                title: "Raw",
                icon: "chevron.left.forwardslash.chevron.right",
                isSelected: !isRenderMode,
                accessibilityId: "rawModeButton"
            ) {
                captureScrollAndSwitchMode(toRenderMode: false)
            }

            toggleButton(
                title: "Read",
                icon: "book",
                isSelected: isRenderMode,
                accessibilityId: "readModeButton"
            ) {
                captureScrollAndSwitchMode(toRenderMode: true)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: Theme.smallRadius)
                .fill(Theme.tertiaryBackgroundColor)
        )
        .accessibilityIdentifier("modeToggle")
    }

    private func captureScrollAndSwitchMode(toRenderMode: Bool) {
        // Don't switch if already in desired mode
        guard isRenderMode != toRenderMode else { return }

        // Post notification to capture scroll position before switching
        if let docId = documentId {
            NotificationCenter.default.post(name: .captureScrollPosition, object: docId)
        }

        // Switch mode immediately for snappy response
        withAnimation(Theme.quickAnimation) {
            isRenderMode = toRenderMode
            AppSettings.shared.markdownPreviewMode = toRenderMode
        }

        // If switching to Raw mode, send focusEditor notification to restore scroll
        if !toRenderMode, let docId = documentId {
            // Get source line from document
            let sourceLine = DocumentManager.shared.openDocuments
                .first(where: { $0.id == docId })?.scrollSourceLine ?? 0

            // Minimal delay to allow SyntaxTextView to be created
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
        icon: String,
        isSelected: Bool,
        accessibilityId: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10))
                Text(title)
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundColor(isSelected ? Theme.primaryTextColor : Theme.secondaryTextColor)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .frame(minWidth: 50, minHeight: 24)
            .contentShape(Rectangle())
            .background(
                RoundedRectangle(cornerRadius: Theme.smallRadius - 1)
                    .fill(isSelected ? Theme.secondaryBackgroundColor : Color.clear)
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
    }
    .padding()
    .background(Theme.secondaryBackgroundColor)
}
