# Research: Hover Tooltip Bug Fix

**Issue:** Hover tooltips do not show at all - specifically in the tab bar and mini shortcuts (HelpAnchor).

## Current Implementation

The app uses SwiftUI's native `.help()` modifier exclusively for tooltips. There are **no custom tooltip implementations**.

### Tooltip Locations (20 instances across 9 files)

| File | Line | Context | Tooltip Text |
|------|------|---------|--------------|
| DocumentTabBar.swift | 188 | TabActionButton | Dynamic label ("Close Saved", "Close All") |
| DocumentTabBar.swift | 293 | DocumentTab | `document.displayName` |
| DocumentTabBar.swift | 348 | OverflowBadge | "⌘K to see all {count} tabs" |
| ContentView.swift | 771 | Rename badge | "Click to rename and move this file" |
| ContentView.swift | 811 | Filename area | "Click to copy filename • Double-click to rename" |
| ContentView.swift | 1029 | HelpAnchor (⇧⌘M) | "Markdown help" |
| ContentView.swift | 1047 | HelpAnchor (⌘/) | "Keyboard shortcuts" |
| FileBrowserView.swift | 68, 82, 371, 400, 461 | Sidebar buttons | Various |
| AutoSaveIndicator.swift | 69 | LED indicator | Dynamic based on state |
| JSONValidityBadge.swift | 28 | Badge | Error message or "JSON is valid" |
| + others | ... | ... | ... |

## Potential Root Causes

### 1. `.clipped()` on Tab Bar Container (HIGH LIKELIHOOD)

**Location:** `DocumentTabBar.swift:81`

```swift
HStack(spacing: 2) {
    ForEach(...) { doc in
        DocumentTab(...)
            .help(document.displayName)  // Line 293
    }
}
.padding(...)
.frame(width: geometry.size.width, alignment: .leading)
.clipped()  // <-- This may clip tooltips!
```

**Issue:** `.clipped()` prevents content from rendering outside the view's bounds. SwiftUI tooltips are rendered as child views (not window-level), so they may be clipped by parent views.

**Evidence:** The tab bar uses `GeometryReader` + `.clipped()` to manage overflow. Tooltips that would appear above/below the 32pt tab bar height could be cut off.

### 2. `fullSizeContentView` Window Style

**Location:** `AppDelegate.swift:47`

```swift
window.styleMask.insert(.fullSizeContentView)
```

**Issue:** When content extends under the title bar, macOS may suppress certain UI elements in that region. The tab bar sits directly below (or partially under) the transparent title bar.

### 3. GeometryReader Interference

**Location:** `DocumentTabBar.swift:25`, `ContentView.swift:34`

```swift
GeometryReader { geometry in
    // Tab content with .help() modifiers
}
```

**Known Issue:** `GeometryReader` can sometimes interfere with tooltip display because:
- It proposes a size of 0x0 initially during layout passes
- Child views may not properly inherit the geometry for hit testing
- Combined with `.clipped()`, tooltips have no space to render

### 4. ZStack Layering in ContentView

**Location:** `ContentView.swift:20-145`

The HelpAnchor lives inside a `ZStack` with multiple overlay layers:

```swift
ZStack {
    VStack(spacing: 0) {
        DocumentTabBar(...)  // Tab bar with tooltips
        NavigationSplitView { ... }
    }

    // Multiple overlay conditions
    if showMarkdownGuide { ... }
    if showKeyboardShortcutsGuide { ... }
    if searchOverlayViewModel.isVisible { ... }

    // HelpAnchor is here - tooltips may be blocked by ZStack siblings
    if !showKeyboardShortcutsGuide && !showMarkdownGuide ... {
        HelpAnchor(...)  // Lines 1029, 1047 have .help()
    }
}
```

**Issue:** ZStack siblings can intercept hit testing. Even invisible views may interfere with tooltip display.

### 5. Rapid Hover State Changes

**Location:** Multiple files

```swift
.onHover { hovering in
    withAnimation(.linear(duration: 0.1)) {
        isHovering = hovering
    }
}
.help("...")
```

**Issue:** The combination of `onHover` + animation + `.help()` may cause race conditions where:
- Hover state changes before tooltip timer fires (macOS tooltip delay is ~0.5s)
- Animation causes view updates that reset tooltip state

