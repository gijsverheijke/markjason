import Foundation

/// Represents a heading found in a markdown document
struct HeadingItem: Identifiable, Equatable {
    let id = UUID()
    /// Heading level (1-6)
    let level: Int
    /// Heading text (without the # markers)
    let text: String
    /// 1-based line number in the document
    let lineNumber: Int

    static func == (lhs: HeadingItem, rhs: HeadingItem) -> Bool {
        lhs.level == rhs.level && lhs.text == rhs.text && lhs.lineNumber == rhs.lineNumber
    }
}
