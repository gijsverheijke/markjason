import SwiftUI

struct JSONModeToggle: View {
    @Binding var isReadMode: Bool
    var showShortcutHint: Bool = true

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 0) {
                togglePill(title: "Raw", isSelected: !isReadMode) {
                    withAnimation(Theme.quickAnimation) {
                        isReadMode = false
                        AppSettings.shared.jsonReadMode = false
                    }
                }
                
                togglePill(title: "Read", isSelected: isReadMode) {
                    withAnimation(Theme.quickAnimation) {
                        isReadMode = true
                        AppSettings.shared.jsonReadMode = true
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Theme.tertiaryBackgroundColor.opacity(0.5))
            )

            // Keyboard shortcut hint
            if showShortcutHint {
                HStack(spacing: 2) {
                    Text("⌘")
                        .font(.system(size: 12, weight: .medium))
                    Text("E")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                }
                .foregroundColor(Theme.tertiaryTextColor)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Theme.tertiaryBackgroundColor.opacity(0.3))
                )
            }
        }
        .accessibilityIdentifier("jsonModeToggle")
    }

    private func togglePill(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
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
        .onHover { hovering in
            if hovering {
                NSCursor.arrow.push()
            } else {
                NSCursor.pop()
            }
        }
        .contentShape(Rectangle())
    }
}

#Preview {
    VStack(spacing: 20) {
        JSONModeToggle(isReadMode: .constant(false))
        JSONModeToggle(isReadMode: .constant(true))
    }
    .padding()
    .background(Theme.secondaryBackgroundColor)
}
