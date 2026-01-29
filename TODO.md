# markjason TODO

## Bugs
- Rename and move file button after `new from clipboard` is broken, copies filename instead
- The close saved file warning dialog still does not work
- In the sidebar, when in a folder, the path still does not show the abbreviated path

**Auto-save**: 
- If auto-save is off, turning it does NOT immediately save changes even though the UI shows it. 
- Auto-save should NEVER EVER BE ALLOWED TO FAIL SILENTLY!


---

## Remaining Work

### Fix bugs with below work

### Sidebar polish
- Add a solution to remove items from `RECENTS` 

### Keyboard shortcuts
- Verify and list all existing shortcuts in the codebase

---


### User Guidance & Onboarding
- ✅ Help Anchor (⌘/ hint in bottom-right)
- ✅ Welcome screen Quick Start shortcuts 
- ⚠️ Shortcut Hint Toasts ("Next time, press ⌘E") | DOES NOT WORK
- ✅ Keyboard shortcuts guide grouped by task (5 sections)
- ⚠️ First-run onboarding overlay -> Change new to CMD+SHFT+V as it is a more important feature`

### Sidebar
- ✅ CMD+K quick file search (pinned, open tabs, recents, folder contents)
- ✅ CMD+L for markdown links
- ✅ Sidebar updates immediately on pin/unpin
- ✅ Folder/file creation
- ✅ Pinning UI

### Tab Bar
- ⚠️ BUG Tabs shrink adaptively (150px → 80px)
> They start shrinking way too early. They should be as large as possible for as long as possible. PLS FIX

- ⚠️ DOES NOT WORK Tooltip shows full filename on hover
- ✅ Overflow badge (+N) opens CMD+K | COOL!

### Dialogs
- ✅ Unsaved changes warning (auto-save off)

### File Creation
- ✅ CMD+N new document
- ✅ CMD+Shift+N from clipboard

---

## Backlog

### Copy as Image (Export to WhatsApp)
`Cmd+Shift+C` — Render markdown as styled image, copy to clipboard.

### Scratchpad Browser
Sidebar section showing all files in scratchpad folder. Deferred.

### Tables with Local LLM
Help with markdown table limitations. Needs UX thought.

---

## Performance (deferred)

### JSONReadView Optimizations
See `docs/archive/PERFORMANCE_SIMPLICITY_REVIEW.md`

---

## Notes
- Core value prop: Beautiful viewer for CC terminal output
- Key workflow: CC → MarkJason → Share to non-technical colleagues
- Keep it simple — "tabbed Notepad for markdown"
