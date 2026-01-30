# markjason TODO

## Bugs


## Remaining Work
### SMALL IMPROVEMENTS
- Somewhere around filename in Toolbar, filepath and token count appears in animated manner. Include a shortcut (CMD+I for info?) to also achieve the same. But where? See LEARNINGS.md

### UI


## Backlog

### Scratchpad Browser
Sidebar section showing all files in scratchpad folder. Deferred.

### Tables with Local LLM
Help with markdown table limitations. Needs UX thought.

### Show estimate token count for markdown
For AI users using Markdown as prompts, it will be helpful to get a feel for how many tokens a file will take up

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
