import SwiftUI
import AppKit

enum Theme {
    // MARK: - Background Colors (warm dark - hint of brown, not pure gray)
    static let backgroundColor = Color(hex: "141210")          // Primary: warm near-black
    static let secondaryBackgroundColor = Color(hex: "1c1a17") // Panels, cards - warm
    static let tertiaryBackgroundColor = Color(hex: "252320")  // Hover states - warm

    // MARK: - Text Colors (softer contrast - easier on eyes)
    static let primaryTextColor = Color(hex: "e8e4df")         // Warm off-white
    static let secondaryTextColor = Color(hex: "9a958d")       // Warm muted
    static let tertiaryTextColor = Color(hex: "5c5852")        // Warm disabled

    // MARK: - Accent Colors (muted)
    static let accentColor = Color(hex: "6b9fcc")   // Softer blue
    static let shortcutAccentColor = Color(hex: "c7bead") // Warm bone for shortcut glyphs
    static let successColor = Color(hex: "7fb87f")  // Softer green
    static let errorColor = Color(hex: "d4847a")    // Softer red
    static let warningColor = Color(hex: "d4b57a")  // Softer yellow

    // MARK: - File Type Colors (subtle)
    static let markdownColor = Color(hex: "8bb8d4")  // Soft blue for .md
    static let jsonColor = Color(hex: "d4a878")      // Soft orange for .json
    static let envColor = Color(hex: "a78bfa")       // Soft purple for .env
    static let textColor = Color(hex: "9ec59a")      // Soft sage for generic text/code files

    // MARK: - Editor Colors (reuse base colors to avoid redundant allocations)
    static let editorBackgroundColor = backgroundColor         // Match primary background
    static let readModeBackgroundColor = Color(hex: "181614") // Slightly warmer for read mode
    static let readModeBorderColor = Color(hex: "2d2a26")    // Warm border for read mode
    static let lineNumberColor = Color(hex: "3d3a36")
    static let cursorColor = primaryTextColor                  // Warm off-white
    static let selectionColor = Color(hex: "3a3530")           // Warm selection
    
    // MARK: - Find Highlight Colors (saturated yellow for visibility)
    static let findHighlightColor = Color(hex: "E6C740")       // Saturated yellow for find matches
    static let findHighlightAlpha: CGFloat = 0.35              // Alpha for non-current matches
    static let findCurrentHighlightAlpha: CGFloat = 0.55       // Alpha for current match (brighter)

    // MARK: - Sidebar Colors (reuse base colors)
    static let sidebarBackgroundColor = backgroundColor        // Match primary
    static let sidebarHoverColor = secondaryBackgroundColor    // Secondary level
    static let sidebarSelectedColor = tertiaryBackgroundColor  // Tertiary level

    // MARK: - Border Colors (reuse base colors)
    static let borderColor = tertiaryBackgroundColor           // Barely visible
    static let dividerColor = secondaryBackgroundColor         // Nearly invisible

    // MARK: - JSON Syntax Colors (for read mode)
    static let jsonKeyColor = Color(hex: "8bb8d4")      // Soft blue for keys
    static let jsonStringColor = Color(hex: "98c379")   // Soft green for strings
    static let jsonNumberColor = Color(hex: "d19a66")   // Soft orange for numbers
    static let jsonBoolColor = Color(hex: "c678dd")     // Soft purple for booleans
    static let jsonNullColor = Color(hex: "5c5852")     // Muted for null

    // MARK: - Fonts (iA Writer family)
    // Mono: true monospace for raw editing
    // Quattro: proportional with monospace feel - for reading
    
    static let monospacedFont = Font.custom("iAWriterMonoS-Regular", size: 15)
    static let editorFont = monospacedFont                    // Alias for consistency
    static let editorFontBold = Font.custom("iAWriterMonoS-Bold", size: 15)
    static let editorFontItalic = Font.custom("iAWriterMonoS-Italic", size: 15)
    static let previewFont = Font.custom("iAWriterQuattroS-Regular", size: 17)
    static let previewFontBold = Font.custom("iAWriterQuattroS-Bold", size: 17)
    static let sidebarFont = Font.custom("iAWriterQuattroS-Regular", size: 13)
    static let uiFont = sidebarFont                           // Alias for consistency
    
