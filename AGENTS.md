# AGENTS.md - Markjason Codebase Guide

## What is Markjason?

A **lightning-fast, native Mac app** for reading and editing markdown and JSON files — the two formats that define working with AI.

**Target users:** AI power users, developers, technical writers who work with LLMs daily and accumulate markdown/JSON files.

---

## Core Principles

### 1. Dark Mode Only
There is **no light mode**. Don't add light mode checks or conditionals.

**Dark mode design rules** (see `designguide/darkmodetips.md`):
- Avoid pure black (#000000) and pure white (#FFFFFF) — use grays
- Avoid shadows — use highlights, gradients, or subtle glows instead
- Be careful with color saturation — no neon colors
- Leverage negative space, embrace minimalism

### 2. Performance is Everything
Speed is a core feature. The app must feel instant.

**Performance patterns in use:**
- View caching with ZStack + opacity toggle (not destroying/recreating views)
- Async parsing and validation (JSON, markdown)
- Lazy loading (LazyVStack for large documents)
- Deferred syntax highlighting

**Never introduce:**
- Blocking main thread operations
- Unnecessary view rebuilds
- Heavy computations in body properties

### 3. Typography & Spacing
Text is the star. Pay extreme attention to:
- Line spacing and padding
- Font choices (we use iA Writer fonts)
- Consistent use of Theme.swift values

### 4. Keyboard-First
This is a shortcut-focused app. Mouse users should learn shortcuts naturally.

---

## Key Documentation

| File | Purpose |
|------|---------|
| `designguide/design.md` | Design philosophy & references |
| `designguide/darkmodetips.md` | Dark mode design rules |
| `BRAND.md` | Positioning, tone, target users |
| `TODO.md` | Current bugs and polish items |
| `MASTER_PLAN.md` | Current status and next steps

---

## Project Structure

```
markjason/markjason/
├── App/                 # App entry, ContentView, main UI
├── Views/
│   ├── Components/      # Reusable UI components
│   ├── Editor/          # Text editors (SyntaxTextView, JSON, Env)
│   ├── Sidebar/         # Sidebar (FileBrowserView only - recents model)
│   └── Onboarding/      # Welcome/onboarding views
├── Models/
│   ├── Document/        # OpenDocument, DocumentType
│   ├── FileSystem/      # FileItem, FileTreeNode
│   └── Settings/        # AppSettings, user preferences
├── Services/            # AutoSave, validation services
├── ViewModels/          # SidebarStore, FileTreeController, DocumentManager
├── Utilities/           # Helpers, extensions
└── Resources/
    ├── Fonts/           # iA Writer fonts
    └── Themes/          # CSS themes for preview
```

### Sidebar Architecture (Jan 2026)
The sidebar uses a **recents-based model**, not a full file tree:
- `SidebarStore.swift` — Persists recent folders/files + pins (UserDefaults)
- `FileBrowserView.swift` — Home view (recents) or folder contents (flat, one level)
- `FileTreeController.swift` — Loads single folder contents on demand
- **No file watcher** — Refresh on click only
- **No recursive tree** — Only shows contents of currently selected folder

---

## ⚠️ Protected Code: External File Change Detection

The file watcher system (`FileWatcherService.swift`) detects external edits and reloads documents.

**Critical rule:** Never use `document.reloadToken` in a SwiftUI `.id()` modifier.

```swift
// ❌ WRONG — destroys view, resets scroll to top
.id("editor-\(document.reloadToken)")

// ✅ RIGHT — stable identity, view updates in place  
.id("editor-\(document.id)")
```

The `reloadToken` is for internal use in `SyntaxTextView.updateNSView()` to force text refresh. Using it in `.id()` causes SwiftUI to destroy and recreate the entire NSTextView, losing scroll position and cursor.

**This bug took 6 hours to diagnose.** Don't reintroduce it.

---

## ⚠️ Protected Code: Keyboard Shortcuts

The keyboard shortcuts system has been **broken multiple times** by agents who "simplified" it.

### Do Not Modify Without Permission:

1. **`SyntaxTextView.swift`** — `performKeyEquivalent` method
   - Handles Cmd+B (bold), Cmd+I (italic), Cmd+K (link), etc.
   - Must be at NSTextView level — SwiftUI `.keyboardShortcut()` doesn't work when NSTextView has focus
   - The modifier flag filtering (`intersection([.command, .shift, .option, .control])`) is critical for Caps Lock compatibility

2. **`MarkjasonApp.swift`** — Format menu suppression
   ```swift
   CommandGroup(replacing: .textFormatting) { }
   ```
   - Prevents macOS from intercepting Cmd+B/I before they reach our handler
   - Must stay as empty replacement

---

## Safe to Modify

- UI styling and theming (respect dark mode rules)
- File handling and document management
- Preview rendering
- New features that don't touch editor shortcuts

## Needs Care

- Anything in `Views/Editor/` — test shortcuts after changes
- Performance-sensitive paths — profile before/after
- Theme.swift values — affects entire app consistency

---

## Quick Reference

- **Build:** Open `markjason/markjason.xcodeproj` in Xcode
- **Theme colors:** `Models/Settings/Theme.swift`
- **App settings:** `Models/Settings/AppSettings.swift`
- **Main view:** `App/ContentView.swift`

## Building features

You are expected to complete your work. Run build to verify the work builds, fix any errors, then build again. Do not stop until all your assigned work is completed. 

You will always write concise learnings to LEARNINGS.md to make life easier for future AI agents. 
