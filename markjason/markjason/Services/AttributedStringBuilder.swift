import AppKit

/// Reusable attributed string builder that minimizes allocations.
/// Uses a single internal buffer that can be reset and reused.
final class AttributedStringBuilder {
    private var buffer: NSMutableAttributedString
    private let pool: ResourcePool

    init(pool: ResourcePool = .shared) {
        self.pool = pool
        buffer = NSMutableAttributedString()
    }

    // MARK: - Buffer Management

    /// Clears the buffer for reuse without deallocating memory.
    func reset() {
        if buffer.length > 0 {
            buffer.deleteCharacters(in: NSRange(location: 0, length: buffer.length))
        }
    }

    /// Returns the current length of the buffer.
    var length: Int {
        buffer.length
    }

    /// Returns true if the buffer is empty.
    var isEmpty: Bool {
        buffer.length == 0
    }

    /// Returns the underlying string content.
    var string: String {
        buffer.string
    }

    /// Returns true if the buffer ends with a newline.
    var endsWithNewline: Bool {
        buffer.string.hasSuffix("\n")
    }

    // MARK: - Append Operations

    /// Appends a string with the given attributes.
    func append(_ string: String, attributes: [NSAttributedString.Key: Any]) {
        buffer.append(NSAttributedString(string: string, attributes: attributes))
    }

    /// Appends a string with base attributes from the resource pool.
    func appendText(_ string: String) {
        buffer.append(NSAttributedString(string: string, attributes: pool.baseAttributes))
    }

    /// Appends an attributed string.
    func append(_ attributedString: NSAttributedString) {
        buffer.append(attributedString)
    }

    /// Appends a newline with base attributes.
    func appendNewline() {
        buffer.append(pool.newline)
    }

    /// Ensures the buffer ends with a newline.
    func ensureNewline() {
        if buffer.length > 0 && !buffer.string.hasSuffix("\n") {
            appendNewline()
        }
    }

    // MARK: - Block Element Helpers

    /// Appends a heading with proper styling.
    func appendHeading(level: Int, content: NSAttributedString) {
        ensureNewline()
        let clampedLevel = min(max(level, 1), 6)
        if let attrs = pool.headingAttributes[clampedLevel] {
            let heading = NSMutableAttributedString(attributedString: content)
            heading.addAttributes(attrs, range: NSRange(location: 0, length: heading.length))
            buffer.append(heading)
        } else {
            buffer.append(content)
        }
        appendNewline()
    }

    /// Appends a code block with syntax highlighting.
    func appendCodeBlock(_ code: String, language: String?, sourceLine: Int = 0) {
        ensureNewline()

        // Get highlighted code from CodeBlockHighlighter
        let highlightedCode = CodeBlockHighlighter.shared.highlight(code: code, language: language, pool: pool)

        // Create the final styled code block
        let styledCode = NSMutableAttributedString()

        // Code block attributes with background
        var codeAttrs = pool.codeBlockAttributes
        codeAttrs[.sourceLineNumber] = sourceLine

        // PDF: use NSTextBlock for continuous code block background
        // (NSAttributedString .backgroundColor renders per-line stripes in PDF)
        if pool.isPDF {
            let textBlock = NSTextBlock()
            textBlock.backgroundColor = pool.codeBackgroundColor
            textBlock.setContentWidth(100, type: .percentageValueType)
            let paraStyle = pool.codeBlockParagraphStyle.mutableCopy() as! NSMutableParagraphStyle
            paraStyle.textBlocks = [textBlock]
            codeAttrs[.paragraphStyle] = paraStyle
            codeAttrs.removeValue(forKey: .backgroundColor)
        }

        // Padding configuration
        let leftPadding = "   "   // 3 spaces left padding
        let rightPadding = "   "  // 3 spaces right padding
        
        // Top padding line with background (uses code block start line)
        styledCode.append(NSAttributedString(string: "\n", attributes: codeAttrs))

        // Process line by line, preserving syntax highlighting
        // Track current line number for accurate scroll sync
        let codeString = highlightedCode.string
        var lineStart = codeString.startIndex
        var currentSourceLine = sourceLine + 1  // +1 for the ``` fence line
        
        while lineStart < codeString.endIndex {
            // Find the end of this line
            let lineEnd = codeString[lineStart...].firstIndex(of: "\n") ?? codeString.endIndex
            
            // Update attributes with current line number
            var lineAttrs = codeAttrs
            lineAttrs[.sourceLineNumber] = currentSourceLine
            
            // Add left padding
            styledCode.append(NSAttributedString(string: leftPadding, attributes: lineAttrs))
            
            // Get the NSRange for this line in the attributed string
            let nsLineStart = codeString.distance(from: codeString.startIndex, to: lineStart)
            let nsLineLength = codeString.distance(from: lineStart, to: lineEnd)
            
            if nsLineLength > 0 {
                let nsRange = NSRange(location: nsLineStart, length: nsLineLength)
                let lineContent = highlightedCode.attributedSubstring(from: nsRange)
                let mutableLine = NSMutableAttributedString(attributedString: lineContent)
                
                let fullRange = NSRange(location: 0, length: mutableLine.length)
                if !pool.isPDF {
                    mutableLine.addAttribute(.backgroundColor, value: pool.codeBackgroundColor, range: fullRange)
                }
                mutableLine.addAttribute(.sourceLineNumber, value: currentSourceLine, range: fullRange)
                
                styledCode.append(mutableLine)
            }
            
            // Add right padding
            styledCode.append(NSAttributedString(string: rightPadding, attributes: lineAttrs))
            
            // Add newline
            styledCode.append(NSAttributedString(string: "\n", attributes: lineAttrs))
            
            // Move to next line (skip past the newline character if present)
            if lineEnd < codeString.endIndex {
                lineStart = codeString.index(after: lineEnd)
                currentSourceLine += 1
            } else {
                break
            }
        }

        // Bottom padding line with background
        styledCode.append(NSAttributedString(string: "\n", attributes: codeAttrs))

        buffer.append(styledCode)
    }

