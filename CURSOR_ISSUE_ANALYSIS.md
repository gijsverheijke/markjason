# Cursor Issue Analysis: Floating UI Over Text Editors

## The Problem

When hovering over floating UI elements (buttons, toggles, banners) that overlay the text editor area, the cursor displays as an I-beam (text cursor) instead of the expected arrow pointer.

**Affected UI Elements:**
- Raw/Read toggle (`ModeToggle`, `JSONModeToggle`, `EnvModeToggle`)
- AutoSave toggle (`AutoSaveIndicator`)
- FileNamingDialog buttons
- Env suggestion banner (`EnvSuggestionBanner`)

## Root Cause Analysis

### The View Hierarchy Problem

```
ContentView
├── DocumentEditorView (full window height)
│   └── ZStack
│       ├── editorContent (SyntaxTextView - fills entire area)
│       │   └── NSTextView (with cursor rects covering full bounds)
│       └── VStack (floating UI overlay)
│           ├── HStack (top toolbar: ModeToggle, AutoSaveIndicator)
│           └── EnvSuggestionBanner (bottom)
```

The key issue is:
1. **NSTextView sets cursor rects for its entire bounds** via the AppKit cursor rect system
2. **These rects are registered at the window level** and processed before SwiftUI hover events
3. **The SwiftUI overlay sits in the same ZStack** but the cursor rect system doesn't respect SwiftUI's Z-order for cursor determination

### Why Current `onHover` + `NSCursor.push()/pop()` Doesn't Work

The current approach used in the codebase:

```swift
.onHover { hovering in
    if hovering {
        NSCursor.arrow.push()
    } else {
        NSCursor.pop()
    }
}
```

**Why it fails:**
1. **Cursor rect priority**: AppKit's `resetCursorRects()` system runs at the window level and is called during display cycles
2. **The battle of cursor updates**: When the mouse moves, both systems fire:
   - `NSWindow._setCursorForMouseLocation:` processes cursor rects
   - SwiftUI's hover callbacks fire
3. **NSTextView wins**: The text view's cursor rect covers the area, and the window's cursor update happens *after* SwiftUI's `push()`, effectively overriding it
4. **Stack trace evidence**: Cursor updates flow through `NSWindowDisplayCycleUpdateStructuralRegions` → `_setCursorForMouseLocation:` → `cursorUpdate:` 

## Researched Solutions

### Solution 1: Exclude Button Areas from Text View's Cursor Rects

**Approach:** Override `resetCursorRects()` in `SyntaxHighlightingTextView` to exclude regions where floating UI exists.

```swift
class SyntaxHighlightingTextView: NSTextView {
    var excludedCursorRects: [CGRect] = []
    
    override func resetCursorRects() {
        discardCursorRects()
        
        // Calculate rects to add
        var rects = [bounds]
        
        // Subtract excluded areas
        for excluded in excludedCursorRects {
            rects = rects.flatMap { $0.subtracting(excluded) }
        }
        
        // Add cursor rects for remaining areas
        for rect in rects {
            addCursorRect(rect, cursor: .iBeam)
        }
    }
}
```

**Pros:**
- Works with the system's cursor mechanism
- No Z-order fighting

**Cons:**
- Requires communicating overlay positions from SwiftUI to NSTextView
- Complex rect arithmetic (subtracting overlapping regions)
- Must update when overlays move or resize
- **Hard to coordinate** between SwiftUI layout and AppKit cursor rects

---

### Solution 2: Overlay NSView with Custom Cursor Rects

**Approach:** Create an AppKit NSView overlay for each floating UI element that defines its own cursor rects.

```swift
class CursorOverrideView: NSView {
    override func resetCursorRects() {
        discardCursorRects()
        addCursorRect(bounds, cursor: .arrow)
    }
}
```

Wrap SwiftUI buttons in this view via `NSViewRepresentable`:

```swift
struct CursorOverrideWrapper<Content: View>: NSViewRepresentable {
    let content: Content
    
    func makeNSView(context: Context) -> NSHostingView<Content> {
        let hostingView = HostingViewWithCursor(rootView: content)
        return hostingView
    }
}

class HostingViewWithCursor<Content: View>: NSHostingView<Content> {
    override func resetCursorRects() {
        discardCursorRects()
        addCursorRect(bounds, cursor: .arrow)
    }
}
```

**Pros:**
- Works with AppKit's cursor system directly
- Each overlay defines its own cursor behavior
- Clean separation—SwiftUI doesn't need to know about cursor internals

**Cons:**
- Adds NSViewRepresentable overhead for every floating element
- Potential view hierarchy complexity
- Need to ensure view is in front of text view in the responder chain

---

### Solution 3: NSTrackingArea with cursorUpdate Option

**Approach:** Add `NSTrackingArea` to the overlay views with the `.cursorUpdate` option, and handle `cursorUpdate(_:)`.

