import Foundation

struct JSONValidationResult {
    let isValid: Bool
    let error: JSONValidationError?

    static let valid = JSONValidationResult(isValid: true, error: nil)

    static func invalid(_ error: JSONValidationError) -> JSONValidationResult {
        return JSONValidationResult(isValid: false, error: error)
    }
}

struct JSONValidationError {
    let message: String
    let line: Int?
    let column: Int?

    var displayMessage: String {
        if let line = line, let column = column {
            return "Line \(line), Column \(column): \(message)"
        } else if let line = line {
            return "Line \(line): \(message)"
        } else {
            return message
        }
    }
}

class JSONValidator {
    static let shared = JSONValidator()

    private init() {}

    func validate(_ jsonString: String) -> JSONValidationResult {
        guard !jsonString.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .invalid(JSONValidationError(message: "Empty JSON", line: nil, column: nil))
        }

        guard let data = jsonString.data(using: .utf8) else {
            return .invalid(JSONValidationError(message: "Invalid UTF-8 encoding", line: nil, column: nil))
        }

        do {
            _ = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
            return .valid
        } catch let error as NSError {
            return .invalid(parseJSONError(error, in: jsonString))
        }
    }

    private func parseJSONError(_ error: NSError, in jsonString: String) -> JSONValidationError {
        let description = error.localizedDescription

        // Try to extract position information from error description
        // NSJSONSerialization errors often include position like "around character 42"
        var line: Int? = nil
        var column: Int? = nil

        if let range = description.range(of: "around character "),
           let endRange = description.range(of: ".", range: range.upperBound..<description.endIndex) {
            let charPosString = description[range.upperBound..<endRange.lowerBound]
            if let charPos = Int(charPosString.trimmingCharacters(in: .whitespaces)) {
                (line, column) = lineAndColumn(for: charPos, in: jsonString)
            }
        }

        // Clean up the error message
        var message = description
        if let range = description.range(of: "around character") {
            message = String(description[..<range.lowerBound]).trimmingCharacters(in: .whitespaces)
            if message.hasSuffix(".") {
                message = String(message.dropLast())
            }
        }

        if message.isEmpty {
            message = "Invalid JSON"
        }

        return JSONValidationError(message: message, line: line, column: column)
    }

    private func lineAndColumn(for characterOffset: Int, in string: String) -> (line: Int, column: Int) {
        var line = 1
        var column = 1
        var currentOffset = 0

        for char in string {
            if currentOffset >= characterOffset {
                break
            }

            if char == "\n" {
                line += 1
                column = 1
            } else {
                column += 1
            }

            currentOffset += 1
        }

        return (line, column)
    }

    func format(_ jsonString: String, indent: Int = 2) -> String? {
        guard let data = jsonString.data(using: .utf8),
              let jsonObject = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        else {
            return nil
        }

        guard let formattedData = try? JSONSerialization.data(
            withJSONObject: jsonObject,
            options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        ) else {
            return nil
        }

        return String(data: formattedData, encoding: .utf8)
    }
}
