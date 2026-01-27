# Critical Bug Analysis: Document Loading and Saving Issues

**Date:** 2025-01-26  
**Analyzed Files:**
- `markjason/markjason/ViewModels/DocumentManager.swift`
- `markjason/markjason/App/ContentView.swift`
- `markjason/markjason/Services/AutoSaveService.swift`
- `markjason/markjason/Views/Editor/SyntaxTextView.swift`
- `markjason/markjason/Views/Components/DocumentTabBar.swift`

---

## Executive Summary

Both bugs stem from **stale closures and state persistence** in SwiftUI's view lifecycle. The auto-save system captures document references at the wrong time, and error handling is completely absent.

---

## Bug 1: Document Content Mismatch on Tab Switch

### Root Cause: Stale AutoSaveService Closure

**Location:** `ContentView.swift`, lines ~240-248

```swift
struct DocumentEditorView: View, Equatable {
    @ObservedObject var document: OpenDocument
    @State private var autoSaveService = AutoSaveService()  // ⚠️ PROBLEM 1
    ...
    
    private func handleTextChange(_ newText: String) {
        if let url = document.url {
            autoSaveService.documentDidChange {
                try? newText.write(to: url, atomically: true, encoding: .utf8)  // ⚠️ PROBLEM 2
                document.hasUnsavedChanges = false
                document.originalText = newText
            }
        }
        ...
    }
}
```

**Why this breaks:**

1. **`@State` persists across view updates.** When SwiftUI reuses `DocumentEditorView` for a different document (common optimization), the `autoSaveService` instance remains the same.

2. **The closure captures `url` at call time.** When `documentDidChange` is called, it stores this closure:
   ```swift
   self.saveAction = saveAction  // Stored closure references OLD document's URL
   ```

3. **Debounced save uses the stale closure.** After 1 second (debounce interval), `performSave()` executes the stored `saveAction` — which writes to the **wrong file**.

### Secondary Issue: Editor Not Updating on Tab Switch

**Location:** `SyntaxTextView.swift`, lines ~105-112

```swift
func updateNSView(_ scrollView: NSScrollView, context: Context) {
    ...
    // Only update text if it's different and not currently being edited
    if textView.currentText != text && !context.coordinator.isEditing {
        textView.setTextWithoutNotification(text)
        textView.applyHighlighting()
    }
}
```

The `isEditing` flag can block text updates. If the user was editing in tab A, switches to tab B, and `isEditing` hasn't been reset yet, tab B's content won't load.

### Race Condition in Document Loading

**Location:** `DocumentManager.swift`, lines ~35-67

```swift
func openDocument(at url: URL) {
    // Create placeholder immediately
    let document = OpenDocument(url: url, text: "", documentType: documentType)
    document.isLoading = true
    openDocuments.append(document)
    selectedDocumentId = document.id  // Tab switches immediately
    
    // Load content async
    DispatchQueue.global(qos: .userInitiated).async {
        ...
        DispatchQueue.main.async {
            // ⚠️ No check if this document is still selected
            document.text = text  // Could update while user is in another tab
        }
    }
}
```

While `loadToken` prevents completely stale loads, there's no check for whether the document is still the active/displayed one when setting text.

---

## Bug 2: Silent Save Failures

### Root Cause 1: `try?` Swallows All Errors

**Location:** `ContentView.swift`, line ~244

```swift
autoSaveService.documentDidChange {
    try? newText.write(to: url, atomically: true, encoding: .utf8)  // ⚠️ SILENT FAILURE
    document.hasUnsavedChanges = false  // Always executed even if write failed!
    document.originalText = newText
}
```

The `try?` operator discards any error. File write can fail due to:
- Disk full
- File locked by another process
- Security/sandbox permission revoked
- File was moved/deleted

**After a failed write, the code still sets `hasUnsavedChanges = false`**, making the user believe their changes are saved.

### Root Cause 2: AutoSaveService Has No Error Feedback

**Location:** `AutoSaveService.swift`, lines ~54-66

```swift
private func performSave() {
    guard let saveAction = saveAction else { return }
    
    state = .saving
    
    saveAction()  // ⚠️ No way to know if this succeeded
    
    // Unconditionally sets state to .saved
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
        if self?.state == .saving {
            self?.state = .saved  // ⚠️ Always "saved" regardless of actual outcome
        }
    }
}
```

The service has no error handling mechanism. The save action is a `() -> Void` closure with no return value or error propagation.

### Root Cause 3: URL Can Become Stale

