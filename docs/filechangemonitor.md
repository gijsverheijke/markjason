# External File Change Detection Plan

## Problem
When a file is open in the editor and modified externally (e.g., by an AI agent), the changes are not reflected in markjason. The app currently loads files once and has no file watching mechanism.

## Solution
Minimal approach: **one watcher for the active tab only**, stat check on tab switch.

- **Active tab**: DispatchSource monitoring with debounce, auto-reload
- **Inactive tabs**: No watching; stat check when tab becomes active
- **Conflict handling**: Consider auto-save state

---

## Tasks

### Task 1: Create FileWatcherService

**File:** `markjason/markjason/Services/FileWatcherService.swift` (NEW)

Create a lightweight service managing a single file watcher:

```swift
import Foundation

class FileWatcherService {
    static let shared = FileWatcherService()

    private var activeSource: DispatchSourceFileSystemObject?
    private var activeFileDescriptor: Int32 = -1
    private var activeDocumentId: UUID?
    private var debounceWorkItem: DispatchWorkItem?

    var onFileChanged: ((UUID) -> Void)?

    func startWatching(document: OpenDocument) {
        guard let url = document.url else { return }
        stopWatching()

        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else { return }

        activeFileDescriptor = fd
        activeDocumentId = document.id

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .delete, .rename, .extend],
            queue: .main
        )

        source.setEventHandler { [weak self] in
            self?.handleEvent(documentId: document.id, url: url)
        }

        source.setCancelHandler { [weak self] in
            if let fd = self?.activeFileDescriptor, fd >= 0 {
                close(fd)
            }
            self?.activeFileDescriptor = -1
        }

        activeSource = source
        source.resume()
    }

    func stopWatching() {
        debounceWorkItem?.cancel()
        activeSource?.cancel()
        activeSource = nil
        activeDocumentId = nil
    }

    private func handleEvent(documentId: UUID, url: URL) {
        // Check for atomic save (file replaced via rename)
        // If file was replaced, recreate the watcher
        let flags = activeSource?.data ?? []
        if flags.contains(.rename) || flags.contains(.delete) {
            // File was replaced - recreate watcher after short delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                if let doc = DocumentManager.shared.openDocuments.first(where: { $0.id == documentId }) {
                    self?.startWatching(document: doc)
                }
            }
        }

        // Debounce rapid changes (AI streaming)
        debounceWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            self?.onFileChanged?(documentId)
        }
        debounceWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: workItem)
    }
}
```

**Subtasks:**
- [ ] Create new file with basic structure
- [ ] Implement `startWatching(document:)` with DispatchSource
- [ ] Implement `stopWatching()` with proper cleanup
- [ ] Handle atomic saves (.rename/.delete events) by recreating watcher
- [ ] Add debouncing (0.3s) for rapid writes
- [ ] Add `onFileChanged` callback

---

### Task 2: Extend OpenDocument Model

**File:** `markjason/markjason/ViewModels/DocumentManager.swift` (MODIFY)

Add properties to track file state:

```swift
// Add to OpenDocument class:
var lastKnownModificationDate: Date?
var lastKnownFileSize: Int?
```

**Subtasks:**
- [ ] Add `lastKnownModificationDate: Date?` property
- [ ] Add `lastKnownFileSize: Int?` property
- [ ] Set these values when document is loaded (in `openDocument(at:)`)
- [ ] Update these values after reload and after save

---

### Task 3: Add File Stat Helper Methods

**File:** `markjason/markjason/ViewModels/DocumentManager.swift` (MODIFY)

Add utility methods:

```swift
// Add to DocumentManager:

private func getFileAttributes(url: URL) -> (Date?, Int?)? {
    guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path) else {
        return nil
    }
    let modDate = attrs[.modificationDate] as? Date
    let size = attrs[.size] as? Int
    return (modDate, size)
}

func checkFileChanged(document: OpenDocument) -> Bool {
    guard let url = document.url,
          let (modDate, size) = getFileAttributes(url: url) else {
        return false
    }

    if let lastMod = document.lastKnownModificationDate,
       let currentMod = modDate,
       currentMod > lastMod {
        return true
    }

    if let lastSize = document.lastKnownFileSize,
       let currentSize = size,
       currentSize != lastSize {
        return true
    }

    return false
}
```

