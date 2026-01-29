# markjason TODO

## Bugs to Verify
- **Auto-save**: If auto-save is off, turning it on may not immediately save changes. Also check for silent failures.

---

## Remaining Work

### Warning on closing unsaved
- With auto-save off, closing a doc with local changes just closes. Need a design-matching warning dialog.

### User Guidance (minor)
- Group shortcuts by task in ⌘/ guide
- First-run onboarding overlay (one-time welcome)

### Sidebar polish
- UI is a little cramped when inside a folder view

---

## Completed ✅

### Sidebar
- ✅ CMD+K quick file search (pinned, open tabs, recents, folder contents)
- ✅ CMD+L for markdown links
- ✅ Sidebar updates immediately on pin/unpin
- ✅ Folder/file creation
- ✅ Pinning UI

### Tab Bar
- ✅ Tabs shrink adaptively (150px → 80px)
- ✅ Tooltip shows full filename on hover
- ✅ Overflow badge (+N) opens CMD+K

### Discoverability
- ✅ Help Anchor (⌘/ hint in bottom-right)
- ✅ Welcome screen Quick Start shortcuts
- ✅ Shortcut Hint Toasts ("Next time, press ⌘E")

### File Creation
- ✅ CMD+N new document
- ✅ CMD+Shift+N from clipboard

---

## Backlog

### Copy as Image (Export to WhatsApp)
`Cmd+Shift+C` — Render markdown as styled image, copy to clipboard. One shortcut → paste to WhatsApp.

### Scratchpad Browser
Sidebar section showing all files in scratchpad folder. Deferred until needed.

### Tables with Local LLM
Help with markdown table limitations. Needs UX thought.

---

## Performance (deferred)

### JSONReadView Optimizations
See `docs/archive/PERFORMANCE_SIMPLICITY_REVIEW.md`

1. Cache visible nodes
2. Debounce search
3. Cancel stale parses
4. Index nodes by ID
5. Reduce ancestor memory

---

## Notes
- Core value prop: Beautiful viewer for CC terminal output
- Key workflow: CC → MarkJason → Share to non-technical colleagues
- Keep it simple — "tabbed Notepad for markdown"
