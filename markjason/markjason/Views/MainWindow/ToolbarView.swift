import SwiftUI

struct ToolbarView: View {
    let documentType: DocumentType
    @Binding var isRenderMode: Bool
    let autoSaveState: AutoSaveState
    @Binding var autoSaveEnabled: Bool
    let validationResult: JSONValidationResult?

    var body: some View {
        HStack(spacing: Theme.mediumPadding) {
            // Document type badge
            documentTypeBadge

            Spacer()

            // Mode toggle for Markdown
            if documentType == .markdown {
                ModeToggle(isRenderMode: $isRenderMode)
            }

            // JSON validity badge
            if documentType == .json, let result = validationResult {
                JSONValidityBadge(result: result)
            }

            // Auto-save indicator
            AutoSaveIndicator(state: autoSaveState, isEnabled: $autoSaveEnabled)
        }
        .padding(.horizontal, Theme.mediumPadding)
        .padding(.vertical, Theme.smallPadding)
        .background(Theme.secondaryBackgroundColor)
    }

    private var documentTypeBadge: some View {
        Text(documentType.displayName)
            .font(.system(size: 11, weight: .medium))
            .foregroundColor(documentType == .markdown ? Theme.markdownColor : Theme.jsonColor)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: Theme.smallRadius)
                    .fill((documentType == .markdown ? Theme.markdownColor : Theme.jsonColor).opacity(0.15))
            )
    }
}

#Preview {
    VStack {
        ToolbarView(
            documentType: .markdown,
            isRenderMode: .constant(false),
            autoSaveState: .saved,
            autoSaveEnabled: .constant(true),
            validationResult: nil
        )
        ToolbarView(
            documentType: .json,
            isRenderMode: .constant(false),
            autoSaveState: .unsaved,
            autoSaveEnabled: .constant(true),
            validationResult: .valid
        )
        ToolbarView(
            documentType: .json,
            isRenderMode: .constant(false),
            autoSaveState: .saving,
            autoSaveEnabled: .constant(true),
            validationResult: .invalid(JSONValidationError(message: "Invalid", line: 1, column: 5))
        )
    }
    .frame(width: 600)
    .background(Theme.backgroundColor)
}
