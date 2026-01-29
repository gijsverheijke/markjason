# Unsaved Changes Dialog - Bug Diagnosis

## Summary

The unsaved changes warning dialog never appears when closing a document with auto-save OFF because `AppSettings.shared.autoSaveEnabled` is out of sync with the actual auto-save state controlled by `AutoSaveService`.

---

## Intended Flow

1. User clicks close tab → `DocumentTab.onClose()` → `DocumentManager.closeDocument(id:)`
2. `closeDocument()` checks: `!AppSettings.shared.autoSaveEnabled && document.hasUnsavedChanges`
3. If auto-save is OFF **AND** document has unsaved changes → show dialog
4. User chooses Save/Don't Save/Cancel

---

## What Actually Happens

1. User opens app → `AppSettings.shared.autoSaveEnabled` is initialized to `true` (from UserDefaults)
2. User toggles auto-save OFF via the indicator → `AutoSaveService.isEnabled` is set to `false`
3. `AutoSaveService.isEnabled` writes `false` to UserDefaults
4. **BUT** `AppSettings.shared.autoSaveEnabled` is **never updated** - it's still `true`!
5. User edits document → `hasUnsavedChanges = true` (auto-save didn't run)
6. User closes tab → `closeDocument()` checks `!AppSettings.shared.autoSaveEnabled`
7. `!true = false` → condition is `false && true = false`
8. Dialog is **never shown**, document closes with unsaved changes!

---

## Root Cause: State Desynchronization

### Two Separate Properties, Same UserDefaults Key

**AutoSaveService** (per-document instance):
```swift
var isEnabled: Bool {
    didSet {
        UserDefaults.standard.set(isEnabled, forKey: Constants.UserDefaultsKey.autoSaveEnabled)
        // ...
    }
}

init(...) {
    self.isEnabled = UserDefaults.standard.object(forKey: Constants.UserDefaultsKey.autoSaveEnabled) as? Bool ?? true
}
```

**AppSettings** (singleton):
```swift
var autoSaveEnabled: Bool {
    didSet {
        UserDefaults.standard.set(autoSaveEnabled, forKey: "autoSaveEnabled")
    }
}

private init() {
    self.autoSaveEnabled = UserDefaults.standard.object(forKey: "autoSaveEnabled") as? Bool ?? true
}
```

### The Problem

1. Both properties read from the **same** UserDefaults key (`"autoSaveEnabled"`)
2. Both properties write to the **same** key on `didSet`
3. **Neither observes UserDefaults changes** made by the other!
4. `AppSettings.autoSaveEnabled` is only read once during `init()` - never updated after

### State Flow Diagram

```
User toggles auto-save via indicator
        ↓
AutoSaveService.isEnabled = false
        ↓
UserDefaults["autoSaveEnabled"] = false  ← Written correctly!
        ↓
AppSettings.autoSaveEnabled = true       ← STALE! Never updated!
        ↓
closeDocument() reads AppSettings.shared.autoSaveEnabled
        ↓
Returns true (should be false)
        ↓
Dialog condition fails, document closes silently
```

---

## Why This Is The Second Failed Implementation

The first implementation likely tried to use `AppSettings.shared.autoSaveEnabled` directly. The bug wasn't in the dialog logic itself, but in the **state management** that feeds into it.

---

## Proposed Fix Options

### Option A: Make AutoSaveService Use AppSettings (Recommended)

Remove `isEnabled` from `AutoSaveService` and use `AppSettings.shared.autoSaveEnabled` directly:

```swift
// AutoSaveService.swift
func documentDidChange(saveAction: @escaping () -> Void) {
    guard AppSettings.shared.autoSaveEnabled else { return }  // Use AppSettings!
    // ...
}
```

And in `AutoSaveIndicator`:
```swift
AutoSaveIndicator(
    state: autoSaveService.state, 
    isEnabled: $appSettings.autoSaveEnabled  // Bind to AppSettings
)
```

**Pros:** Single source of truth
**Cons:** Requires passing AppSettings or using EnvironmentObject

### Option B: Observe UserDefaults Changes in AppSettings

Make `AppSettings.autoSaveEnabled` observe UserDefaults changes:

```swift
private init() {
    // Initial read
    self.autoSaveEnabled = UserDefaults.standard.object(forKey: "autoSaveEnabled") as? Bool ?? true
    
    // Observe changes from other sources
    NotificationCenter.default.addObserver(
        self,
        selector: #selector(userDefaultsDidChange),
        name: UserDefaults.didChangeNotification,
        object: nil
    )
}

@objc private func userDefaultsDidChange() {
    let newValue = UserDefaults.standard.object(forKey: "autoSaveEnabled") as? Bool ?? true
    if autoSaveEnabled != newValue {
        autoSaveEnabled = newValue
    }
}
```

**Pros:** Minimal changes
**Cons:** Notification-based, might fire too often

### Option C: Have DocumentManager Check AutoSaveService State

Pass the current auto-save state when closing:

```swift
// DocumentTab calls this differently
onClose: {
    documentManager.closeDocument(id: doc.id, autoSaveEnabled: autoSaveService.isEnabled)
}
```

**Pros:** Direct, no global state issues
**Cons:** API change, doesn't fix the fundamental desync

---

## Recommended Fix: Option A

**Single source of truth** for the auto-save setting. `AppSettings.shared.autoSaveEnabled` should be the canonical source, and `AutoSaveService` should read from it.

### Changes Required:

1. **AutoSaveService.swift** - Remove `isEnabled` property, use `AppSettings.shared.autoSaveEnabled`:
   ```swift
   var isEnabled: Bool { AppSettings.shared.autoSaveEnabled }
   ```

2. **AutoSaveIndicator** - Bind to `AppSettings.shared.autoSaveEnabled`

3. **DocumentEditorView** - Pass `appSettings` binding to indicator

This ensures `closeDocument()` and `AutoSaveService` always see the same value.

---

## Files Affected

- `Services/AutoSaveService.swift` - Primary fix location
- `Views/Components/AutoSaveIndicator.swift` - Binding update
- `Views/Components/DocumentEditorView` (in ContentView.swift) - Pass correct binding
- `Models/Settings/AppSettings.swift` - May need to add `@Bindable` support

---

## Testing the Fix

1. Open a document
2. Turn OFF auto-save via the indicator
3. Make changes to the document
4. Try to close the tab
5. **Expected:** Unsaved changes dialog appears
6. **Current:** Document closes silently (bug)