    // NSFont versions for AppKit views
    static let editorNSFont = NSFont(name: "iAWriterMonoS-Regular", size: 15) ?? NSFont.monospacedSystemFont(ofSize: 15, weight: .regular)
    static let editorNSFontBold = NSFont(name: "iAWriterMonoS-Bold", size: 15) ?? NSFont.monospacedSystemFont(ofSize: 15, weight: .bold)

    // MARK: - Spacing (generous for calm feel)
    static let smallPadding: CGFloat = 6
    static let mediumPadding: CGFloat = 12
    static let largePadding: CGFloat = 24
    
    // MARK: - Editor Layout (iA Writer style)
    static let maxContentWidth: CGFloat = 800        // Max text width for readability
    static let editorLineHeight: CGFloat = 1.7       // Generous line height
    static let editorHorizontalInset: CGFloat = 0.15 // 15% of window width for margins

    // MARK: - Corner Radius
    static let smallRadius: CGFloat = 4
    static let mediumRadius: CGFloat = 8
    static let largeRadius: CGFloat = 12

    // MARK: - Animation (subtle)
    static let defaultAnimation = Animation.easeInOut(duration: 0.25)
    static let quickAnimation = Animation.easeOut(duration: 0.15)

    // MARK: - Apollo LED Colors (vintage backlit button aesthetic)
    // Default warm white LED
    static let ledCenterColor = Color(hex: "fffef8")     // Bright warm white center
    static let ledEdgeColor = Color(hex: "f0e8d8")       // Soft cream edge (modern)
    static let ledGlowColor = Color(hex: "f5e6c8")       // Warm glow for shadows

    // Red/Error Apollo LED colors
    static let ledErrorCenterColor = Color(hex: "fff0f0")  // Soft pink-white center
    static let ledErrorEdgeColor = Color(hex: "f0d0d0")    // Soft red edge
    static let ledErrorGlowColor = Color(hex: "f5c8c8")    // Soft red glow

    // Green/Success Apollo LED colors
    static let ledSuccessCenterColor = Color(hex: "f0fff0")  // Soft green-white center
    static let ledSuccessEdgeColor = Color(hex: "d0f0d0")    // Soft green edge
    static let ledSuccessGlowColor = Color(hex: "c8f5c8")    // Soft green glow

    // Amber/Warning Apollo LED colors
    static let ledWarningCenterColor = Color(hex: "fffaf0")  // Soft amber-white center
    static let ledWarningEdgeColor = Color(hex: "f0e0c0")    // Soft amber edge
    static let ledWarningGlowColor = Color(hex: "f5dcc0")    // Soft amber glow

    // MARK: - DSKY Phosphor Green (Apollo numeric display aesthetic)
    // The iconic green from Apollo guidance computer seven-segment displays
    static let dskyGreenColor = Color(hex: "66cc77")         // Primary DSKY green
    static let dskyGreenBrightColor = Color(hex: "88ee99")   // Brighter for active states
    static let dskyGreenGlowColor = Color(hex: "55bb66")     // Glow shadow color

    /// LED color variants for Apollo-style backlit effects
    enum LEDColor {
        case warm      // Default warm white
        case error     // Red
        case success   // Green
        case warning   // Amber

        var centerColor: Color {
            switch self {
            case .warm: return ledCenterColor
            case .error: return ledErrorCenterColor
            case .success: return ledSuccessCenterColor
            case .warning: return ledWarningCenterColor
            }
        }

        var edgeColor: Color {
            switch self {
            case .warm: return ledEdgeColor
            case .error: return ledErrorEdgeColor
            case .success: return ledSuccessEdgeColor
            case .warning: return ledWarningEdgeColor
            }
        }
    }

    /// Radial gradient for Apollo-style backlit LED effect
    /// - Parameters:
    ///   - color: LED color variant (default: .warm)
    ///   - radius: Gradient radius (default: 20)
    static func ledGradient(color: LEDColor = .warm, radius: CGFloat = 20) -> RadialGradient {
        RadialGradient(
            colors: [color.centerColor, color.edgeColor],
            center: .center,
            startRadius: 0,
            endRadius: radius
        )
    }

