# Simple MacOs app called markjason

## Purpose: 
A reader and editor for just markdown and json files on your device, meant for people who work with AI a lot.

## Philosophy
When you work with AI, you accumulate a lot of markdown files and work with JSON a lot. It's a bit cumbersome to open an IDE every time you want to read or edit some markdown. 

Therefore, we need to build a SIMPLE, FAST and lighweight MacOs app to handle just these tasks. 

## User stories
- As a user I want this app to open super fast and consume litte memory, because otherwise I might as well use my IDE
- As a user, I want the app to open .md files, and .json files and display them very nicely with great syntax highlighting
- For Markdown there should be two display modes, raw and formatted, for easier reading/typing in fully formatted mode if the user wants
- For JSON there should be built-in insta-check if the JSON is valid
- As a user, I want there to be a simple file browser on the left in a collapsible side panel. Markdown and JSON files should stand out in that browser in a different color
- The whole app should be in dark mode at all times
- There should be a prompt to make it the default app to open .md and .json files
- As a user I should be able to drag a file into the app and that will open it
- Auto-save by default, but show it clearly and it can be turned off. Good undo/redo controls. 

## Design guidance
- Brand / logo, simple text "markjason" (lowercase)
- Minimalist, simple. "It's not about how it looks it's about how it works" - Apple style
- Modern, no colors except for where they are functional (syntax, actions). Avoid purple. 
- Make interesting choices in typography. It must be readable, and NICE
- Use animations to make the app feel smoother, for every action show feedback INSTANTLY in the form of a nice loading animation. The app has to feel super super fast. 

## Non priorities
- No accounts, no payments, zero-config, open it and it just works