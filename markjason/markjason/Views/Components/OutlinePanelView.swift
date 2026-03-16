import SwiftUI

/// Left-side outline panel showing document headings for quick navigation
struct OutlinePanelView: View {
    let headings: [HeadingItem]
    let currentLineNumber: Int
    let onClose: () -> Void
    let onHeadingTapped: (HeadingItem) -> Void

    /// The heading whose lineNumber is the largest value <= currentLineNumber
    private var currentHeadingIndex: Int? {
        var best: Int?
        for (index, heading) in headings.enumerated() {
            if heading.lineNumber <= currentLineNumber {
                best = index
            } else {
                break
            }
        }
        return best
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            header

            Divider()
                .background(Theme.dividerColor)

            // Headings list
            if headings.isEmpty {
                emptyState
            } else {
                headingsList
            }

            Divider()
                .background(Theme.dividerColor)

            // Footer with shortcut hint
            footer
        }
        .frame(width: 200)
        .background(Theme.editorBackgroundColor)
        .clipped()
        .overlay(alignment: .trailing) {
            // Soft right-edge fade instead of hard divider
            LinearGradient(
                colors: [Color.clear, Theme.dividerColor.opacity(0.5)],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: 6)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack {
            Text("OUTLINE")
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(Theme.tertiaryTextColor)
                .tracking(1.2)

            Spacer()

            Button {
                onClose()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 16))
                    .padding(4)
                    .actionButtonHover()
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, Theme.mediumPadding)
        .padding(.vertical, Theme.mediumPadding)
    }

    // MARK: - Headings List

    private var headingsList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(headings.enumerated()), id: \.element.id) { index, heading in
                        HeadingRowView(
                            heading: heading,
                            isCurrent: index == currentHeadingIndex,
                            onTapped: { onHeadingTapped(heading) }
                        )
                        .id(heading.id)
                    }
                }
                .padding(.vertical, Theme.smallPadding)
                .padding(.horizontal, 4)
            }
            .overlay(alignment: .top) {
                // Top scroll fade
                LinearGradient(
                    colors: [Theme.editorBackgroundColor, Theme.editorBackgroundColor.opacity(0)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 12)
                .allowsHitTesting(false)
            }
            .overlay(alignment: .bottom) {
                // Bottom scroll fade
                LinearGradient(
                    colors: [Theme.editorBackgroundColor.opacity(0), Theme.editorBackgroundColor],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 16)
                .allowsHitTesting(false)
            }
            .onChange(of: currentHeadingIndex) { _, newIndex in
                if let newIndex, newIndex < headings.count {
                    withAnimation(Theme.quickAnimation) {
                        proxy.scrollTo(headings[newIndex].id, anchor: .center)
                    }
                }
            }
        }
    }

    // MARK: - Footer

    private var footer: some View {
        HStack(spacing: 6) {
            Text("⇧⌘O")
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(Theme.tertiaryTextColor)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Theme.tertiaryBackgroundColor)
                )

            Text("to toggle")
                .font(.system(size: 11))
                .foregroundColor(Theme.tertiaryTextColor)

            Spacer()
        }
        .padding(.horizontal, Theme.mediumPadding)
        .padding(.vertical, Theme.smallPadding)
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 8) {
            Spacer()
            Image(systemName: "list.bullet.indent")
                .font(.system(size: 20))
                .foregroundColor(Theme.tertiaryTextColor.opacity(0.6))
            Text("No headings found")
                .font(.system(size: 11))
                .foregroundColor(Theme.tertiaryTextColor)
            Text("Add # headings to your document")
                .font(.system(size: 10))
                .foregroundColor(Theme.tertiaryTextColor.opacity(0.6))
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - HeadingRowView

private struct HeadingRowView: View {
    let heading: HeadingItem
    let isCurrent: Bool
    let onTapped: () -> Void

    @State private var isHovering = false

    private var fontSize: CGFloat {
        switch heading.level {
        case 1: return 12
        case 2: return 11.5
        default: return 11
        }
    }

    private var fontWeight: Font.Weight {
        if isCurrent { return .semibold }
        return heading.level == 1 ? .medium : .regular
    }

    private var textColor: Color {
        if isCurrent { return Theme.primaryTextColor }
        let base = Theme.secondaryTextColor
        if isHovering { return base }
        return heading.level == 1 ? base : base.opacity(0.8)
    }

    var body: some View {
        Button {
            onTapped()
        } label: {
            HStack(spacing: 0) {
                // DSKY green accent bar for current heading
                if isCurrent {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Theme.dskyGreenBrightColor)
                        .frame(width: 2)
                        .shadow(color: Theme.dskyGreenGlowColor.opacity(0.8), radius: 4, x: 0, y: 0)
                        .shadow(color: Theme.dskyGreenGlowColor.opacity(0.5), radius: 8, x: 0, y: 0)
                } else {
                    Color.clear.frame(width: 2)
                }

                Text(heading.text)
                    .font(.system(size: fontSize, weight: fontWeight))
                    .foregroundColor(textColor)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, CGFloat(heading.level - 1) * 14 + 8)
                    .padding(.vertical, 5)
                    .padding(.trailing, 4)
            }
            .background(
                isCurrent
                    ? Theme.tertiaryBackgroundColor.opacity(0.7)
                    : (isHovering ? Theme.tertiaryBackgroundColor.opacity(0.4) : Color.clear)
            )
            .clipShape(RoundedRectangle(cornerRadius: Theme.smallRadius))
            .contentShape(Rectangle())
            .animation(Theme.quickAnimation, value: isHovering)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovering = hovering
        }
    }
}

// MARK: - Previews

#Preview("Outline - Populated") {
    HStack(spacing: 0) {
        OutlinePanelView(
            headings: [
                HeadingItem(level: 1, text: "Introduction", lineNumber: 1),
                HeadingItem(level: 2, text: "Getting Started", lineNumber: 10),
                HeadingItem(level: 3, text: "Prerequisites", lineNumber: 15),
                HeadingItem(level: 3, text: "Installation Steps", lineNumber: 25),
                HeadingItem(level: 2, text: "Configuration", lineNumber: 40),
                HeadingItem(level: 3, text: "Environment Variables", lineNumber: 45),
                HeadingItem(level: 1, text: "API Reference", lineNumber: 60),
                HeadingItem(level: 2, text: "Authentication", lineNumber: 65),
                HeadingItem(level: 2, text: "Endpoints", lineNumber: 80),
            ],
            currentLineNumber: 42,
            onClose: {},
            onHeadingTapped: { _ in }
        )
        Color(hex: "1c1a17")
            .frame(width: 400)
    }
    .frame(height: 500)
}

#Preview("Outline - Empty") {
    HStack(spacing: 0) {
        OutlinePanelView(
            headings: [],
            currentLineNumber: 0,
            onClose: {},
            onHeadingTapped: { _ in }
        )
        Color(hex: "1c1a17")
            .frame(width: 400)
    }
    .frame(height: 400)
}
