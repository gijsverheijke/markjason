import SwiftUI

// MARK: - Action Button Hover Modifier

/// Hover effect for action buttons: brightens text and adds subtle background
struct ActionButtonHoverModifier: ViewModifier {
    @State private var isHovering = false
    
    func body(content: Content) -> some View {
        content
            .foregroundColor(isHovering ? Theme.primaryTextColor : Theme.tertiaryTextColor.opacity(0.6))
            .background(
                RoundedRectangle(cornerRadius: Theme.smallRadius)
                    .fill(isHovering ? Theme.tertiaryBackgroundColor : Color.clear)
            )
            .onHover { hovering in
                withAnimation(Theme.quickAnimation) {
                    isHovering = hovering
                }
            }
    }
}

// MARK: - Sidebar Row Hover Modifier

/// Hover effect for sidebar rows with exposed isHovering binding for X button reveal
struct SidebarRowHoverModifier: ViewModifier {
    @Binding var isHovering: Bool
    
    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: Theme.smallRadius)
                    .fill(isHovering ? Theme.sidebarHoverColor : Theme.sidebarBackgroundColor.opacity(0.001))
            )
            .onHover { hovering in
                withAnimation(Theme.quickAnimation) {
                    isHovering = hovering
                }
            }
    }
}

// MARK: - View Extensions

extension View {
    /// Applies action button hover effect (text brightening + background)
    func actionButtonHover() -> some View {
        modifier(ActionButtonHoverModifier())
    }
    
    /// Applies sidebar row hover effect with exposed isHovering state for X button reveal
    func sidebarRowHover(isHovering: Binding<Bool>) -> some View {
        modifier(SidebarRowHoverModifier(isHovering: isHovering))
    }
}
