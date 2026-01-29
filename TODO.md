# markjason TODO

## Bugs
- Hover tooltips do not show at all. Tab bar, mini shortcuts 
---

## Remaining Work

### SMALL IMPROVEMENTS
- Hover on filename in Toolbar, filepath appears in animated manner
- The app always opens in a screen filling size. It should be a more reasonable size, what is the normal way apps handle this? 


### UI
- All good for now

---

## Backlog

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
