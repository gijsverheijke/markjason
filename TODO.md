# markjason TODO
One space for todos
## Bugs
- The UI for 'FIND' and for 'File externally edited' has been changed for the worse. It has to be re-aligned with the design properly. It used to be good, review git commit ID for the correct code: `9456b138f8d197ba47561c37485e795ab6dc8415`
- **VERIFY IF STILL BUG:** If auto-save is off, turning it on does not immediately save changes but the UI makes it look as if it did. Also, auto-save still fails silently

---
## Finishing Touches

### Small things
- Clear for now

### Warning on closing unsaved
- Right now, with auto-save off if you close a doc with local changes, it will just close. We need a standard (design matching) dialog to warn the user

### User Guidance & Onboarding 
**Plans and docs exist in markdown**
- ✅ CMD+/ hint in bottom right (Help Anchor)
- ✅ Welcome screen shows Quick Start shortcuts (⌘E, ⌘⇧N, ⌘K, ⌘/)
- 🚧 Shortcut Hint Toasts (files created, need to add to Xcode project):
  - Add `markjason/Services/ShortcutHintService.swift` to Xcode
  - Add `markjason/Views/Components/ShortcutHintToast.swift` to Xcode
  - Shows "Next time, press ⌘E" when clicking Raw/Read toggle
- TODO: Group shortcuts by task in ⌘/ guide

### Sidebar (recents-based model)
**There are analysis docs in the docs folder on this**
- UI is a little cramped when inside a folder view 
- ✅ CMD+K for quick file finding in recents (scans 1 layer deep in folders)
- ✅ CMD+L for links in markdown
- ✅ Sidebar updates immediately on pin/unpin (was using computed properties)
- MAYBE LATER: persist opened tabs across app sessions (may eliminate need for recent files — show folders only)
- MAYBE LATER: "Show in Finder" for currently open file

### File Creation ✅ TESTED AND COMPLETE
- CMD+N works (falls back to ~/Documents)
- Need better UX for choosing file location on create (location picker in FileNamingDialog)

### Tab bar with many tabs
- ✅ Tabs shrink adaptively (150px → 80px based on count)
- ✅ Tooltip shows full filename on hover
- ✅ Overflow badge (+N) when tabs don't fit, click opens ⌘K search
- MAYBE LATER: Auto-cleanup of old tabs

---

## Backlog

#### Copy as Image (Export to WhatsApp)
**Problem:** Non-technical colleagues can't read markdown. Need elegant way to share in WhatsApp threads.

**Solution:** `Cmd+Shift+C` — Render markdown as styled image, copy to clipboard. One shortcut → paste to WhatsApp.

Think: Carbon/Ray.so but for markdown output.

**Flow:** CC terminal → Cmd+Shift+N → Cmd+Shift+C → Paste to WhatsApp
---
### Not Now

#### Scratchpad Browser
**Concept:** Sidebar section showing all files in the scratchpad/container folder — an "inbox" of unsorted captures.

**Why not now:** Rename+Move UX solves the immediate pain. Browser is nice-to-have for power users with lots of scratch files.

**When to revisit:** If users accumulate many scratch files and lose track of them.

#### Tables with Local LLM
**Problem:** Markdown table limitations (no merged cells, no bullets in cells).

**Solution:** Use local LLM to help generate/format complex tables? Or convert to richer format?

*Needs more thought on UX*

---

## Performance
**NOTE:** I am not sure right now if this is done, or how much of it is done. To revisit after building remaining features
---
### JSONReadView Optimizations
Ref: `docs/archive/PERFORMANCE_SIMPLICITY_REVIEW.md`

1. **Cache visible nodes** — `visibleNodes` recomputes O(n × depth) every render. Precompute when `collapsed` changes.
2. **Debounce search** — `updateMatches()` scans all nodes on every keystroke. Add 150-250ms debounce.
3. **Cancel stale parses** — `parseJSONAsync()` has no cancellation. Use Task with cancellation or DispatchWorkItem.
4. **Index nodes by ID** — Linear lookups in `expandAncestors`. Maintain `[Int: FlatJSONNode]` map.
5. **Reduce ancestor memory** — Each node stores full ancestor chain. Consider `parentId` only + derived visibility.

---

## Notes

- Core value prop: Beautiful viewer for CC terminal output
- Key workflow: CC → MarkJason → Share to non-technical colleagues
- Keep it simple — "tabbed Notepad for markdown"
