# markjason TODO

## Bugs
- See `Tab bar` below

> a quote
---

## Remaining Work

### Fix bugs with below work

### UI
- All good for now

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

### Show estimate token count for markdown
For AI users using Markdown as prompts, it will be helpful to get a feel for how many tokens a file will take up

---

## Performance (deferred)

### How many recents and tabs should we allow?
- There is a low cap for number of files in recents. This also affects CMD+K when many tabs are open. What is a realistic max? See performance....
Should there be a limit on the number of open tabs? If so what should it be? 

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
