# markjason TODO

## Bugs
- When switching from Read to Edit mode, the scroll position preservation is visible. It's fast, but it's jarring to see the content flash to the top of the page and then move. We need to resolve this. 
	- First let's investigate the code and the order of operations, if we handle the scroll part first, perhaps it will be done before the content shows? 
	- If that doesn't work, we might need to think of a way to delay the content being displayed via an isScrolling statevar (or simply isLoading), so the user doesn't see it

## Remaining Work
### SMALL IMPROVEMENTS
- Somewhere around filename in Toolbar, filepath and token count appears in animated manner. Include a shortcut (CMD+I for info?) to also achieve the same. But where? See LEARNINGS.md

### UI
- The hover effect on the CMD+M and CMD+? buttons in the main content area bottom right are not the same as the hover effects on similar components in the rest of the app, e.g. Filename, Autosave toggle. The hover effect in the pinned section of sidebar is different yet again, and the Recents section does not seem to have a hover effect at all. This all needs to be straightened out and set up properly in a DRY way in the codebase.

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
