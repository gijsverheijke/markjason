import SwiftUI

struct JSONEditorView: View {
    @Binding var text: String
    let validationResult: JSONValidationResult
    var documentId: UUID?

    var body: some View {
        VStack(spacing: 0) {
            SyntaxTextView(text: $text, language: "json", documentId: documentId)
                .background(Theme.editorBackgroundColor)

            // Error bar at bottom
            if let error = validationResult.error {
                errorBar(error)
            }
        }
    }

    private func errorBar(_ error: JSONValidationError) -> some View {
        HStack(spacing: Theme.smallPadding) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(Theme.errorColor)
                .font(.system(size: 12))

            Text(error.displayMessage)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(Theme.errorColor)
                .lineLimit(1)

            Spacer()
        }
        .padding(.horizontal, Theme.mediumPadding)
        .padding(.vertical, Theme.smallPadding)
        .background(Theme.errorColor.opacity(0.1))
        .transition(.move(edge: .bottom).combined(with: .opacity))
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
