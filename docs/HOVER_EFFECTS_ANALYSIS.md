# Hover Effects Analysis

> **Purpose:** Comprehensive mapping of all hover effects in the markjason codebase with consolidation recommendations.
>
> **Date:** January 2025

---

## Executive Summary

The codebase has **14 distinct hover effect implementations** across **8 files**. While all use the same basic pattern (`@State private var isHovering` + `.onHover`), the visual treatments vary significantly, creating an inconsistent user experience.

### Key Problems Identified

1. **HelpAnchor buttons (⇧⌘M, ⌘/)** - Custom hover with text color change + background fill, but no animation wrapper
2. **PinnedItemRow** - Uses `Theme.sidebarHoverColor` with animation
3. **RecentItemRow** - Uses an **invisible** background fill (opacity 0.001) with **no visible hover state** 
4. **Filename area** - Uses `Theme.tertiaryBackgroundColor` directly
5. **ModeToggle** - Has **no hover effect at all** (only selected state)
6. **SearchResultRow** - Uses `isSelected` state only, **no independent hover**

---

## Full Inventory

### 1. ContentView.swift

| Location | State Variable | Visual Treatment | Animation | Notes |
|----------|---------------|------------------|-----------|-------|
| **Filename area** (line 808) | `isFilenameHovered` | Background: `Theme.tertiaryBackgroundColor`, Text: `secondaryTextColor` ↔ `tertiaryTextColor` | None (no `withAnimation`) | Interactive area with tap/double-tap |
| **Toolbar area** (line 873) | `isToolbarHovered` | Controls child opacity (`1` ↔ `0.4`) | None | Parent hover for AutoSaveIndicator visibility |
| **⇧⌘M button** (line 1033) | `isHoveringMarkdown` | Background: `Theme.tertiaryBackgroundColor` ↔ `Color.clear`, Text: `primaryTextColor` ↔ `tertiaryTextColor.opacity(0.6)` | None | In HelpAnchor view |
| **⌘/ button** (line 1051) | `isHoveringKeyboard` | Same as ⇧⌘M | None | In HelpAnchor view |

### 2. PinnedItemRow.swift

| Location | State Variable | Visual Treatment | Animation | Notes |
|----------|---------------|------------------|-----------|-------|
| **Full row** (line 61) | `isHovering` | Background: `Theme.sidebarHoverColor` ↔ `Theme.sidebarBackgroundColor.opacity(0.001)` | `Theme.quickAnimation` ✓ | Shows X button on hover, has context menu |

### 3. FileBrowserView.swift (RecentItemRow)

| Location | State Variable | Visual Treatment | Animation | Notes |
|----------|---------------|------------------|-----------|-------|
| **Full row** (line 475) | `isHovering` | Background: **Always** `Theme.sidebarBackgroundColor.opacity(0.001)` (invisible!) | `Theme.quickAnimation` ✓ | **BUG: No visible hover state!** Only shows X button |

### 4. JSONValidityBadge.swift

| Location | State Variable | Visual Treatment | Animation | Notes |
|----------|---------------|------------------|-----------|-------|
| **Badge** (line 23) | `isHovering` | Shows/hides "Valid"/"Invalid" text | `withAnimation(Theme.quickAnimation)` ✓ | Text reveal pattern |

### 5. DocumentTabBar.swift

| Location | State Variable | Visual Treatment | Animation | Notes |
|----------|---------------|------------------|-----------|-------|
| **TabActionButton** (line 174) | `isHovering` | Icon color changes, text reveals, background: `color.opacity(0.15)` ↔ `Color.clear` | `.linear(duration: 0.1)` | Custom animation for menu stability |
| **DocumentTab** (line 300) | `isHovering` | Background: `secondaryBackgroundColor.opacity(0.5)` when hovered (non-selected) | None | Also changes cursor |
| **OverflowBadge** (line 345) | `isHovering` | Text color: `accentColor` ↔ `secondaryTextColor`, Background: `accentColor.opacity(0.15)` ↔ `secondaryBackgroundColor` | None | |

### 6. AutoSaveIndicator.swift

| Location | State Variable | Visual Treatment | Animation | Notes |
|----------|---------------|------------------|-----------|-------|
| **Indicator** (line 50) | `isHovering` | Only affects alert state background: `errorColor.opacity(0.25)` ↔ `errorColor.opacity(0.15)` | `withAnimation(Theme.quickAnimation)` ✓ | Subtle hover change |

### 7. EnvReadView.swift

| Location | State Variable | Visual Treatment | Animation | Notes |
|----------|---------------|------------------|-----------|-------|
| **Key button** (line 264) | `isKeyHovered` | Background: `envColor.opacity(0.1)`, shows copy icon, adds padding | `withAnimation(Theme.quickAnimation)` ✓ | |
| **Value button** (line 297) | `isValueHovered` | Background: `jsonStringColor.opacity(0.1)`, shows copy icon, adds padding | `withAnimation(Theme.quickAnimation)` ✓ | |
| **Full row** (line 323) | `isHovered` | Background: `tertiaryBackgroundColor.opacity(0.5)` | `withAnimation(Theme.quickAnimation)` ✓ | |

