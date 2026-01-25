import SwiftUI

struct JSONEditorView: View {
    @Binding var text: String
    let validationResult: JSONValidationResult
    var documentId: UUID?

    var body: some View {
        VStack(spacing: 0) {
            EditorFindOverlay(text: $text, documentId: documentId) { topInset in
                SyntaxTextView(
                    text: $text,
                    language: "json",
                    documentId: documentId,
                    additionalTopInset: topInset
                )
                .background(Theme.editorBackgroundColor)
            }

            // Error bar at bottom
            if let error = validationResult.error {
                errorBar(error)
            }
        }
    }

    private func errorBar(_ error: JSONValidationError) -> some View {
        Button(action: {
            jumpToError(error)
        }) {
            HStack(spacing: Theme.smallPadding) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundColor(Theme.errorColor)
                    .font(.system(size: 12))

                Text(error.displayMessage)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Theme.errorColor)
                    .lineLimit(1)

                Spacer()

                if error.line != nil {
                    Text("Click to jump")
                        .font(.system(size: 10))
                        .foregroundColor(Theme.errorColor.opacity(0.7))
                }
            }
            .padding(.horizontal, Theme.mediumPadding)
            .padding(.vertical, Theme.smallPadding)
            .background(Theme.errorColor.opacity(0.1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .cursor(.pointingHand)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private func jumpToError(_ error: JSONValidationError) {
        guard let line = error.line, let docId = documentId else { return }

        NotificationCenter.default.post(
            name: .focusEditor,
            object: docId,
            userInfo: [
                "sourceLine": line,
                "placeCursorAtVisibleStart": true
            ]
        )
    }
}

#Preview("Valid JSON") {
    JSONEditorView(
        text: .constant("""
        {
            "name": "markjason",
            "version": "1.0.0",
            "features": [
                "markdown",
                "json"
            ]
        }
        """),
        validationResult: .valid
    )
    .frame(width: 600, height: 400)
}

#Preview("Invalid JSON") {
    JSONEditorView(
        text: .constant("""
        {
            "name": "markjason"
            "version": "1.0.0"
        }
        """),
        validationResult: .invalid(JSONValidationError(
            message: "Expected comma separator",
            line: 3,
            column: 5
        ))
    )
    .frame(width: 600, height: 400)
}
