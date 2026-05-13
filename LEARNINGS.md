# markjason Development Learnings

## External Change Review Notice Model - 2026-05-13

- External disk edits are forward progress, not conflicts: load the latest text into the editor immediately and keep review state only as an optional inspection notice.
- Do not clear the inspection notice during programmatic reload. Clear it only on explicit accept/dismiss, explicit Keep Local revert, close/sync cleanup, superseding external content, or the first real user edit after reload.
- When a second external edit arrives before review, keep the original pre-external text as the baseline and compare it to the newest disk text.

## Blank Screen Fix: EDIT→READ Mode Switch - 2026-04-16

- `MarkdownRenderedText` (NSViewRepresentable) had two bugs causing blank screens when switching from EDIT to READ mode:
  1. **No guaranteed fade-in timeout**: When `scrollView.alphaValue = 0` was set for scroll restoration, there was no safety timeout to restore visibility if `fadeInIfNeeded()` never fired (e.g., coordinator deallocated before async dispatch). The `SyntaxTextView` already had this pattern (`fadeInWorkItem` with 0.5s timeout), but `MarkdownRenderedText` did not.
  2. **Render task cancellation loop**: `updateNSView` called `scheduleRender()` whenever `lastRenderedAt == nil`, which cancelled the in-progress render Task. If SwiftUI called `updateNSView` multiple times before the async render completed (common during layout), each call cancelled the previous render, preventing content from ever appearing. Fix: added `isRendering` flag — skip `scheduleRender` if content hasn't changed and a render is already in progress.
- Always add a defensive `alphaValue < 1.0 && !needsInitialFadeIn` check in `updateNSView` for NSViewRepresentable views that start hidden — this catches race conditions where alpha gets stuck at 0.
- When `SyntaxTextView` already has safety mechanisms (timeout, defensive alpha check), mirror those patterns in any similar NSViewRepresentable views like `MarkdownRenderedText`.

## Share as PDF Review - 2026-03-25

- `dataWithPDF(inside:)` on an off-screen `NSTextView` produces a valid PDF, but it captures the entire view as one oversized page; for shareable markdown exports, use `NSPrintOperation` with an A4 `NSPrintInfo` and `jobSavingURL` so long documents paginate correctly.
- The shared `LRUCache` is only thread-safe if `get()` also takes the queue's barrier path, because LRU reads mutate the linked-list order; a concurrent `sync` read is not safe when it calls `moveToFront`.
- Anchor `NSSharingServicePicker` to the preview's visible rect, not `.zero` in the full document view, or the popover can appear relative to an off-screen origin after the user has scrolled.

## Terminal Integration Research - 2026-03-25

- `libghostty-spm` is a very new third-party package around Ghostty. Its `GhosttyKit.xcframework` is only a static C library plus `ghostty.h`; the Swift/AppKit ergonomics live in source targets like `GhosttyTerminal`, not in the xcframework itself.
- For markjason, `SwiftTerm` is the safer dependency for a first embedded terminal because it already ships a proven AppKit terminal view plus local PTY/session plumbing. A Ghostty-based path is attractive, but should be treated as a prototype or vendored/forked integration rather than an unowned external dependency.

## Hidden Files In Folder Views - 2026-03-18

- Folder visibility for the sidebar browser is controlled in `Models/FileSystem/FileTreeNode.swift` and `Models/FileSystem/FileItem.swift`; both were skipping hidden entries via `contentsOfDirectory(..., options: [.skipsHiddenFiles])`.
- Showing dotfiles cleanly works by removing that option while keeping the existing supported-file filter, then sorting visible entries before hidden ones so `.env` files appear without pushing dotfiles to the top of the folder list.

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
- `markjason/markjason/Services/TableRenderer.swift`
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

## Multi-line String Editor for JSON Read Mode (Feature #7) - 2026-03-02

### Problem
Users needed a way to view and edit JSON string values containing newlines, tabs, and escaped characters. In JSON Read Mode, strings were displayed with escape sequences (`\n`, `\t`, `\"`) making them hard to read and edit when they contained formatted text.

### Solution Implemented