### 8. ModeToggle.swift

| Location | State Variable | Visual Treatment | Animation | Notes |
|----------|---------------|------------------|-----------|-------|
| **Toggle pills** | None | **NO HOVER EFFECT** - only selected/unselected state | N/A | Uses Apollo LED glow for selected state |

### 9. SearchResultRow.swift

| Location | State Variable | Visual Treatment | Animation | Notes |
|----------|---------------|------------------|-----------|-------|
| **Result row** | None | **NO HOVER EFFECT** - uses `isSelected` from parent | N/A | Selection driven by keyboard/click, no independent hover |

---

## Style Comparison Matrix

| Component | Background on Hover | Text/Icon Change | Reveals Element | Animation | Cursor Change |
|-----------|---------------------|------------------|-----------------|-----------|---------------|
| **Filename** | `tertiaryBackgroundColor` | ✓ (brighter) | No | ✗ | ✗ |
| **HelpAnchor buttons** | `tertiaryBackgroundColor` | ✓ (brighter) | No | ✗ | ✗ |
| **PinnedItemRow** | `sidebarHoverColor` | No | X button | ✓ | ✗ |
| **RecentItemRow** | **None (bug)** | No | X button | ✓ | ✗ |
| **TabActionButton** | `color.opacity(0.15)` | ✓ | Label text | ✓ (linear) | ✓ |
| **DocumentTab** | `secondaryBackgroundColor.opacity(0.5)` | No | No | ✗ | ✓ |
| **OverflowBadge** | `accentColor.opacity(0.15)` | ✓ | No | ✗ | ✗ |
| **JSONValidityBadge** | No | No | Label text | ✓ | ✗ |
| **AutoSaveIndicator** | Only in alert state | No | No | ✓ | ✗ |
| **EnvRowView** | `tertiaryBackgroundColor.opacity(0.5)` | No | Copy icon | ✓ | ✗ |
| **ModeToggle** | **None** | N/A | N/A | N/A | ✗ |
| **SearchResultRow** | **None (uses selection)** | N/A | N/A | N/A | ✗ |

---

## Inconsistencies Identified

### 1. **CRITICAL: RecentItemRow has no visible hover state**
```swift
// Current code - BUG
.background(
    RoundedRectangle(cornerRadius: Theme.smallRadius)
        .fill(Theme.sidebarBackgroundColor.opacity(0.001))  // Always invisible!
)
```
Should match PinnedItemRow:
```swift
.fill(isHovering ? Theme.sidebarHoverColor : Theme.sidebarBackgroundColor.opacity(0.001))
```

### 2. **HelpAnchor vs Filename vs Sidebar - Different hover colors**
- HelpAnchor: `Theme.tertiaryBackgroundColor`
- Filename: `Theme.tertiaryBackgroundColor`
- PinnedItemRow: `Theme.sidebarHoverColor` (which equals `Theme.secondaryBackgroundColor`)

Note: `tertiaryBackgroundColor` = `#252320`, `secondaryBackgroundColor` = `#1c1a17`
These are different! Sidebar uses a darker hover, main area uses lighter.

### 3. **Animation inconsistency**
- Some use `Theme.quickAnimation`
- Some use `.linear(duration: 0.1)`
- Some have **no animation at all**

### 4. **Cursor change inconsistency**
- Only TabActionButton and DocumentTab change cursor to pointing hand
- Other clickable hover areas don't

### 5. **ModeToggle missing hover feedback**
The toggle pills only show selected state (Apollo LED glow), but no hover preview. Users can't tell which pill they're about to click.

---

## Consolidation Plan

### Phase 1: Define Shared Hover Styles

Create these view modifiers in `Theme.swift` or a new `HoverStyles.swift`:

```swift
// MARK: - Hover Style Definitions

enum HoverStyle {
    /// Sidebar items (pinned, recents, file browser)
    case sidebar
    
    /// Main content area interactive elements (filename, badges)
    case content
    
    /// Small buttons/badges that reveal text on hover
    case badge
    
    /// Accent-colored hover for action buttons
    case action(color: Color)
}

struct HoverableModifier: ViewModifier {
    let style: HoverStyle
    @State private var isHovering = false
    
    func body(content: Content) -> some View {
        content
            .background(hoverBackground)
            .onHover { hovering in
                withAnimation(Theme.quickAnimation) {
                    isHovering = hovering
                }
            }
    }
    
    @ViewBuilder
    private var hoverBackground: some View {
        switch style {
        case .sidebar:
            RoundedRectangle(cornerRadius: Theme.smallRadius)
                .fill(isHovering ? Theme.sidebarHoverColor : Color.clear.opacity(0.001))
        case .content:
            RoundedRectangle(cornerRadius: Theme.smallRadius)
                .fill(isHovering ? Theme.tertiaryBackgroundColor : Color.clear)
        case .badge:
            // No background change - used for text reveal only
            Color.clear
        case .action(let color):
            RoundedRectangle(cornerRadius: Theme.smallRadius)
                .fill(isHovering ? color.opacity(0.15) : Color.clear)
        }
    }
}

extension View {
    func hoverable(_ style: HoverStyle) -> some View {
        modifier(HoverableModifier(style: style))
    }
}
```

