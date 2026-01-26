# MarkJason Feature Ideas

Collected from user feedback (Mark, Jan 2026)

---

## Next Up

### Rename + Move UX
**Problem:** Scratchpad files land in sandboxed container. Need easy way to rename AND move in one step.

**Solution:**
- Rename dialog includes **location picker**
- Default: current folder
- Quick option: "Move to Documents" 
- Or "Choose folder..." for custom location
- Rename + move happen together in one action

**Also:** Move the "Rename me" badge from tab bar to **editor header area** — more prominent, near the filename display.

---

## High Value

### Copy as Image (Export to WhatsApp)
**Problem:** Non-technical colleagues can't read markdown. Need elegant way to share in WhatsApp threads.

**Solution:** `Cmd+Shift+C` — Render markdown as styled image, copy to clipboard. One shortcut → paste to WhatsApp.

Think: Carbon/Ray.so but for markdown output.

**Flow:** CC terminal → Cmd+Shift+N → Cmd+Shift+C → Paste to WhatsApp

---

### Ephemeral Tabs (Notepad Mode)
**Problem:** User wants 100+ tabs open, most never saved. Current impl always saves to disk.

**Solution:** In-memory tabs by default. Explicit save only when user wants to keep.

**Tradeoff:** Crash = data loss (but that's fine for scratch content)

---

### Tables with Local LLM
**Problem:** Markdown table limitations (no merged cells, no bullets in cells).

**Solution:** Use local LLM to help generate/format complex tables? Or convert to richer format?

*Needs more thought on UX*

---

## Not Now

### Scratchpad Browser
**Concept:** Sidebar section showing all files in the scratchpad/container folder — an "inbox" of unsorted captures.

**Why not now:** Rename+Move UX solves the immediate pain. Browser is nice-to-have for power users with lots of scratch files.

**When to revisit:** If users accumulate many scratch files and lose track of them.

---

## Performance (from code review)

### JSONReadView Optimizations
Ref: `docs/archive/PERFORMANCE_SIMPLICITY_REVIEW.md`

1. **Cache visible nodes** — `visibleNodes` recomputes O(n × depth) every render. Precompute when `collapsed` changes.
2. **Debounce search** — `updateMatches()` scans all nodes on every keystroke. Add 150-250ms debounce.
3. **Cancel stale parses** — `parseJSONAsync()` has no cancellation. Use Task with cancellation or DispatchWorkItem.
4. **Index nodes by ID** — Linear lookups in `expandAncestors`. Maintain `[Int: FlatJSONNode]` map.
5. **Reduce ancestor memory** — Each node stores full ancestor chain. Consider `parentId` only + derived visibility.

---

## Technical Debt

### Cursor Issues (macOS/SwiftUI)
Cursor shows I-beam in middle of buttons instead of arrow. Affected areas:
- JSONModeToggle (read/raw button) - typing cursor in center
- AutoSave toggle - typing cursor
- FileNamingDialog - typing cursor outside text field
- JSON error banner - typing cursor in notification area

**Root cause:** SwiftUI buttons with text children can still show I-beam cursors even with `.cursor()` or `NSCursor` handling.

**Next steps:**
- Try `.allowHitTesting(false)` on text elements inside buttons
- Or wrap buttons in container views with proper hit testing
- Research SwiftUI macOS cursor handling patterns

---

## Backlog (Hard)

### Capture Claude Conversation ID
**Problem:** Would be amazing to capture CC conversation ID from terminal output, enable one-click resume to that point.

**Challenges:**
- Parsing conversation ID from terminal output
- Deep linking back to Claude conversation
- May require CC integration/API

*Park for now — cool but complex*

---

## Joke Features (v99)

- Eye dilation mind reading plugin 👁️
- Jupiter-Pluto alignment Codex compatibility 🪐

---

## Notes

- Core value prop: Beautiful viewer for CC terminal output
- Key workflow: CC → MarkJason → Share to non-technical colleagues
- Keep it simple — "tabbed Notepad for markdown"
