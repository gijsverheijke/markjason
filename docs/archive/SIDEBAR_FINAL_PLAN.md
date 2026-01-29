# Sidebar Feature Implementation Plan

*Final plan based on Claude + Codex spec synthesis*
*Date: Jan 28, 2026*

---

## Overview

Three features to implement for the sidebar, in priority order:

1. **New Folder** — Fix broken flow with inline naming
2. **Pinning** — Make existing code visible in UI
3. **CMD+K Search** — Command palette for recents

**Note:** Link shortcut changes from CMD+K → CMD+L (to free CMD+K for search).

---

## Pre-requisite: Shortcut Change

Before implementing CMD+K search, update the link shortcut:

**Files to modify:**
- `Views/Editor/SyntaxTextView.swift` — Change `key == "k"` to `key == "l"` for link insertion
- `Views/Components/KeyboardShortcutsGuideView.swift` — Update "⌘K" to "⌘L" for link description

DONE AND TESTED
---

## Feature 1: New Folder (P0)

### Problem
Current flow creates folders without naming and unclear location.

### Solution

**Flow A: Inside folder view**
1. User triggers new folder (click or CMD+Shift+N)
2. Inline creation row appears at top with editable "Untitled Folder" (selected)

> BUG: The folder name is not editable upon creation, there appears to be no way to control the name of the folder

3. Enter confirms, Escape cancels
4. Folder created, added to recents

**Flow B: From Recents home**
1. User triggers new folder
2. NSOpenPanel opens to choose parent directory
> BUG: DOES NOT WORK NO PANEL OPENS AT ALL

3. After selection, navigate to that folder and show inline creation row

### Implementation

**New file:** `Views/Sidebar/FolderCreationRowView.swift`
- Text field with folder icon
- Checkmark and X buttons
- Inline error display

**Modified files:**
- `ViewModels/FileTreeController.swift` — Add `isCreatingFolder`, `pendingFolderName`, `beginFolderCreation()`, `confirmFolderCreation()`, `cancelFolderCreation()`
- `Views/Sidebar/FileBrowserView.swift` — Render creation row when active

### Validation
- Empty name → "Folder name cannot be empty"
- Name collision → "A folder with this name already exists"
- Invalid characters (`/`, `:`) → "Name contains invalid characters"

### Keyboard
- CMD+Shift+N — Trigger creation
> NOT ALLOWED THIS SHORTCUT IS PROTECTED FOR 'CREATE NEW FROM CLIPBOARD' RESOLVE ASAP 

- Enter — Confirm
- Escape — Cancel

---

## Feature 2: Pinning UI (P1)

### Problem
`togglePin()` works but has zero visual effect.

### Solution

**Pinned section** at top of sidebar, above Recents:

```
┌─────────────────────────────┐
│ PINNED                      │
│ 📌 projects              ✕  │
│ 📌 notes.md              ✕  │
├─────────────────────────────┤
│ RECENTS                     │
│ 📁 markjason                │
│ 📄 README.md                │
└─────────────────────────────┘
```

### Implementation

**New file:** `Views/Sidebar/PinnedItemRow.swift`
- Pin icon (filled, rotated 45°)
- Unpin X button on hover
- Context menu: Unpin, Show in Finder

**Modified files:**
- `Views/Sidebar/FileBrowserView.swift` — Add `pinnedSection` above `recentsSection`
- `ViewModels/SidebarStore.swift` — Add `pinnedAt: Date?` to track pin order

### Behavior
- Pin via context menu or hover pin icon
- Unpin via X button or context menu
- Pinned items excluded from Recents display (no duplication)
- Missing pinned items show "Missing" badge

> BUG: THE SIDEBAR CONTENTS DO NOT UPDATE ON PIN/UNPIN. ONLY UPDATES WHEN RELOADED BY GOING INTO A FOLDER AND BACK OUT OR REOPENING APP

### Keyboard
- CMD+D — Toggle pin for selected item
> DELETE, NO SHORTCUT NEEDED FOR PINNING

---

## Feature 3: CMD+K Search (P0)

### Problem
No quick way to find files; violates keyboard-first principle.

### Solution

**Command palette** overlay:

```
┌─────────────────────────────────────────────┐
│ 🔍  Search recents...                       │
├─────────────────────────────────────────────┤
│ PINNED                                      │
│   📌 README.md          ~/projects/markjason│
├─────────────────────────────────────────────┤
│ RECENTS                                     │
│   📄 notes.md           ~/Documents         │
│   📁 other-project      ~/projects          │
└─────────────────────────────────────────────┘
      ↵ Open  •  ↑↓ Navigate  •  esc Close
```

### Search Scope (priority order)
1. Pinned items
2. Recent files
3. Recent folders
4. Current folder contents (if folder open)

### Implementation

**New files:**
- `Views/Components/SearchOverlayView.swift` — Main overlay
- `ViewModels/SearchOverlayViewModel.swift` — Search logic, debounce, results
- `Views/Components/SearchResultRow.swift` — Individual result row

**Modified files:**
- `ContentView.swift` — Add overlay, CMD+K shortcut

### Behavior
- 100ms debounce on search
- Fuzzy match on filename, case-insensitive
- Max 20 results
- Enter opens, Escape closes
- Arrow keys navigate

### Visual Design
- 500px wide, max 400px tall
- Centered horizontally, 20% from top
- Theme.primaryBackgroundColor with subtle shadow
- Sections separated by headers

---

## Implementation Order

1. **Shortcut change** (15 min) — CMD+K → CMD+L for links
2. **New Folder** (2-3 hrs) — Inline creation flow
3. **Pinning UI** (2 hrs) — Visual section + interactions
4. **CMD+K Search** (3-4 hrs) — Full command palette

**Total estimate:** 8-10 hours

---

## Testing Checklist

### New Folder
- [FAIL] Create in active folder view
- [FAIL] Create from home (picker flow)
- [FAIL] Duplicate name handling
- [FAIL] Cancel with Escape
- [ ] Permission denied error

### Pinning
- [ ] Pin from context menu
- [ ] Unpin from hover X
- [FAIL] Section displays correctly
- [ ] Persists across restart
- [OK] No duplicates in Recents

### CMD+K Search
- [OK] Opens with CMD+K
- [OK] Closes with Escape
- [OK] Keyboard navigation
- [OK] Enter opens file/folder
- [OK] Search filters correctly
- [OK] Empty state displays

> PROBLEM: NO SEPARATION BETWEEN OPEN TABS AND RECENT FILES AS WAS PLANNED

---

*Plan ready for implementation*
