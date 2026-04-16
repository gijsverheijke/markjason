import Foundation
import UniformTypeIdentifiers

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

    func validate(_ jsonString: String, documentType: DocumentType = .json) -> JSONValidationResult {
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
            if documentType == .jsonc {
                let stripped = JSONCStripper.strip(jsonString)
                guard let strippedData = stripped.data(using: .utf8) else {
                    return .invalid(parseJSONError(error, in: jsonString))
                }
                do {
                    _ = try JSONSerialization.jsonObject(with: strippedData, options: [.fragmentsAllowed])
                    return .valid
                } catch let strippedError as NSError {
                    return .invalid(parseJSONError(strippedError, in: stripped))
                }
            }
            return .invalid(parseJSONError(error, in: jsonString))
        }
    }

    private func parseJSONError(_ error: NSError, in jsonString: String) -> JSONValidationError {
        var line: Int? = nil
        var column: Int? = nil
        var message = "Invalid JSON"

        // First try NSDebugDescription which has the detailed error info
        if let debugDescription = error.userInfo["NSDebugDescription"] as? String {
            // Modern format: "Badly formed object around line 3, column 4."
            if let lineRange = debugDescription.range(of: "around line "),
               let commaRange = debugDescription.range(of: ", column ", range: lineRange.upperBound..<debugDescription.endIndex) {
                let lineStr = debugDescription[lineRange.upperBound..<commaRange.lowerBound]
                if let parsedLine = Int(lineStr) {
                    line = parsedLine
                }
                
                // Find column number (ends with "." or end of string)
                let afterColumn = debugDescription[commaRange.upperBound...]
                let columnStr = afterColumn.prefix(while: { $0.isNumber })
                if let parsedColumn = Int(columnStr) {
                    column = parsedColumn
                }
            }
            // Legacy format: "around character 42"
            else if let charRange = debugDescription.range(of: "around character ") {
                let afterChar = debugDescription[charRange.upperBound...]
                let charPosStr = afterChar.prefix(while: { $0.isNumber })
                if let charPos = Int(charPosStr) {
                    (line, column) = lineAndColumn(for: charPos, in: jsonString)
                }
            }

            // Extract message (text before "around")
            if let aroundRange = debugDescription.range(of: " around") {
                message = String(debugDescription[..<aroundRange.lowerBound])
            } else {
                message = debugDescription
            }
        }

        // Clean up message
        message = message.trimmingCharacters(in: .whitespaces)
        if message.hasSuffix(".") {
            message = String(message.dropLast())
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

    func format(_ jsonString: String, indent: Int = 2, documentType: DocumentType = .json) -> String? {
        let textToFormat = documentType == .jsonc ? JSONCStripper.strip(jsonString) : jsonString
        guard let data = textToFormat.data(using: .utf8),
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
