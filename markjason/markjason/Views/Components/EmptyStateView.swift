import SwiftUI

struct EmptyStateView: View {
    let documentType: DocumentType

    var body: some View {
        VStack(spacing: Theme.largePadding) {
            Spacer()

            Image(systemName: iconName)
                .font(.system(size: 48))
                .foregroundColor(Theme.tertiaryTextColor)

            VStack(spacing: Theme.smallPadding) {
                Text("Empty \(documentType.displayName) File")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(Theme.secondaryTextColor)

                Text("Start typing to add content")
                    .font(.system(size: 14))
                    .foregroundColor(Theme.tertiaryTextColor)
            }

            hints

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.editorBackgroundColor)
    }
    
    private var iconName: String {
        switch documentType {
        case .markdown: return "doc.text"
        case .json, .jsonc: return "curlybraces"
        case .env: return "key.fill"
        case .text: return "chevron.left.forwardslash.chevron.right"
        }
    }

    @ViewBuilder
    private var hints: some View {
        switch documentType {
        case .markdown:
            markdownHints
        case .json, .jsonc:
            jsonHints
        case .env:
            envHints
        case .text:
            textHints
        }
    }

    private var markdownHints: some View {
        VStack(alignment: .leading, spacing: Theme.smallPadding) {
            hintRow("# Heading 1", description: "Create a heading")
            hintRow("**bold**", description: "Bold text")
            hintRow("*italic*", description: "Italic text")
            hintRow("- item", description: "Bullet list")
        }
        .font(.system(size: 12, design: .monospaced))
        .padding()
        .background(
            RoundedRectangle(cornerRadius: Theme.mediumRadius)
                .fill(Theme.tertiaryBackgroundColor)
        )
        .padding(.top, Theme.largePadding)
    }

    private var jsonHints: some View {
        VStack(alignment: .leading, spacing: Theme.smallPadding) {
            Text("{\n  \"key\": \"value\"\n}")
                .font(.system(size: 12, design: .monospaced))
                .foregroundColor(Theme.secondaryTextColor)
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: Theme.mediumRadius)
                .fill(Theme.tertiaryBackgroundColor)
        )
        .padding(.top, Theme.largePadding)
    }
    
    private var envHints: some View {
        VStack(alignment: .leading, spacing: Theme.smallPadding) {
            hintRow("KEY=value", description: "Set a variable")
            hintRow("# comment", description: "Add a comment")
            hintRow("export KEY=value", description: "Export variable")
        }
        .font(.system(size: 12, design: .monospaced))
        .padding()
        .background(
            RoundedRectangle(cornerRadius: Theme.mediumRadius)
                .fill(Theme.tertiaryBackgroundColor)
        )
        .padding(.top, Theme.largePadding)
    }

    private var textHints: some View {
        VStack(alignment: .leading, spacing: Theme.smallPadding) {
            Text("Start typing to add content")
                .foregroundColor(Theme.secondaryTextColor)
        }
        .font(.system(size: 12, design: .monospaced))
        .padding()
        .background(
            RoundedRectangle(cornerRadius: Theme.mediumRadius)
                .fill(Theme.tertiaryBackgroundColor)
        )
        .padding(.top, Theme.largePadding)
    }

    private func hintRow(_ code: String, description: String) -> some View {
        HStack {
            Text(code)
                .foregroundColor(Theme.accentColor)
                .frame(width: 120, alignment: .leading)
            Text(description)
                .foregroundColor(Theme.tertiaryTextColor)
        }
    }
}

#Preview {
    HStack {
        EmptyStateView(documentType: .markdown)
        EmptyStateView(documentType: .json)
        EmptyStateView(documentType: .env)
    }
    .frame(width: 1200, height: 400)
}