1. **MultilineStringEditor Component** (`Views/Components/MultilineStringEditor.swift`):
   - Standalone popover editor for string values
   - Full-height TextEditor with monospace font (Theme.monospacedFont)
   - Decodes JSON escape sequences for display (\\n → actual newlines, \\t → tabs, \\" → quotes)
   - Re-encodes on commit (user can edit with actual newlines, saves back as JSON escapes)
   - Keyboard shortcuts: Cmd+Return to save, Escape to cancel
   - Dark mode styling matching Theme.swift

2. **Integration with JSONReadView**:
   - Changed `text: String` parameter to `@Binding var text: String` to enable updates
   - Added `onUpdateStringValue` callback to JSONRowView
   - String values become clickable - tapping opens the popover
   - Popover appears near the clicked row (arrowEdge: .trailing)

3. **JSON Update Logic**:
   - Added `updateStringValue(at:newValue:)` function to JSONReadView
   - Uses JSONSerialization with `.mutableContainers` and `.mutableLeaves`
   - Navigates JSON tree using the node's pathComponents array
   - Handles both dictionaries and arrays correctly
   - Preserves JSON formatting with `.prettyPrinted` and `.sortedKeys`

4. **Escape Sequence Handling**:
   - `decodeJSONString()`: Converts JSON escape sequences to actual characters for editing
   - `encodeJSONString()`: Converts actual characters back to JSON escapes for storage
   - Handles: \\n, \\t, \\r, \\", \\\\, \\b, \\f, \\uXXXX (Unicode escapes)
   - Control characters (< 0x20) are automatically escaped as \\uXXXX

### Implementation Details

**Key Design Decisions:**
- **Popover vs Sheet**: Used popover for lightweight, contextual editing near the value
- **Row tap handling**: Modified JSONRowView's onTapGesture to check for string values
- **Binding pattern**: JSONReadView now accepts Binding<String> matching pattern used in JSONEditorView
- **Update mechanism**: Parse → Navigate → Update → Re-serialize (using JSONSerialization's mutable options)

**Xcode Project Integration:**
When adding new Swift files via CLI, they must be manually added to `project.pbxproj`:
1. PBXBuildFile entry (links file reference to build)
2. PBXFileReference entry (declares the file exists)
3. Add to appropriate group's children array (for project navigator)
4. Add to PBXSourcesBuildPhase files array (includes in compilation)

Used IDs: `AAAMSE001` (build file), `AAAMSE002` (file reference)

**ContentView Integration:**
Updated JSONReadView instantiation to pass binding:
```swift
JSONReadView(
    text: Binding(
        get: { document.text },
        set: { document.updateText($0) }
    ),
    documentId: document.id
)
```

### Technical Notes

**JSONSerialization Mutable Options:**
- `.mutableContainers` - Makes dictionaries and arrays mutable (NSMutableDictionary, NSMutableArray)
- `.mutableLeaves` - Makes leaf values mutable
- These options are essential for in-place JSON modification

**Path Navigation:**
- Used existing `pathComponents` array from FlatJSONNode
- Handles nested objects and arrays correctly
- Array indices are stored as string components (e.g., "0", "1", "2")

**Protected Code Respected:**
- Did NOT modify SyntaxTextView.swift (as instructed)
- Used existing Theme.swift colors and fonts
- Dark mode only styling

### Files Created
- `markjason/markjason/Views/Components/MultilineStringEditor.swift` — popover editor for string values

### Files Modified
- `markjason/markjason/Views/Editor/JSONReadView.swift` — added binding support, popover integration, update logic
- `markjason/markjason/App/ContentView.swift` — updated JSONReadView instantiation to pass binding
- `markjason/markjason.xcodeproj/project.pbxproj` — added MultilineStringEditor.swift to Xcode project

### Build Status
✅ Build succeeded with no errors or warnings

### Testing Recommendations
1. Test with strings containing newlines (e.g., "Hello\\nWorld")
2. Test with strings containing tabs and quotes
3. Test with nested JSON objects and arrays
4. Verify Cmd+Return saves and Escape cancels
5. Test that updates preserve JSON formatting
6. Verify only string values are clickable (not numbers, bools, null)
7. Test with very long strings (scrolling in editor)
8. Verify escape sequence encoding/decoding is bidirectional

### Usage
1. Open a JSON file in markjason
2. Enable JSON Read Mode (Cmd+E or toggle button)
3. Click on any string value in the tree view
4. A popover appears showing the decoded string (actual newlines, not \\n)
5. Edit the text as needed
6. Press Cmd+Return to save or Escape to cancel
7. The JSON source is updated with properly escaped string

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

## Smart Paste Feature (GitHub #16) - 2026-03-02

### Problem
Users needed an easier way to paste and work with JSON content. Common issues:
- Minified JSON (no formatting) is hard to read when pasted
- Broken JSON-like text (trailing commas, single quotes, unquoted keys) from external sources
- No feedback when paste operations modify content

### Solution Implemented

1. **JSONPasteHelper Utility** (`Utilities/JSONPasteHelper.swift`):
   - `detectAndFormatJSON(text:)` - Detects if clipboard text is valid JSON and formats it with 2-space indentation
     - Returns `(formatted: String, wasModified: Bool)?`
     - Returns `nil` if text is not valid JSON
   - `attemptRepairJSON(text:)` - Attempts to fix common JSON errors
     - Removes trailing commas (before `}` or `]`)
     - Converts single quotes to double quotes
     - Adds quotes to unquoted keys
     - Returns `(repaired: String, changes: [String])?` if successful
     - Returns `nil` if repairs fail or no changes needed

2. **Paste Interception** (SyntaxTextView.swift):
   - Overrode `paste(_:)` method in `SyntaxHighlightingTextView`
   - Only intercepts paste for JSON documents (`language == "json"`)
   - Flow:
     1. Get clipboard content
     2. Try to detect and format JSON
     3. If formatting was applied, replace paste content and show banner
     4. If JSON is valid but no formatting needed, paste normally
     5. If not valid JSON, try to repair it
     6. If repair succeeds, paste repaired JSON and show banner with changes
     7. Otherwise, paste normally (fallback)
   - Posts `.smartJSONPaste` notification with action type and changes

3. **Smart Paste Banner** (`Views/Components/SmartPasteBanner.swift`):
   - Non-intrusive banner shown at top of editor
   - Two states:
     - "JSON formatted" (paintbrush icon) - when minified JSON was formatted
     - "JSON repaired and formatted" (wrench icon) - when broken JSON was fixed
   - Shows list of repairs made (e.g., "Removed trailing commas, Converted single quotes")
   - Auto-dismisses after 3 seconds
   - Manual dismiss via X button
   - Uses Theme colors (success green with opacity)

4. **Integration** (JSONEditorView.swift):
   - Added `@State` for banner visibility and content
   - ZStack overlay for banner positioning
   - Listens to `.smartJSONPaste` notification
   - Shows banner with animation
   - Auto-hide timer (3 seconds)

### Implementation Details

**Key Design Decisions:**
- **Paste override, not keyboard shortcut**: Used `paste(_:)` override instead of `performKeyEquivalent` to respect protected code constraints
- **Non-blocking**: All paste operations are synchronous but fast (JSON parsing is quick)
- **Graceful fallback**: If any step fails, paste proceeds normally (no interruption)
- **User feedback**: Banner provides clear feedback about what was changed
- **Language-specific**: Only activates for JSON documents (checks `language == "json"`)

**Regex Patterns Used:**
- Trailing commas: `,\s*([\]}])` → `$1`
- Single quotes: `'([^']*?)'` → `"$1"`
- Unquoted keys: `([\{,]\s*)([a-zA-Z_][a-zA-Z0-9_]*)\s*:` → `$1"$2":`

**Protected Code Respected:**
- Did NOT modify `performKeyEquivalent` in SyntaxTextView.swift
- Did NOT modify keyboard shortcut handling
- Used `paste(_:)` override which is safe and appropriate for this use case
- Followed existing notification pattern (like `.sortJSONKeys`)

### Technical Notes

**Xcode Project Integration:**
When adding new Swift files via CLI, they must be manually added to `project.pbxproj`:
1. PBXBuildFile entry (AAAJPHS001, AAASPB001)
2. PBXFileReference entry (AAAJPHS002, AAASPB002)
3. Add to appropriate group's children array
4. Add to PBXSourcesBuildPhase files array

**Notification Pattern:**
Added `.smartJSONPaste` notification in ContentView.swift extensions, following the pattern of `.sortJSONKeys`

**Auto-dismiss Timer:**
Used `Timer.scheduledTimer(withTimeInterval:repeats:)` instead of `DispatchQueue.asyncAfter` for better timer management and cancellation support

### Files Created
- `markjason/markjason/Utilities/JSONPasteHelper.swift` — JSON detection, formatting, and repair logic
- `markjason/markjason/Views/Components/SmartPasteBanner.swift` — Banner component for paste feedback

### Files Modified
- `markjason/markjason/Views/Editor/SyntaxTextView.swift` — Added `paste(_:)` override for smart paste
- `markjason/markjason/Views/Editor/JSONEditorView.swift` — Added banner state and notification handler
- `markjason/markjason/App/ContentView.swift` — Added `.smartJSONPaste` notification name
- `markjason/markjason.xcodeproj/project.pbxproj` — Added new files to Xcode project

### Build Status
✅ Build succeeded with no errors or warnings

### Testing Recommendations
1. **Minified JSON**: Test pasting `{"name":"test","value":123}` → should format with 2-space indentation
2. **Trailing commas**: Test `{"name": "test",}` → should remove trailing comma and show banner
3. **Single quotes**: Test `{'name': 'test'}` → should convert to double quotes
4. **Unquoted keys**: Test `{name: "test"}` → should add quotes to key
5. **Combined issues**: Test `{name: 'test', value: 123,}` → should fix all issues
6. **Already formatted**: Test pasting nicely formatted JSON → should paste normally (no banner)
7. **Non-JSON text**: Test pasting plain text → should paste normally
8. **Banner auto-dismiss**: Verify banner disappears after 3 seconds
9. **Banner manual dismiss**: Verify X button closes banner immediately
10. **Markdown files**: Verify paste works normally in markdown (no JSON interception)

### Usage
1. Open a JSON document in markjason
2. Copy JSON text to clipboard (minified or broken)
3. Paste into the editor (Cmd+V)
4. If JSON was formatted or repaired, a banner appears for 3 seconds showing what was done
5. The pasted content is automatically improved

### Future Improvements
1. Add user preference to disable smart paste
2. Support more JSON repair patterns (missing commas, etc.)
3. Add undo specifically for paste operations
4. Consider showing a preview before applying repairs
5. Add keyboard shortcut to manually trigger format/repair on selected text

## 2026-03-17 - Folder watcher plan review (Issue #17)

- `DispatchSourceFileSystemObject` on the active directory is the correct mechanism for Markjason’s current non-recursive, single-open-folder sidebar model.
- Use event mask beyond `.write` (`.delete`, `.rename`, `.revoke`) so folder lifecycle changes (move/delete/unmount) are handled explicitly.
- `folderLoadToken` avoids stale UI assignment but does not prevent redundant background scans; add refresh coalescing when `isLoading` is already true.
- For singleton watcher services with mutable callback state, prefer `@MainActor` and clear/rebind callback ownership carefully to avoid stale listeners in previews/tests.
- Keep debounce configurable; ~350ms is a good initial value for a ~500ms UX target, then tune based on real folder churn.

## 2026-04-24 - External Change Review V1

- Keep external-change history and diff generation outside SwiftUI body code; cache `ExternalChangeHistoryEvent` values and let views render precomputed diffs.
- For external reload UX, preserve the protected editor identity rule: `reloadToken` is passed into `SyntaxTextView`, never used as SwiftUI `.id()`.
- `ExternalChangeHistoryStore` is testable with an injected base folder, which avoids touching the real `~/Library/Application Support/markjason/ExternalChangeReview` during unit tests.
- External-change file tracking should update on successful `DocumentManager.writeDocument` so polling does not mistake a human save for an external change.
- Inline external-change review should render through `SyntaxTextView` as a read-only review buffer with inserted/deleted line roles, not as a floating SwiftUI diff panel outside the document content.
- Inline review still needs visible local actions; keep Accept External, Keep Local, and Dismiss adjacent to the editor content so pointer users are not forced to discover menu-only commands.
- Do not expose a per-file watch toggle in the primary editor toolbar. Open supported files are tracked by default; the tab unseen-change marker is the right per-file signal.
- The review state needs separate pending, visible, and unseen flags: selecting a tab clears only unseen state, while the pending diff remains available until Accept External or Keep Local resolves it.

## 2026-05-13 - External Change Review Polish

- Inline external-change review UI should follow existing Markjason status patterns: amber Apollo LED, concise state text, and compact ghost actions that match `ExternalChangeBanner`.
- Keep external-change actions close to the status copy and omit the filename in the inline banner; the active tab already supplies file context.
- Avoid accent-filled CTAs for inline editor state. Reserve primary/secondary button styles for dialogs and welcome flows.
- External-change review is advisory, not blocking: load the latest disk text into the editor immediately, keep the diff available only as an optional review affordance, and clear the pending review when the user continues editing.

## 2026-05-13 - Public Docs Cleanup

- Keep public docs durable: user, contributor, release, and design documentation belongs in the repo; chat transcripts, stale plans, and one-off research logs should stay out.
- The app repository should not carry a stale root `appcast.xml`; the live Sparkle feed is an official release asset in the landing repository.
- Avoid personal machine paths in tracked docs. Use repository-relative paths or named variables for maintainer-only workflows.
