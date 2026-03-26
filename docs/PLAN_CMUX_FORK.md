# markjason IDE: Fork cmux

**Status:** Approved — 2026-03-25

## What We're Building

A terminal-first IDE for agentic work. Take cmux (a Ghostty-powered terminal multiplexer), add markjason's markdown/JSON editor as a native panel type, and ship it as one app.

One window: terminal panes, editor panes, browser panes — all side by side.

## Why Fork cmux

- cmux is a shipping, polished Ghostty terminal multiplexer (206K lines of Swift)
- It already has the panel system, workspace management, split panes, session persistence
- A real markjason user already runs cmux + markjason + lazygit + yazi — this merges that workflow
- Building this from scratch would mean reimplementing everything cmux already does

## Licensing

- Ghostty: MIT (fork freely)
- cmux: AGPL (our fork must be AGPL too — that's fine, markjason isn't a business)
- Public repo, source always available, AGPL satisfied by default
- No PRs accepted, no issues enabled. Open source as distribution, not community.

## User Stories

1. **"I want to edit a markdown file while watching my build run"**
   → Editor panel on the left, terminal panel on the right. Same window.

2. **"I want to see what my agent changed"**
   → File watcher detects external changes, shows diff in the editor panel, badges the sidebar.

3. **"I want my agent to know when I save a file"**
   → Save hook fires a JSONL append / shell exec / webhook. Agent picks it up.

4. **"I want lazygit and yazi alongside my editor"**
   → They run in terminal panes. No need to build a git UI or file manager.

5. **"I want the Ghostty terminal experience"**
   → It IS Ghostty. GPU-accelerated, same config, same shell integration.

---

## Implementation

### Step 1: Fork & Build

- Fork `manaflow-ai/cmux` → `gijsverheijke/markjason-ide`
- Fork `manaflow-ai/ghostty` (their Ghostty fork, needed as submodule)
- Get it building in Xcode from our fork
- Strip: PostHog analytics, Sentry, cmux branding
- Verify: terminals work, splits work, sessions persist

### Step 2: EditorPanel

cmux has a `Panel` protocol with TerminalPanel, BrowserPanel, MarkdownPanel. We add `EditorPanel`.

- Port `SyntaxTextView` from markjason (markdown + JSON editing, syntax highlighting, formatting)
- Implement `EditorPanel` conforming to cmux's Panel protocol
- Wire file opening: sidebar/Cmd+O → opens as EditorPanel
- Editor panels live in the same split pane system as terminal panels

**Files to port from markjason:**
- `SyntaxTextView.swift` — core editor (NSTextView subclass)
- `MarkdownHighlighter.swift` — markdown syntax highlighting
- `JSONHighlighter.swift` — JSON syntax highlighting
- `EditorToolbar.swift` — formatting toolbar
- `LineNumberGutter.swift` — line numbers
- Supporting models (MarkdownDocument, JSONDocument)

### Step 3: File Browser

Add a file browser section to cmux's sidebar:
- Project directory tree
- Recent files
- Click to open in EditorPanel

### Step 4: Agent Bridge

- External change detection: when agents modify open files, show diffs + badge sidebar
- Save hooks: JSONL append / shell exec / webhook on file save (with debounce)
- Extend cmux's Unix socket API (`TerminalController`) for editor operations

### Step 5: Polish

- App name, icon, About window
- Sparkle auto-updates (port from markjason)
- Unified config (terminal + editor prefs)
- DMG distribution + Homebrew cask

---

## Key Architecture Notes

**cmux Panel Protocol:**
```swift
@MainActor
public protocol Panel: AnyObject, Identifiable, ObservableObject {
    var id: UUID { get }
    var panelType: PanelType { get }
    var displayTitle: String { get }
    func close()
    func focus()
    func unfocus()
}
```

**Key cmux source files:**
- `Workspace.swift` — core workspace manager (10K lines)
- `ContentView.swift` — main window layout
- `Panels/Panel.swift` — panel protocol + types
- `GhosttyTerminalView.swift` — Ghostty SwiftUI wrapper
- `TerminalController.swift` — Unix socket API
- `SessionPersistence.swift` — save/restore sessions
- `TabManager.swift` — tab management

**GhosttyKit build:** cmux builds GhosttyKit.xcframework from their Ghostty fork's Zig source. This is the terminal engine. We don't touch it, just consume the xcframework.

**Bonsplit:** cmux's split pane library. Check if vendored or separate repo in Step 1.

---

## Risks

1. **Zig build toolchain** — Building GhosttyKit requires Zig. Set up CI, cache the xcframework. Day-to-day dev is Swift-only.
2. **Ghostty fork maintenance** — Track cmux's fork initially, eventually maintain our own from upstream.
3. **Bonsplit licensing** — Unknown, check during Step 1.

---

*Supersedes: PLAN_TERMINAL_INTEGRATION.md, NEXT_BIG_FEATURE.md*
