# markjason TODO

## Bugs
- See `Tab bar` below
- There is a low cap for number of files in recents. This also affects CMD+K when many tabs are open. What is a realistic max? See performance....

---

## Remaining Work

### Fix bugs with below work

### Sidebar polish
- Add a solution to remove items from `RECENTS` 
 - Plan in/docs/removerecent_plan.md

### UI
- The Raw/Read indicator is inspired by the buttons in the APOLLO space ship. The idea is that it has a slightly warmer, more vintage tint and a gradient glow as if it is a button like that (perhaps gradient radial that is whiter in the middle, as if there is a little LED below it?)

---

## Features in progress

### Tab Bar
- ⚠️ At some point, the +N element shows up, at the correct time, but if I add even more tabs then, it flows off the screen
- ⚠️ DOES NOT WORK | Tooltip shows full filename on hover

---

## Backlog

### Copy as Image from read mode (Export to WhatsApp)
`Cmd+Shift+C` — Render markdown as styled image, copy to clipboard.

### Scratchpad Browser
Sidebar section showing all files in scratchpad folder. Deferred.

### Tables with Local LLM
Help with markdown table limitations. Needs UX thought.

---

## Performance (deferred)

### RAM use has sneakily inflated 
Now ~150MB with just 1 tab open, max number of recents. 
- Identify opportunities to save without impacting performance

### JSONReadView Optimizations
See `docs/archive/PERFORMANCE_SIMPLICITY_REVIEW.md`

---

## Notes
- Core value prop: Beautiful viewer for CC terminal output
- Key workflow: CC → MarkJason → Share to non-technical colleagues
- Keep it simple — "tabbed Notepad for markdown"
