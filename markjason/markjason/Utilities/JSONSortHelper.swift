import Foundation

/// Helper for sorting JSON keys alphabetically
struct JSONSortHelper {
    
    /// Sort JSON keys alphabetically (A→Z), recursively through all nested objects.
    /// Arrays preserve their order.
    /// Returns nil if the JSON is invalid.
    static func sortKeys(in jsonString: String) -> String? {
        // Parse JSON
        guard let data = jsonString.data(using: .utf8),
              let jsonObject = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        else {
            return nil
        }
        
        // Sort recursively
        let sorted = sortedValue(jsonObject)
        
        // Re-serialize with 2-space indentation
        guard let sortedData = try? JSONSerialization.data(
            withJSONObject: sorted,
            options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        ),
              let sortedString = String(data: sortedData, encoding: .utf8)
        else {
            return nil
        }
        
        return sortedString
    }
    
    /// Recursively sort keys in JSON values
    private static func sortedValue(_ value: Any) -> Any {
        if let dict = value as? [String: Any] {
            // Sort dictionary keys recursively
            var sortedDict: [String: Any] = [:]
            for (key, val) in dict {
                sortedDict[key] = sortedValue(val)
            }
            return sortedDict
            
        } else if let array = value as? [Any] {
            // Preserve array order, but sort nested objects
            return array.map { sortedValue($0) }
            
        } else {
            // Leaf values (string, number, bool, null) - return as-is
            return value
        }
    }
}