**Subtasks:**
- [ ] Add `getFileAttributes(url:)` helper
- [ ] Add `checkFileChanged(document:)` method

---

### Task 4: Add Reload Method

**File:** `markjason/markjason/ViewModels/DocumentManager.swift` (MODIFY)

Add method to reload document from disk:

```swift
func reloadDocumentFromDisk(id: UUID, preserveScroll: Bool = true) {
    guard let document = openDocuments.first(where: { $0.id == id }),
          let url = document.url else { return }

    // Save scroll position if needed
    let savedScrollAnchor = preserveScroll ? document.scrollAnchor : nil

    DispatchQueue.global(qos: .userInitiated).async { [weak self] in
        guard let data = try? Data(contentsOf: url),
              let text = String(data: data, encoding: .utf8) else { return }

        DispatchQueue.main.async {
            document.text = text
            document.originalText = text
            document.hasUnsavedChanges = false

            // Update file tracking
            if let (modDate, size) = self?.getFileAttributes(url: url) {
                document.lastKnownModificationDate = modDate
                document.lastKnownFileSize = size
            }

            // Restore scroll if requested
            if let anchor = savedScrollAnchor {
                document.scrollAnchor = anchor
            }
        }
    }
}
```

**Subtasks:**
- [ ] Implement `reloadDocumentFromDisk(id:preserveScroll:)`
- [ ] Preserve scroll anchor during reload
- [ ] Update file tracking properties after reload
- [ ] Ensure reload doesn't trigger auto-save loop

---

### Task 5: Integrate Watcher with Tab Switching

**File:** `markjason/markjason/App/ContentView.swift` (MODIFY)

Update tab switch handling:

```swift
.onChange(of: documentManager.selectedDocumentId) { oldId, newId in
    // Stop watching old document
    FileWatcherService.shared.stopWatching()

    if let newId = newId,
       let document = documentManager.selectedDocument {
        // Check if file changed while inactive
        if documentManager.checkFileChanged(document: document) {
            handleExternalChange(document: document)
        }

        // Start watching new document
        FileWatcherService.shared.startWatching(document: document)
    }

    // Focus editor
    DispatchQueue.main.async {
        NotificationCenter.default.post(name: .focusEditor, object: newId)
    }
}
```

**Subtasks:**
- [ ] Stop watcher when switching away from tab
- [ ] Check for file changes on tab activation
- [ ] Start watcher for newly active tab
- [ ] Wire up `FileWatcherService.onFileChanged` callback

---

### Task 6: Handle External Change Detection

**File:** `markjason/markjason/App/ContentView.swift` (MODIFY)

Add handler for when file changes are detected:

```swift
private func handleExternalChange(document: OpenDocument) {
    // If auto-save is ON, or no unsaved changes: auto-reload
    if autoSaveService.isEnabled || !document.hasUnsavedChanges {
        documentManager.reloadDocumentFromDisk(id: document.id)
    } else {
        // Auto-save OFF + unsaved changes: show conflict banner
        showExternalChangeBanner = true
        conflictDocumentId = document.id
    }
}

// Add state for banner
@State private var showExternalChangeBanner = false
@State private var conflictDocumentId: UUID?
```

**Subtasks:**
- [ ] Add `handleExternalChange(document:)` method
- [ ] Check auto-save state for conflict decision
- [ ] Add state variables for banner

---

### Task 7: Create External Change Banner

**File:** `markjason/markjason/Views/Components/ExternalChangeBanner.swift` (NEW)

Small inline banner for conflict resolution:

```swift
import SwiftUI

struct ExternalChangeBanner: View {
    let onReload: () -> Void
    let onKeepLocal: () -> Void

    var body: some View {
        HStack {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(.orange)

            Text("File changed externally")
                .font(.caption)

            Spacer()

            Button("Reload") {
                onReload()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            Button("Keep Local") {
                onKeepLocal()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.orange.opacity(0.1))
    }
}
```

**Subtasks:**
- [ ] Create banner component
- [ ] Add "Reload" and "Keep Local" buttons
- [ ] Style to match app theme
- [ ] Integrate into ContentView (show above editor when conflict)

