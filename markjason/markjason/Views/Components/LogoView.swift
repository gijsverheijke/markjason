import SwiftUI

/// The markjason logo: # in green, {} in orange, on a dark rounded rectangle
struct LogoView: View {
    let size: CGFloat
    
    // Brand colors from landing page
    private let backgroundColor = Color(hex: "0a0a0b")
    private let hashColor = Color(hex: "22c55e")      // Green
    private let braceColor = Color(hex: "f59e0b")     // Orange/amber
    
    private var cornerRadius: CGFloat {
        size * (14.0 / 64.0)  // Proportional to original 14px on 64px
    }
    
    private var hashSize: CGFloat {
        size * 0.5  // # is larger
    }
    
    private var braceSize: CGFloat {
        size * 0.375  // {} is smaller
    }
    
    var body: some View {
        ZStack {
            // Background
            RoundedRectangle(cornerRadius: cornerRadius)
                .fill(backgroundColor)
            
            // Text: #{} positioned like the favicon
            HStack(spacing: 0) {
                Text("#")
                    .font(.system(size: hashSize, weight: .bold, design: .monospaced))
                    .foregroundColor(hashColor)
                
                Text("{}")
                    .font(.system(size: braceSize, weight: .bold, design: .monospaced))
                    .foregroundColor(braceColor)
            }
            .offset(x: -size * 0.02, y: size * 0.02)  // Slight adjustment for visual centering
        }
        .frame(width: size, height: size)
    }
}

/// Standalone logo without background (for use on dark backgrounds)
struct LogoGlyph: View {
    let size: CGFloat
    
    private let hashColor = Color(hex: "22c55e")      // Green
    private let braceColor = Color(hex: "f59e0b")     // Orange/amber
    
    private var hashSize: CGFloat {
        size * 0.7
    }
    
    private var braceSize: CGFloat {
        size * 0.52
    }
    
    var body: some View {
        HStack(spacing: 0) {
            Text("#")
                .font(.system(size: hashSize, weight: .bold, design: .monospaced))
                .foregroundColor(hashColor)
            
            Text("{}")
                .font(.system(size: braceSize, weight: .bold, design: .monospaced))
                .foregroundColor(braceColor)
        }
    }
}

#Preview("Logo Sizes") {
    VStack(spacing: 20) {
        LogoView(size: 128)
        LogoView(size: 64)
        LogoView(size: 32)
        LogoView(size: 16)
    }
    .padding(40)
    .background(Color.gray.opacity(0.2))
}

#Preview("Logo Glyph") {
    VStack(spacing: 20) {
        LogoGlyph(size: 80)
        LogoGlyph(size: 48)
    }
    .padding(40)
    .background(Theme.editorBackgroundColor)
}