### 6. NSCursor.push()/pop() Interaction

**Location:** `DocumentTabBar.swift:174-179`, `DocumentTab:301-305`

```swift
.onHover { hovering in
    if hovering {
        NSCursor.pointingHand.push()
    } else {
        NSCursor.pop()
    }
    isHovering = hovering
}
```

**Issue:** Programmatic cursor changes may interfere with AppKit's tooltip tracking system, which uses cursor rects internally.

### 7. macOS 14 SwiftUI .help() Regression

**Target:** macOS 14.0 (from `project.pbxproj`)

Known issues in macOS 14:
- `.help()` tooltips sometimes don't appear on buttons with `.buttonStyle(.plain)`
- Tooltips can be suppressed when views have complex gesture recognizers
- `simultaneousGesture` (used in DocumentTab:294) may interfere with tooltip hover detection

## Proposed Fixes (In Order of Likelihood)

### Fix 1: Remove or Replace `.clipped()`

```swift
// Before
.frame(width: geometry.size.width, alignment: .leading)
.clipped()

// After - Option A: Remove clipped entirely
.frame(width: geometry.size.width, alignment: .leading)
// Manage overflow with proper tab limiting instead

// After - Option B: Use clipShape instead (may preserve tooltips)
.frame(width: geometry.size.width, alignment: .leading)
.clipShape(Rectangle())
```

### Fix 2: Move `.help()` Outside Clipped Container

```swift
// Wrap DocumentTab in an outer view that isn't clipped
DocumentTab(...)
    .help(document.displayName)  // Move outside clipped area
```

### Fix 3: Use NSViewRepresentable for Custom Tooltips

If SwiftUI `.help()` is fundamentally broken in this context, create a custom tooltip using NSView's native tooltip system:

```swift
struct TooltipView<Content: View>: NSViewRepresentable {
    let content: Content
    let tooltip: String

    func makeNSView(context: Context) -> NSHostingView<Content> {
        let view = NSHostingView(rootView: content)
        view.toolTip = tooltip
        return view
    }
    // ...
}
```

### Fix 4: Remove NSCursor Manipulation

Test if removing `NSCursor.push()/pop()` fixes the tooltip issue:

```swift
.onHover { hovering in
    // Remove cursor manipulation temporarily
    // if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
    isHovering = hovering
}
```

### Fix 5: Add Tooltip Delay/Debounce

Ensure hover state is stable before tooltip is expected to show:

```swift
@State private var hoverDebounce: DispatchWorkItem?

.onHover { hovering in
    hoverDebounce?.cancel()
    let work = DispatchWorkItem {
        isHovering = hovering
    }
    hoverDebounce = work
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05, execute: work)
}
```

### Fix 6: Try `.help()` at Different View Hierarchy Levels

```swift
// Current (inside complex view)
DocumentTab(...)
    .contentShape(Rectangle())
    .help(document.displayName)
    .simultaneousGesture(...)

// Try moving .help() to outermost position
DocumentTab(...)
    .simultaneousGesture(...)
    .contentShape(Rectangle())
    .help(document.displayName)  // Last modifier
```

## Testing Plan

1. **Isolate the issue:** Create a minimal reproduction in SwiftUI Previews
2. **Test each fix independently** in this order:
   - Remove `.clipped()` from DocumentTabBar
   - Remove `NSCursor` manipulation
   - Try different `.help()` positions
   - Test NSView-based tooltip wrapper
3. **Verify on both components:**
   - DocumentTabBar (tabs, overflow badge, action buttons)
   - HelpAnchor (⌘/ and ⇧⌘M buttons)

## References

- Apple SwiftUI `.help()` documentation
- macOS 14 known issues
- No prior tooltip wisdom found in LEARNINGS.md

## Recommendation

Start with **Fix 1** (remove/replace `.clipped()`) as it's the most likely cause and easiest to test. The `.clipped()` modifier at DocumentTabBar.swift:81 directly wraps all tab views that have `.help()` modifiers, and SwiftUI tooltips render as child views that would be clipped.

If that doesn't work, proceed to **Fix 3** (NSViewRepresentable wrapper) as a more robust solution that bypasses SwiftUI's tooltip system entirely.
