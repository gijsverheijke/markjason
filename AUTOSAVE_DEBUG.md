# Auto-Save Bug Analysis

## Summary

**Root Cause**: The `.equatable()` modifier on `DocumentEditorView` combined with a flawed `Equatable` implementation causes SwiftUI to skip view body re-evaluation when `document.text` changes. This prevents `onChange(of: document.text)` from firing, which means `handleTextChange()` is never called, and auto-save never triggers.

## The Bug

### Location
`markjason/markjason/App/ContentView.swift`, lines 31 and 165-177

### What's happening

1. `DocumentEditorView` conforms to `Equatable` and uses `.equatable()` modifier:
```swift
ForEach(documentManager.openDocuments) { document in
    DocumentEditorView(document: document, isSelected: ...)
        .equatable()  // <-- THIS IS THE PROBLEM
```

2. The `Equatable` conformance compares `document.text` directly:
```swift
static func == (lhs: DocumentEditorView, rhs: DocumentEditorView) -> Bool {
    lhs.isSelected == rhs.isSelected &&
    lhs.document.id == rhs.document.id &&
    lhs.document.text == rhs.document.text &&  // <-- BUG HERE
    // ...
}
```

3. **The critical flaw**: `document` is a **reference type** (class). When SwiftUI compares old vs new view:
   - Both `lhs.document` and `rhs.document` point to the **same object instance**
   - The object has **already been mutated** by the time comparison happens
   - So `lhs.document.text == rhs.document.text` is **always true**

4. Because the views compare as "equal", SwiftUI **skips body re-evaluation**

5. `onChange(of: document.text)` **only fires during body evaluation** — if body doesn't evaluate, onChange doesn't fire

6. `handleTextChange()` is never called → auto-save never triggers

### Data Flow (Broken)

```
User types
    ↓
SyntaxTextView.textDidChange()
    ↓
parent.text = newText (binding setter)
    ↓
document.updateText(newText)
    ↓
document.text = newText  ✓ (text IS updated)
    ↓
SwiftUI detects @Observable change
    ↓
SwiftUI checks Equatable... lhs.document.text == rhs.document.text? YES (same object!)
    ↓
SwiftUI skips body re-evaluation
    ↓
onChange(of: document.text) NEVER FIRES  ✗
    ↓
handleTextChange() NEVER CALLED  ✗
    ↓
Auto-save NEVER TRIGGERS  ✗
```

## The Fix

### Option A: Remove `.equatable()` (Recommended)

Remove the `.equatable()` modifier from DocumentEditorView. This allows SwiftUI's normal observation system to handle updates:

```swift
// In ContentView body:
ForEach(documentManager.openDocuments) { document in
    DocumentEditorView(document: document, isSelected: document.id == documentManager.selectedDocumentId)
        // .equatable()  <-- REMOVE THIS LINE
        .opacity(document.id == documentManager.selectedDocumentId ? 1 : 0)
        .zIndex(document.id == documentManager.selectedDocumentId ? 1 : 0)
        .allowsHitTesting(document.id == documentManager.selectedDocumentId)
}
```

Also remove the `Equatable` conformance from `DocumentEditorView`:

```swift
// Change this:
struct DocumentEditorView: View, Equatable {

// To this:
struct DocumentEditorView: View {
```

And remove the `static func ==` implementation entirely.

### Option B: Fix the Equatable implementation

If you need Equatable for performance, don't compare reference type properties:

```swift
static func == (lhs: DocumentEditorView, rhs: DocumentEditorView) -> Bool {
    // Only compare value types and the document ID
    // Don't compare document properties - they're the same object!
    lhs.isSelected == rhs.isSelected &&
    lhs.document.id == rhs.document.id
    // Remove all document.text, document.hasUnsavedChanges, etc. comparisons
}
```

But this defeats the purpose of Equatable for this use case.

### Why the working version works

The "working" version at commit 230a338 has the **same bug** in the code. However:
- It loads documents **synchronously** (blocking the UI)
- This might affect timing in subtle ways
- Or the bug was always present but not noticed

The safest fix is Option A — remove `.equatable()` entirely.

## Code Changes Required

### File: `markjason/markjason/App/ContentView.swift`

**Change 1**: Remove `.equatable()` from ForEach (around line 31)

```swift
// BEFORE:
ForEach(documentManager.openDocuments) { document in
    DocumentEditorView(document: document, isSelected: document.id == documentManager.selectedDocumentId)
        .equatable()
        .opacity(document.id == documentManager.selectedDocumentId ? 1 : 0)

// AFTER:
ForEach(documentManager.openDocuments) { document in
    DocumentEditorView(document: document, isSelected: document.id == documentManager.selectedDocumentId)
        .opacity(document.id == documentManager.selectedDocumentId ? 1 : 0)
```

**Change 2**: Remove Equatable conformance from DocumentEditorView (around line 165)

```swift
// BEFORE:
struct DocumentEditorView: View, Equatable {
    @ObservedObject var document: OpenDocument
    let isSelected: Bool
    // ...
    
    static func == (lhs: DocumentEditorView, rhs: DocumentEditorView) -> Bool {
        lhs.isSelected == rhs.isSelected &&
        lhs.document.id == rhs.document.id &&
        lhs.document.text == rhs.document.text &&
        lhs.document.isRenderMode == rhs.document.isRenderMode &&
        lhs.document.url == rhs.document.url &&
        lhs.document.hasUnsavedChanges == rhs.document.hasUnsavedChanges &&
        lhs.document.suggestEnvExtension == rhs.document.suggestEnvExtension &&
        lhs.document.needsRenamePrompt == rhs.document.needsRenamePrompt
    }

// AFTER:
struct DocumentEditorView: View {
    @ObservedObject var document: OpenDocument
    let isSelected: Bool
    // ...
    
    // DELETE the entire static func == implementation
```

## Fix Applied ✓

The fix has been applied to `markjason/markjason/App/ContentView.swift`:
- Removed `.equatable()` modifier from DocumentEditorView in ForEach (line 31)
- Removed `Equatable` conformance from `struct DocumentEditorView`
- Build verified: **BUILD SUCCEEDED**

## Verification

After applying the fix:
1. Open a file in markjason
2. Type some text
3. Wait for debounce interval (~0.5-1 second)
4. Verify "Saved" indicator appears
5. Check file on disk to confirm changes persisted

## Additional Notes

### Why `.equatable()` was added

The original intent was likely performance optimization — preventing unnecessary re-renders when switching tabs while keeping all document views alive in memory. However, this optimization breaks when the Equatable implementation compares mutable reference type properties.

### Alternative performance optimization

If render performance is a concern, consider:
1. Using `@StateObject` instead of `@ObservedObject` for document ownership
2. Using `.id(document.id)` instead of keeping all views alive (simpler, slightly more overhead on tab switch)
3. Moving text editing to a separate component that doesn't need Equatable
