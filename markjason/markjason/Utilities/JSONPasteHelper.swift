import Foundation

/// Helper for smart JSON paste operations (auto-formatting and repair)
struct JSONPasteHelper {
    
    /// Detect if text is JSON and format it with 2-space indentation
    /// Returns (formatted: String, wasModified: Bool)? if JSON is detected
    /// Returns nil if text is not JSON
    static func detectAndFormatJSON(text: String) -> (formatted: String, wasModified: Bool)? {
        guard let data = text.data(using: .utf8),
              let jsonObject = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        else {
            return nil
        }
        
        // Successfully parsed - now format it
        guard let formattedData = try? JSONSerialization.data(
            withJSONObject: jsonObject,
            options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        ),
              let formattedString = String(data: formattedData, encoding: .utf8)
        else {
            return nil
        }
        
        // Check if formatting actually changed the text
        let originalTrimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let formattedTrimmed = formattedString.trimmingCharacters(in: .whitespacesAndNewlines)
        let wasModified = originalTrimmed != formattedTrimmed
        
        return (formattedString, wasModified)
    }
    
    private static let trailingCommaRegex = try! NSRegularExpression(pattern: ",\\s*([\\]}])", options: [])
    private static let singleQuoteRegex = try! NSRegularExpression(pattern: "'([^']*?)'", options: [])
    private static let unquotedKeyRegex = try! NSRegularExpression(pattern: "([\\{,]\\s*)([a-zA-Z_][a-zA-Z0-9_]*)\\s*:", options: [])

    /// Attempt to repair broken JSON-like text
    /// Returns (repaired: String, changes: [String])? if repairs were made
    /// Returns nil if text cannot be repaired
    static func attemptRepairJSON(text: String) -> (repaired: String, changes: [String])? {
        var repaired = text
        var changes: [String] = []

        // 1. Fix trailing commas (before } or ])
        let trailingCommaRegex = Self.trailingCommaRegex
        do {
            let range = NSRange(repaired.startIndex..., in: repaired)
            let matches = trailingCommaRegex.matches(in: repaired, options: [], range: range)
            if !matches.isEmpty {
                repaired = trailingCommaRegex.stringByReplacingMatches(
                    in: repaired,
                    options: [],
                    range: range,
                    withTemplate: "$1"
                )
                changes.append("Removed trailing commas")
            }
        }

        // 2. Fix single quotes → double quotes (for strings)
        let singleQuoteRegex = Self.singleQuoteRegex
        do {
            let range = NSRange(repaired.startIndex..., in: repaired)
            let matches = singleQuoteRegex.matches(in: repaired, options: [], range: range)
            if !matches.isEmpty {
                repaired = singleQuoteRegex.stringByReplacingMatches(
                    in: repaired,
                    options: [],
                    range: range,
                    withTemplate: "\"$1\""
                )
                changes.append("Converted single quotes to double quotes")
            }
        }

        // 3. Fix unquoted keys (simple pattern: word: value)
        // This handles cases like: {name: "value"} → {"name": "value"}
        let unquotedKeyRegex = Self.unquotedKeyRegex
        do {
            let range = NSRange(repaired.startIndex..., in: repaired)
            let matches = unquotedKeyRegex.matches(in: repaired, options: [], range: range)
            if !matches.isEmpty {
                repaired = unquotedKeyRegex.stringByReplacingMatches(
                    in: repaired,
                    options: [],
                    range: range,
                    withTemplate: "$1\"$2\":"
                )
                changes.append("Added quotes to unquoted keys")
            }
        }
        
        // Return nil if no changes were made
        if changes.isEmpty {
            return nil
        }
        
        // Verify the repaired text is now valid JSON
        guard let data = repaired.data(using: .utf8),
              let jsonObject = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]),
              let formattedData = try? JSONSerialization.data(
                withJSONObject: jsonObject,
                options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
              ),
              let formattedString = String(data: formattedData, encoding: .utf8)
        else {
            // Repair didn't produce valid JSON
            return nil
        }
        
        return (formattedString, changes)
    }
}
