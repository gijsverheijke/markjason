# AGENT LEARNINGS

## Swift 6 Warning Fixes (Feb 2026)

- To silence the Swift 6 Sendable warning in `SyntaxTextView.Coordinator`, remove the extra `DispatchQueue.main.async` wrapper inside the `.focusEditor` observer and run the scroll/restore logic directly on the main queue callback.
- Deprecated LED helpers were replaced with `Theme.ledGradient(color:radius:)` for error/success/warning indicators across UI components.

## Fix: CMD+K Menu Files Not Loading Content (Feb 2026)

### Problem
When opening files from recents using the CMD+K search menu, content failed to load in both READ and EDIT modes. The view would show empty content with no loading indicator and no way to recover except closing and reopening the file.

### Root Cause
The SearchOverlayViewModel was creating plain `URL(fileURLWithPath: path)` objects instead of resolving security-scoped bookmarks. When files from recents were opened:

1. SearchResult stored URL as `URL(fileURLWithPath: path)` - no security scope
2. Notification posted with plain URL
3. DocumentManager called `url.startAccessingSecurityScopedResource()` - returned false (not a bookmark)
4. Background thread tried `Data(contentsOf: url)` - **failed silently** due to sandbox restrictions
5. Document created with empty text, `isLoading` set to false
6. User saw empty view with no error or recovery option

### Solution Implemented
Made SearchOverlayViewModel resolve security-scoped bookmarks before opening files, matching the pattern used in FileBrowserView:

1. Added `sidebarEntry: SidebarEntry?` to SearchResult to store bookmark reference
2. Updated performSearch() to pass SidebarEntry for pinned/recent files (nil for open tabs)
3. Modified openResult() to call `SidebarStore.shared.resolveURL(for: entry)` before posting notification
4. This provides proper security-scoped access for sandboxed file reads

### Files Changed
- `markjason/markjason/ViewModels/SearchOverlayViewModel.swift` - Bookmark resolution in openResult()
- `markjason/markjason/Views/Components/SearchResultRow.swift` - Preview updates

### Key Implementation Details
- Pinned files: resolve bookmark before opening
- Recent files: resolve bookmark before opening
- Open tabs: no bookmark needed (file already open, no resolution required)
- Stale bookmarks: automatically refreshed via SidebarStore

### Verification
Test by opening a file from outside the sandbox (e.g., ~/Documents) via CMD+K → should load content properly now.

---

## Fix: Read/Edit Mode Content Not Loading Race Condition (Feb 2026)

### Problem
When switching from Read mode to Edit mode in Markdown documents, content sometimes failed to appear (intermittent). The workaround was to switch back to Read mode and then to Edit mode again. This indicated a race condition in the view lifecycle.

### Root Cause
SwiftUI could recreate `SyntaxTextView` AFTER the `.focusEditor` notification had been processed. When this happened:
- New coordinator was created with `needsInitialFadeIn = false` (because `initialScrollAnchor` was now nil after the 0.3s reset)
- `fadeInIfNeeded()` would check the flag and return early without fading in
- View remained stuck at `alphaValue = 0` forever
- User saw "content not loaded"

### Solution Implemented
Replaced timing-based async choreography with a **deterministic, self-healing approach**:

1. **Guaranteed Fade-In Timeout**: Added 0.5s timeout in `makeNSView()` that ensures view always becomes visible
2. **Cancellable Operations**: Added `fadeInWorkItem: DispatchWorkItem?` property to cancel stale operations when view is recreated
3. **Defensive Alpha Reset**: Added check in `updateNSView()` to catch views stuck at `alphaValue = 0`
4. **Optimized Timing**: Reduced notification delay (0.15s → 0.05s), extended reset delay (0.3s → 0.6s)

### Files Changed
- `markjason/markjason/Views/Editor/SyntaxTextView.swift` - Added guaranteed fade-in mechanism
- `markjason/markjason/ViewModels/DocumentManager.swift` - Optimized timing values

### Key Implementation Details
- Replaced `fadeInIfNeeded()` with `fadeInScrollView()` that always executes regardless of `needsInitialFadeIn` flag
- Added cancellable `DispatchWorkItem` tracking in coordinator
- Updated all 5 call sites to cancel pending operations before fading in
- Added defensive check: if `alphaValue < 1.0` and not waiting for fade-in, immediately set to 1.0

### How This Fixes The Bug
**Before:** View created → hides → waits for notification → notification fires → fades in. If view recreated after notification: **stuck hidden forever**

**After:** View created → hides → **guaranteed 0.5s timeout** → fades in regardless. Early fade-in if scroll restoration succeeds quickly. Defensive reset catches any views that slip through. Cancellable work items prevent stale operations.

---

## macOS Deployment Target Decision (Jan 2026)

### Decision
Keep macOS 14.0 (Sonoma) as deployment target. Do not bump to 15.

### Rationale
- App already uses macOS 14 APIs: `@Bindable`, two-parameter `onChange(of:) { old, new in }`, Observation framework
- No macOS 15-specific APIs are needed
- macOS 14 gives ~2 years of user coverage vs ~1 year for 15
- Universal binary (Intel + Apple Silicon) works with both

### Rule of Thumb
Target one or two versions back from current. Only bump when you need a specific API from the newer OS. Don't exclude users for no functional benefit.

---

## Primary Button Styling (Feb 2026)

- Primary buttons should avoid pure white text; use `Theme.primaryTextColor` to stay consistent with dark-mode guidance.
- A subtle warm fill (`Theme.secondaryBackgroundColor`) with a hover lift (`Theme.tertiaryBackgroundColor`) keeps CTAs distinct from secondary buttons without introducing a new accent color.

