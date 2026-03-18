# FolderWatcher Diagnosis

## Scope Reviewed

I traced the actual code paths through:

- `markjason/markjason/Services/FolderWatcherService.swift`
- `markjason/markjason/ViewModels/FileTreeController.swift`
- `markjason/markjason/App/ContentView.swift`
- `markjason/markjason/ViewModels/DocumentManager.swift`
- `markjason/markjason/Services/FileWatcherService.swift`
- `markjason/markjason/Views/Editor/SyntaxTextView.swift`

I also checked the recent `os_log` output for the `FolderWatcher` subsystem and ran two local harnesses against the built `markjason` module:

1. `FileTreeController + DocumentManager + FolderWatcherService` without SwiftUI UI interaction
2. A hosted `ContentView` in `NSHostingView` to see whether normal SwiftUI ownership recreates the folder controller during document open/edit flow

## Actual Code Path

### Folder open path

1. `FileTreeController.openFolder(_:)` sets `currentFolderURL`, loads the folder, then starts the singleton watcher with `FolderWatcherService.shared.startWatching(url:)`, then rebinds callbacks with `setupFolderWatcher()`. See `FileTreeController.swift:110-133`.
2. `FolderWatcherService.startWatching(url:)` always begins by calling `stopWatching()`, then opens the directory fd with `O_EVTONLY`, creates a `DispatchSourceFileSystemObject`, and resumes it. See `FolderWatcherService.swift:29-58`.
3. `FolderWatcherService.stopWatching()` cancels the source and also clears both callbacks (`onDirectoryChanged` / `onDirectoryGone`). See `FolderWatcherService.swift:60-71`.

### Document open / edit path

1. `DocumentManager.openDocument(at:)` appends the document, selects it, loads it in the background, updates file tracking, and may start the active-file watcher when the load completes. See `DocumentManager.swift:43-106`.
2. `ContentView.onChange(of: documentManager.selectedDocumentId)` stops the previous file watcher and starts `FileWatcherService` for the newly selected document. This path does not touch `FolderWatcherService`. See `ContentView.swift:189-216`.
3. Editing flows through `DocumentEditorView.handleTextChange(_:)`, which schedules an auto-save and writes the file with `try newText.write(to: url, atomically: true, encoding: .utf8)`. See `ContentView.swift:714-739`.

## Findings

### 1. The current HEAD does not reproduce the reported stop in code-level harnesses

I ran the real `FolderWatcherService` / `FileTreeController` / `DocumentManager` code against a temp folder with this sequence:

1. Open folder
2. Open file inside that folder
3. Perform an atomic write to the opened file
4. Create a second file in the same folder

Result: the watcher stayed alive and the folder contents refreshed correctly. After the sibling file was created, `FileTreeController.rootNode` updated to include the new file.

I also hosted `ContentView` in `NSHostingView` and verified that:

- `FileTreeController.shared` kept the same object identity across mount, folder open, document open, and edit-model mutation
- `FolderWatcherService.shared.onDirectoryChanged` and `.onDirectoryGone` stayed bound

That rules out normal SwiftUI view refreshes as the cause in the current code path.

### 2. The original root cause of the “watcher dies when editing begins” bug was false-fatal `.delete` / `.rename` handling on the parent directory

This is the only code path that actually matches the symptom and the recent history.

Why it happened:

- Editing a file triggers auto-save in `DocumentEditorView.handleTextChange(_:)` via an atomic file write. See `ContentView.swift:718-727`.
- `DispatchSourceFileSystemObject` can report `.rename` or `.delete` on the watched directory when files inside that directory are moved/replaced/trash-moved.
- In the original implementation, `FolderWatcherService.handleEvent()` treated any `.delete` / `.rename` on the watched directory as “the folder is gone”, immediately called `stopWatching()`, and the watcher never recovered.
- Because `stopWatching()` also clears `onDirectoryChanged` and `onDirectoryGone`, the service becomes effectively dead from the sidebar’s point of view. See `FolderWatcherService.swift:60-71`.