```swift
class FloatingButtonView: NSView {
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        
        // Remove old tracking areas
        trackingAreas.forEach { removeTrackingArea($0) }
        
        // Add new tracking area
        let area = NSTrackingArea(
            rect: bounds,
            options: [.cursorUpdate, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
    }
    
    override func cursorUpdate(with event: NSEvent) {
        NSCursor.arrow.set()  // Use set(), not push()
    }
}
```

**Pros:**
- Uses the preferred modern API (`NSTrackingArea` over legacy cursor rects)
- More control over when cursor updates happen
- `cursorUpdate(_:)` is called with priority based on view order

**Cons:**
- Requires NSView subclasses for SwiftUI elements
- Same overhead as Solution 2

---

### Solution 4: Disable Cursor Rects on Window, Use Only Tracking Areas

**Approach:** Disable the legacy cursor rect system and use tracking areas exclusively.

```swift
// In your window setup
window.disableCursorRects()
```

Then use tracking areas for both the text view and overlays.

**Pros:**
- Eliminates the legacy/modern API conflict
- Full control over cursor behavior

**Cons:**
- **Major refactor**—need to manage all cursor behavior manually
- NSTextView relies on cursor rects internally; disabling may break its default behavior
- Risk of unintended side effects

---

### Solution 5: Separate Window for Overlay (NSPanel)

**Approach:** Put the floating UI elements in a child window (NSPanel) that floats above the editor window.

```swift
class ToolbarPanel: NSPanel {
    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 44),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        
        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
    }
}
```

