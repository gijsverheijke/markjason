# Tab Bar with Many Tabs — Specification

## 1. Problem Statement

The current tab bar (`DocumentTabBar.swift`) uses a horizontal `ScrollView` that grows indefinitely. When users open many files (common in AI workflows), problems emerge:

**Current behavior:**
- Tabs scroll horizontally, requiring manual scrolling to find tabs
- No visual indication of overflow or how many tabs exist
- No quick navigation to tabs outside the viewport
- Tabs maintain fixed width, becoming unwieldy at 10+ tabs
- No auto-cleanup mechanism for old/unused tabs

**User pain:**
- Power users working with AI outputs accumulate 10-30+ tabs quickly
- Finding a specific tab requires scrolling or Cmd+[ / Cmd+] cycling
- Screen real estate wasted on horizontal scrolling
- No way to manage tab clutter without manual close

**Target:** Handle 20+ tabs elegantly while maintaining the keyboard-first, minimal dark UI.

---

## 2. How Other Apps Handle This

### Safari
- **Approach:** Tab icons shrink → show count badge → overflow menu
- **Pros:** Graceful degradation, familiar
- **Cons:** Favicons essential for identification; markjason has no icons

### Chrome
- **Approach:** Tabs shrink to minimum width (~50px), then scroll
- **Pros:** Shows more tabs
- **Cons:** Titles become unreadable quickly

### VS Code
- **Approach:** Scroll + dropdown list of all tabs (chevron menu)
- **Pros:** Always accessible list, search in dropdown
- **Cons:** Requires extra click, not keyboard-optimized

### Arc Browser
- **Approach:** Vertical sidebar with collapsible spaces
- **Pros:** Unlimited tabs, grouping
- **Cons:** Major UI paradigm shift, uses sidebar space

### Sublime Text / Nova
- **Approach:** Multi-row tabs ("tiling")
- **Pros:** All tabs visible
- **Cons:** Variable height UI, can become messy

### Terminal.app / iTerm2
- **Approach:** Tab bar scrolls; Cmd+number for direct access
- **Pros:** Keyboard shortcuts handle navigation
- **Cons:** Still requires scrolling for visual discovery

### Obsidian
- **Approach:** Tabs + "tab stacks" (groups of tabs in same space)
- **Pros:** Grouping reduces clutter
- **Cons:** Complexity, learning curve

---

## 3. Proposed Solutions

### Option A: Adaptive Tab Shrinking + Overflow Menu

**Behavior:**
1. Tabs start at full width (~150px max)
2. As tabs accumulate, shrink to minimum readable width (~80px)
3. Beyond threshold, show overflow chevron with dropdown list
4. Keyboard: Cmd+1-9 for first 9 tabs, Cmd+0 for last, Cmd+K for fuzzy finder

**Trade-offs:**
| Pros | Cons |
|------|------|
| Minimal UI change | Still scrolls at extreme counts |
| Familiar pattern | Overflow menu requires mouse |
| Graceful degradation | Extension names get truncated |

### Option B: Two-Row Tab Bar ("Second Floor")

**Behavior:**
1. Single row up to N tabs (e.g., 8)
2. Beyond N, tabs flow to second row
3. Rows are scrollable independently or together
4. Most recent tabs at start of row 1

**Trade-offs:**
| Pros | Cons |
|------|------|
| All tabs visible | Variable height UI |
| No hidden tabs | Complexity in layout |
| Clear mental model | May feel cluttered |

### Option C: Tab Groups + Collapsible Sections

**Behavior:**
1. Auto-group by folder or file type
2. Groups show as collapsed headers with count badge
3. Click to expand, showing tabs within
4. Ungrouped/recent tabs always visible

**Trade-offs:**
| Pros | Cons |
|------|------|
| Organized at scale | Significant UX change |
| Logical grouping | Users must understand grouping |
| Reduces visual noise | Over-engineering for simple app |

### Option D: Smart Auto-Cleanup + Minimal UI