---

## Shortcut Accent Color (Feb 2026)

- Shortcut glyphs use `Theme.shortcutAccentColor` (warm bone) so the blue accent stays associated with Markdown/file-type cues.

---

## Markdown Help Syntax Color (Feb 2026)

- Markdown syntax examples in help panels use `Theme.primaryTextColor` to match editor body text instead of the file-type blue.

---

## File Info Display (Jan 2026) - EXPLORATION PARKED

### Goal
Show filepath and token count somewhere near the filename in the toolbar, triggered by hover or CMD+I.

### Approaches Explored
1. **Replace filename with info** — Rejected: loses context of what file you're in
2. **Popover anchored to filename** — Viable but z-index complexity (toolbar can't overflow into editor; needs to be lifted to DocumentEditorView level)
3. **Fixed-height toolbar with reserved second line** — Implemented and reverted: too much empty space when hidden, height felt wrong
4. **Native tooltip (.help())** — Possible minimal option, limited styling
5. **Status bar at bottom of editor** — Not explored yet

### Key Lessons
- **Don't reserve space for hidden UI** — Fixed-height toolbar with invisible second row creates awkward empty space. Users notice the wasted vertical real estate.
- **Toolbar can't easily overflow** — DocumentToolbar is inside a VStack in DocumentEditorView; overlays need to be lifted to the parent ZStack level to float over the editor.
- **Hover-triggered info needs escape hatch** — If info appears on hover, need clear way to dismiss (mouse-out, click-away, or CMD+I toggle).
- **Path abbreviation** — Use `/Users/` + `NSUserName()` for tilde abbreviation (sandboxed apps have different NSHomeDirectory).

### Status
Parked for now. Need to think about whether this info is worth dedicated UI space at all, or if enhanced tooltip is sufficient.

---

## Copy as Image Feature (Jan 2026) - IN PROGRESS

### Current State
- Menu item + Cmd+Shift+C shortcut: ✅ Working (MarkjasonApp.swift)
- Image capture code: ✅ Working (MarkdownPreviewView.swift, Coordinator)
- Copies to clipboard: ✅ Working
- Apollo-style feedback overlay: ✅ Working

### Key Lesson
- Copy-as-image feedback is now a toolbar LED next to the filename (DocumentToolbar), driven by `.showCopyFeedback`; keep it static text and don’t move it into MarkdownPreviewView.
- DocumentToolbar is a separate `View` struct to create a new type-checking boundary; moving the toolbar out of `DocumentEditorView` avoids compiler limits while keeping the “row of lights” UX.
- Copy-as-image capture now uses `bitmapImageRepForCachingDisplay` + `cacheDisplay` to preserve flipped coordinates (avoids upside-down output) and captures full `textView.bounds.width` instead of a fixed 860pt width.
- Replaced deprecated NSView.canDraw checks with window visibility (isHiddenOrHasHiddenAncestor) in Markdown preview copy-as-image guard.

---

## Hover State Audit (Jan 2026)

- Sidebar footer + menu, HelpAnchor buttons, filename hover, and AutoSaveIndicator all use local `.onHover` state; no parent hover modifiers alter visuals.
- Hover fills consistently use `Theme.tertiaryBackgroundColor` (#252320) while non-hover backgrounds are `Color.clear`.
- HelpAnchor and sidebar footer icons/text use `Theme.tertiaryTextColor` (#5c5852) at 60% opacity when idle, switching to `Theme.primaryTextColor` (#e8e4df) on hover.
- AutoSaveIndicator hover affects background only; foreground color is `Theme.errorColor` (#d4847a) in alert mode or `Theme.tertiaryTextColor` (#5c5852) in normal mode.

---

## DRY and Simplification Audit (Jan 2026)

### Notes
- Find/search logic is duplicated between `EditorFindOverlay` and `MarkdownPreviewView` (range finding, select match, highlight posting). If refactoring, keep the NotificationCenter flow intact.
- Read-mode layout math (horizontal margins, top inset, border overlay) repeats across Markdown/JSON/Env read views and the editor overlay; a shared helper would reduce drift.
- Banner/button styling repeats (Env/JSON error buttons, toolbar feedback pills, dimmed overlay backgrounds) and could be parameterized for consistency.
- Protected areas: do not refactor `SyntaxTextView.performKeyEquivalent`, `MarkjasonApp` format-menu suppression, or anything that swaps `.id()` to use `reloadToken`.

---

## Cleanup (Jan 2026)

- Removed unused `MarkdownEditorView.swift`; also removed its reference from `markjason.xcodeproj` to avoid missing build input errors.

## Sparkle Re-signing Script Sandboxing (Feb 2026)

- Xcode User Script Sandboxing blocks `find`/`codesign` from reading the built app during Archive, causing `Sandbox: deny` errors. Set `ENABLE_USER_SCRIPT_SANDBOXING = NO` for the app target when a signing script needs access to built products.
- Avoid `find` in Run Script phases; use simple glob loops over known framework subpaths to reduce sandbox friction and keep scripts predictable.

## Read/Edit Mode Toggle (Feb 2026)

- Markdown read/edit scroll preservation only works when using `Document.toggleRenderMode()` because it captures/restores scroll via notifications. Directly setting `document.isRenderMode` bypasses that path and loses scroll state.

## Sparkle Xattr Hygiene (Feb 2026)

- Clearing xattrs (`xattr -cr`) on the app bundle and Sparkle framework inside the build step prevents notarization/signature issues from `com.apple.FinderInfo` metadata.
- After clearing xattrs, re-sign the app bundle (and Sparkle components) because xattr changes invalidate signatures.
