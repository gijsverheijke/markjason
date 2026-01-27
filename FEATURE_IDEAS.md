# MarkJason Feature Ideas

Collected from user feedback (Mark, Jan 2026)

---

## Next Up

## High Value
/Users/gijspro/devprojects/markjason-landing/README.md
### Copy as Image (Export to WhatsApp)
**Problem:** Non-technical colleagues can't read markdown. Need elegant way to share in WhatsApp threads.

**Solution:** `Cmd+Shift+C` — Render markdown as styled image, copy to clipboard. One shortcut → paste to WhatsApp.

Think: Carbon/Ray.so but for markdown output.

**Flow:** CC terminal → Cmd+Shift+N → Cmd+Shift+C → Paste to WhatsApp

---


---

## Not Now

### Scratchpad Browser
**Concept:** Sidebar section showing all files in the scratchpad/container folder — an "inbox" of unsorted captures.

**Why not now:** Rename+Move UX solves the immediate pain. Browser is nice-to-have for power users with lots of scratch files.

**When to revisit:** If users accumulate many scratch files and lose track of them.

### Tables with Local LLM
**Problem:** Markdown table limitations (no merged cells, no bullets in cells).

**Solution:** Use local LLM to help generate/format complex tables? Or convert to richer format?

*Needs more thought on UX*


---

## Performance (from code review)

### JSONReadView Optimizations
Ref: `docs/archive/PERFORMANCE_SIMPLICITY_REVIEW.md`

1. **Cache visible nodes** — `visibleNodes` recomputes O(n × depth) every render. Precompute when `collapsed` changes.
2. **Debounce search** — `updateMatches()` scans all nodes on every keystroke. Add 150-250ms debounce.
3. **Cancel stale parses** — `parseJSONAsync()` has no cancellation. Use Task with cancellation or DispatchWorkItem.
4. **Index nodes by ID** — Linear lookups in `expandAncestors`. Maintain `[Int: FlatJSONNode]` map.
5. **Reduce ancestor memory** — Each node stores full ancestor chain. Consider `parentId` only + derived visibility.
********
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

---

## Notes

- Core value prop: Beautiful viewer for CC terminal output
- Key workflow: CC → MarkJason → Share to non-technical colleagues
- Keep it simple — "tabbed Notepad for markdown"
