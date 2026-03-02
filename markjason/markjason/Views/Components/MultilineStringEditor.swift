import SwiftUI

// MARK: - Multiline String Editor for JSON Read Mode

struct MultilineStringEditor: View {
    @Binding var isPresented: Bool
    let originalValue: String
    let onCommit: (String) -> Void
    
    @State private var editedText: String = ""
    @FocusState private var isFocused: Bool
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack {
                Text("Edit String Value")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(Theme.secondaryTextColor)
                
                Spacer()
                
                HStack(spacing: 8) {
                    // Cancel button
                    Button {
                        cancel()
                    } label: {
                        Text("Cancel")
                            .font(.system(size: 12))
                            .foregroundColor(Theme.secondaryTextColor)
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.escape, modifiers: [])
                    
                    // Commit button
                    Button {
                        commit()
                    } label: {
                        Text("Done")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(Theme.accentColor)
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.return, modifiers: .command)
                }
            }
            .padding(.horizontal, Theme.mediumPadding)
            .padding(.vertical, Theme.smallPadding)
            .background(Theme.secondaryBackgroundColor)
            
            Divider()
                .background(Theme.borderColor)
            
            // Editor
            TextEditor(text: $editedText)
                .font(Theme.monospacedFont)
                .foregroundColor(Theme.primaryTextColor)
                .scrollContentBackground(.hidden)
                .background(Theme.backgroundColor)
                .focused($isFocused)
                .padding(Theme.mediumPadding)
            
            // Footer with hint
            HStack {
                Image(systemName: "info.circle")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.tertiaryTextColor)
                
                Text("Cmd+Return to save • Escape to cancel")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.tertiaryTextColor)
                
                Spacer()
            }
            .padding(.horizontal, Theme.mediumPadding)
            .padding(.vertical, Theme.smallPadding)
            .background(Theme.secondaryBackgroundColor)
        }
        .frame(width: 500, height: 400)
        .background(Theme.backgroundColor)
        .cornerRadius(Theme.mediumRadius)
        .overlay(
            RoundedRectangle(cornerRadius: Theme.mediumRadius)
                .stroke(Theme.borderColor, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.3), radius: 20, x: 0, y: 10)
        .onAppear {
            // Decode JSON escape sequences for display
            editedText = decodeJSONString(originalValue)
            isFocused = true
        }
    }
    
    private func commit() {
        // Re-encode to JSON format
        let encoded = encodeJSONString(editedText)
        onCommit(encoded)
        isPresented = false
    }
    
    private func cancel() {
        isPresented = false
    }
    
    // MARK: - JSON String Encoding/Decoding
    
    /// Decode JSON escape sequences to display actual characters
    /// \n → newline, \t → tab, \" → quote, \\ → backslash, etc.
    private func decodeJSONString(_ jsonString: String) -> String {
        var result = ""
        var iterator = jsonString.makeIterator()
        
        while let char = iterator.next() {
            if char == "\\" {
                // Handle escape sequence
                if let next = iterator.next() {
                    switch next {
                    case "n":
                        result.append("\n")
                    case "t":
                        result.append("\t")
                    case "r":
                        result.append("\r")
                    case "\"":
                        result.append("\"")
                    case "\\":
                        result.append("\\")
                    case "/":
                        result.append("/")
                    case "b":
                        result.append("\u{08}") // backspace
                    case "f":
                        result.append("\u{0C}") // form feed
                    case "u":
                        // Unicode escape: \uXXXX
                        var hexString = ""
                        for _ in 0..<4 {
                            if let hexChar = iterator.next() {
                                hexString.append(hexChar)
                            }
                        }
                        if let unicodeValue = UInt16(hexString, radix: 16),
                           let scalar = Unicode.Scalar(unicodeValue) {
                            result.append(String(scalar))
                        } else {
                            // Invalid unicode escape, keep as-is
                            result.append("\\u\(hexString)")
                        }
                    default:
                        // Unknown escape, keep backslash and character
                        result.append("\\")
                        result.append(next)
                    }
                } else {
                    // Trailing backslash
                    result.append("\\")
                }
            } else {
                result.append(char)
            }
        }
        
        return result
    }
    
    /// Encode a string back to JSON format with escape sequences
    /// newline → \n, tab → \t, quote → \", backslash → \\, etc.
    private func encodeJSONString(_ plainString: String) -> String {
        var result = ""
        
        for char in plainString {
            switch char {
            case "\n":
                result.append("\\n")
            case "\t":
                result.append("\\t")
            case "\r":
                result.append("\\r")
            case "\"":
                result.append("\\\"")
            case "\\":
                result.append("\\\\")
            case "\u{08}": // backspace
                result.append("\\b")
            case "\u{0C}": // form feed
                result.append("\\f")
            default:
                // Check if character needs Unicode escape (control characters)
                if char.unicodeScalars.first!.value < 0x20 {
                    let hexValue = String(format: "%04X", char.unicodeScalars.first!.value)
                    result.append("\\u\(hexValue)")
                } else {
                    result.append(char)
                }
            }
        }
        
        return result
    }
}

// MARK: - Preview

#Preview {
    MultilineStringEditor(
        isPresented: .constant(true),
        originalValue: "Hello\\nWorld\\tWith\\ttabs\\nAnd \"quotes\"",
        onCommit: { newValue in
            print("Committed: \(newValue)")
        }
    )
}
