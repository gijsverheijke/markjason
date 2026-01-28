# Tab Bar with Many Tabs — Final Implementation Plan

*Date: Jan 28, 2026*

---

## Problem

Tab bar doesn't scale beyond ~10 tabs. Users accumulate many files in AI workflows and can't find what they need.

---

## Solution

Unified CMD+K quick switcher + adaptive tab shrinking + session cleanup.

**Key insight:** CMD+K should search both open tabs AND recent files — same mental model as sidebar search.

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

### Overflow Indicator
- When tabs overflow, show "+N" badge at right edge
- Click badge opens quick switcher

### Shortcuts
- CMD+1 through CMD+9 — Select tab by position
- CMD+0 — Select last tab

### Files
- Modify: `Views/Components/DocumentTabBar.swift`

---

## Phase 3: Session Cleanup + Pinning (P2)

### Pinning
- Right-click tab → "Pin Tab" (or CMD+D)
- Pinned tabs: show pin icon, stay leftmost
- Pinned tabs persist across sessions

### Session Behavior
- On quit: Only persist pinned tabs + unsaved tabs
- On launch: Start with persisted tabs only
- No auto-close while running (too surprising)

### Files
- Modify: `Models/Document/OpenDocument.swift` — Add `isPinned`, `lastAccessedAt`
- Modify: `ViewModels/DocumentManager.swift` — Pin/unpin methods, persistence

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

## Estimate

- Phase 1: 2 days
- Phase 2: 1 day
- Phase 3: 1 day
- **Total: 4 days**

---

## Testing

### Quick Switcher
- [ ] CMD+K opens overlay
- [ ] Shows open tabs + recent files
- [ ] Fuzzy search filters correctly
- [ ] Enter opens selected item
- [ ] Escape closes

### Tab Bar
- [ ] Tabs shrink at 8+ tabs
- [ ] Overflow badge shows count
- [ ] CMD+1-9 selects tabs
- [ ] Tooltip shows full filename

### Pinning
- [ ] Right-click → Pin works
- [ ] Pinned tabs show icon
- [ ] Pinned persist across restart
- [ ] Unpinned cleared on restart
