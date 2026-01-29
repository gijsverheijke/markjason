# Tab Bar with Many Tabs — Final Implementation Plan

*Date: Jan 28, 2026*

---

## Problem

Tab bar doesn't scale beyond ~10 tabs. Users accumulate many files in AI workflows and can't find what they need.

---

## Solution

Unified CMD+K quick switcher + adaptive tab shrinking + session cleanup.

**Key insight:** CMD+K should search both open tabs AND recent files — same mental model as sidebar search.

> IT IS IMPOSSIBLE TO TEST BECAUSE OPEN TABS ARE BY DEFINITION ALSO RECENT. THE ONLY THING TO DO HERE IS TO HAVE A SEPARATE SECTION OR COLOR IN CMD+K FOR OPEN TABS VS RECENTS. CURRENTLY THERE IS NO UI SEPARATION BETWEEN THE TWO

---

## Phase 1: Unified CMD+K Quick Switcher (P0)

### Behavior
1. CMD+K opens centered overlay
2. Shows open tabs first (sorted by last accessed), then recent files
3. Type to fuzzy filter by filename
4. Arrow keys navigate, Enter selects, Escape closes
5. Selecting a tab switches to it; selecting a recent file opens it

### UI
```
┌─────────────────────────────────────────┐
│ 🔍 [Search tabs and files...]           │
├─────────────────────────────────────────┤
│ OPEN TABS                               │
│   ● config.json           ● unsaved     │
│   ● README.md                           │
├─────────────────────────────────────────┤
│ RECENT FILES                            │
│   📄 notes.md            ~/Documents    │
│   📁 markjason           ~/Projects     │
└─────────────────────────────────────────┘
      ↵ Open  •  ↑↓ Navigate  •  esc Close
```

### Files
- New: `Views/Components/QuickSwitcherView.swift`
- New: `ViewModels/QuickSwitcherViewModel.swift`
- Modify: `ContentView.swift` — Add overlay + CMD+K shortcut
- Modify: `MarkjasonApp.swift` — Menu item

---

## Phase 2: Tab Bar Improvements (P1)

### Adaptive Shrinking
- Tabs shrink from 150px → 80px based on count
- File type dot becomes primary identifier at small sizes
- Full filename on hover tooltip

> DOES NOT WORK

### Overflow Indicator
- When tabs overflow, show "+N" badge at right edge
- Click badge opens quick switcher

> DOES NOT WORK

### Shortcuts
- CMD+1 through CMD+9 — Select tab by position
- CMD+0 — Select last tab

### Files
- Modify: `Views/Components/DocumentTabBar.swift`

---

## Session Persistence

NO SESSION PERSISTENCE FOR NOW

---

## Keyboard Summary

| Shortcut | Action |
|----------|--------|
| CMD+K | Open quick switcher |
| CMD+1-9 | Select tab by position |
| CMD+0 | Select last tab |
| CMD+D | Toggle pin on current tab |
| CMD+W | Close current tab |
| CMD+Shift+[ / ] | Previous/next tab (existing) |

---

## Testing

### Quick Switcher
- [ ] CMD+K opens overlay
- [ ] Shows open tabs + recent files
- [ ] Fuzzy search filters correctly
- [ ] Enter opens selected item
- [ ] Escape closes

### Tab Bar
- [FAIL] Tabs shrink at 8+ tabs
- [FAIL] Overflow badge shows count
- [OK] CMD+1-9 selects tabs
- [ ] Tooltip shows full filename

### Pinning
- [ ] Right-click → Pin works
- [ ] Pinned tabs show icon
- [ ] Pinned persist across restart
- [ ] Unpinned cleared on restart