**Pros:**
- **Complete cursor isolation**—each window manages its own cursors
- Professional pattern (used by apps like Xcode's minimap, floating inspectors)
- No Z-order cursor conflicts

**Cons:**
- **Significant architectural change**
- Window management complexity (positioning, resizing with parent)
- Need to handle window activation, focus, key events
- SwiftUI-AppKit bridging for the panel content

---

### Solution 6: SwiftUI-Only Cursor Modifier with Aggressive Pop

**Approach:** Force cursor reset on every frame while hovering.

```swift
extension View {
    func forceCursor(_ cursor: NSCursor) -> some View {
        self.onContinuousHover { phase in
            switch phase {
            case .active:
                // Aggressively set on every position update
                cursor.set()
            case .ended:
                NSCursor.arrow.set()
            }
        }
    }
}
```

**Pros:**
- Pure SwiftUI solution
- Simple implementation

**Cons:**
- **Doesn't reliably work**—the cursor rect system still overrides
- Performance concern (setting cursor on every mouse move)
- Flicker potential as two systems fight

---

### Solution 7: Shrink Text View's Visible Frame

**Approach:** Instead of overlaying, shrink the text view's frame to not extend under the toolbar.

```swift
VStack(spacing: 0) {
    // Toolbar at top (fixed height)
    HStack {
        ModeToggle(...)
        AutoSaveIndicator(...)
    }
    .frame(height: 44)
    .background(Theme.editorBackgroundColor)
    
    // Editor takes remaining space
    SyntaxTextView(...)
}
```

**Pros:**
- No overlap = no cursor conflict
- Simplest architectural solution
- Natural layout

**Cons:**
- **Loses the floating aesthetic** (toolbar fading over content)
- May not work for bottom banners that should slide up
- Design compromise

---

## Recommended Approach

### Primary Recommendation: Solution 2 (NSHostingView with Cursor Rects)

Create a reusable wrapper that can be applied to any SwiftUI view that needs an arrow cursor:

```swift
// MARK: - Cursor-Safe Hosting View

class ArrowCursorHostingView<Content: View>: NSHostingView<Content> {
    override func resetCursorRects() {
        discardCursorRects()
        addCursorRect(bounds, cursor: .arrow)
    }
}

// MARK: - SwiftUI Wrapper

struct ArrowCursorWrapper<Content: View>: NSViewRepresentable {
    let content: Content
    
    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }
    
    func makeNSView(context: Context) -> ArrowCursorHostingView<Content> {
        ArrowCursorHostingView(rootView: content)
    }
    
    func updateNSView(_ nsView: ArrowCursorHostingView<Content>, context: Context) {
        nsView.rootView = content
    }
}

// MARK: - Usage

// In ContentView toolbar:
ArrowCursorWrapper {
    HStack {
        ModeToggle(isRenderMode: $document.isRenderMode)
        AutoSaveIndicator(state: autoSaveService.state)
    }
}
```

**Why this is best:**
1. **Works with the system**: Uses AppKit's cursor rect mechanism correctly
2. **Minimal code change**: Wrap existing SwiftUI views
3. **Reusable**: One wrapper works for all floating UI
4. **No architectural upheaval**: Keeps current layout structure
5. **Future-proof**: Uses documented, stable AppKit APIs

### Secondary/Alternative: Solution 7 (Non-Overlapping Layout)

If the floating aesthetic isn't critical, restructure to avoid overlap entirely. This is the simplest and most robust solution, but requires accepting a design change.

## Implementation Sketch

### Step 1: Create ArrowCursorWrapper

```swift
// File: Views/Components/ArrowCursorWrapper.swift

import SwiftUI
import AppKit

/// Wraps SwiftUI content in an NSHostingView that overrides cursor rects.
/// Use this for floating UI that appears over NSTextView.
struct ArrowCursorWrapper<Content: View>: NSViewRepresentable {
    let content: Content
    
    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }
    
    func makeNSView(context: Context) -> ArrowCursorHostingView<Content> {
        let view = ArrowCursorHostingView(rootView: content)
        view.wantsLayer = true
        view.layer?.backgroundColor = .clear
        return view
    }
    
    func updateNSView(_ nsView: ArrowCursorHostingView<Content>, context: Context) {
        nsView.rootView = content
    }
}

final class ArrowCursorHostingView<Content: View>: NSHostingView<Content> {
    
    override var isFlipped: Bool { true }
    
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        
        // Remove existing tracking areas
        trackingAreas.forEach { removeTrackingArea($0) }
        
        // Add tracking area for cursor updates
        let area = NSTrackingArea(
            rect: bounds,
            options: [.cursorUpdate, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
    }
    
    override func resetCursorRects() {
        discardCursorRects()
        addCursorRect(bounds, cursor: .arrow)
    }
    
    override func cursorUpdate(with event: NSEvent) {
        NSCursor.arrow.set()
    }
}
```

### Step 2: Apply to DocumentEditorView Toolbar

```swift
// In DocumentEditorView.swift, wrap the toolbar HStack:

VStack {
    ArrowCursorWrapper {
        HStack(spacing: Theme.mediumPadding) {
            // Document name
            if let url = document.url {
                // ... filename display code
            }
            
            Spacer()
            
            // Mode toggles
            if document.documentType == .markdown {
                ModeToggle(...)
            }
            // etc.
        }
        .padding(.horizontal, Theme.largePadding)
        .padding(.top, Theme.mediumPadding)
        .padding(.bottom, Theme.smallPadding)
    }
    
    Spacer()
    
    // Bottom banner
    if document.suggestEnvExtension {
        ArrowCursorWrapper {
            EnvSuggestionBanner(...)
        }
    }
}
```

### Step 3: Remove Old Cursor Handling

Remove the `.onHover` cursor push/pop code from:
- `ModeToggle.swift` (the `.cursor(.arrow)` extension)
- `JSONModeToggle.swift`
- `EnvModeToggle.swift`
- `AutoSaveIndicator.swift`
- `EnvSuggestionBanner.swift`
- `FileNamingDialog.swift`

The extension in ModeToggle.swift can be deleted:
```swift
// DELETE THIS:
extension View {
    func cursor(_ cursor: NSCursor) -> some View {
        self.onHover { hovering in
            if hovering { cursor.push() } else { NSCursor.pop() }
        }
    }
}
```

### Step 4: Handle FileNamingDialog

The dialog appears as a modal overlay. Wrap its entire content:

```swift
// In ContentView.swift
if documentManager.fileNamingState.isPresented {
    Color.black.opacity(0.4)
        .ignoresSafeArea()
        .onTapGesture { documentManager.cancelFileNaming() }
    
    ArrowCursorWrapper {
        FileNamingDialog(...)
    }
    .transition(.opacity.combined(with: .scale(scale: 0.98)))
}
```

## Testing Plan

After implementation, verify:
1. **Hover over ModeToggle buttons** → Arrow cursor ✓
2. **Hover over AutoSave indicator** → Arrow cursor ✓
3. **Hover over EnvSuggestionBanner** → Arrow cursor ✓
4. **Hover over FileNamingDialog** → Arrow cursor ✓
5. **Hover over text editor** → I-beam cursor ✓
6. **Move between editor and toolbar** → Cursor changes appropriately ✓
7. **Keyboard shortcuts still work** (Cmd+B, etc.) → ✓
8. **Click interactions work normally** → ✓

## References

- [Medium: NSCursor for NSView above NSTextView](https://medium.com/@clyapp/nscursor-for-nsview-above-an-nstextview-wkwebview-contenteditable-6007090a8187)
- [Apple: resetCursorRects() Documentation](https://developer.apple.com/documentation/appkit/nsview/resetcursorrects())
- [Apple: NSTrackingArea Documentation](https://developer.apple.com/documentation/appkit/nstrackingarea)
- [Stack Overflow: Changing NSCursor for NSView above NSTextView](https://stackoverflow.com/questions/32447739/changing-nscursor-for-nsview-above-an-nstextview)

---

**Document created:** 2026-01-27  
**Status:** Research complete, ready for implementation