**Behavior:**
1. Keep current horizontal scroll
2. Auto-close tabs after N minutes of inactivity (configurable)
3. "Saved" tabs auto-close after 30 min; "Unsaved" preserved
4. Add Cmd+K quick switcher as primary navigation
5. Optional: shrink tabs slightly when count > threshold

**Trade-offs:**
| Pros | Cons |
|------|------|
| Minimal UI change | May surprise users (auto-close) |
| Prevents accumulation | Doesn't help active 20-tab sessions |
| Aligns with "fast & minimal" | Requires preference setting |

---

## 4. Recommended Approach

**Hybrid: Adaptive Shrinking + Cmd+K Switcher + Optional Auto-Cleanup**

This combines the best elements while staying true to markjason's keyboard-first, minimal philosophy:

### Phase 1: Adaptive Shrinking (immediate)
- Tabs shrink from 150px → 80px based on count
- Show full filename on hover (tooltip)
- Colored extension always visible
- File type dot becomes primary identifier at small sizes

### Phase 2: Cmd+K Quick Switcher (immediate)
- Fuzzy search across all open tabs
- Shows filename + folder path
- Keyboard-only navigation (↑↓ + Enter)
- Also searches recent files (unified access point)

### Phase 3: Auto-Cleanup (optional, settings)
- Off by default
- "Close inactive saved tabs after X minutes" setting
- Never auto-close unsaved tabs
- Subtle notification when auto-closing ("Tab auto-closed")

### Why This Approach

1. **Keyboard-first:** Cmd+K becomes the power-user path; mouse users still have visual tabs
2. **Minimal:** No new UI chrome, no second rows, no grouping complexity
3. **Progressive:** Works at 5 tabs or 50 tabs
4. **Reversible:** Auto-cleanup is opt-in, non-destructive (can reopen from recents)

---

## 5. UI/UX Considerations

### Tab Appearance at Different Sizes

```
Full (150px):       [● readme.md        ×]
Compact (100px):    [● readme.md    ×]
Minimal (80px):     [● readme ×]
Overflow (60px):    [● read… ×]
```

### Dark Mode Compliance
- No shadows on tab transitions
- Use subtle opacity changes for hover states
- Maintain Theme.swift color values
- Shrunk tabs: increase file-type dot prominence (8px instead of 6px)

### Keyboard Shortcuts

| Shortcut | Action |
|----------|--------|
| Cmd+K | Open quick switcher |
| Cmd+1...9 | Select tab 1-9 |
| Cmd+0 | Select last tab |
| Cmd+[ | Previous tab |
| Cmd+] | Next tab |
| Cmd+W | Close current tab |
| Cmd+Shift+W | Close all saved tabs |

### Quick Switcher Design

```
┌─────────────────────────────────────────┐
│ 🔍 readme                               │
├─────────────────────────────────────────┤
│ ● readme.md          ~/Projects/app/    │
│   README.md          ~/Projects/lib/    │
│   readme-old.md      ~/Documents/       │
└─────────────────────────────────────────┘
```

- Dark background (Theme.secondaryBackgroundColor)
- Highlight current selection with Theme.tertiaryBackgroundColor
- File type dot color on left
- Folder path in muted text (Theme.secondaryTextColor)
- Opens centered, 400px wide, max 10 results

### Auto-Cleanup UX (if enabled)

- Toast notification: "Closed `readme.md` (inactive 30m)" — dismisses after 3s
- Setting in preferences: slider 15min / 30min / 1h / 2h / Off
- Unsaved indicator prevents auto-close
- Currently visible tab never auto-closes

---

## 6. Code Architecture

### Files to Modify

| File | Changes |
|------|---------|
| `Views/Components/DocumentTabBar.swift` | Adaptive width calculation, overflow indicator |
| `Views/Components/QuickSwitcher.swift` | **New file** — Cmd+K overlay |
| `ViewModels/DocumentManager.swift` | Auto-cleanup timer, tab metadata (lastAccessTime) |
| `Models/Document/OpenDocument.swift` | Add `lastAccessedAt: Date` property |
| `Models/Settings/AppSettings.swift` | Add `autoCloseInactiveTabsMinutes: Int?` |
| `App/ContentView.swift` | Quick switcher overlay integration |
| `App/MarkjasonApp.swift` | Cmd+K keyboard shortcut |

