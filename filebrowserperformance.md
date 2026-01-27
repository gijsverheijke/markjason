# File Browser Performance and pivot
It turned out the filebrowser was untennable from a performance and RAM standpoint. The filewatcher and recursive tree monitoring led to beachballing and >500MB RAM use, which goes directly against the goals and philosophy of markjason. 

In addition, the UX doesn't make sense. Why would you work from the mental model of having a file browser of your full computer, it's not the finder. 

## Pivot to 'Recents'
The sidebar now shows a list of recent folders and files, ordered chronologically. 
- If it's a file, clicking it will just open it
- If it's a folder, the folder will open in the sidebar, changing the UI to make it clear we're in a folder

### Why this model wins
It aligns perfectly with our goals: minimal memory, instant interactions, and zero confusion about permissions or tree state. Matches Vibecoders reality of having many files across multiple projects in use. 
- Predictable: One action = one outcome. No hidden state, no recursive load
- Fast: Only a single directory listing when the user clicks a folder.
- Lightweight: You store paths + small metadata only.

### Counterpoint for discussion
There is an element of redundancy in having recent files in the filebrowser and tabs on top. If we can persist the opened tabs across app sessions, we may not need files in recents.

What if we only showed folders? 

## TODOs 

- the UI in the sidebar when opening a folder is a little cramped
- There is absolutely no handling of the 'New folder' option. When I use it, I cannot name the folder, and I don't even know where that folder is created
- Pinning an item doesn't work. It doesn't change anything in the UI
- It is currently not possible to open a file from within markjason. 
- CMD+N now always creates a new file in one place. We need a fast and easy way there to decide on the location of the new file
- We need search / CMD+K for these recent files, a lightning fast way to search recents
- Do we need a 'show in finder' button for the currently open file, if we don't have a full file browser? 
    - Should that (could it without breaking the memory requirement) include files in recent folders? What's the impact? 