### Phase 2: Reveal-on-Hover Pattern

Create a reusable pattern for elements that reveal content on hover:

```swift
struct HoverRevealModifier<Revealed: View>: ViewModifier {
    @State private var isHovering = false
    let revealed: () -> Revealed
    
    func body(content: Content) -> some View {
        HStack {
            content
            if isHovering {
                revealed()
                    .transition(.opacity.combined(with: .scale(scale: 0.8)))
            }
        }
        .onHover { hovering in
            withAnimation(Theme.quickAnimation) {
                isHovering = hovering
            }
        }
    }
}

extension View {
    func hoverReveal<V: View>(@ViewBuilder content: @escaping () -> V) -> some View {
        modifier(HoverRevealModifier(revealed: content))
    }
}
```

### Phase 3: Component-to-Style Mapping

| Component | Recommended Style | Notes |
|-----------|-------------------|-------|
| PinnedItemRow | `.sidebar` | Keep as-is, but use shared modifier |
| RecentItemRow | `.sidebar` | **FIX BUG** - add visible hover state |
| Filename area | `.content` | Standardize |
| HelpAnchor buttons | `.content` + text color change | Add animation |
| DocumentTab | `.sidebar` (or new `.tab` variant) | Add animation |
| OverflowBadge | `.action(color: Theme.accentColor)` | |
| TabActionButton | `.action(color: self.color)` | Keep custom, works well |
| JSONValidityBadge | `.badge` + hoverReveal | |
| AutoSaveIndicator | Keep current (special case) | Error state is unique |
| EnvRowView | `.content` | Standardize |
| ModeToggle | **Add `.content` style** | New hover feedback needed |
| SearchResultRow | **Consider adding hover** | Currently selection-only |

### Phase 4: Implementation Order

1. **Immediate fixes (bugs):**
   - [ ] Fix RecentItemRow missing hover background
   - [ ] Add animation wrapper to Filename hover
   - [ ] Add animation wrapper to HelpAnchor hovers

2. **Create shared infrastructure:**
   - [ ] Create `HoverStyles.swift` with `HoverableModifier`
   - [ ] Create `HoverRevealModifier` for text reveal patterns
   - [ ] Add `.hoverable()` extension to View

3. **Migrate components (one at a time):**
   - [ ] PinnedItemRow → use shared modifier
   - [ ] RecentItemRow → use shared modifier
   - [ ] Filename area → use shared modifier
   - [ ] HelpAnchor → use shared modifier
   - [ ] DocumentTab → use shared modifier
   - [ ] EnvRowView → use shared modifier

4. **Enhancements:**
   - [ ] Add hover effect to ModeToggle pills
   - [ ] Consider hover effect for SearchResultRow
   - [ ] Standardize cursor changes (add where missing, or remove everywhere)

---

## Theme Constants to Add

```swift
// In Theme.swift

// MARK: - Hover Timing
static let hoverAnimation = Animation.easeOut(duration: 0.15)  // Alias quickAnimation

// MARK: - Hover Opacity Values
static let hoverBackgroundOpacity: CGFloat = 0.15  // For colored action hovers
static let invisibleHitArea: CGFloat = 0.001       // For contentShape workaround
```

---

## Testing Checklist

After consolidation, verify:

- [ ] PinnedItemRow: Background highlights on hover, X button appears
- [ ] RecentItemRow: Same behavior as PinnedItemRow
- [ ] Filename: Background highlights on hover (with animation)
- [ ] HelpAnchor (⇧⌘M, ⌘/): Background highlights, text brightens (with animation)
- [ ] DocumentTab: Background highlights on hover (with animation)
- [ ] TabActionButton: Color tint appears, label reveals
- [ ] OverflowBadge: Accent color tint appears
- [ ] JSONValidityBadge: Text reveals on hover
- [ ] AutoSaveIndicator: Subtle background change in alert state
- [ ] EnvRowView: Row and individual key/value highlight
- [ ] ModeToggle: Pills show hover preview before selection
- [ ] All hovers animate smoothly (no jarring state changes)
- [ ] Consistent hover colors within regions (sidebar vs content)

---

## Appendix: File Locations

| File | Path |
|------|------|
| ContentView | `markjason/App/ContentView.swift` |
| PinnedItemRow | `markjason/Views/Sidebar/PinnedItemRow.swift` |
| FileBrowserView | `markjason/Views/Sidebar/FileBrowserView.swift` |
| DocumentTabBar | `markjason/Views/Components/DocumentTabBar.swift` |
| AutoSaveIndicator | `markjason/Views/Components/AutoSaveIndicator.swift` |
| JSONValidityBadge | `markjason/Views/Components/JSONValidityBadge.swift` |
| ModeToggle | `markjason/Views/Components/ModeToggle.swift` |
| SearchResultRow | `markjason/Views/Components/SearchResultRow.swift` |
| EnvReadView | `markjason/Views/Editor/EnvReadView.swift` |
| Theme | `markjason/Utilities/Theme.swift` |
