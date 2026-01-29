# Tab Bar with Many Tabs — Feature Specification

**Document Version:** 1.0  
**Date:** January 2026  
**Author:** Claude (Anthropic)  
**Status:** Draft for Review

---

## Table of Contents

1. [Problem Statement](#1-problem-statement)
2. [Research: Industry Approaches](#2-research-industry-approaches)
3. [Proposed Solutions](#3-proposed-solutions)
4. [Recommended Approach](#4-recommended-approach)
5. [UI/UX Considerations](#5-uiux-considerations)
6. [Code Architecture](#6-code-architecture)
7. [Edge Cases](#7-edge-cases)
8. [Implementation Estimate](#8-implementation-estimate)
9. [Appendix](#appendix)

---

## 1. Problem Statement

### Current Behavior

The `DocumentTabBar` component uses a horizontal `ScrollView` with fixed-width tabs (~100-150px each, depending on filename length). When users open many files:

1. **Tabs overflow horizontally** — Users must scroll to find tabs, losing the overview
2. **No visual feedback** — No indicator that more tabs exist off-screen
3. **Cognitive load increases** — With 10+ tabs, finding the right file becomes tedious
4. **Keyboard navigation is linear** — Cmd+Shift+] cycles through all tabs, slow for many tabs
5. **No cleanup mechanism** — Old, forgotten tabs accumulate indefinitely

### User Impact

**markjason's target users** (from BRAND.md) are AI power users who:
- Open many markdown/JSON files throughout a work session
- Work with LLM outputs, prompts, configs, and API responses
- Value speed and minimalism over features
- Are keyboard-first users

For these users, a cluttered tab bar is particularly painful:

| Scenario | Pain Level | Frequency |
|----------|------------|-----------|
| Opening 15+ files in a coding session | High | Daily |
| Returning to app with 20+ stale tabs | Medium | Daily |
| Finding a specific file among many tabs | High | Many times/day |
| Accidentally closing wrong tab | Medium | Occasionally |

### Success Criteria

1. **Scannable at 15+ tabs** — Users can visually identify all open files
2. **Fast navigation** — Find any tab in <2 seconds (keyboard or mouse)
3. **Zero cognitive overhead** — No mental mapping of "where is that tab?"
4. **Graceful degradation** — Still works at 30+ tabs (extreme case)
5. **Maintains brand identity** — Dark, minimal, keyboard-first

---

## 2. Research: Industry Approaches

### 2.1 VS Code: Horizontal Scroll + Row Stacking

**Approach:**
- Single row by default with horizontal scroll
- Optional "Wrap Tabs" setting creates multiple rows
- Tab dropdown menu shows all open files
- Pinned tabs stay leftmost
- Dirty indicator (dot) on unsaved files

**Strengths:**
- Familiar to developers
- Dropdown provides fallback when overwhelmed
- Pinning creates hierarchy

**Weaknesses:**
- Scrolling still hides context
- Multiple rows take vertical space
- No smart cleanup

**Applicability to markjason:** Medium — Dropdown menu is useful, but multi-row feels bloated for a minimal app.

---

### 2.2 Chrome/Safari: Shrinking Tabs + Tab Groups

**Approach:**
- Tabs shrink proportionally (down to ~40px showing only favicon)
- Scroll arrows appear at extremes
- Tab groups with collapsible headers (Chrome)
- "Too many tabs" becomes favicon-only strip
- Tab search via Cmd+Shift+A (Chrome)

**Strengths:**
- Maintains horizontal continuity
- Favicons provide visual anchor
- Tab groups for organization

**Weaknesses:**
- Tabs become unreadable when shrunk
- Relies heavily on favicons (not applicable to markjason)
- No file-type-aware logic

**Applicability to markjason:** Low — We can't rely on favicons; shrinking makes filenames unreadable.

---

### 2.3 Firefox: Horizontal Scroll + Overflow Menu

**Approach:**
- Tabs stay minimum readable width
- Overflow arrows at edges
- Dropdown menu for all tabs
- Ctrl+Tab shows visual tab switcher

**Strengths:**
- Clean, predictable
- Visual tab switcher is delightful

**Weaknesses:**
- Still linear, no overview

**Applicability to markjason:** Medium — Visual switcher is interesting.

---

### 2.4 Sublime Text: Goto Anything (Cmd+P)

**Approach:**
- Minimal tab bar (can be hidden entirely)
- Relies on Cmd+P "Goto Anything" fuzzy finder
- Shows recently opened files first
- No visual tab management needed

**Strengths:**
- Keyboard-first, extremely fast
- Zero visual clutter
- Scales infinitely

**Weaknesses:**
- Requires memorizing shortcut
- No at-a-glance overview
- Steep learning curve

**Applicability to markjason:** High — Aligns perfectly with keyboard-first philosophy. Could complement (not replace) visual tabs.

---

### 2.5 Arc Browser: Vertical Sidebar Tabs

**Approach:**
- Tabs in vertical sidebar
- Pinned tabs at top
- Auto-archive old tabs
- Spaces for context grouping

**Strengths:**
- Vertical space is abundant
- Auto-cleanup reduces cruft
- Pins create persistent workspace

**Weaknesses:**
- Requires significant UI rethinking
- Conflicts with file browser sidebar

**Applicability to markjason:** Low — Would conflict with existing sidebar architecture.

---

### 2.6 Zed Editor: Minimal Tabs + Command Palette

**Approach:**
- Simple horizontal tabs, no special handling
- Heavy reliance on command palette
- Recently opened files in palette
- Tabs are almost optional

**Strengths:**
- Minimal UI footprint
- Fast switching via palette

**Weaknesses:**
- Tabs become useless at scale

**Applicability to markjason:** Medium — Validates command palette approach.

---

### 2.7 Nova (Panic): Tab Groups + Grid View

**Approach:**
- Horizontal tabs with overflow scroll
- Tab groups with names
- "Show All Tabs" opens grid view
- Elegant animations

**Strengths:**
- Grid view provides overview
- Groups for organization
- Native Mac feel

**Weaknesses:**
- Complexity overhead

**Applicability to markjason:** High — Grid view for overview is compelling.

---

### Research Summary

| Approach | Scalability | Keyboard-First | Visual Clarity | Complexity | Fit |
|----------|-------------|----------------|----------------|------------|-----|
| Shrinking tabs | Poor | ❌ | ❌ | Low | ❌ |
| Multi-row tabs | Medium | ❌ | Medium | Medium | ⚠️ |
| Command palette (Sublime) | Excellent | ✅ | N/A | Low | ✅ |
| Grid/Panel view (Nova) | Excellent | ✅ | ✅ | Medium | ✅ |
| Overflow menu | Medium | ⚠️ | ❌ | Low | ⚠️ |
| Auto-cleanup (Arc) | Excellent | N/A | N/A | Low | ✅ |

**Key Insight:** The best solutions either:
1. **Bypass tabs entirely** (command palette) — for keyboard power users
2. **Provide an alternate view** (grid) — for visual overview
3. **Reduce tab count automatically** (cleanup) — prevents the problem

---

## 3. Proposed Solutions

### Solution A: Progressive Tab Compression

**Concept:** Tabs shrink in stages as count increases, with smart visual hierarchy.

**Stages:**
1. **1-6 tabs:** Full width with filename + extension
2. **7-12 tabs:** Compressed width, truncate long names with ellipsis
3. **13-20 tabs:** Show only file type dot + first 8 chars
4. **21+ tabs:** Icon-only mode with tooltip on hover

**Visual Design:**
```
Stage 1 (6 tabs):
[● README.md] [● config.json] [● notes.md] [● api-response.json] ...

Stage 3 (15 tabs):
[●README..] [●config..] [●notes.md] [●api-res..] [●prompt..] ...

Stage 4 (25 tabs):
[●] [●] [●] [●] [●] [●] [●] [●] ... (dots colored by file type)
```

**Pros:**
- No additional UI real estate
- Graceful degradation
- File type dots maintain visual anchor (per existing design)
- Low implementation complexity

**Cons:**
- Tabs become hard to identify at high counts
- No escape hatch for visual overview
- Doesn't address root problem (too many tabs)

**Estimated Effort:** 1-2 days

---

### Solution B: Quick Switcher (Cmd+K)

**Concept:** Fuzzy-find command palette for instant tab switching.

**Behavior:**
1. `Cmd+K` opens modal overlay
2. Shows list of open tabs (most recent first)
3. Type to fuzzy filter by filename
4. Arrow keys + Enter to select
5. `Esc` to dismiss

**Visual Design:**
```
┌─────────────────────────────────────┐
│ 🔍 [Search open files...        ]   │
├─────────────────────────────────────┤
│ ● README.md                    ⌘1   │
│ ● config.json              unsaved  │
│ ● api-response-2024-01-28.json      │
│ ● notes.md                          │
│ ● prompt-template.md                │
│   ...                               │
└─────────────────────────────────────┘
```

**Enhancements:**
- Show unsaved indicator
- Show file path for disambiguation
- `Cmd+1` through `Cmd+9` for quick access to first 9 tabs
- Type `#md` to filter by file type

**Pros:**
- Infinite scalability
- Keyboard-first (aligns with brand)
- Fast for power users
- Minimal UI footprint
- Synergy with planned Cmd+K sidebar search

**Cons:**
- Requires learning shortcut
- No visual overview
- Doesn't help mouse users

**Estimated Effort:** 2-3 days

---

### Solution C: Tab Tray / Grid View

**Concept:** Secondary view showing all tabs in a grid for overview.

**Trigger:**
- Click overflow indicator in tab bar
- `Cmd+Shift+T` keyboard shortcut
- Appears when tabs exceed threshold

**Visual Design:**
```
┌─────────────────────────────────────────────────────┐
│  All Open Files (12)                           [×]  │
├─────────────────────────────────────────────────────┤
│  ┌──────────┐  ┌──────────┐  ┌──────────┐          │
│  │ ●        │  │ ●        │  │ ●        │          │
│  │ README   │  │ config   │  │ api-resp │          │
│  │ .md      │  │ .json    │  │ .json    │          │
│  │          │  │ unsaved  │  │          │          │
│  └──────────┘  └──────────┘  └──────────┘          │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐          │
│  │ ...      │  │ ...      │  │ ...      │          │
└─────────────────────────────────────────────────────┘
```

**Behavior:**
- Grid cells show: file type dot, truncated name, extension, unsaved indicator
- Click to select and close tray
- Right-click for context menu (Close, Close Others, Reveal in Sidebar)
- Keyboard navigation: Arrow keys, Enter to select, Delete to close

**Pros:**
- Full visual overview at any scale
- Mouse-friendly
- Can show more info (path, modified date)
- Native macOS feel (similar to Safari tab overview)

**Cons:**
- Additional UI complexity
- Covers content while open
- Another thing to learn

**Estimated Effort:** 3-4 days

---

### Solution D: Two-Row Tab Bar ("Second Floor")

**Concept:** When tabs overflow, create a second row rather than scrolling.

**Visual Design:**
```
┌──────────────────────────────────────────────────────────────┐
│ [●README.md] [●config.json] [●api-resp.json] [●notes.md]    │
│ [●prompt.md] [●output.md] [●settings.json] [●schema.json]   │
└──────────────────────────────────────────────────────────────┘
```

**Behavior:**
- Threshold: Second row appears at 8+ tabs (configurable)
- Third row at 16+ tabs, etc.
- Maximum 3 rows, then scroll
- Tabs distribute evenly across rows

**Pros:**
- All tabs visible at once (up to ~24)
- Simple mental model
- No hidden state

**Cons:**
- Takes vertical space from editor
- Can look cluttered
- Doesn't scale past 3 rows
- Against minimalism ethos

**Estimated Effort:** 2-3 days

---

### Solution E: Smart Auto-Cleanup

**Concept:** Automatically close stale tabs to prevent accumulation.

**Rules:**
1. **Age-based:** Close tabs not viewed in >1 hour (configurable)
2. **Unsaved protection:** Never auto-close unsaved tabs
3. **Pin protection:** Pinned tabs never auto-close
4. **Recency cap:** Keep at most 10 tabs; close oldest on new open
5. **Session boundary:** Close all non-pinned on app restart

**Implementation Options:**

**Option E1: Aggressive (Arc-style)**
- Close after 1 hour of inactivity
- Notification: "Closed 3 inactive tabs"
- Undo available for 30 seconds

**Option E2: Gentle (Manual trigger)**
- "Close Stale Tabs" menu option (Cmd+Shift+W)
- Closes tabs not viewed in 30+ minutes
- Shows list before closing

**Option E3: Session-based**
- Only persist pinned tabs across sessions
- Fresh start on each app launch
- Aligns with sidebar's recents model

**Pros:**
- Addresses root cause
- Zero additional UI
- "It just works" feel

**Cons:**
- May surprise users ("where did my tab go?")
- Data loss risk (if unsaved protection fails)
- Requires careful tuning

**Estimated Effort:** 1-2 days (E2/E3), 2-3 days (E1 with undo)

---

### Solution F: Tab Pinning

**Concept:** Let users pin important tabs that persist and stay visible.

**Behavior:**
- Right-click → "Pin Tab" or `Cmd+P` on tab
- Pinned tabs: smaller (icon + truncated name), leftmost, always visible
- Unpinned tabs: in scrollable area to the right
- Pinned tabs persist across sessions

**Visual Design:**
```
[●R..] [●c..] [●n..] │ [●api-response.json] [●prompt-template.md] [→]
  ↑ pinned (compact)  │        ↑ unpinned (scrollable)
```

**Pros:**
- User control over importance
- Natural hierarchy
- Common pattern (VS Code, Chrome)

**Cons:**
- Requires user effort
- Doesn't help if user doesn't pin
- Complexity

**Estimated Effort:** 2 days

---

## 4. Recommended Approach

### Phased Implementation

Based on research and markjason's brand values, I recommend a **layered approach** implemented in phases:

---

### Phase 1: Quick Switcher (Cmd+K) — Core Solution
**Priority: High | Effort: 2-3 days**

This aligns perfectly with markjason's keyboard-first philosophy and provides infinite scalability.

**Implementation:**
1. Create `TabSwitcherView` modal overlay
2. Fuzzy matching on filename (use existing patterns from planned sidebar search)
3. Keyboard-only navigation initially
4. Show unsaved indicator, file type color
5. Bind to `Cmd+K` (or `Cmd+O` if Cmd+K reserved for sidebar)

**Why first:**
- Highest value for target users
- Synergy with planned Cmd+K sidebar feature (from TODO.md)
- Establishes keyboard navigation pattern
- Low risk, high reward

---

### Phase 2: Tab Bar Enhancements — Visual Improvements
**Priority: Medium | Effort: 2 days**

Improve the existing tab bar without major architectural changes.

**2a. Progressive Compression (2-3 hours)**
- Shrink tabs proportionally when >8 tabs
- Minimum width: 80px (shows type dot + ~6 chars)
- Truncate with ellipsis

**2b. Overflow Indicator (1-2 hours)**
- When tabs scroll, show edge gradients/arrows
- Click to scroll in that direction
- Badge showing "+N" hidden tabs

**2c. Cmd+1 through Cmd+9 shortcuts (1 hour)**
- Select first 9 tabs by position
- Show hints in quick switcher

---

### Phase 3: Session-Based Cleanup — Prevention
**Priority: Medium | Effort: 1 day**

Prevent tab accumulation rather than managing it.

**Implementation:**
1. On app quit: persist only pinned tabs + tabs with unsaved changes
2. On app launch: start with persisted tabs only
3. Add "Pin Tab" to context menu (right-click)
4. Pinned tabs show pin icon (small, subtle)

**Why not auto-close while running:**
- Too surprising for users
- Risk of data loss
- Against the "it just works" ethos

---

### Phase 4: Tab Tray (Optional) — Advanced Feature
**Priority: Low | Effort: 3-4 days**

Only if user feedback indicates need for visual overview.

**Trigger:** Button at right edge of tab bar (appears when >10 tabs)

---

### Recommended Shortcut Bindings

| Shortcut | Action | Phase |
|----------|--------|-------|
| `Cmd+K` | Open Quick Switcher | 1 |
| `Cmd+1` to `Cmd+9` | Select tab by position | 2 |
| `Cmd+Shift+]` | Next tab (existing) | — |
| `Cmd+Shift+[` | Previous tab (existing) | — |
| `Cmd+W` | Close current tab (existing) | — |
| `Cmd+Shift+W` | Close all tabs | 3 |
| `Cmd+D` | Pin/unpin current tab | 3 |

---

## 5. UI/UX Considerations

### 5.1 Keyboard-First Design

Per AGENTS.md: "This is a shortcut-focused app."

**Quick Switcher Design:**
- Opens instantly (<50ms)
- Focus immediately in search field
- Arrow keys navigate list (no mouse required)
- Enter selects, Esc dismisses
- Tab key does NOT cycle (confusing in tab context)
- Type-to-filter is primary interaction

**Discoverability:**
- Show "Cmd+K" hint in empty tab bar state
- Include in keyboard shortcuts guide (Cmd+?)
- Brief toast on first use: "Tip: Use Cmd+K to switch tabs quickly"

### 5.2 Dark Mode Design

Per `darkmodetips.md`:

**Avoid pure colors:**
```swift
// ❌ Wrong
backgroundColor = Color.black
textColor = Color.white

// ✅ Correct (use Theme values)
backgroundColor = Theme.backgroundColor  // #141210
textColor = Theme.primaryTextColor       // #e8e4df
```

**Quick Switcher visual treatment:**
- Background: `Theme.secondaryBackgroundColor` (#1c1a17) with slight transparency
- Border: `Theme.tertiaryBackgroundColor` (#252320)
- No drop shadow — use subtle outer glow if needed
- Selected item: `Theme.tertiaryBackgroundColor` background
- Hover: subtle highlight, not bright

**Tab overflow indicator:**
- Gradient fade (not hard edge)
- Uses `Theme.backgroundColor` → transparent gradient
- Arrow icon in `Theme.tertiaryTextColor`, brightens on hover

### 5.3 Typography

Per AGENTS.md: "Text is the star."

- Quick switcher list: `Theme.uiFont` (iAWriterQuattroS-Regular, 13pt)
- Search input: `Theme.monospacedFont` (iAWriterMonoS-Regular, 15pt)
- Generous line height (1.6+)
- File type colored extension (existing pattern from `DocumentTab`)

### 5.4 Animation

Per Theme.swift:
```swift
static let quickAnimation = Animation.easeOut(duration: 0.15)
```

- Quick switcher: fade in/out (0.15s)
- Tab compression: animate width changes (0.15s)
- List filtering: no animation (instant feedback)

### 5.5 Empty States

**No open tabs:**
```
[No open files — Cmd+O to open, Cmd+Shift+N to create]
```

**Quick switcher with no matches:**
```
No matching files
```

---

## 6. Code Architecture

### 6.1 Files to Create

```
markjason/Views/Components/
├── TabSwitcherView.swift       # Quick switcher modal (Phase 1)
├── TabOverflowIndicator.swift  # Edge scroll indicators (Phase 2)
└── TabTrayView.swift           # Grid overview (Phase 4, optional)

markjason/ViewModels/
└── TabSwitcherViewModel.swift  # Search/filter logic (Phase 1)

markjason/Models/Document/
└── (modify) OpenDocument.swift # Add isPinned property (Phase 3)
```

### 6.2 Files to Modify

**DocumentTabBar.swift** (Phase 2)
```swift
// Add:
// - Progressive width calculation based on tab count
// - Overflow detection and indicator rendering
// - Cmd+1-9 shortcut handling
```

**DocumentManager.swift** (Phase 3)
```swift
// Add:
// - Tab pinning methods: pinTab(id:), unpinTab(id:), togglePin(id:)
// - Session persistence: savePinnedTabs(), loadPinnedTabs()
// - Tab ordering: pinned tabs first
```

**ContentView.swift** (Phase 1)
```swift
// Add:
// - Quick switcher overlay state
// - Cmd+K shortcut binding
```

**MarkjasonApp.swift** (Phase 1, 2)
```swift
// Add:
// - Menu items: "Quick Switcher" (Cmd+K)
// - Menu items: "Pin Tab" (Cmd+D)
// - Cmd+1-9 keyboard shortcuts
```

### 6.3 Data Model Changes

**OpenDocument.swift additions:**
```swift
class OpenDocument {
    // Existing properties...
    
    // Phase 3: Pinning
    var isPinned: Bool = false
    var pinnedAt: Date?  // For sort order
    
    // Phase 1: Last accessed tracking
    var lastAccessedAt: Date = Date()
}
```

**AppSettings.swift additions (optional):**
```swift
// User preferences for tab behavior
var tabCleanupOnQuit: Bool = true  // Clear unpinned on quit
var maxUnpinnedTabs: Int = 20      // Cap before warning
```

### 6.4 Quick Switcher Implementation Sketch

```swift
// TabSwitcherView.swift
struct TabSwitcherView: View {
    @Bindable var documentManager: DocumentManager
    @State private var searchText = ""
    @State private var selectedIndex = 0
    @FocusState private var isSearchFocused: Bool
    
    var filteredDocuments: [OpenDocument] {
        if searchText.isEmpty {
            return documentManager.openDocuments
                .sorted { $0.lastAccessedAt > $1.lastAccessedAt }
        }
        return documentManager.openDocuments
            .filter { fuzzyMatch($0.displayName, searchText) }
            .sorted { fuzzyScore($0.displayName, searchText) > 
                      fuzzyScore($1.displayName, searchText) }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Search field
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(Theme.tertiaryTextColor)
                TextField("Search open files...", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(Theme.monospacedFont)
                    .focused($isSearchFocused)
            }
            .padding(Theme.mediumPadding)
            .background(Theme.backgroundColor)
            
            Divider()
            
            // Results list
            ScrollViewReader { proxy in
                List(filteredDocuments.indices, id: \.self) { index in
                    TabSwitcherRow(
                        document: filteredDocuments[index],
                        isSelected: index == selectedIndex,
                        shortcutHint: index < 9 ? "⌘\(index + 1)" : nil
                    )
                    .id(index)
                }
                .listStyle(.plain)
            }
        }
        .frame(width: 400, height: 300)
        .background(Theme.secondaryBackgroundColor)
        .cornerRadius(Theme.mediumRadius)
        .overlay(
            RoundedRectangle(cornerRadius: Theme.mediumRadius)
                .stroke(Theme.tertiaryBackgroundColor, lineWidth: 1)
        )
        .onAppear {
            isSearchFocused = true
        }
        .onKeyPress(.upArrow) { handleUpArrow() }
        .onKeyPress(.downArrow) { handleDownArrow() }
        .onKeyPress(.return) { selectCurrent() }
    }
}
```

### 6.5 Persistence Strategy (Phase 3)

Pinned tabs persist in UserDefaults alongside existing SidebarStore data:

```swift
// In DocumentManager or separate PinnedTabsStore
private let pinnedTabsKey = "pinnedTabURLs"

func savePinnedTabs() {
    let urls = openDocuments
        .filter { $0.isPinned && $0.url != nil }
        .map { $0.url!.absoluteString }
    UserDefaults.standard.set(urls, forKey: pinnedTabsKey)
}

func loadPinnedTabs() {
    guard let urlStrings = UserDefaults.standard.stringArray(forKey: pinnedTabsKey) else { return }
    for urlString in urlStrings {
        if let url = URL(string: urlString), FileManager.default.fileExists(atPath: url.path) {
            openDocument(at: url)
            // Mark as pinned after opening
            if let doc = openDocuments.first(where: { $0.url == url }) {
                doc.isPinned = true
            }
        }
    }
}
```

---

## 7. Edge Cases

### 7.1 Quick Switcher Edge Cases

| Case | Behavior |
|------|----------|
| No open tabs | Show empty state: "No open files" |
| All tabs filtered out | Show: "No matching files" |
| Exact filename match | Prioritize exact match at top |
| Multiple files with same name | Show parent folder: `config.json (api/)` |
| Very long filename | Truncate middle with ellipsis |
| Tab closed while switcher open | Remove from list immediately |
| 100+ tabs | Virtual list for performance |

### 7.2 Tab Bar Edge Cases

| Case | Behavior |
|------|----------|
| Single very long filename | Truncate at max-width (200px) |
| All tabs are pinned | No "unpinned" section, all tabs equal |
| Pinned tab has unsaved changes | Show both pin icon and unsaved dot |
| Tab pinned while compressed | Expand to show pin state |
| Drag reordering | Pinned stay pinned, unpinned stay unpinned |

### 7.3 Session Persistence Edge Cases

| Case | Behavior |
|------|----------|
| Pinned file was moved | Show "File not found" state, offer to locate |
| Pinned file was deleted | Remove from pinned list silently |
| Permission denied on reopen | Show error, remove from pinned |
| >50 pinned tabs | Warn user; consider unpinning prompt |
| App crashes | Pinned state persists (saved on pin/unpin) |

### 7.4 Keyboard Shortcut Conflicts

| Shortcut | Potential Conflict | Resolution |
|----------|-------------------|------------|
| `Cmd+K` | Could be sidebar search | Use `Cmd+K` for unified search (tabs + files) or `Cmd+P` for tabs |
| `Cmd+1-9` | Could be nav shortcuts | Override for tabs when editor focused |
| `Cmd+D` | Could be "Duplicate" | Choose another: `Cmd+Shift+P` |

---

## 8. Implementation Estimate

### Phase 1: Quick Switcher
**Estimated:** 2-3 days

| Task | Estimate |
|------|----------|
| TabSwitcherView UI | 3-4 hours |
| Fuzzy matching logic | 2-3 hours |
| Keyboard navigation | 2-3 hours |
| Integration (overlay, shortcuts) | 2-3 hours |
| Testing and polish | 4-6 hours |
| **Total** | **13-19 hours (~2-3 days)** |

### Phase 2: Tab Bar Enhancements
**Estimated:** 1.5-2 days

| Task | Estimate |
|------|----------|
| Progressive compression | 2-3 hours |
| Overflow indicators | 2-3 hours |
| Cmd+1-9 shortcuts | 1-2 hours |
| Testing | 2-3 hours |
| **Total** | **7-11 hours (~1.5-2 days)** |

### Phase 3: Session Cleanup + Pinning
**Estimated:** 1.5-2 days

| Task | Estimate |
|------|----------|
| Pin/unpin logic | 2-3 hours |
| Visual pin indicator | 1-2 hours |
| Session persistence | 3-4 hours |
| Testing | 2-3 hours |
| **Total** | **8-12 hours (~1.5-2 days)** |

### Phase 4: Tab Tray (Optional)
**Estimated:** 3-4 days

| Task | Estimate |
|------|----------|
| Grid layout | 4-5 hours |
| Animations | 2-3 hours |
| Keyboard navigation | 3-4 hours |
| Context menus | 2-3 hours |
| Integration | 2-3 hours |
| Testing | 4-5 hours |
| **Total** | **17-23 hours (~3-4 days)** |

### Total Estimate

| Scope | Days |
|-------|------|
| Minimum (Phase 1 only) | 2-3 days |
| Recommended (Phases 1-3) | 5-7 days |
| Complete (All phases) | 8-11 days |

---

## Appendix

### A. Mockups

#### Quick Switcher (Phase 1)
```
┌─────────────────────────────────────────┐
│  🔍 con                                 │
├─────────────────────────────────────────┤
│  ● config.json              ●  ⌘1      │
│  ● api-config.json              ⌘2      │
│  ● container-settings.json      ⌘3      │
└─────────────────────────────────────────┘
         ↑ fuzzy match "con"
         ● = unsaved indicator
```

#### Compressed Tab Bar (Phase 2)
```
[📌●R..] [📌●c..] │ [●api-res..] [●prompt..] [●out..] [+4 →]
   ↑ pinned         ↑ compressed               ↑ overflow
```

#### Tab Tray (Phase 4)
```
┌─────────────────────────────────────────────────────────┐
│  Open Files (12)                    [Close Saved] [×]   │
├─────────────────────────────────────────────────────────┤
│  📌 README.md     📌 config.json    api-response.json   │
│  prompt.md        output.md ●       schema.json         │
│  notes.md         settings.json     data.json           │
│  test.md          results.json      temp.json           │
└─────────────────────────────────────────────────────────┘
```

### B. Related Documentation

- `TODO.md` — Original feature request
- `AGENTS.md` — Coding guidelines and protected code
- `BRAND.md` — Target users and tone
- `designguide/darkmodetips.md` — Visual design rules
- `docs/SIDEBAR_SPEC_CLAUDE.md` — Related sidebar improvements (Cmd+K search)
- `docs/DISCOVERABILITY_SPEC_CLAUDE.md` — Shortcut teaching strategy

### C. Open Questions

1. **Shortcut for Quick Switcher:** Should it be `Cmd+K` (conflicts with planned sidebar search) or `Cmd+P` (Sublime/VS Code convention)?
   - **Recommendation:** Unified `Cmd+K` that searches both tabs and recent files

2. **Tab pinning persistence scope:** Should pins persist per-folder or globally?
   - **Recommendation:** Globally (simpler mental model)

3. **Auto-cleanup aggression:** Should we auto-close stale tabs while app is running?
   - **Recommendation:** No — too surprising. Only cleanup on quit/launch.

4. **Maximum tabs warning:** Should we warn users at 20+ tabs?
   - **Recommendation:** No warning, just graceful degradation. Power users gonna power user.

---

*End of specification*