The current code already contains the defensive fix:

- `.revoke` is still fatal
- `.delete` / `.rename` only stop the watcher if `activeURL` no longer exists on disk
- otherwise they are treated as ordinary content changes and debounced refreshes

That logic is in `FolderWatcherService.swift:78-100`.

This matches the recent commit history exactly:

- `93bf855`: added logging and fixed the callback-clearing issue for the folder-gone callback
- `9363272`: changed `.delete` / `.rename` handling to verify the directory still exists before stopping the watcher

### 3. Secondary bug already fixed: callback loss during folder-gone handling

There was another bug in the earlier version:

- `handleEvent()` called `stopWatching()`
- `stopWatching()` cleared `onDirectoryGone`
- the service then attempted to call `onDirectoryGone?()`, but the callback had already been nulled out

That explains the `93bf855` fix, but it is not the “editing starts and watcher dies” root cause. It was a separate consequence of clearing callbacks inside `stopWatching()`.

### 4. The following candidates are not supported by the code path I traced

- **File descriptor closed by editor focus**: not supported. `FolderWatcherService` and `FileWatcherService` are separate singletons with separate fds and separate dispatch sources. See `FolderWatcherService.swift:16-18` and `FileWatcherService.swift:8-10`.
- **Thread / queue issue when editor takes focus**: not supported. Both watcher event handlers are explicitly dispatched on `.main`. See `FolderWatcherService.swift:42-46` and `FileWatcherService.swift:43-47`.
- **SwiftUI destroying the folder watcher during ordinary document open/edit flow**: not supported by the hosted `ContentView` harness. `FileTreeController.shared` stayed stable and callbacks remained bound.

## `os_log` Review

The recent `FolderWatcher` logs are useful and consistent with the current fixed behavior.

In my harness runs, the log stream showed:

- `startWatching: /tmp/...`
- `handleEvent: flags=2 write=true ...`
- `scheduleChange: firing debounced refresh`

Critically, after the edit-triggered write there was **no** `stopWatching` entry. That is consistent with the current `handleEvent()` implementation treating the parent directory as still present and continuing to refresh normally.

## Diagnosis

The original bug was **not** editor focus, fd invalidation, or normal SwiftUI view recreation.

The root cause was:

> The folder watcher treated `.delete` / `.rename` events on the watched parent directory as fatal, even when those events were only caused by saving or moving a file inside that directory. The first edit-triggered save could therefore call `stopWatching()`, which also cleared the sidebar callbacks, making the folder watcher appear dead.

The current repo already contains the code that addresses that root cause.

## Proposed Fix Plan

1. Keep the current `.delete` / `.rename` existence guard in `FolderWatcherService.handleEvent()`.
2. Add an explicit regression test for:
   - open folder
   - open file in that folder
   - perform atomic save / replace of that file
   - create or delete a sibling file
   - assert the watcher remains active and the sidebar model refreshes
3. Add temporary instrumentation if the bug is still reported from the full app UI:
   - log `ObjectIdentifier(self)` in `FileTreeController.init`, `openFolder`, `refresh`, and `closeFolder`
   - log callback binding/unbinding in `FolderWatcherService`
   - log save start/end in `DocumentEditorView.handleTextChange(_:)`
4. Reduce service fragility by separating “cancel source” from “clear callbacks”. Right now `stopWatching()` does both, which makes the singleton easy to break during future refactors.
5. If UI automation is needed later, add a test-only `--open-folder` launch argument so this exact flow can be covered by a UI regression test.

## Bottom Line

- The historical bug was parent-directory `.rename` / `.delete` being misclassified as “folder gone” during edits.
- Current HEAD already includes the defensive fix for that.
- I could not reproduce a watcher stop in the current code using either a direct service harness or a hosted `ContentView` harness.
