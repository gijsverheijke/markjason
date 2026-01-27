# Sidebar Resize Issue Analysis

## Summary
The sidebar in markjason cannot be resized by dragging. This is a regression introduced in commit `2bb3d91` ("title bar changes, some other things").

---

## Root Cause

**The removal of `.toolbar(.hidden, for: .windowToolbar)` modifier from NavigationSplitView.**

In commit `2bb3d91`, the following modifier was removed:
```swift
NavigationSplitView(columnVisibility: $columnVisibility) {
    ...
}
.toolbar(.hidden, for: .windowToolbar)  // ← REMOVED
```

This modifier was critical because:

1. **On macOS, NavigationSplitView integrates with the window toolbar** to render its resize handle/divider
2. When the toolbar is NOT hidden, there's potential conflict between the system toolbar and the NavigationSplitView's internal UI
3. The resize handle may be rendered in a location that's obscured or non-interactive

Additionally, the same commit removed window customizations:
```swift
// Also removed:
window.titlebarAppearsTransparent = true
window.titleVisibility = .hidden
```

---

## Contributing Factor: VStack Wrapping

The current layout wraps NavigationSplitView inside a VStack:

```swift
// ContentView.swift, lines 14-35
VStack(spacing: 0) {
    // Tab bar - always visible
    DocumentTabBar(documentManager: documentManager)  // ← 32px fixed height
    
    // Main content with sidebar  
    NavigationSplitView(columnVisibility: $columnVisibility) {
        FileBrowserView(controller: fileTreeController)
            .navigationSplitViewColumnWidth(min: 200, ideal: 250, max: 400)
    } detail: {
        ...
    }
}
```

This structure is problematic because:
- NavigationSplitView expects to manage window-level UI elements
- The 32px tab bar above it can interfere with resize handle positioning
- macOS's NavigationSplitView resize divider typically spans the full height including the toolbar area

---

## Specific Code Location

**File:** `markjason/markjason/App/ContentView.swift`  
**Lines:** 20-35 (NavigationSplitView declaration)

The NavigationSplitView is correctly configured with:
```swift
.navigationSplitViewColumnWidth(min: 200, ideal: 250, max: 400)
```

This modifier specifies the resize bounds, but the resize functionality itself is broken.

---

## Historical Context

| Commit | State | Resize Works? |
|--------|-------|---------------|
| `79ce27f` | Had `.toolbar(.hidden)` + window customizations | ✅ Yes |
| `2bb3d91` | Removed `.toolbar(.hidden)` + window customizations | ❌ No |
| `1f375a6` | Current (simplified sidebar) | ❌ No |

The app has **always used NavigationSplitView** (never HSplitView), but it worked when the toolbar was hidden.

---

## Recommended Fix

### Option 1: Restore `.toolbar(.hidden)` (Simplest)

Add back the modifier to NavigationSplitView:

```swift
NavigationSplitView(columnVisibility: $columnVisibility) {
    FileBrowserView(controller: fileTreeController)
        .navigationSplitViewColumnWidth(min: 200, ideal: 250, max: 400)
} detail: {
    ...
}
.toolbar(.hidden, for: .windowToolbar)  // ← ADD THIS BACK
```

**Pros:** Minimal change, restores previous working behavior  
**Cons:** Hides the window toolbar entirely (may affect other features)

---

### Option 2: Use HSplitView for Explicit Control (Recommended)

Replace NavigationSplitView with HSplitView for more predictable resize behavior:

```swift
HSplitView {
    // Sidebar
    FileBrowserView(controller: fileTreeController)
        .frame(minWidth: 200, idealWidth: 250, maxWidth: 400)
    
    // Detail
    if let document = documentManager.selectedDocument ?? documentManager.openDocuments.first {
        DocumentEditorView(document: document, isSelected: true)
    } else {
        WelcomeView(...)
    }
}
```

**Pros:** 
- Explicit resize control
- Works properly inside VStack
- Native macOS drag handle

**Cons:** 
- Loses NavigationSplitView's columnVisibility animation
- Need to implement sidebar show/hide manually

---

### Option 3: Move Tab Bar Inside Detail View

Restructure so NavigationSplitView is the root:

```swift
NavigationSplitView(columnVisibility: $columnVisibility) {
    FileBrowserView(...)
        .navigationSplitViewColumnWidth(min: 200, ideal: 250, max: 400)
} detail: {
    VStack(spacing: 0) {
        DocumentTabBar(documentManager: documentManager)  // ← Move here
        // Editor content...
    }
}
```

**Pros:** NavigationSplitView manages full window, resize should work  
**Cons:** Tab bar is inside detail area (may not span full width as desired)

---

## Verification Steps

1. Apply one of the fixes above
2. Build and run the app
3. Open a folder to show the sidebar
4. Hover over the divider between sidebar and editor
5. Cursor should change to resize cursor (↔)
6. Drag to resize sidebar width

---

## Files Modified in the Breaking Commit

From `git show 2bb3d91 --stat`:
- `ContentView.swift` — removed `.toolbar(.hidden)` and window customizations

The sidebar itself (FileBrowserView) was NOT modified in that commit.
