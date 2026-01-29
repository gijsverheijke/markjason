# Auto-Save Bug Investigation

## Claude Code Research Findings

### Bug 1: Turning ON doesn't immediately save

**Root Cause Identified:** When user toggles auto-save ON, no immediate save is triggered.

**Code Path Analysis:**

1. User clicks `AutoSaveIndicator` → `isEnabled.toggle()` is called
2. This hits the `isEnabled` setter in `AutoSaveService.swift`:

```swift
var isEnabled: Bool {
    get {
        AppSettings.shared.autoSaveEnabled
    }
    set {
        AppSettings.shared.autoSaveEnabled = newValue
        if !newValue {
            state = .disabled
            cancelPendingSave()
        } else {
            state = .saved  // ← ONLY sets state to .saved, doesn't save!
        }
    }
}
```

3. **The bug:** When `newValue = true`, it only sets `state = .saved`. It does NOT:
   - Check if there are unsaved changes
   - Trigger an immediate save
   - Call `saveImmediately()` or `documentDidChange()`

**Why auto-save normally works:** Auto-save only triggers via `documentDidChange()` which is called in `DocumentEditorView.handleTextChange()`:

```swift
private func handleTextChange(_ newText: String) {
    guard !isReloading else { return }
    if let url = document.url {
        autoSaveService.documentDidChange { ... }  // Only here!
    }
}
```

**Result:** If a document has unsaved changes and user enables auto-save:
- The UI shows auto-save is ON (green checkmark)
- But the pending changes are NOT saved
- Changes only save on the NEXT keystroke

---

### Bug 2: Silent failures

**Partial Fix Already Exists:** The save closure in `handleTextChange()` DOES have error handling:

```swift
autoSaveService.documentDidChange { [self] in
    do {
        try newText.write(to: url, atomically: true, encoding: .utf8)
        document.hasUnsavedChanges = false
        // ...
    } catch {
        DispatchQueue.main.async {
            self.saveErrorMessage = "Failed to save..."
            self.showSaveError = true  // Shows alert!
            print("❌ SAVE FAILED: \(error)")
        }
    }
}
```

**But there's a state synchronization bug in `performSave()`:**

```swift
private func performSave() {
    guard let saveAction = saveAction else { return }
    
    state = .saving
    saveAction()  // This can fail!
    
    // After 0.2s, ALWAYS sets state to .saved - even if save failed!
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
        if self?.state == .saving {
            self?.state = .saved  // ← BUG: No error awareness!
        }
    }
}
```

