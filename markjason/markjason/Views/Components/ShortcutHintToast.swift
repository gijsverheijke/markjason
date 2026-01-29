import SwiftUI

/// Toast that shows "Next time, press ⌘X" hints
struct ShortcutHintToast: View {
    let hint: ShortcutHint
    
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "lightbulb.fill")
                .font(.system(size: 12))
                .foregroundColor(Theme.warningColor)
            
            Text("Next time, press ")
                .font(.system(size: 12))
                .foregroundColor(Theme.secondaryTextColor)
            +
            Text(hint.shortcut)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundColor(Theme.accentColor)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: Theme.smallRadius)
                .fill(Theme.secondaryBackgroundColor.opacity(0.95))
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.smallRadius)
                .stroke(Theme.accentColor.opacity(0.2), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.2), radius: 8, x: 0, y: 4)
    }
}

/// Overlay container for the toast - positioned in bottom-right
struct ShortcutHintOverlay: View {
    // Access singleton directly - reading @Observable properties in body creates observation
    private var currentHint: ShortcutHint? {
        ShortcutHintService.shared.currentHint
    }
    
    var body: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                if let hint = currentHint {
                    ShortcutHintToast(hint: hint)
                        .transition(.opacity.combined(with: .move(edge: .trailing)))
                }
            }
            .padding(.trailing, 16)
            .padding(.bottom, 48) // Above the help anchor
        }
        .animation(.easeInOut(duration: 0.15), value: currentHint)
    }
}

#Preview {
    ZStack {
        Theme.backgroundColor.ignoresSafeArea()
        
        ShortcutHintToast(hint: ShortcutHint(shortcut: "⌘E", description: "Toggle preview"))
    }
}
