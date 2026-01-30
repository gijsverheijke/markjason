# DRY and Simplification Report

Date: 2026-01-30

## DRY Opportunities
- Shared find logic: `EditorFindOverlay` and `MarkdownPreviewView` duplicate range-finding, match selection, and NotificationCenter highlight posting. Consider a tiny shared helper (e.g., `FindUtils.findRanges`, `FindUtils.postHighlights`) to keep behavior identical while reducing copy/paste.
  - Files: `markjason/markjason/Views/Editor/EditorFindOverlay.swift`, `markjason/markjason/Views/Editor/MarkdownPreviewView.swift`
- Find bar hosting/layout repeats across Markdown/JSON/Env read modes and the editor overlay (same top inset, `horizontalMargin`, `FindBarView`, `onExitCommand`). A small wrapper like `FindBarHost` or `ReadModeContainer` would centralize layout and margin math.
  - Files: `markjason/markjason/Views/Editor/MarkdownPreviewView.swift`, `markjason/markjason/Views/Editor/JSONReadView.swift`, `markjason/markjason/Views/Editor/EnvReadView.swift`, `markjason/markjason/Views/Editor/EditorFindOverlay.swift`
- Horizontal margin calculation is repeated in multiple views (`max(60, (width - Theme.maxContentWidth)/2)`). A `Theme.contentHorizontalMargin(for:)` helper would remove drift.
  - Files: `markjason/markjason/App/ContentView.swift`, `markjason/markjason/Views/Editor/MarkdownPreviewView.swift`, `markjason/markjason/Views/Editor/JSONReadView.swift`, `markjason/markjason/Views/Editor/EnvReadView.swift`, `markjason/markjason/Views/Editor/EditorFindOverlay.swift`
- Banner button styles: `EnvButtonStyle` and `JSONErrorButtonStyle` are identical except color. A parameterized style (e.g., `FilledActionButtonStyle(color:)`) would be clean and low-risk.
  - Files: `markjason/markjason/Views/Components/EnvSuggestionBanner.swift`, `markjason/markjason/Views/Editor/JSONEditorView.swift`
- Dimmed overlays: `Color.black.opacity(0.4).ignoresSafeArea()` repeats in `ContentView` and `SearchOverlayView`. A `DimmedBackdrop` view would keep opacity consistent and make tap-to-dismiss wiring reusable.
  - Files: `markjason/markjason/App/ContentView.swift`, `markjason/markjason/Views/Components/SearchOverlayView.swift`
- Toolbar feedback pills ("Name copied" / "Image copied") share the same LED-style markup and timing pattern. A small `ToolbarFeedbackPill` view would reduce repetition and keep styling consistent.
  - File: `markjason/markjason/App/ContentView.swift`

## Simplification Opportunities (No Behavior Change)
- Remove unused `MarkdownEditorView` (only referenced in its own preview). Safe dead-code cleanup.
  - File: `markjason/markjason/Views/Editor/MarkdownEditorView.swift`
- Extract a helper for repeated external-change checks in `ContentView` (`didBecomeActive` and `didBecomeKey` handlers share logic). Keeps logic in one place without touching protected code.
  - File: `markjason/markjason/App/ContentView.swift`
- `DocumentManager.confirmFileCreation` and `confirmRename` both validate filename and handle "already exists" errors. A small helper for destination validation would reduce branching and keep error messaging consistent.
  - File: `markjason/markjason/ViewModels/DocumentManager.swift`
- `EnvReadView.parseEnv()` is a thin wrapper around `EnvEntry.parse(text)`; could be inlined in `onAppear`/`onChange` to reduce indirection.
  - File: `markjason/markjason/Views/Editor/EnvReadView.swift`

## Protected Areas (Do Not Simplify)
- Keyboard shortcuts: do not refactor `performKeyEquivalent` or related flow in `SyntaxTextView`.
  - File: `markjason/markjason/Views/Editor/SyntaxTextView.swift`
- Keep `CommandGroup(replacing: .textFormatting) { }` as-is.
  - File: `markjason/markjason/App/MarkjasonApp.swift`
- Never use `document.reloadToken` in a SwiftUI `.id()` modifier.