**Problems:**
1. `performSave()` doesn't know if `saveAction()` succeeded or failed
2. State transitions to `.saved` after 0.2s regardless of actual save result
3. The alert shows (NO IT DOESN'T THERE IS NO ALERT WHEN BUG 1 HAPPENS), but the indicator misleadingly shows "saved" (green checkmark)

**Missing feedback scenarios:**
- Disk full → alert shows, but indicator shows ✓ saved
- Permission denied → alert shows, but indicator shows ✓ saved
- File locked → alert shows, but indicator shows ✓ saved

---

### Recommended Fixes

#### Fix for Bug 1: Immediate save on toggle ON

In `AutoSaveService.swift`, modify the `isEnabled` setter:

```swift
var isEnabled: Bool {
    get {
        AppSettings.shared.autoSaveEnabled
    }
    set {
        AppSettings.shared.autoSaveEnabled = newValue
        if !newValue {
            state = .disabled
            cancelPendingSave()
        } else {
            // Check if there's a pending save action with unsaved content
            if saveAction != nil {
                // Trigger immediate save for pending changes
                saveImmediately()
            } else {
                state = .saved
            }
        }
    }
}
```

**Alternative approach:** Add a callback/notification mechanism:
1. When auto-save is toggled ON, post a notification
2. `DocumentEditorView` listens for it and calls save if `hasUnsavedChanges`

```swift
// In AutoSaveService setter:
} else {
    state = .saved
    NotificationCenter.default.post(name: .autoSaveEnabled, object: nil)
}

// In DocumentEditorView:
.onReceive(NotificationCenter.default.publisher(for: .autoSaveEnabled)) { _ in
    if document.hasUnsavedChanges, let url = document.url {
        // Trigger save
        autoSaveService.documentDidChange { ... }
    }
}
```

#### Fix for Bug 2: Error state feedback

**Option A:** Add error state and callback mechanism:

```swift
enum AutoSaveState {
    case saved
    case saving
    case unsaved
    case disabled
    case error(String)  // NEW: Show error in indicator
}

// In AutoSaveService:
func documentDidChange(saveAction: @escaping () -> Result<Void, Error>) {
    // ... debounce logic ...
    self.saveAction = {
        let result = saveAction()
        switch result {
        case .success:
            self.state = .saved
        case .failure(let error):
            self.state = .error(error.localizedDescription)
        }
    }
}
```

**Option B (simpler):** Keep indicator in `.unsaved` state until save confirmed:

```swift
private func performSave() {
    guard let saveAction = saveAction else { return }
    state = .saving
    saveAction()
    // Don't auto-transition to .saved!
    // Let the saveAction closure set state explicitly on success
}

// In handleTextChange:
autoSaveService.documentDidChange { [self] in
    do {
        try newText.write(...)
        autoSaveService.markSaved()  // Explicit success signal
    } catch {
        autoSaveService.markFailed()  // Explicit failure signal
        // Show alert...
    }
}
```

---

### Summary

| Bug | Root Cause | Impact | Fix Complexity |
|-----|-----------|--------|----------------|
| Toggle ON | Setter only sets state, doesn't save | Data loss risk | Low - add `saveImmediately()` call |
| Silent failure | `performSave()` blindly transitions to `.saved` | False confidence | Medium - need state callback mechanism |

Both bugs stem from the same architectural issue: **AutoSaveService doesn't get feedback about save success/failure**. The save action is a fire-and-forget closure.

---

## Architecture Investigation: Close Without Prompt Bug

### What controls hasUnsavedChanges?

**Definition:** `hasUnsavedChanges` is a property on the `OpenDocument` class in `DocumentManager.swift`:

```swift
@Observable
class OpenDocument: Identifiable, ObservableObject {
    // ...
    var hasUnsavedChanges: Bool = false  // Default: false
    var originalText: String
    // ...
}
```

**What sets it to TRUE:**

The `updateText()` method on `OpenDocument`:

```swift
func updateText(_ newText: String) {
    if isLoading {
        isLoading = false
    }
    text = newText
    hasUnsavedChanges = text != originalText  // ← Compares to original
}
```

This is called from editor bindings:
```swift
SyntaxTextView(
    text: Binding(
        get: { document.text },
        set: { document.updateText($0) }  // ← Triggers hasUnsavedChanges update
    ),
    // ...
)
```

**What sets it to FALSE:**

1. **After auto-save** in `handleTextChange()`:
   ```swift
   try newText.write(to: url, atomically: true, encoding: .utf8)
   document.hasUnsavedChanges = false  // ← Reset after save
   document.originalText = newText      // ← Update baseline
   ```

2. **After manual save** in `saveDocument()`:
   ```swift
   try document.text.write(to: url, atomically: true, encoding: .utf8)
   document.hasUnsavedChanges = false
   document.originalText = document.text
   ```

3. **After file reload** in `reloadDocumentFromDisk()`:
   ```swift
   document.text = text
   document.originalText = text
   document.hasUnsavedChanges = false  // ← Reset after reload
   ```

4. **On new file creation** in `confirmFileCreation()`:
   ```swift
   document.hasUnsavedChanges = false
   document.originalText = initialContent
   ```

### What does closeDocument check?

The `closeDocument(id:)` method in `DocumentManager.swift`:

```swift
func closeDocument(id: UUID) {
    guard let index = openDocuments.firstIndex(where: { $0.id == id }) else { return }

    let document = openDocuments[index]
    
    // Check if we need to warn about unsaved changes
    // Only warn if: auto-save is OFF AND document has unsaved changes
    if !AppSettings.shared.autoSaveEnabled && document.hasUnsavedChanges {
        // Show the unsaved changes dialog
        unsavedChangesState.documentId = id
        unsavedChangesState.documentName = document.displayName
        unsavedChangesState.isPresented = true
        return
    }

    // Safe to close - either auto-save is on, or no unsaved changes
    forceCloseDocument(id: id)
}
```

**The condition decoded:**
```
if !autoSaveEnabled && hasUnsavedChanges
     │                    │
     │                    └─ Document has pending changes
     └─ Auto-save is DISABLED
```

This translates to: **Only warn the user if BOTH conditions are true:**
- Auto-save is OFF
- Document has unsaved changes

**The implicit assumption:** If auto-save is ON, changes will be automatically saved, so no warning is needed.

### Where is the disconnect?

**🔴 ROOT CAUSE: Race Condition Between Close and Debounced Auto-Save**

The bug occurs because:

1. **Auto-save is debounced** (default ~500ms delay in `Constants.autoSaveDebounceInterval`)
2. **Close check happens instantly** when user clicks X
3. **The logic assumes auto-save = saved**, but auto-save may be *pending*

**The bug timeline:**

```
T=0ms    User types something
         → document.updateText() called
         → hasUnsavedChanges = true
         → autoSaveService.documentDidChange() schedules debounced save

T=100ms  User clicks close button
         → closeDocument() called
         → Checks: if !autoSaveEnabled && hasUnsavedChanges
         → autoSaveEnabled is TRUE (default)
         → Condition is FALSE (because !TRUE = FALSE)
         → SKIPS the warning dialog entirely!
         → Calls forceCloseDocument()
         → Document closes with unsaved changes!

T=500ms  Debounced save would have fired... but document is gone
```

**The logic flaw:**

```swift
// CURRENT (BUGGY):
if !AppSettings.shared.autoSaveEnabled && document.hasUnsavedChanges {
    // Show warning
}
// Falls through to forceCloseDocument() if auto-save is ON

// WHAT IT SHOULD BE:
if document.hasUnsavedChanges {
    if AppSettings.shared.autoSaveEnabled {
        // Auto-save is ON but changes are pending
        // FORCE IMMEDIATE SAVE before closing
        saveDocument(id: id)  // Synchronous save
    }
    // Still show warning if hasUnsavedChanges is true AFTER attempted save
    if document.hasUnsavedChanges {
        // Show warning
        return
    }
}
```

**Secondary Issue: No Sync Between AutoSaveService State and Document State**

The `AutoSaveService` tracks its own `state` (`.unsaved`, `.saving`, `.saved`) but `closeDocument()` doesn't check it:

```swift
// AutoSaveService has:
var state: AutoSaveState = .saved  // Could be .unsaved or .saving!

// But closeDocument() only checks:
document.hasUnsavedChanges  // AND relies on autoSaveEnabled flag
```

If auto-save is enabled and has scheduled but not yet executed a save, `autoSaveService.state` would be `.unsaved` or `.saving`, but `closeDocument()` doesn't know this.

### Summary: Three-Part Failure

| Component | What It Knows | What It Should Do |
|-----------|--------------|-------------------|
| `OpenDocument.hasUnsavedChanges` | Whether text differs from saved original | ✅ Correct |
| `AutoSaveService.state` | Whether a save is pending/in-progress | ⚠️ Isolated - not consulted on close |
| `closeDocument()` | Only checks `autoSaveEnabled` flag | ❌ Should check actual save state |

### Recommended Fix

**Option A: Force immediate save on close (simplest)**

```swift
func closeDocument(id: UUID) {
    guard let index = openDocuments.firstIndex(where: { $0.id == id }) else { return }
    let document = openDocuments[index]
    
    // If document has unsaved changes, handle it
    if document.hasUnsavedChanges {
        if AppSettings.shared.autoSaveEnabled && document.url != nil {
            // Auto-save is ON - force immediate save
            saveDocument(id: id)  // This sets hasUnsavedChanges = false on success
        }
        
        // Re-check after save attempt (may have failed, or document has no URL)
        if document.hasUnsavedChanges {
            // Show warning dialog
            unsavedChangesState.documentId = id
            unsavedChangesState.documentName = document.displayName
            unsavedChangesState.isPresented = true
            return
        }
    }
    
    // Safe to close
    forceCloseDocument(id: id)
}
```

**Option B: Check AutoSaveService state (more complex)**

Would require passing the `AutoSaveService` instance from `DocumentEditorView` to `DocumentManager`, or using a global registry.

---

## Architecture Investigation: False Checkmark Bug

**Critical Bug:** The auto-save indicator shows a checkmark (saved) when the file is NOT actually saved.

### What controls the indicator?

The `AutoSaveIndicator` in `Views/Components/AutoSaveIndicator.swift` displays state based on:

```swift
struct AutoSaveIndicator: View {
    let state: AutoSaveState  // ← Passed in from parent
    @Binding var isEnabled: Bool

    private var effectiveState: AutoSaveState {
        isEnabled ? state : .disabled  // Shows .disabled when auto-save is OFF
    }
```

The indicator is rendered in `ContentView.swift` (line 495):

```swift
AutoSaveIndicator(state: autoSaveService.state, isEnabled: $bindableAutoSave.isEnabled)
```

**Key insight:** The indicator reads from `autoSaveService.state`, NOT from `document.hasUnsavedChanges`.

### Where is state set to .saved?

Found 5 places in `AutoSaveService.swift` that set `state = .saved`:

| Line | Location | Trigger |
|------|----------|---------|
| 38 | `var state: AutoSaveState = .saved` | Initial value |
| 57 | `isEnabled` setter | When auto-save toggled ON and `saveAction == nil` |
| 70 | `init()` | If `autoSaveEnabled` is true at startup |
| 96 | `markSaved()` | Called explicitly after successful save |
| 110 | `cancelPendingSave(resetState: true)` | External reset (e.g., after file reload) |

### Is it derived from document truth?

**NO!** This is the root cause of the bug.

The `AutoSaveService.state` is **independently managed** and can diverge from `document.hasUnsavedChanges`:

```swift
// TWO SEPARATE SOURCES OF TRUTH:
document.hasUnsavedChanges  // ← The ACTUAL state of the document
autoSaveService.state       // ← A PARALLEL tracking that can get out of sync
```

**🔴 THE BUG: Line 57 in `isEnabled` setter**

```swift
var isEnabled: Bool {
    set {
        AppSettings.shared.autoSaveEnabled = newValue
        if !newValue {
            state = .disabled
            cancelPendingSave()
        } else {
            // Bug 1 fix: If there's a pending save action...
            if saveAction != nil {
                saveImmediately()
            } else {
                state = .saved  // ← 🔴 BUG: Blindly sets .saved!
            }
        }
    }
}
```

**Why `saveAction == nil` when there ARE unsaved changes:**

Look at `documentDidChange()`:

```swift
func documentDidChange(saveAction: @escaping () -> Void) {
    guard isEnabled else { return }  // ← GUARD: Returns early if disabled!
    
    self.saveAction = saveAction  // Only set if enabled
    state = .unsaved
    // ...
}
```

**The bug scenario:**

1. User opens a file with auto-save **DISABLED**
2. User types something (document now has unsaved changes)
3. `handleTextChange()` calls `autoSaveService.documentDidChange(...)`
4. **But `isEnabled` is false, so the guard returns early**
5. `saveAction` is **NEVER SET** (remains `nil`)
6. User enables auto-save
7. In the setter: `saveAction == nil` → goes to `else` branch
8. **`state = .saved` even though `document.hasUnsavedChanges == true`!**
9. **CHECKMARK APPEARS FALSELY** ✓

### The architectural fix needed:

**The Problem:** `AutoSaveService` has no knowledge of the document's actual state. It only knows about save actions that were scheduled through it.

**Correct Design Principle:**
```swift
// The checkmark should be DERIVED from document truth:
showCheckmark = (document.hasUnsavedChanges == false)

// NOT from an independent state machine:
showCheckmark = (autoSaveService.state == .saved)  // ❌ WRONG
```

**Fix Options:**

**Option A: Make indicator read document state directly (Architectural Fix)**

```swift
// In ContentView, instead of:
AutoSaveIndicator(state: autoSaveService.state, isEnabled: ...)

// Use:
AutoSaveIndicator(
    state: document.hasUnsavedChanges ? .unsaved : .saved,
    isEnabled: ...
)
```

This makes the indicator show truth from the document, not from AutoSaveService's potentially-stale state.

**Option B: Fix the `isEnabled` setter to check document state**

The setter needs access to document state. Since `AutoSaveService` doesn't own the document, use a callback:

```swift
class AutoSaveService {
    var checkUnsavedChanges: (() -> Bool)?  // Callback to check document
    
    var isEnabled: Bool {
        set {
            // ...
            } else {
                // When enabling, check if document actually has unsaved changes
                if checkUnsavedChanges?() == true || saveAction != nil {
                    saveImmediately()
                } else {
                    state = .saved
                }
            }
        }
    }
}
```

**Option C: Post notification when enabling, let view handle it (Current partial fix)**

The current code attempts this with:
```swift
if saveAction != nil {
    saveImmediately()
```

But `saveAction` is only set when auto-save is already enabled. The fix should trigger a save based on `document.hasUnsavedChanges`, not `saveAction`.

### Recommended Implementation: Option A

**Why Option A is best:**
1. Single source of truth (document owns the state)
2. No sync issues possible
3. Simpler mental model
4. AutoSaveService only manages timing/debouncing, not display state

**Implementation:**

In `ContentView.swift`, change line 495 from:
```swift
AutoSaveIndicator(state: autoSaveService.state, isEnabled: $bindableAutoSave.isEnabled)
```

To:
```swift
AutoSaveIndicator(
    state: deriveAutoSaveState(document: document, service: autoSaveService),
    isEnabled: $bindableAutoSave.isEnabled
)

// Helper function:
private func deriveAutoSaveState(document: OpenDocument, service: AutoSaveService) -> AutoSaveState {
    if service.state == .saving {
        return .saving  // Show spinner when actively saving
    }
    return document.hasUnsavedChanges ? .unsaved : .saved
}
```

This ensures:
- Checkmark only shows when `document.hasUnsavedChanges == false`
- Spinner shows during active save
- Cannot show checkmark with unsaved changes (logically impossible)

**Note:** Keep AutoSaveService's internal state for debounce logic, but don't use it for display.
