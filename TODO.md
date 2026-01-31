# markjason TODO

## Bugs
- It happened once that I was switching around a lot between files and there was a scratchpad file involved, the content disappeared. That should not happen, obviously.

### ENHANCEMENTS
- ✅ ~~What if the shortcuts guide and markdown guide didn't show up as a popover, but as an inset on the right side of the screen to enable the user to have it open while editing~~ (shipped in v0.1)

### UI
- In the Markdown and Shotcuts help menus, there is both a close X and a close button, neither of them have the proper hover effect

## Backlog

### Scratchpad Browser
Sidebar section showing all files in scratchpad folder. Deferred.

### Tables with Local LLM
Help with markdown table limitations. Needs UX thought.

---

## Performance

### How many recents and tabs should we allow?
- There is a low cap for number of files in recents. This also affects CMD+K when many tabs are open. What is a realistic max? See performance....
Should there be a limit on the number of open tabs? If so what should it be? 

### RAM use has sneakily inflated 
Has been improved from 220MB with 3 tabs to 100MB with 6 tabs

### JSONReadView Optimizations
See `docs/archive/PERFORMANCE_SIMPLICITY_REVIEW.md`

---

## Notes
- Core value prop: Beautiful viewer for CC terminal output
- Key workflow: CC → MarkJason → Share to non-technical colleagues
- Keep it simple — "tabbed Notepad for markdown"