---

### Task 8: Handle App Activation

**File:** `markjason/markjason/App/ContentView.swift` (MODIFY)

Check for changes when app becomes active:

```swift
.onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
    if let document = documentManager.selectedDocument {
        if documentManager.checkFileChanged(document: document) {
            handleExternalChange(document: document)
        }
    }
}
```

**Subtasks:**
- [ ] Subscribe to `didBecomeActiveNotification`
- [ ] Check active document for changes
- [ ] Trigger reload or conflict handling

---

### Task 9: Suppress Auto-Save During Reload

**File:** `markjason/markjason/App/ContentView.swift` (MODIFY)

Prevent reload from triggering auto-save:

```swift
// Add flag to track programmatic text changes
@State private var isReloading = false

// In reloadDocumentFromDisk, wrap the text update:
isReloading = true
document.text = text
isReloading = false

// In onChange(of: document.text):
.onChange(of: document.text) { _, newValue in
    guard !isReloading else { return }
    handleTextChange(newValue)
}
```

**Subtasks:**
- [ ] Add `isReloading` flag
- [ ] Set flag during programmatic text updates
- [ ] Guard auto-save trigger with flag check

---

### Task 10: Start Watcher on Initial Document Open

**File:** `markjason/markjason/ViewModels/DocumentManager.swift` (MODIFY)

Ensure watcher starts when first document opens:

```swift
// In openDocument(at:), after document is loaded:
if let (modDate, size) = getFileAttributes(url: url) {
    document.lastKnownModificationDate = modDate
    document.lastKnownFileSize = size
}

// If this is the selected document, start watching
if selectedDocumentId == document.id {
    FileWatcherService.shared.startWatching(document: document)
}
```

**Subtasks:**
- [ ] Set initial file attributes on load
- [ ] Start watcher if document is immediately selected

---

## Files Summary

| File | Action | Description |
|------|--------|-------------|
| `Services/FileWatcherService.swift` | NEW | Single-file watcher with debounce |
| `ViewModels/DocumentManager.swift` | MODIFY | Add file tracking + reload methods |
| `App/ContentView.swift` | MODIFY | Wire up watcher + conflict handling |
| `Views/Components/ExternalChangeBanner.swift` | NEW | Conflict resolution UI |

---

## Behavior Summary

| Scenario | Auto-save ON | Auto-save OFF |
|----------|-------------|---------------|
| External change, no local edits | Auto-reload | Auto-reload |
| External change, has local edits | Auto-reload | Show banner |

---

## Edge Cases

- **Atomic saves (file replace)**: Recreate watcher on `.rename`/`.delete` events
- **Rapid writes**: Debounced (0.3s) to avoid excessive reloads
- **File deleted**: Keep content in memory, show warning
- **App backgrounded**: Stat check on `didBecomeActiveNotification`
- **Security scope**: Use existing `securityScopedURL` from OpenDocument

---

## Performance

- **One watcher at a time** - minimal FD usage
- **Zero CPU when idle** - kernel handles notifications
- **No polling for inactive tabs** - just quick stat on activation
- **Debounced reloads** - prevents thrashing during streaming

---

## Verification

1. (a) Open markdown file, edit externally, observe update within ~0.5s
> @ Claude, put something here to test: ⚡ LIVE TEST - This should appear within ~1.3 seconds! ⚡
1. (b) Open markdown file, with markjason window visible but not selected, edit externally and observe update
> 🚀 RAW MODE LIVE UPDATE! If you see this, it's working! 🚀

2. Switch tabs, modify inactive file externally, switch back, verify reload
> Verified with: ✅ Hello from Claude! This text was added externally at the command line. If you can see this, the file watcher is working! 🎉
3. Turn off auto-save, make local edit, modify externally, verify banner appears
> ⚠️ EXTERNAL EDIT - You should see a banner asking to Reload or Keep Local!

4. Test with VS Code (atomic saves) - verify watcher survives file replacement
> HEY THIS SHOULD SAVE and how about this

5. AI agent streams edits - verify debounced single reload 
> Not sure how to test, seems ok

Some text here
