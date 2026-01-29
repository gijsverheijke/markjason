# AGENT LEARNINGS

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
