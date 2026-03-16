import Foundation

/// Extracts headings from markdown text, skipping fenced code blocks
enum HeadingExtractor {
    private static let headingRegex = try! NSRegularExpression(
        pattern: #"^(#{1,6})\s+(.+)$"#,
        options: .anchorsMatchLines
    )

    /// Extract all headings from markdown text, sorted by line number
    static func extractHeadings(from text: String) -> [HeadingItem] {
        let lines = text.components(separatedBy: "\n")
        var headings: [HeadingItem] = []
        var inFencedBlock = false

        for (index, line) in lines.enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            // Track fenced code block toggles (``` or ~~~)
            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
                inFencedBlock.toggle()
                continue
            }

            guard !inFencedBlock else { continue }

            // Match heading pattern
            let nsLine = line as NSString
            let range = NSRange(location: 0, length: nsLine.length)
            if let match = headingRegex.firstMatch(in: line, range: range) {
                let hashRange = match.range(at: 1)
                let textRange = match.range(at: 2)
                let level = hashRange.length
                let headingText = nsLine.substring(with: textRange)
                    .trimmingCharacters(in: .whitespaces)

                headings.append(HeadingItem(
                    level: level,
                    text: headingText,
                    lineNumber: index + 1 // 1-based
                ))
            }
        }

        return headings
    }
}
