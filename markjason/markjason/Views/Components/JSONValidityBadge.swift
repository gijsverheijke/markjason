import SwiftUI

struct JSONValidityBadge: View {
    let result: JSONValidationResult

    @State private var isHovering: Bool = false

    var body: some View {
        HStack(spacing: 4) {
            // Apollo LED indicator - green for valid, red for invalid
            Circle()
                .fill(result.isValid ? Theme.ledGradient(color: .success, radius: 4) : Theme.ledGradient(color: .error, radius: 4))
                .frame(width: 8, height: 8)
                .apolloGlow(outerRadius: 5, innerRadius: 2, color: result.isValid ? .success : .error)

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
