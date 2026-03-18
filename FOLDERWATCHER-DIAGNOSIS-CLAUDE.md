# FolderWatcher Bug Diagnosis

**Branch:** `feat/show-hidden-files`
**Symptom:** Open a folder in the sidebar, start editing any file → folder watcher stops producing refreshes on external changes.

---

## Code Paths Read

- `Services/FolderWatcherService.swift`
- `Services/FileWatcherService.swift`
- `Services/AutoSaveService.swift`
- `ViewModels/FileTreeController.swift`
- `ViewModels/DocumentManager.swift`
- `App/ContentView.swift` (full)
- `Views/Sidebar/FileBrowserView.swift`
- `App/MarkjasonApp.swift`
- `App/AppDelegate.swift`

---

## Architecture Summary (Relevant Parts)

```
MarkjasonApp
  └── Window (single, not WindowGroup → only ONE ContentView ever exists)
        └── ContentView
              @State var fileTreeController = FileTreeController()
              @State var documentManager = DocumentManager.shared

FileTreeController.init()
  → FileTreeController.shared = self        (static var, strong ref)
  → setupFolderWatcher()                   (wires FolderWatcherService callbacks)

FileTreeController.openFolder(url)
  → FolderWatcherService.shared.startWatching(url)   (starts DispatchSource)
  → setupFolderWatcher()                              (re-wires callbacks after startWatching clears them)
```

`FolderWatcherService` is a singleton, always on `.main` queue.
`FileWatcherService` is a separate singleton, also always on `.main` queue.
They share **no state** — different objects, different fd variables.

---

## What Happens When Editing Begins

1. User types → `document.text` changes → `onChange(of: document.text)` → `handleTextChange(newValue)` → `autoSaveService.documentDidChange { saveAction }`
2. After debounce (2s by default per `Constants.autoSaveDebounceInterval`): `newText.write(to: url, atomically: true, encoding: .utf8)`
3. `atomically: true` = Foundation creates a temp file (e.g., `.CF1A2B3C`) in the **same directory** as the target, writes to it, then calls `rename(tmp, target)` to atomically replace the file.
4. This in-directory rename causes kqueue to fire `NOTE_WRITE` on the **directory fd** held by `FolderWatcherService`.
5. Separately, the rename fires `NOTE_RENAME` on the **document file's fd** held by `FileWatcherService`.

These two fd's belong to different objects and have **no interference path** between them.

---

## Root Cause #1 (PRIMARY HYPOTHESIS): False "directory gone" detection in `handleEvent()`

### The problematic code path

`FolderWatcherService.handleEvent()` has this branch:

```swift
if flags.contains(.delete) || flags.contains(.rename) {
    if let url = activeURL, !FileManager.default.fileExists(atPath: url.path) {
        logger.info("handleEvent: directory gone at \(url.path, privacy: .public)")
        let callback = onDirectoryGone
        stopWatching()    // ← CLEARS BOTH SOURCE AND CALLBACKS
        callback?()
        return
    }
    logger.info("handleEvent: delete/rename flag but directory still exists, treating as content change")
}
scheduleChange()
```

And `stopWatching()`:

```swift
func stopWatching() {
    ...
    activeSource?.cancel()
    activeSource = nil
    activeURL = nil
    activeFileDescriptor = -1
    onDirectoryChanged = nil   // ← PERMANENTLY CLEARED
    onDirectoryGone = nil      // ← PERMANENTLY CLEARED
}
```

After `stopWatching()`, the callbacks are nil. The source is cancelled. **The watcher is dead.** There is no automatic recovery — callbacks are only re-set by `setupFolderWatcher()`, which is only called from `FileTreeController.init()` or `FileTreeController.openFolder()`.

### When would `NOTE_DELETE` or `NOTE_RENAME` fire on the directory fd during editing?

According to the code comment:
```swift
// .delete/.rename can fire when files INSIDE the directory are trashed/moved
// (Finder uses renameat to move files to .Trash)
```

The developers already observed this happening. macOS kqueue fires `NOTE_RENAME` (and sometimes `NOTE_DELETE`) on the **parent directory fd** when:
- A file inside is moved to Trash via `renameat()`
- A file inside is renamed cross-directory

The atomic save does an **in-directory** rename (`rename(tmp, original)`). By strict POSIX kqueue semantics, this should only fire `NOTE_WRITE` on the directory fd. But macOS has a history of firing additional flags (`NOTE_RENAME`, `NOTE_DELETE`) for in-directory renames too, depending on the macOS/APFS version.

**If macOS fires `NOTE_RENAME` or `NOTE_DELETE` on the directory fd during the atomic save**, the code checks `FileManager.default.fileExists(atPath: activeURL.path)`. The folder exists, so it returns `true`, and the code falls through to `scheduleChange()`. This case is handled correctly.

**BUT**: there is a specific scenario where `fileExists` could return `false` even though the folder exists:

