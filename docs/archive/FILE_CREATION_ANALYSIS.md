# File Creation Analysis — markjason

## Executive Summary

The **+ button in the sidebar is disabled because `targetFolderForNewFile` is `nil` when no folder is open**. This is by design but creates a poor UX. The CMD+N shortcut works around this by falling back to the user's Documents folder.

---

## Current Behavior

### 1. The + Button (Sidebar)

**Location:** `FileBrowserView.swift:88-103`

```swift
.disabled(controller.targetFolderForNewFile == nil)
```

The + button is **disabled when `targetFolderForNewFile` is nil**.

**When is `targetFolderForNewFile` nil?**

`FileTreeController.swift:17-19`:
```swift
var targetFolderForNewFile: URL? {
    currentFolderURL
}
```

`targetFolderForNewFile` is just an alias for `currentFolderURL`, which is **only set when the user explicitly opens a folder** via:
- `openFolderPicker()` — user clicks folder icon
- `openFolder(url)` — programmatic folder open

**This means: The + button is disabled in the "Home" view (before opening any folder).**

### 2. CMD+N (Menu Shortcut)

**Location:** `MarkjasonApp.swift:33-36`

```swift
Button("New File") {
    documentManager.newDocument()
}
.keyboardShortcut("n", modifiers: .command)
```

This calls `DocumentManager.newDocument()` which routes to `startFileCreation()`:

**Location:** `DocumentManager.swift:67-73`

```swift
func startFileCreation(type: DocumentType, folderURL: URL? = nil) {
    let folder = folderURL 
        ?? FileTreeController.shared?.targetFolderForNewFile 
        ?? defaultDocumentsURL()
    // ...
}
```

**The fallback chain is:**
1. Explicit `folderURL` parameter (if provided)
2. `FileTreeController.shared?.targetFolderForNewFile` (current open folder)
3. `defaultDocumentsURL()` — the user's `~/Documents` folder

**This means: CMD+N always works because it falls back to ~/Documents.**

### 3. Complete Flow: CMD+N → File Created

```
User presses CMD+N
       │
       ▼
MarkjasonApp: documentManager.newDocument()
       │
       ▼
DocumentManager.startFileCreation(type: .markdown)
       │
       ├─► Check FileTreeController.shared?.targetFolderForNewFile
       │   (nil if no folder open)
       │
       └─► Fall back to ~/Documents
       │
       ▼
Show FileNamingDialog with:
  - filename: "Untitled"
  - folderURL: ~/Documents (or current folder)
  - File type picker (.md, .json, .env)
       │
       ▼
User enters name, clicks "Create"
       │
       ▼
DocumentManager.confirmFileCreation()
  - Validates filename
  - Creates file at folder/filename.ext
  - Opens document in editor
  - Posts .fileBrowserShouldRefresh
```

### 4. The FileNamingDialog

**Location:** `FileNamingDialog.swift`

The dialog provides:
- **File type picker** (`.md`, `.json`, `.env`)
- **Filename input** field
- **Location display** (shows current folder path)
- **Location actions** (only in rename mode):
  - "Move to Documents" quick button
  - "Choose folder..." button with NSOpenPanel

**Key limitation:** In **create mode**, there's NO way to change the target folder. The location buttons only appear in rename mode.

---

## Why the + Button Stays Disabled

The sidebar has two states:

| State | `currentFolderURL` | `targetFolderForNewFile` | + Button |
|-------|-------------------|--------------------------|----------|
| Home view | `nil` | `nil` | **Disabled** |
| Folder open | Set to folder URL | Same URL | Enabled |

When the user first launches the app, they see the "Home" view with Recents/Pinned. At this point, **no folder is open**, so `targetFolderForNewFile == nil` and the + button is disabled.

**The intent seems to be:** "You can only create files inside a folder you've explicitly opened."

**The problem:** This conflicts with CMD+N behavior, which happily creates files in ~/Documents. Users expect the + button to work the same way.

---

## Issues Found

### Issue 1: Inconsistent Behavior
- **CMD+N:** Always works, falls back to ~/Documents
- **+ Button:** Only works when a folder is open
- Users expect both to behave the same

### Issue 2: No Location Picker in Create Mode
The `FileNamingDialog` only shows "Move to Documents" and "Choose folder..." buttons in **rename mode** (`if !isCreateMode`). In create mode, the location is fixed.

### Issue 3: Hidden Default Location
When CMD+N creates a file in ~/Documents, there's no clear indication where the file will be saved until it's created. The dialog shows the path, but users can't change it.

### Issue 4: Scratchpad Files Created Without User Choice
`newDocumentFromClipboard()` (CMD+Shift+N) creates files in `~/Documents/markjason/` without asking the user. This is intentional for "quick paste" but contributes to file location confusion.

---

## Recommended UX Improvements

### Option A: Enable + Button Always (Quick Fix)

Change `FileBrowserView.swift`:
```swift
// Current (disabled when no folder):
.disabled(controller.targetFolderForNewFile == nil)

// Proposed (always enabled):
// Remove the .disabled() modifier
```

Then the menu action falls through to the same `startFileCreation()` logic with the ~/Documents fallback.

**Pros:** Simple, consistent with CMD+N
**Cons:** User might not realize files go to ~/Documents

### Option B: Add Location Picker to Create Mode (Better UX)

In `FileNamingDialog.swift`, show location actions in **both** create and rename modes:

```swift
// Current:
if !isCreateMode {
    // location buttons
}

// Proposed:
// Show location buttons always (remove the if)
```

This would let users choose where to save new files.

**Pros:** User has full control, consistent UI
**Cons:** More clicks for simple use case

### Option C: Smart Default + Picker (Best UX)

Combine approaches:
1. Enable + button always
2. Show location picker in create mode
3. Remember last-used folder as default
4. Add "Recent folders" quick-select

**Implementation:**
1. Store `lastUsedFolderForNewFile` in `AppSettings`
2. Update fallback chain: explicit → lastUsed → openFolder → Documents
3. Add folder picker UI to create mode dialog

### Option D: Quick-Create vs Full Dialog

Two creation paths:
1. **Quick create (+ button):** Instant file in current folder (or ~/Documents), auto-named
2. **Full create (CMD+N or long-press +):** Shows dialog with all options

This matches apps like Bear, Obsidian where + creates instantly.

---

## File Locations Summary

| Action | Default Location | User Can Choose? |
|--------|-----------------|------------------|
| CMD+N | ~/Documents | No (dialog shows path but no picker) |
| + Button (folder open) | Current folder | No |
| + Button (no folder) | **Disabled** | N/A |
| CMD+Shift+N (clipboard) | ~/Documents/markjason/ | No |
| Rename dialog | Current location | Yes (has folder picker) |

---

## Relevant Code Locations

| File | Key Functions/Properties |
|------|-------------------------|
| `FileTreeController.swift:17-19` | `targetFolderForNewFile` property |
| `FileBrowserView.swift:88-103` | + button with `.disabled()` |
| `DocumentManager.swift:67-73` | `startFileCreation()` fallback logic |
| `DocumentManager.swift:79-127` | `confirmFileCreation()` actual file creation |
| `FileNamingDialog.swift:144-180` | Location picker (rename-only currently) |
| `MarkjasonApp.swift:33-36` | CMD+N shortcut |

---

## Conclusion

The + button disabled state is **intentional but inconsistent** with CMD+N. The simplest fix is Option A (remove `.disabled()`), but Option C provides the best user experience by giving users control over file location in all creation scenarios.
