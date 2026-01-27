# BUGS and finishing touches

## Critical (fixed 2026-01-27)
- ~~Document content mismatch on tab switch~~ → Fixed with `.id(document.id)`
- ~~Silent save failures~~ → Fixed with proper error handling

## Markdown read mode
- The Read view looks better but still a bit cluttered. It needs more space between lines. Make it nice!

## Finishing touches

- We must have guidance and some tutorial type things for the user. How will they know this is a shortcut focused app? 
	- We have CMD+? but how will they know? Maybe show that in the bottom right? 
	- Superhuman email has this cool system where every time you do something with a mouse click that could have been done with the keyboard, it briefly shows the shortcut 'for next time' Could we do that? 
	- When the app is open with no document opened, we have real estate to show some key stuff there as well
	- Make a good plan for this, this has to have attention to detail and be well integrated with the design. Delightful

## Sidebar (new recents-based model)
- UI is a little cramped when inside a folder view
- Need search / CMD+K for quick file finding in recents
- Consider: persist opened tabs across app sessions (may eliminate need for recent files)
- Consider: "Show in Finder" for currently open file

## File creation
- CMD+N works (falls back to ~/Documents)
- Need better UX for choosing file location on create (location picker in FileNamingDialog)
