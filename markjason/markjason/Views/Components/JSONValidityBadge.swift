import SwiftUI

struct JSONValidityBadge: View {
    let result: JSONValidationResult

    @State private var isHovering: Bool = false

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(result.isValid ? Theme.successColor : Theme.errorColor)
                .frame(width: 6, height: 6)

            if isHovering {
                Text(result.isValid ? "Valid" : "Invalid")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.secondaryTextColor)
                    .transition(.opacity)
            }
        }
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
