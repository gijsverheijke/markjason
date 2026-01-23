import SwiftUI

struct ModeToggle: View {
    @Binding var isRenderMode: Bool
    var documentId: UUID?

    var body: some View {
        HStack(spacing: 0) {
            toggleButton(
                title: "Raw",
                icon: "chevron.left.forwardslash.chevron.right",
                isSelected: !isRenderMode
            ) {
                captureScrollAndSwitchMode(toRenderMode: false)
            }

            toggleButton(
                title: "Read",
                icon: "book",
                isSelected: isRenderMode
            ) {
                captureScrollAndSwitchMode(toRenderMode: true)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: Theme.smallRadius)
                .fill(Theme.tertiaryBackgroundColor)
        )
    }

    private func captureScrollAndSwitchMode(toRenderMode: Bool) {
        // Don't switch if already in desired mode
        guard isRenderMode != toRenderMode else { return }

        // Post notification to capture scroll position before switching
        if let docId = documentId {
            NotificationCenter.default.post(name: .captureScrollPosition, object: docId)
        }

        // Small delay to allow scroll capture, then switch mode
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) {
            withAnimation(Theme.defaultAnimation) {
                isRenderMode = toRenderMode
                AppSettings.shared.markdownPreviewMode = toRenderMode
            }

            // If switching to Raw mode, send focusEditor notification to restore scroll
            if !toRenderMode, let docId = documentId {
                // Get scroll percentage from document
                let scrollPercent = DocumentManager.shared.openDocuments
                    .first(where: { $0.id == docId })?.scrollPercentage ?? 0

                // Delay to allow SyntaxTextView to be created
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    NotificationCenter.default.post(
                        name: .focusEditor,
                        object: docId,
                        userInfo: ["scrollPercent": scrollPercent]
                    )
                }
            }
        }
    }

    private func toggleButton(
        title: String,
        icon: String,
        isSelected: Bool,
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
