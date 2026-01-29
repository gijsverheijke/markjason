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
