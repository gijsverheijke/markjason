# BUGS and finishing touches

## Content leakage between files ((!!!))
- We have a more fundamental problem here. After switching tabs a bit, when using a shortcut like CMD+B causes the markdown syntax stars to go into ANOTHER FILE! 
- This can never happen, this must be fixed

## Markdown read mode
- The Read view still looks a bit cluttered. It needs a more space between lines. Make it nice

## Finishing touches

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

**Root cause for Raw/Read:** The content area of this app stretches vertically all the way to the top and bottom. The content flows underneath the raw/read buttons. This is cool. It looks great. But it's probably what causes this issue. 
- Is there a better way to handle buttons like this? Research things like floating buttons in SWIFTUI? What are the tricks? 