    /// Appends a blockquote indicator.
    func appendBlockquoteIndicator() {
        ensureNewline()
        append(pool.blockquoteIndicator, attributes: pool.blockquoteIndicatorAttributes)
    }

    /// Appends a list bullet or number.
    func appendListMarker(ordered: Bool, index: Int, depth: Int, sourceLine: Int = 0) {
        let indent = pool.listIndent(depth: depth)
        let marker = ordered ? pool.numberedMarker(index) : pool.bullet
        var attrs = pool.listBulletAttributes
        attrs[.sourceLineNumber] = sourceLine
        append(indent + marker, attributes: attrs)
    }

    /// Appends a checkbox marker (☑ or ☐) for task list items.
    func appendCheckboxMarker(checked: Bool, depth: Int, sourceLine: Int = 0) {
        let indent = pool.listIndent(depth: depth)
        let marker = checked ? pool.checkboxChecked : pool.checkboxUnchecked
        let color = checked ? pool.checkboxCheckedColor : pool.checkboxUncheckedColor
        var attrs = pool.listBulletAttributes
        attrs[.foregroundColor] = color
        attrs[.sourceLineNumber] = sourceLine
        append(indent + marker, attributes: attrs)
    }

    /// Appends a thematic break (horizontal rule).
    func appendThematicBreak(sourceLine: Int = 0) {
        ensureNewline()
        var attrs = pool.thematicBreakAttributes
        attrs[.sourceLineNumber] = sourceLine
        append(pool.thematicBreak + "\n", attributes: attrs)
    }

    /// Appends YAML frontmatter with subtle styling.
    /// Renders top border, YAML key:value pairs with key highlighting, and bottom border.
    func appendFrontmatter(_ content: String, sourceLine: Int = 0) {
        var borderAttrs = pool.frontmatterBorderAttributes
        borderAttrs[.sourceLineNumber] = sourceLine

        // Top border line
        append(pool.frontmatterLine + "\n", attributes: borderAttrs)

        // Parse and render YAML lines
        let lines = content.components(separatedBy: "\n")
        var currentLine = sourceLine + 1  // +1 for the opening ---
        for line in lines {
            var lineAttrs = pool.frontmatterAttributes
            lineAttrs[.sourceLineNumber] = currentLine

            // Check if line contains a key: value pattern
            if let colonRange = line.range(of: ":") {
                let key = String(line[..<colonRange.lowerBound])
                let rest = String(line[colonRange.lowerBound...])

                // Render key with brighter color
                var keyAttrs = pool.frontmatterKeyAttributes
                keyAttrs[.sourceLineNumber] = currentLine
                append(key, attributes: keyAttrs)

                // Render the rest (colon + value) with regular frontmatter color
                append(rest, attributes: lineAttrs)
            } else {
                // No colon - render entire line as-is
                append(line, attributes: lineAttrs)
            }
            append("\n", attributes: lineAttrs)
            currentLine += 1
        }

        // Bottom border line (use closing --- source line)
        var bottomBorderAttrs = pool.frontmatterBorderAttributes
        bottomBorderAttrs[.sourceLineNumber] = currentLine
        append(pool.frontmatterLine + "\n", attributes: bottomBorderAttrs)
    }

    // MARK: - Inline Element Helpers

    /// Appends inline code.
    func appendInlineCode(_ code: String) {
        var attrs = pool.inlineCodeAttributes
        attrs[.font] = pool.inlineCodeFont
        // No padding - just mono font + color
        append(code, attributes: attrs)
    }

    /// Appends a link.
    func appendLink(text: String, url: URL?) {
        var attrs = pool.baseAttributes
        attrs[.foregroundColor] = pool.linkColor
        attrs[.underlineStyle] = NSUnderlineStyle.single.rawValue
        if let url = url {
            attrs[.link] = url
        }
        append(text, attributes: attrs)
    }

    // MARK: - Result Extraction

    /// Returns the result without copying (caller must not modify).
    /// Use this when you immediately copy/cache the result.
    func borrowResult() -> NSAttributedString {
        buffer
    }

    /// Returns a copy of the result that the caller owns.
    func copyResult() -> NSAttributedString {
        buffer.copy() as! NSAttributedString
    }

    /// Returns the result as a mutable string for further modification.
    func mutableResult() -> NSMutableAttributedString {
        buffer.mutableCopy() as! NSMutableAttributedString
    }
}
