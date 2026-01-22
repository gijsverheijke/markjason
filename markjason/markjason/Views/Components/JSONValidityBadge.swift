import SwiftUI

struct JSONValidityBadge: View {
    let result: JSONValidationResult

    @State private var isHovering: Bool = false

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: result.isValid ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(.system(size: 12))

            if isHovering {
                Text(result.isValid ? "Valid JSON" : "Invalid JSON")
                    .font(.system(size: 11, weight: .medium))
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }
        }
        .foregroundColor(result.isValid ? Theme.successColor : Theme.errorColor)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: Theme.smallRadius)
                .fill((result.isValid ? Theme.successColor : Theme.errorColor).opacity(0.1))
        )
        .onHover { hovering in
            withAnimation(Theme.quickAnimation) {
                isHovering = hovering
            }
        }
        .help(result.error?.displayMessage ?? "JSON is valid")
    }
}

#Preview {
    HStack(spacing: 20) {
        JSONValidityBadge(result: .valid)
        JSONValidityBadge(result: .invalid(JSONValidationError(
            message: "Expected comma",
            line: 5,
            column: 10
        )))
    }
    .padding()
    .background(Theme.secondaryBackgroundColor)
}
