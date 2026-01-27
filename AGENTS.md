# AGENTS.md - Markjason Codebase Guidelines for AI Assistants

## ⚠️ CRITICAL: Keyboard Shortcuts Architecture

This codebase has a carefully designed keyboard shortcuts system for markdown editing that has been **broken multiple times** by AI coding agents who "simplified" or refactored the code without understanding its purpose.

**DO NOT MODIFY, REFACTOR, OR "SIMPLIFY" THE FOLLOWING CODE WITHOUT EXPLICIT USER PERMISSION:**

### Protected Files & Code

#### 1. `SyntaxTextView.swift` - `performKeyEquivalent` method

Location: `markjason/Views/Editor/SyntaxTextView.swift`

The `performKeyEquivalent(with:)` override in `SyntaxHighlightingTextView` handles:
- **Cmd+B** → Bold (`**text**`)
- **Cmd+I** → Italic (`*text*`)
- **Cmd+K** → Link (`[text](url)`)
- **Cmd+Shift+K** → Inline code (`` `code` ``)
- **Cmd+Shift+C** → Code block (` ```...``` `)

**Why this exists:**
- SwiftUI `.keyboardShortcut()` modifiers **do not work** when an `NSTextView` has focus
- These shortcuts must be handled at the `NSTextView` level via `performKeyEquivalent`
- The modifier flag filtering (`intersection([.command, .shift, .option, .control])`) is **critical** - without it, shortcuts break when Caps Lock is enabled

#### 2. `MarkjasonApp.swift` - Format Menu Suppression

Location: `markjason/App/MarkjasonApp.swift`

```swift
CommandGroup(replacing: .textFormatting) { }
```

**Why this exists:**
- macOS has a default Format menu that intercepts Cmd+B (bold) and Cmd+I (italic) for rich text formatting
- Without this line, macOS captures these key combinations **before** they reach our `performKeyEquivalent` method
- This MUST remain as an empty replacement - do not add menu items here

### Historical Context

This architecture was debugged and fixed across multiple commits:
- `1f88d63` - Added Format menu suppression to prevent macOS interception
- `0944b77` - Fixed modifier flag handling for Caps Lock compatibility  
- `2629526` - Related keyboard shortcut fixes

### Why AI Agents Keep Breaking This

1. **The code looks "unnecessary"** - An empty `CommandGroup(replacing:)` seems pointless without context
2. **The modifier filtering looks redundant** - `intersection()` seems like over-engineering
3. **SwiftUI shortcuts seem "better"** - Agents try to "modernize" by moving to `.keyboardShortcut()`
4. **The comments get ignored** - Inline comments explaining the necessity are often deleted during "cleanup"

### Testing After Any Changes

If you make ANY changes to editor-related code, verify:

1. Open a markdown file
2. Select some text
3. Press **Cmd+B** - should wrap in `**`
4. Press **Cmd+I** - should wrap in `*`
5. Press **Cmd+K** - should create `[]()`
6. Enable **Caps Lock** and repeat tests - all shortcuts must still work

### Safe Refactoring

You MAY safely modify:
- Syntax highlighting logic
- UI styling and theming
- File handling and document management
- Preview rendering

You MUST NOT modify without explicit permission:
- `performKeyEquivalent` method signature or core logic
- The `CommandGroup(replacing: .textFormatting)` line
- Modifier flag intersection filtering
- The keyboard shortcut key bindings themselves

---

## General Guidelines

- **Ask before "simplifying"** - Code that looks unnecessary often exists for a reason
- **Read existing comments** - They contain hard-won debugging knowledge
- **Test keyboard shortcuts** - Always verify Cmd+B/I/K work after changes
- **Preserve git history** - Reference commits above for context on why things work this way
