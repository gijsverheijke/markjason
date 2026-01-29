import SwiftUI

struct FirstRunOnboarding: View {
    @Binding var isPresented: Bool
    
    var body: some View {
        VStack(spacing: Theme.largePadding) {
            // Header
            VStack(spacing: Theme.mediumPadding) {
                Text("Welcome to markjason")
                    .font(.system(size: 24, weight: .light))
                    .foregroundColor(Theme.primaryTextColor)
                
                Text("The fastest way to read and edit specs, prompts, and configs")
                    .font(.system(size: 13))
                    .foregroundColor(Theme.secondaryTextColor)
                    .multilineTextAlignment(.center)
            }
            
            // Shortcuts
            VStack(spacing: Theme.mediumPadding) {
                shortcutRow(key: "⌘⇧N", description: "New from clipboard")
                shortcutRow(key: "⌘E", description: "Toggle preview mode")
                shortcutRow(key: "⌘⇧M", description: "Markdown syntax")
                shortcutRow(key: "⌘/", description: "All shortcuts")
            }
            .padding(.vertical, Theme.mediumPadding)
            
            // Single action button
            Button {
                dismiss()
            } label: {
                Text("Get Started")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Theme.mediumPadding)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.smallRadius)
                            .fill(Theme.accentColor)
                    )
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.return, modifiers: [])
        }
        .padding(Theme.largePadding * 1.5)
        .frame(width: 360)
        .background(
            RoundedRectangle(cornerRadius: Theme.largeRadius)
                .fill(Theme.secondaryBackgroundColor)
        )
        .shadow(color: .black.opacity(0.4), radius: 30, x: 0, y: 15)
    }
    
    private func shortcutRow(key: String, description: String) -> some View {
        HStack {
            Text(key)
                .font(.system(size: 14, weight: .medium, design: .monospaced))
                .foregroundColor(Theme.accentColor)
                .frame(width: 50, alignment: .center)
                .padding(.vertical, 6)
                .padding(.horizontal, 8)
                .background(
                    RoundedRectangle(cornerRadius: Theme.smallRadius)
                        .fill(Theme.tertiaryBackgroundColor)
                )
            
            Text(description)
                .font(.system(size: 14))
                .foregroundColor(Theme.primaryTextColor)
            
            Spacer()
        }
    }
    
    private func dismiss() {
        AppSettings.shared.hasSeenOnboarding = true
        isPresented = false
    }
}

#Preview {
    ZStack {
        Color.black.opacity(0.5)
        FirstRunOnboarding(isPresented: .constant(true))
    }
    .frame(width: 500, height: 400)
}
