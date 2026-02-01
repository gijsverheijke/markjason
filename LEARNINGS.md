# AGENT LEARNINGS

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