    // MARK: - Legacy Gradient Functions (Deprecated - use ledGradient(color:radius:) instead)

    /// Radial gradient for red/error Apollo LED
    @available(*, deprecated, message: "Use ledGradient(color: .error) instead")
    static func ledErrorGradient(radius: CGFloat = 20) -> RadialGradient {
        ledGradient(color: .error, radius: radius)
    }

    /// Radial gradient for green/success Apollo LED
    @available(*, deprecated, message: "Use ledGradient(color: .success) instead")
    static func ledSuccessGradient(radius: CGFloat = 20) -> RadialGradient {
        ledGradient(color: .success, radius: radius)
    }

    /// Radial gradient for amber/warning Apollo LED
    @available(*, deprecated, message: "Use ledGradient(color: .warning) instead")
    static func ledWarningGradient(radius: CGFloat = 20) -> RadialGradient {
        ledGradient(color: .warning, radius: radius)
    }
}

// MARK: - Apollo LED Glow Modifier
/// Applies the warm Apollo-style LED glow effect (shadows only, no fill)
struct ApolloGlow: ViewModifier {
    enum GlowColor {
        case warm      // Default warm white
        case error     // Red
        case success   // Green
        case warning   // Amber
        case dsky      // DSKY phosphor green (secondary indicators)

        var glowColor: Color {
            switch self {
            case .warm: return Theme.ledGlowColor
            case .error: return Theme.ledErrorGlowColor
            case .success: return Theme.ledSuccessGlowColor
            case .warning: return Theme.ledWarningGlowColor
            case .dsky: return Theme.dskyGreenGlowColor
            }
        }
    }

    let isLit: Bool
    var outerRadius: CGFloat = 8
    var innerRadius: CGFloat = 3
    var color: GlowColor = .warm

    func body(content: Content) -> some View {
        content
            .shadow(
                color: isLit ? color.glowColor.opacity(0.3) : .clear,
                radius: outerRadius, x: 0, y: 0
            )
            .shadow(
                color: isLit ? color.glowColor.opacity(0.2) : .clear,
                radius: innerRadius, x: 0, y: 0
            )
    }
}

extension View {
    /// Applies Apollo-style warm LED glow effect
    func apolloGlow(isLit: Bool = true, outerRadius: CGFloat = 8, innerRadius: CGFloat = 3) -> some View {
        modifier(ApolloGlow(isLit: isLit, outerRadius: outerRadius, innerRadius: innerRadius, color: .warm))
    }

    /// Applies Apollo-style LED glow effect with specified color
    func apolloGlow(isLit: Bool = true, outerRadius: CGFloat = 8, innerRadius: CGFloat = 3, color: ApolloGlow.GlowColor) -> some View {
        modifier(ApolloGlow(isLit: isLit, outerRadius: outerRadius, innerRadius: innerRadius, color: color))
    }

    /// Applies a standard card background with rounded corners and optional border
    /// - Parameters:
    ///   - fill: The fill style for the background (color, gradient, etc.)
    ///   - stroke: The border color (default: Theme.borderColor)
    ///   - cornerRadius: Corner radius (default: Theme.smallRadius)
    ///   - lineWidth: Border line width (default: 1)
    func cardBackground<S: ShapeStyle>(
        fill: S,
        stroke: Color = Theme.borderColor,
        cornerRadius: CGFloat = Theme.smallRadius,
        lineWidth: CGFloat = 1
    ) -> some View {
        self.background(
            RoundedRectangle(cornerRadius: cornerRadius)
                .fill(fill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius)
                .stroke(stroke, lineWidth: lineWidth)
        )
    }

    /// Applies a standard card background without border
    /// - Parameters:
    ///   - fill: The fill style for the background
    ///   - cornerRadius: Corner radius (default: Theme.smallRadius)
    func cardBackground<S: ShapeStyle>(
        fill: S,
        cornerRadius: CGFloat = Theme.smallRadius
    ) -> some View {
        self.background(
            RoundedRectangle(cornerRadius: cornerRadius)
                .fill(fill)
        )
    }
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
