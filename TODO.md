# markjason TODO
One space for todos
## Bugs
- The UI for 'FIND' and for 'File externally edited' has been changed for the worse. It has to be re-aligned with the design properly. It used to be good, review git commit ID for the correct code: `9456b138f8d197ba47561c37485e795ab6dc8415`
- **VERIFY IF STILL BUG:** If auto-save is off, turning it on does not immediately save changes but the UI makes it look as if it did. Also, auto-save still fails silently

---
## Finishing Touches

### Small things
- The UI for 'copied!' when copying a filename shows as blue. It needs to be aligned with the app properly. Given how other things look it should be subtle, and dark mode'ish
- In find, the higlight color can be a bit more saturated yellow. Bug the first find is highlighted, but cycling through other occurances turns it to grey highlight

### User Guidance & Onboarding 
**Plans and docs exist in markdown**
- We must have guidance and some tutorial type things for the user. How will they know this is a shortcut focused app? 
  - We have CMD+? but how will they know? Maybe show that in the bottom right?
  - Superhuman email has this cool system where every time you do something with a mouse click that could have been done with the keyboard, it briefly shows the shortcut 'for next time'. Could we do that?
  - When the app is open with no document opened, we have real estate to show some key stuff there as well
  - Make a good plan for this, this has to have attention to detail and be well integrated with the design. Delightful

### Sidebar (recents-based model)
**There are analysis docs in the docs folder on this**
- UI is a little cramped when inside a folder view
- Need search / CMD+K for quick file finding in recents — will it find files one layer deeper?
- Consider: persist opened tabs across app sessions (may eliminate need for recent files — show folders only)
- Consider: "Show in Finder" for currently open file

### File Creation
- CMD+N works (falls back to ~/Documents)
- Need better UX for choosing file location on create (location picker in FileNamingDialog)

### Tab bar with many tabs
- Tab bar doesn't handle many tabs well, needs tiling (second floor) and resizing to smaller, some other smart and elegant solution? Auto-cleanup?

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
