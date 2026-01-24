import SwiftUI

enum Theme {
    // MARK: - Background Colors (from BRAND.md)
    static let backgroundColor = Color(hex: "0d0d0d")          // Primary: near-black
    static let secondaryBackgroundColor = Color(hex: "1a1a1a") // Panels, cards
    static let tertiaryBackgroundColor = Color(hex: "262626")  // Hover states, borders

    // MARK: - Text Colors (from BRAND.md - no pure white)
    static let primaryTextColor = Color(hex: "f5f5f5")         // Off-white, easier on eyes
    static let secondaryTextColor = Color(hex: "a0a0a0")       // Muted, for metadata
    static let tertiaryTextColor = Color(hex: "666666")        // Disabled states

    // MARK: - Accent Colors
    static let accentColor = Color(hex: "4a9eff")  // Blue for actions
    static let successColor = Color(hex: "4ade80")  // Green for valid
    static let errorColor = Color(hex: "f87171")    // Red for errors
    static let warningColor = Color(hex: "fbbf24")  // Yellow for warnings

    // MARK: - File Type Colors
    static let markdownColor = Color(hex: "60a5fa")  // Blue for .md
    static let jsonColor = Color(hex: "fb923c")      // Orange for .json

    // MARK: - Editor Colors
    static let editorBackgroundColor = Color(hex: "0d0d0d")    // Match primary background
    static let lineNumberColor = Color(hex: "4a4a4a")
    static let cursorColor = Color(hex: "f5f5f5")              // Off-white, not pure white
    static let selectionColor = Color(hex: "3a3a5a")

    // MARK: - Sidebar Colors
    static let sidebarBackgroundColor = Color(hex: "0d0d0d")   // Match primary background
    static let sidebarHoverColor = Color(hex: "1a1a1a")        // Secondary level
    static let sidebarSelectedColor = Color(hex: "262626")     // Tertiary level

    // MARK: - Border Colors
    static let borderColor = Color(hex: "262626")              // Tertiary level
    static let dividerColor = Color(hex: "1a1a1a")             // Secondary level

    // MARK: - Fonts
    static let monospacedFont = Font.system(.body, design: .monospaced)
    static let editorFont = Font.system(size: 14, weight: .regular, design: .monospaced)
    static let previewFont = Font.system(size: 15, weight: .regular, design: .serif)
    static let sidebarFont = Font.system(size: 13, weight: .regular)

    // MARK: - Spacing
    static let smallPadding: CGFloat = 4
    static let mediumPadding: CGFloat = 8
    static let largePadding: CGFloat = 16

    // MARK: - Corner Radius
    static let smallRadius: CGFloat = 4
    static let mediumRadius: CGFloat = 8
    static let largeRadius: CGFloat = 12

    // MARK: - Animation
    static let defaultAnimation = Animation.easeInOut(duration: 0.2)
    static let quickAnimation = Animation.easeOut(duration: 0.15)
}

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }

    var nsColor: NSColor {
        NSColor(self)
    }
}
