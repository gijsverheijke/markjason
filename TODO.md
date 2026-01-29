# markjason TODO

## Bugs to Verify
- **Auto-save**: If auto-save is off, turning it on may not immediately save changes. Also check for silent failures.

---

## Remaining Work

### Sidebar polish
- UI is a little cramped when inside a folder view (see proposals below)

---

## Completed ✅

### User Guidance & Onboarding
- ✅ Help Anchor (⌘/ hint in bottom-right)
- ✅ Welcome screen Quick Start shortcuts
- ✅ Shortcut Hint Toasts ("Next time, press ⌘E")
- ✅ Keyboard shortcuts guide grouped by task (5 sections)
- ✅ First-run onboarding overlay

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

### Dialogs
- ✅ Unsaved changes warning (auto-save off)

### File Creation
- ✅ CMD+N new document
- ✅ CMD+Shift+N from clipboard

---

## Sidebar UI Proposals (not yet implemented)

**Problem:** Sidebar feels cramped in folder view.

**Option A: Collapsible Density Toggle**
Toggle between Compact (12px) and Comfortable (20px) row heights.

**Option B: Responsive Spacing**
Auto-adjust based on item count (<10 items = comfortable, >30 = compact).

**Option C: Increase Base Padding (Recommended)**
Just increase padding: row 6px→10px, section headers 8px→14px, icon gap 6px→8px.

**Option D: Two-Line Rows for Folders**
Show folder name + path/item count on second line.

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
