# BUGS and finishing touches

## Shortcut keys in editor
- Once again, the CMD+B etc shortcuts got broken by one of our code editors. Figure out why you and your coding agents dislike the way the correct implementation looks, and then create an AGENTS.MD file that tells them strongly not to fuck this up again. We can't let this happen in an update in the future. 

## Markdown read mode
- There is an issue with line breaks, for example check this file. Some of the bullet points below like the one about CMD+? don't come onto a new line in the read view
- The Read view looks a bit cluttered. It needs a little more space between lines. A touch smaller fonts for headers. Maybe a slightly darker color grey for the letters as it looks a bit bright. **There is a screenshot in the project directory for you to check**

## Finishing touches
- The subtle color circles in the tab bar are too suble. We should make it a bit more colorful there. Try also in that place making the extension of the file (.md, etc) the right color to give it that pop


- We must have guidance and some tutorial type things for the user. How will they know this is a shortcut focused app? 
	- We have CMD+? but how will they know? Maybe show that in the bottom right? 
	- Superhuman email has this cool system where every time you do something with a mouse click that could have been done with the keyboard, it briefly shows the shortcut 'for next time' Could we do that? 
	- When the app is open with no document opened, we have real estate to show some key stuff there as well
	- Make a good plan for this, this has to have attention to detail and be well integrated with the design. Delightful

## File browser
- It randomly closes folders
- When I have a folder uncollapsed and press 'new' it still gets created in the top-level folder. We need to figure out a way to do better here

## Cursor Issues (macOS/SwiftUI)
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