**Scenario:**
1. User opens file A, edits it
2. File A is renamed/moved externally (or via app's rename feature)
3. Auto-save triggers with the old URL
4. Write silently fails (file doesn't exist)
5. User sees "Saved" indicator

---

## Recommended Fixes

### Fix 1: Key the AutoSaveService to the Document

```swift
// ContentView.swift
struct DocumentEditorView: View {
    @ObservedObject var document: OpenDocument
    
    // Remove @State - create service per document instead
    private var autoSaveService: AutoSaveService {
        AutoSaveServiceRegistry.shared.service(for: document.id)
    }
    ...
}

// New file: AutoSaveServiceRegistry.swift
class AutoSaveServiceRegistry {
    static let shared = AutoSaveServiceRegistry()
    private var services: [UUID: AutoSaveService] = [:]
    
    func service(for documentId: UUID) -> AutoSaveService {
        if let existing = services[documentId] {
            return existing
        }
        let new = AutoSaveService()
        services[documentId] = new
        return new
    }
    
    func remove(for documentId: UUID) {
        services[documentId] = nil
    }
}
```

### Fix 2: Make Save Action Return Success/Error

```swift
// AutoSaveService.swift
enum SaveResult {
    case success
    case failure(Error)
}

func documentDidChange(saveAction: @escaping () -> SaveResult) {
    self.saveAction = saveAction
    ...
}

private func performSave() {
    guard let saveAction = saveAction else { return }
    
    state = .saving
    
    let result = saveAction()
    
    DispatchQueue.main.async { [weak self] in
        switch result {
        case .success:
            self?.state = .saved
        case .failure(let error):
            self?.state = .failed  // Add this state
            self?.lastError = error
            // Show user notification
        }
    }
}
```

### Fix 3: Proper Error Handling in Save Closure

```swift
// ContentView.swift
private func handleTextChange(_ newText: String) {
    guard let url = document.url else { return }
    
    // Capture document ID, not the document itself
    let documentId = document.id
    let documentURL = url
    
    autoSaveService.documentDidChange { [weak self] in
        do {
            try newText.write(to: documentURL, atomically: true, encoding: .utf8)
            
            // Verify the document still matches
            DispatchQueue.main.async {
                guard let doc = DocumentManager.shared.openDocuments.first(where: { $0.id == documentId }),
                      doc.url == documentURL else {
                    return  // Document was closed or URL changed
                }
                doc.hasUnsavedChanges = false
                doc.originalText = newText
            }
            return .success
        } catch {
            return .failure(error)
        }
    }
}
```

### Fix 4: Force Editor Refresh on Tab Switch

```swift
// SyntaxTextView.swift
func updateNSView(_ scrollView: NSScrollView, context: Context) {
    guard let textView = scrollView.documentView as? SyntaxHighlightingTextView else { return }
    context.coordinator.parent = self
    
    // Check if document changed (different documentId)
    let documentChanged = context.coordinator.lastDocumentId != documentId
    if documentChanged {
        context.coordinator.isEditing = false  // Reset editing state
        context.coordinator.lastDocumentId = documentId
    }
    
    // Always update if document changed OR text differs
    if documentChanged || (textView.currentText != text && !context.coordinator.isEditing) {
        textView.setTextWithoutNotification(text)
        textView.applyHighlighting()
    }
}
```

### Fix 5: Use Document ID as View Identity

```swift
// ContentView.swift - Force SwiftUI to recreate view when document changes
if let document = documentManager.selectedDocument {
    DocumentEditorView(document: document, isSelected: true)
        .id(document.id)  // ⚠️ Critical: Forces view recreation
}
```

This is the simplest fix but has performance implications (full view rebuild on tab switch).

---

## Summary Table

| Bug | Root Cause | Location | Fix Priority |
|-----|-----------|----------|--------------|
| Content mismatch | Stale `@State` AutoSaveService | ContentView.swift:135 | **Critical** |
| Content mismatch | `isEditing` blocks updates | SyntaxTextView.swift:108 | High |
| Content mismatch | Async load race condition | DocumentManager.swift:55 | Medium |
| Silent save fail | `try?` swallows errors | ContentView.swift:244 | **Critical** |
| Silent save fail | No error feedback in AutoSave | AutoSaveService.swift:54 | **Critical** |
| Silent save fail | Stale URL in closure | ContentView.swift:244 | High |

---

## Immediate Stopgap (If Full Fix Not Possible)

Add `.id(document.id)` to force view recreation:

```swift
// ContentView.swift, around line 35
if let document = documentManager.selectedDocument ?? documentManager.openDocuments.first {
    DocumentEditorView(document: document, isSelected: true)
        .id(document.id)  // Add this line
}
```

This prevents view reuse but doesn't fix the silent save failures. The `try?` → `try` + error handling change is still required.
