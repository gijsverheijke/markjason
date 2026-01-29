# AGENT LEARNINGS

## Copy as Image Feature (Jan 2026) - IN PROGRESS

### Current State
- Menu item + Cmd+Shift+C shortcut: ✅ Working (MarkjasonApp.swift)
- Image capture code: ✅ Working (MarkdownPreviewView.swift, Coordinator)
- Copies to clipboard: ✅ Working
- Apollo-style feedback overlay: ❌ Not done

### What's Left
Add feedback overlay directly in MarkdownPreviewView (NOT ContentView):
1. Already added `@State private var copyFeedbackMessage: String?` to MarkdownPreviewView
2. Already added `copyFeedbackMessage: $copyFeedbackMessage` binding to MarkdownRenderedText
3. Still need to:
   - Add `@Binding var copyFeedbackMessage: String?` to MarkdownRenderedText struct
   - Update Coordinator's showFeedback() to set `copyFeedbackMessage` instead of posting notification
   - Add feedback overlay in MarkdownPreviewView's ZStack using Apollo styles:
     - `Theme.ledGradient(radius: 30)` for background
     - `.apolloGlow(outerRadius: 4)` modifier
     - `Theme.backgroundColor` for text color
   - Add animation to show/hide after 1.5s

### Key Lesson
ContentView.swift is at the edge of Swift type-checker limits (~1000 lines). Don't try to wire notifications across views to reuse the exact feedback component. Instead, add feedback locally in the view where the action happens, using the same STYLES (Theme.ledGradient, .apolloGlow, etc.)

### Build Status
✅ Building. Reverted the incomplete binding - feedback overlay not wired yet but feature works (copies to clipboard).

### Files Modified
- markjason/markjason/App/ContentView.swift - Only notification names added (+3 lines)
- markjason/markjason/App/MarkjasonApp.swift - Menu item + shortcut
- markjason/markjason/Views/Editor/MarkdownPreviewView.swift - Capture code + partial feedback state
- markjason/markjason/Views/Components/KeyboardShortcutsGuideView.swift - Shortcut docs
- Recents in sidebar are rendered via custom `ScrollView` + `LazyVStack` with context menus; removal UX should avoid List-only gestures or require extra view rebuilds.
- Tab bar sizing should be driven by available width (GeometryReader) rather than tab count so tabs stay at 150px until space forces shrink.
- Shortcut hint toasts are implemented (service + overlay), but only Markdown `ModeToggle` triggers `ShortcutHintService.showHint`; JSON/Env toggles and other actions never call it, so hints often appear "broken."
- Recents rows can reuse the pinned-row hover pattern (overlay trailing X) without changing row styling or adding keyboard delete.
- For recents, using a dedicated row view with internal hover state avoids parent Button taps leaking through the remove X.
- When using GeometryReader to constrain content, apply `.frame(width: geometry.size.width, alignment: .leading).clipped()` to the inner content HStack to prevent overflow - a trailing `Spacer()` alone won't contain the content within bounds.
- SwiftUI `.help()` tooltips can be unreliable when applied to views with `.onHover` and gesture handlers; using a `Color.clear` overlay with `.help()` provides more reliable tooltip display.
- `SidebarStore` caps recents at 20 (`maxRecents`); open tabs are unlimited and all tab views stay alive in a `ZStack`, so memory scales with tab count.
- `OpenDocument` currently stores both `text` and `originalText`, and read-mode/syntax caches (MarkdownRenderer, SyntaxHighlighter, CodeBlockHighlighter) retain attributed strings via count-based LRU caches.
- Markdown read mode uses `MarkdownRenderedText` (NSViewRepresentable) wrapping an `NSScrollView` + `DoubleClickTextView`, with margins set by `textContainerInset` based on `Theme.maxContentWidth` and current view width.
- Notification.Name extensions live in `markjason/markjason/App/ContentView.swift`; there is no shared `Utilities/Notifications.swift` file.
- Copy as Image feature (Cmd+Shift+C) captures the markdown preview NSTextView to clipboard as PNG. Key implementation details: (1) observer lives in `MarkdownRenderedText.Coordinator`, (2) must clear find highlights via `layoutManager.removeTemporaryAttribute(.backgroundColor)` and resign first responder to hide caret before capture, (3) uses `NSBitmapImageRep` with window's `backingScaleFactor` for Retina support, (4) capture rect is calculated from textContainerInset (80px padding) and capped at 10,000px height for memory safety.
- Menu items with computed disabled state can use an immediately-invoked closure: `.disabled({ guard let doc = ... }())`.
- Copy-as-image temporarily clears find highlights; restore them after capture by caching the last highlight ranges in `MarkdownRenderedText.Coordinator`.
- Copy-as-image feedback is now a toolbar LED next to the filename (DocumentToolbar), driven by `.showCopyFeedback`; keep it static text and don’t move it into MarkdownPreviewView.
- DocumentToolbar is a separate `View` struct to create a new type-checking boundary; moving the toolbar out of `DocumentEditorView` avoids compiler limits while keeping the “row of lights” UX.
- Copy-as-image capture now uses `bitmapImageRepForCachingDisplay` + `cacheDisplay` to preserve flipped coordinates (avoids upside-down output) and captures full `textView.bounds.width` instead of a fixed 860pt width.
- Replaced deprecated NSView.canDraw checks with window visibility (isHiddenOrHasHiddenAncestor) in Markdown preview copy-as-image guard.