### New Components

**QuickSwitcher.swift:**
```swift
struct QuickSwitcher: View {
    @Binding var isPresented: Bool
    @Bindable var documentManager: DocumentManager
    @State private var searchText = ""
    @State private var selectedIndex = 0
    
    var filteredTabs: [OpenDocument] { ... }
    
    var body: some View {
        // Centered overlay with search field + results list
    }
}
```

**TabWidthCalculator (utility):**
```swift
struct TabWidthCalculator {
    static func width(for tabCount: Int, availableWidth: CGFloat) -> CGFloat {
        let maxWidth: CGFloat = 150
        let minWidth: CGFloat = 80
        let idealTotal = CGFloat(tabCount) * maxWidth
        
        if idealTotal <= availableWidth {
            return maxWidth
        }
        
        let calculated = availableWidth / CGFloat(tabCount)
        return max(calculated, minWidth)
    }
}
```

### Auto-Cleanup Logic (DocumentManager)

```swift
private var cleanupTimer: Timer?

func startAutoCleanup() {
    guard let minutes = AppSettings.shared.autoCloseInactiveTabsMinutes else { return }
    cleanupTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
        self?.cleanupInactiveTabs(olderThan: minutes)
    }
}

func cleanupInactiveTabs(olderThan minutes: Int) {
    let threshold = Date().addingTimeInterval(-Double(minutes * 60))
    let toClose = openDocuments.filter {
        !$0.hasUnsavedChanges &&
        $0.id != selectedDocumentId &&
        ($0.lastAccessedAt ?? .distantPast) < threshold
    }
    for doc in toClose {
        forceCloseDocument(id: doc.id)
        // Post notification for toast
    }
}
```

### Data Flow

```
User opens tab → DocumentManager.openDocument()
                 → sets lastAccessedAt = Date()
                 
User switches tab → selectedDocumentId didSet
                    → update lastAccessedAt for new tab
                    
Cleanup timer fires → filter inactive + saved tabs
                      → forceCloseDocument for each
                      → post toast notification
```

---

## 7. Edge Cases

### Tab Width Edge Cases
- **1 tab:** Full width (150px), no shrinking
- **Window resize:** Recalculate widths on geometry change
- **Very narrow window:** Minimum 80px, scroll overflow beyond
- **Filename longer than tab:** Truncate with ellipsis, show full on hover

### Quick Switcher Edge Cases
- **No matches:** Show "No matching tabs" message
- **Empty search:** Show all tabs, most recent first
- **Duplicate filenames:** Show folder path to disambiguate
- **0 open tabs:** Don't show switcher (or show recent files only)

### Auto-Cleanup Edge Cases
- **All tabs would close:** Keep the selected tab regardless of time
- **Unsaved tab with no activity:** Never auto-close
- **App backgrounded:** Pause cleanup timer
- **User disabled auto-save:** Extra caution — only close if confirmed saved

### Keyboard Navigation Edge Cases
- **Cmd+5 with 3 tabs:** No-op (don't wrap)
- **Cmd+0 with 0 tabs:** No-op
- **Quick switcher open + Cmd+W:** Close switcher, don't close tab
- **Tab closes while quick switcher open:** Refresh list, adjust selection

### State Persistence
- **App restart:** Load last session's tabs if "persist tabs" enabled
- **Crash recovery:** Unsaved content should prompt recovery (separate feature)

---

## 8. Implementation Order

1. **Adaptive tab widths** — Low risk, immediate visual improvement
2. **Cmd+K quick switcher** — High value, medium effort
3. **Cmd+1-9 shortcuts** — Low effort, complements switcher
4. **Auto-cleanup** — Lower priority, add to settings later

Estimated effort: 2-3 days for phases 1-2, +1 day for phase 3.

---

## 9. Success Metrics

- Users can manage 20+ tabs without frustration
- Cmd+K becomes preferred navigation method for power users
- No reported confusion from auto-cleanup (if enabled)
- Tab bar remains visually clean at any tab count

---

*Spec version: 1.0 — January 2026*