- The app is sandboxed and the folder was opened via `NSOpenPanel` (security-scoped bookmark)
- `FileTreeController` called `url.startAccessingSecurityScopedResource()` and holds the scope open
- `FolderWatcherService.handleEvent()` calls `FileManager.default.fileExists(atPath: url.path)` — but if the path in `activeURL` is **stale** (e.g., the URL was derived from a security-scoped bookmark that has been invalidated, or the folder path contains a symlink component that was resolved differently), `fileExists` returns `false`
- `stopWatching()` is called → watcher permanently dead

This is the most likely trigger for the "when editing begins" symptom: the first auto-save causes the atomic rename, which fires a kqueue event on the directory fd that triggers the false-positive path.

---

## Root Cause #2 (SECONDARY HYPOTHESIS): DispatchSource coalescing causes `.rename` to appear alongside `.write`

kqueue events can be **coalesced** when multiple events fire before the handler runs. `DispatchSourceFileSystemObject.data` returns the OR of all pending flags.

Timeline:
1. Temp file created in watched directory → `NOTE_WRITE` fires, enqueued on main
2. `rename(tmp, original)` → `NOTE_WRITE` fires again, coalesced into pending event
3. Possibly `NOTE_RENAME` fires (macOS-specific behavior) → also coalesced
4. DispatchSource handler runs: `data` = `write | rename`

If `data` contains `.rename`, `handleEvent()` enters the guard branch. If `fileExists` returns false at this moment for any reason, the watcher stops.

---

## Root Cause #3 (LESS LIKELY): Timing window between `startWatching` and `setupFolderWatcher`

`startWatching()` calls `stopWatching()` internally, which **clears `onDirectoryChanged` and `onDirectoryGone`**. The callbacks are only restored by the `setupFolderWatcher()` call that follows in `openFolder()`.

If anything triggers `startWatching()` on `FolderWatcherService` **without** a subsequent `setupFolderWatcher()` — even briefly — the callbacks would be nil.

Currently only `FileTreeController.openFolder()` calls `startWatching()`, and it always calls `setupFolderWatcher()` immediately after. So this path appears safe. **However**, if a future code path calls `startWatching()` directly, the watcher would silently stop working (source active but no callbacks).

---

## What the os_log Would Reveal

The `os_log` statements in `FolderWatcherService` are placed correctly. To diagnose:

**In Console.app**, filter for subsystem `com.markjason`, category `FolderWatcher`.

**Expected log sequence** (working correctly):
```
startWatching: /Users/.../MyFolder
handleEvent: flags=4 write=true delete=false rename=false ...    ← auto-save
scheduleChange: firing debounced refresh
handleEvent: flags=4 write=true delete=false rename=false ...    ← external change
scheduleChange: firing debounced refresh
```

**Log sequence that confirms Root Cause #1/#2**:
```
startWatching: /Users/.../MyFolder
handleEvent: flags=... write=true rename=true ...                 ← NOTE: rename=true during auto-save
handleEvent: directory gone at /Users/.../MyFolder               ← FALSE POSITIVE
stopWatching                                                      ← BUG TRIGGERED
```
*After this, no more `handleEvent:` or `scheduleChange:` entries appear.*

**Log sequence that confirms something else is calling `stopWatching`**:
```
startWatching: /Users/.../MyFolder
stopWatching                                                      ← appears without a preceding directory-gone log
```
*This would indicate `FileTreeController.closeFolder()` or `deinit` is being called — but given the single-window `Window` scene and stable `@State`, this is unlikely.*

---

## Design Flaw (Independent of Root Cause)

`stopWatching()` clearing callbacks is fragile. There is an invariant that must hold:

> **Every call to `startWatching()` must be paired with a call to `setupFolderWatcher()`.**

Currently this is maintained by `openFolder()`. But `stopWatching()` is also called internally from `handleEvent()` on revoke/gone events — and the callback cleanup there is intentional to prevent stale owners from receiving events after the directory is gone.

The problem is that the same `stopWatching()` that is used for **cleanup** is also triggered on potential **false positives**. If the false positive fires (wrongly detecting the folder as gone), the callbacks are cleared and the watcher never recovers — unless the user explicitly re-opens the folder.

---

## Proposed Fix Plan

### Fix 1: Make `handleEvent()` resilient to transient `fileExists` failures

The current code permanently kills the watcher on first `fileExists` failure. Add a retry before treating the directory as gone:

```swift
if flags.contains(.delete) || flags.contains(.rename) {
    if let url = activeURL, !FileManager.default.fileExists(atPath: url.path) {
        // Retry once — APFS/kqueue timing can cause a brief false negative
        let stillExists = FileManager.default.fileExists(atPath: url.path)
        if !stillExists {
            logger.info("handleEvent: directory gone at \(url.path, privacy: .public)")
            let callback = onDirectoryGone
            stopWatching()
            callback?()
            return
        }
        logger.info("handleEvent: transient fileExists=false, directory still there, treating as content change")
    }
}
```

