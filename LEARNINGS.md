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

## Sparkle Auto-Update in Sandboxed App - 2026-02-12

### Problem
Sparkle auto-update detected new versions but the installer always failed with:
"An error occurred while launching the installer. Please try again later."

Console logs showed:
- `Sandbox denied authorizing right 'config.add.com.markjason.app.sparkle2-auth'`
- `Failed to submit installer job`
- `deny(1) mach-lookup com.markjason.app-spks`

### Root Cause
markjason is a **sandboxed app** (`com.apple.security.app-sandbox = true`). Sandboxed apps need explicit configuration for Sparkle's XPC services to communicate. Three things were missing/wrong:

1. **Missing mach-lookup entitlements** — Sparkle uses XPC services (`-spks` and `-spki`) that the sandbox blocks by default
2. **Missing `SUEnableInstallerLauncherService`** — required Info.plist key for sandboxed apps
3. **`--deep` flag on codesign** — re-signs XPC services without their required entitlements

### Fix

**1. Entitlements (`markjason.entitlements`)**:
```xml
<key>com.apple.security.temporary-exception.mach-lookup.global-name</key>
<array>
    <string>$(PRODUCT_BUNDLE_IDENTIFIER)-spks</string>
    <string>$(PRODUCT_BUNDLE_IDENTIFIER)-spki</string>
</array>
```

**2. Info.plist**:
```xml
<key>SUEnableInstallerLauncherService</key>
<true/>
```

**3. Re-sign script (Build Phase "Re-sign Sparkle")**:
Remove `--deep` from the final app bundle codesign. Sign components individually, then sign the app bundle WITHOUT `--deep`.

### Key Facts
- `sparkle:version` in appcast = `CFBundleVersion` (build number) — this is what Sparkle compares for update detection
- `sparkle:shortVersionString` = `CFBundleShortVersionString` (marketing version) — display only
- Build number must increment with each release (e.g., 5, 6, 7...)
- Marketing version is independent (0.27, 0.28...)
- The **running** app needs the entitlements, not just the downloaded update — so 0.26 users can't auto-update to 0.27

### Important: This App Is Sandboxed
The sandbox entitlements are applied by Xcode from project settings, not just the `.entitlements` file. The entitlements file may look incomplete but the built binary includes `com.apple.security.app-sandbox`, network.client, files.user-selected.read-write, files.downloads.read-write, and files.bookmarks.app-scope.

### References
- Sparkle sandboxing docs: https://sparkle-project.org/documentation/sandboxing/
- Blog with same issue: https://steipete.me/posts/2025/code-signing-and-notarization-sparkle-and-tears
- Sparkle publishing docs: https://sparkle-project.org/documentation/publishing/

### Files Modified
- `markjason/markjason.entitlements` — added mach-lookup exceptions
- `markjason/Info.plist` — added `SUEnableInstallerLauncherService`
- `markjason.xcodeproj/project.pbxproj` — removed `--deep` from re-sign script

## Sort JSON Keys Feature (GitHub #6) - 2026-03-02

### Problem
Users needed a way to alphabetically sort JSON keys to improve readability and consistency, especially when working with configuration files or API responses.

### Solution Implemented

1. **Utility Helper** (`JSONSortHelper.swift`):
   - Created a standalone utility in `Utilities/` folder
   - `sortKeys(in:)` method takes JSON string, returns sorted JSON string
   - Returns `nil` if JSON is invalid (graceful failure)
   - Recursive sorting through all nested objects
   - Preserves array order (arrays are not sorted, only their nested objects)
   - Re-serializes with 2-space indentation using standard JSON formatting

2. **Menu Integration** (`MarkjasonApp.swift`):
   - Added "Sort JSON Keys" command to Edit menu
   - Keyboard shortcut: Cmd+Shift+K
   - Only enabled when a JSON document is active
   - Posts notification to trigger sort action

3. **Document Handler** (`ContentView.swift`):
   - Added `.sortJSONKeys` notification name
   - Notification handler in `DocumentEditorView`
   - Validates document type is JSON before sorting
   - Updates document text via existing binding (triggers auto-save if enabled)

### Implementation Details

**Key Design Decisions:**
- **Recursive sorting**: The helper recursively processes nested objects, ensuring all keys at all levels are sorted
- **Array preservation**: Arrays maintain their order but nested objects within arrays are sorted
- **Standard options**: Uses `JSONSerialization` with `.sortedKeys` option for consistent output
- **Graceful failure**: Returns `nil` instead of throwing, making error handling simple
- **No UI changes**: Works with existing document text binding, no special UI needed

**JSONSerialization Options Used:**
- `.prettyPrinted` — 2-space indentation
- `.sortedKeys` — ensures keys are alphabetically ordered
- `.withoutEscapingSlashes` — preserves URLs and paths
- `.fragmentsAllowed` — supports top-level primitives (though rarely used)

### Technical Notes

**Xcode Project Integration:**
When adding new Swift files via CLI (not through Xcode UI), the file must be manually added to `project.pbxproj`:
1. Add `PBXBuildFile` entry (links file reference to build)
2. Add `PBXFileReference` entry (declares the file exists)
3. Add file to appropriate group's `children` array (for project navigator)
4. Add build file to `PBXSourcesBuildPhase` files array (includes in compilation)

Used IDs: `AAAJSHS001` (build file), `AAAJSHS002` (file reference)

**Protected Code Respected:**
- Did NOT modify `SyntaxTextView.swift` keyboard handling
- Used menu bar integration (not NSTextView key intercept)
- Followed existing notification pattern for feature triggers

### Files Created
- `markjason/markjason/Utilities/JSONSortHelper.swift` — utility for sorting JSON keys

### Files Modified
- `markjason/markjason/App/MarkjasonApp.swift` — added menu command and keyboard shortcut
- `markjason/markjason/App/ContentView.swift` — added notification handler
- `markjason/markjason.xcodeproj/project.pbxproj` — added file to Xcode project

### Build Status
✅ Build succeeded with no errors or warnings

### Testing Recommendations
1. Test with valid JSON (nested objects, arrays, primitives)
2. Test with invalid JSON (should fail gracefully, no crash)
3. Test with very large JSON files (performance)
4. Verify arrays preserve order while their nested objects are sorted
5. Test undo/redo after sort operation
6. Verify auto-save triggers correctly after sort

### Usage
1. Open a JSON document in markjason
2. Use Edit menu → "Sort JSON Keys" or press Cmd+Shift+K
3. JSON keys are alphabetically sorted in place
4. Document is marked as changed (auto-save triggers if enabled)
