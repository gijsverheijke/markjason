# MarkJason Feature Ideas

Collected from user feedback (Mark, Jan 2026)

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