Or, even simpler, double-check using `isDirectory`:

```swift
var isDir: ObjCBool = false
let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir)
if !exists || !isDir.boolValue {
    // truly gone or replaced by a non-directory
    ...stopWatching()...
}
```

### Fix 2: Don't clear callbacks in `stopWatching()`

Separate "cancel the source" from "clear the callbacks". The callbacks should only be cleared when the watcher is intentionally shut down (folder closed by user), not on every `stopWatching()` call:

```swift
func stopWatching(clearCallbacks: Bool = false) {
    logger.info("stopWatching clearCallbacks=\(clearCallbacks)")
    debounceWorkItem?.cancel()
    debounceWorkItem = nil
    activeSource?.cancel()
    activeSource = nil
    activeURL = nil
    activeFileDescriptor = -1
    if clearCallbacks {
        onDirectoryChanged = nil
        onDirectoryGone = nil
    }
}
```

Then in `handleEvent()` for revoke/gone: `stopWatching(clearCallbacks: true)`.
In `FileTreeController.closeFolder()`: `FolderWatcherService.shared.stopWatching(clearCallbacks: true)`.
In `startWatching()`: the internal `stopWatching()` call doesn't need to clear callbacks (they'll be immediately overwritten by `setupFolderWatcher()` anyway).

This makes the invariant explicit and reduces fragility.

### Fix 3: Add `startWatching()` caller for `setupFolderWatcher`

As a defensive measure, call `setupFolderWatcher()` inside `FileTreeController.openFolder()` **before** `startWatching()` as well, so callbacks are always set regardless of call order:

```swift
func openFolder(_ url: URL) {
    ...
    setupFolderWatcher()                               // ensure callbacks set before start
    FolderWatcherService.shared.startWatching(url: url)
    // setupFolderWatcher() already called above; repeat only needed if startWatching clears them
    // (with Fix 2 applied, this second call becomes unnecessary)
    ...
}
```

### Fix 4: Add a `startWatching` call site guard (defensive)

Inside `startWatching()`, after creating and resuming the source, assert that callbacks are set. This will surface the invariant violation during development:

```swift
func startWatching(url: URL) {
    ...
    source.resume()
    // Callbacks must be set by caller after startWatching()
    // (they were cleared by stopWatching() above)
    assert(onDirectoryChanged != nil || onDirectoryGone != nil,
           "startWatching: caller must call setupFolderWatcher() after this")
}
```

---

## Investigation Steps (To Confirm Root Cause Before Fixing)

1. **Run Console.app** while reproducing the bug. Filter: subsystem=`com.markjason`, category=`FolderWatcher`. Look for `stopWatching` appearing after `startWatching` WITHOUT a subsequent `startWatching`.

2. **Check which flags trigger the false positive**: If the logs show `handleEvent: flags=... rename=true` when only editing (not moving files to Trash), that confirms macOS is firing `NOTE_RENAME` on the directory fd during atomic saves.

3. **Check if `fileExists` returns false**: Add a temporary log inside the `if let url = activeURL, !fileExists` branch:
   ```swift
   logger.info("handleEvent: fileExists=\(FileManager.default.fileExists(atPath: url.path)) for \(url.path)")
   ```

4. **Test with non-atomic write**: Temporarily change the auto-save to `atomically: false` and see if the bug disappears. If yes, the atomic rename is the trigger.

5. **Check security-scoped URL path vs. fd path**: Log `url.path` inside `startWatching()` and inside `handleEvent()`'s `fileExists` check to verify the path hasn't drifted.

---

## Summary

| | Root Cause |
|---|---|
| **Most likely** | `handleEvent()` fires with `NOTE_RENAME` or `NOTE_DELETE` on the directory fd during atomic auto-save; `fileExists(atPath:)` returns false for the watched folder (sandbox/path/timing issue); `stopWatching()` permanently kills both source and callbacks. |
| **Secondary** | Same trigger but via kqueue event coalescing delivering `NOTE_WRITE \| NOTE_RENAME` together. |
| **Code smell (independent)** | `stopWatching()` clearing callbacks is a fragile design — any unexpected call kills the watcher permanently with no recovery path unless `openFolder()` is called again. |
| **Confirmed safe** | `FileWatcherService` and `FolderWatcherService` are fully independent; no fd reuse between them; no second `FileTreeController` instance (single `Window` scene); `@State` on `FileTreeController` is stable. |

The highest-confidence fix is **Fix 2** (stop clearing callbacks unconditionally in `stopWatching()`), combined with **Fix 1** (add a retry/double-check before treating directory as gone). Fix 2 alone would make the watcher resilient to whatever is triggering the false-positive `stopWatching()` call.
