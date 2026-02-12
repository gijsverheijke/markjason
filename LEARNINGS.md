# markjason Development Learnings

## Table Rendering Fix (GitHub #2) - 2026-02-12

### Problem
Tables pasted from Claude's terminal output (and other sources with emoji/Unicode) rendered incorrectly in markjason. The column widths were miscalculated, causing alignment issues.

### Root Cause
The `TableRenderer.swift` used `String.count` to calculate column widths, which counts Swift Characters (extended grapheme clusters), not visual display width. This breaks with:

- **Emoji** (✅, 🔄, etc.): Count as 1 character but display 2 columns wide in monospace fonts
- **CJK characters** (中文, 日本語, 한글): Count as 1 character but display 2 columns wide
- **Combining characters**: Can affect visual width vs character count

### Solution Implemented

1. **Visual Width Calculation** (`visualWidth()` method):
   - Properly calculates display width based on Unicode properties
   - Emoji: 2 columns (using `scalar.properties.isEmoji`)
   - East Asian Wide/Fullwidth (CJK): 2 columns (custom range checking)
   - Zero-width characters (combining marks, ZWJ, variation selectors): 0 columns
   - Control characters: 0 columns
   - Default (ASCII, most Unicode): 1 column

2. **Column Width Calculation**:
   - Replaced `String.count` with `visualWidth()` throughout
   - Added max column width (60 chars) to prevent overflow
   - Added max table width (180 chars) with proportional scaling
   - Minimum column width maintained at 8 chars after scaling

3. **Text Truncation** (`truncate()` method):
   - Truncates text that exceeds column width
   - Preserves visual alignment with ellipsis (…)
   - Handles Unicode properly during truncation

4. **Cell Padding** (`padCell()` updates):
   - Uses `visualWidth()` instead of `String.count`
   - Applies truncation when needed
   - Maintains proper alignment (left/center/right)

### Technical Details

#### East Asian Width Detection
Implemented ranges for:
- CJK Unified Ideographs (0x4E00-0x9FFF)
- CJK Compatibility Ideographs (0xF900-0xFAFF)
- Hangul Syllables (0xAC00-0xD7A3)
- CJK Symbols and Punctuation (0x3000-0x303F)
- Hiragana (0x3040-0x309F)
- Katakana (0x30A0-0x30FF)
- Fullwidth Forms (0xFF01-0xFF60, 0xFFE0-0xFFE6)

#### Zero-Width Detection
Uses `Unicode.Scalar.Properties.generalCategory`:
- `.nonspacingMark`
- `.spacingMark`
- `.enclosingMark`

Plus specific codepoints:
- Zero Width Joiner (0x200D)
- Zero Width Non-Joiner (0x200C)
- Zero Width Space (0x200B, 0xFEFF)
- Variation Selectors (0xFE00-0xFE0F, 0xE0100-0xE01EF)

### Testing
Test table with emoji and CJK:
```markdown
| Feature | Status | Notes |
|---------|--------|-------|
| Auth | ✅ Done | OAuth2 |
| API | 🔄 WIP | REST endpoints |
| Database | 中文测试 | Testing CJK |
```

Expected behavior:
- Status column properly sized for 2-column emoji
- Database column properly sized for 2-column CJK characters
- All columns aligned correctly with box-drawing borders

### Files Modified
- `/Users/gijsmini/projects/markjason/markjason/markjason/Services/TableRenderer.swift`
  - Added `visualWidth()` method (65 lines)
  - Added `isEastAsianWide()` helper (25 lines)
  - Added `isZeroWidth()` helper (15 lines)
  - Added `truncate()` method (30 lines)
  - Updated `parseTable()` to use visual width and apply constraints
  - Updated `padCell()` to use visual width and truncate when needed
  - Added `maxColumnWidth` (60) and `maxTableWidth` (180) constants

### Build Status
✅ Build succeeded with no warnings (except unrelated AppIntents metadata warning)

### Future Improvements
1. Consider using actual font metrics (`NSAttributedString.boundingRect`) for pixel-perfect width calculation
2. Add user preference for max table width
3. Support horizontal scrolling for very wide tables instead of scaling
4. Add table rendering tests with various Unicode scenarios
5. Consider handling emoji with skin tone modifiers and ZWJ sequences more precisely

### References
- Unicode East Asian Width: https://www.unicode.org/reports/tr11/
- Swift Unicode.Scalar.Properties: https://developer.apple.com/documentation/swift/unicode/scalar/properties
- Terminal width standards: Based on wcwidth() behavior in POSIX terminals
