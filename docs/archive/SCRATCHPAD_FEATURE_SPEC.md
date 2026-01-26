# Scratchpad / Quick Paste Feature

## Overview
Enable quick clipboard-to-document workflow for users who want to paste content, preview/edit, and share — without cluttering project directories.

---

## CONSOLIDATED REVIEW FEEDBACK

### Critical Changes (must address)

1. **Filename collision** — `scratch-YYYY-MM-DD-HHmm` collides within same minute
   - **Solution**: Use `scratch-YYYY-MM-DD-HHmmss` (add seconds)

2. **Always create file** — Two-path logic (disk vs memory) adds complexity and risks crash data loss
   - **Solution**: Always save to scratchpad folder, ignore auto-save setting for this feature
   - Scratchpad folder already solves "don't clutter" — no need for in-memory path

3. **Clipboard type handling** — NSPasteboard can contain images, RTF, files, or nil
   - **Solution**: Only handle `public.utf8-plain-text`. Show alert for unsupported types.

4. **Sandbox permissions** — App may not have write access to ~/Documents
   - **Solution**: Use `FileManager.default.urls(for: .documentDirectory)` which respects sandbox
   - Handle permission denied gracefully with user-facing error

### Important Changes

5. **JSON detection performance** — JSONSerialization on large content blocks UI
   - **Solution**: Add 1MB size cap. Skip JSON detection for content larger than that (default to .md)

6. **Simplify visual treatment** — Three treatments (bigger name, pulse, badge) is over-designed
   - **Solution**: Just use "Rename me" badge. Remove pulse/glow complexity.

7. **Badge dismiss behavior** — Unclear when badge goes away
   - **Solution**: Badge clears when user renames the file OR clicks to dismiss

8. **Rename extension state** — Callback signature vs state property
   - **Solution**: Add `selectedType: DocumentType` to `FileNamingDialogState` (cleaner data flow)

### Minor Changes

9. **Accessibility** — Respect Reduce Motion (not applicable now since we dropped animations)

10. **Shortcut conflict check** — Cmd+Shift+N may conflict with system shortcuts
    - **Note**: Test on clean macOS install. Can change if conflicts found.

---

## FINAL SPEC

## Scratchpad Folder
- **Location**: `FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)` + `/markjason/`
- Create automatically on first use
- Handle permission errors gracefully

## Quick Paste Shortcut: Cmd+Shift+N

### Behavior
1. Read clipboard as `public.utf8-plain-text`
   - If nil or unsupported type → show alert "No text content in clipboard"
2. Check content size (max 1MB for JSON detection)
3. Auto-detect format:
   - If ≤1MB: try JSON parse → `.json` if valid, else `.md`
   - If >1MB: default to `.md`
4. Generate filename: `scratch-YYYY-MM-DD-HHmmss.{ext}`
5. Create scratchpad folder if needed
6. Save file to disk immediately
7. Open document in editor
8. Show "Rename me" badge on filename

### Filename Visual Treatment
- **"Rename me" badge** — small badge/tag next to filename in tab bar or title
- Badge clears when:
  - User renames the file, OR
  - User clicks the badge to dismiss
- No animations (keep it simple)

### Don't Interrupt Workflow
- Do NOT auto-select filename
- Do NOT show modal dialogs
- Badge is non-blocking visual nudge only

## Shortcuts Menu
Add entry:
> **Cmd+Shift+N** — "New from Clipboard" — Creates a new document from clipboard content in your scratchpad folder

---

## IMPLEMENTATION TASKS

### Task 1: Add content-based format detection to DocumentType.swift
```swift
static func from(content: String) -> DocumentType {
    // Size check - skip detection for large content
    guard content.utf8.count <= 1_000_000 else { return .markdown }
    
    let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
    
    // JSON detection - auto-apply
    if let data = trimmed.data(using: .utf8),
       (try? JSONSerialization.jsonObject(with: data)) != nil {
        return .json
    }
    
    return .markdown
}

/// Check if content looks like an ENV file (for suggestion prompt, not auto-detection)
static func looksLikeEnv(content: String) -> Bool {
    let lines = content.components(separatedBy: .newlines).prefix(5)
    let envPattern = #"^[A-Za-z_][A-Za-z0-9_]*=.+"#
    guard let regex = try? NSRegularExpression(pattern: envPattern) else { return false }
    
    var envLineCount = 0
    for line in lines {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }
        let range = NSRange(trimmed.startIndex..., in: trimmed)
        if regex.firstMatch(in: trimmed, range: range) != nil {
            envLineCount += 1
        }
    }
    
    // If 2+ of first 5 lines match KEY=value pattern, suggest .env
    return envLineCount >= 2
}
```

### Task 2: Add scratchpad folder helper to DocumentManager.swift
```swift
private func scratchpadFolderURL() -> URL? {
    guard let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
        return nil
    }
    return documentsURL.appendingPathComponent("markjason")
}

private func ensureScratchpadFolder() -> URL? {
    guard let folder = scratchpadFolderURL() else { return nil }
    do {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    } catch {
        print("Failed to create scratchpad folder: \(error)")
        return nil
    }
}
```

### Task 3: Add newDocumentFromClipboard() to DocumentManager.swift
```swift
func newDocumentFromClipboard() {
    // 1. Get clipboard content
    guard let clipboardString = NSPasteboard.general.string(forType: .string) else {
        // Show alert - no text content
        showClipboardError()
        return
    }
    
    // 2. Detect format
    let documentType = DocumentType.from(content: clipboardString)
    
    // 3. Generate filename with seconds
    let formatter = DateFormatter()
    formatter.dateFormat = "yyyy-MM-dd-HHmmss"
    let timestamp = formatter.string(from: Date())
    let filename = "scratch-\(timestamp).\(documentType.fileExtension)"
    
    // 4. Ensure scratchpad folder exists
    guard let folder = ensureScratchpadFolder() else {
        // Show error - couldn't create folder
        showFolderError()
        return
    }
    
    // 5. Save file
    let fileURL = folder.appendingPathComponent(filename)
    do {
        try clipboardString.write(to: fileURL, atomically: true, encoding: .utf8)
    } catch {
        // Show error
        showSaveError(error)
        return
    }
    
    // 6. Create and open document
    let document = OpenDocument(
        url: fileURL,
        text: clipboardString,
        documentType: documentType
    )
    document.hasUnsavedChanges = false
    document.originalText = clipboardString
    document.needsRenamePrompt = true  // NEW: for badge
    
    openDocuments.append(document)
    selectedDocumentId = document.id
    
    // 7. Refresh file browser
    NotificationCenter.default.post(name: .fileBrowserShouldRefresh, object: nil)
}

private func showClipboardError() {
    // TODO: Show alert "No text content in clipboard"
}

private func showFolderError() {
    // TODO: Show alert "Couldn't create scratchpad folder"
}

private func showSaveError(_ error: Error) {
    // TODO: Show alert with error
}
```

### Task 4: Add needsRenamePrompt to OpenDocument
```swift
// In OpenDocument class
var needsRenamePrompt: Bool = false
```

### Task 5: Update DocumentTabBar to show "Rename me" badge
Show a small badge/tag when `document.needsRenamePrompt == true`.
Badge should be clickable to dismiss (sets `needsRenamePrompt = false`).

### Task 6: Clear badge on rename
In `DocumentManager.confirmRename()`, add:
```swift
document.needsRenamePrompt = false
```

### Task 7: Add keyboard shortcut Cmd+Shift+N
In MarkjasonApp.swift or appropriate place:
```swift
.keyboardShortcut("n", modifiers: [.command, .shift])
```
Hook to `DocumentManager.shared.newDocumentFromClipboard()`

### Task 8: Add to shortcuts/help menu
Add menu item showing "Cmd+Shift+N — New from Clipboard"

### Task 9: ENV suggestion prompt
After creating a scratch file, check if content looks like ENV and show a non-intrusive prompt:

```swift
// In newDocumentFromClipboard(), after creating document:
if documentType == .markdown && DocumentType.looksLikeEnv(content: clipboardString) {
    document.suggestEnvExtension = true  // NEW property
}
```

Add to OpenDocument:
```swift
var suggestEnvExtension: Bool = false
```

Create a small inline banner/drawer component that appears below the tab bar or at top of editor when `suggestEnvExtension == true`:

```swift
// EnvSuggestionBanner.swift
struct EnvSuggestionBanner: View {
    let onAccept: () -> Void
    let onDismiss: () -> Void
    
    var body: some View {
        HStack(spacing: Theme.mediumPadding) {
            Image(systemName: "doc.badge.gearshape")
                .foregroundColor(Theme.secondaryTextColor)
            
            Text("This looks like a .env file")
                .font(.system(size: 12))
                .foregroundColor(Theme.secondaryTextColor)
            
            Spacer()
            
            Button("Change to .env") {
                onAccept()
            }
            .buttonStyle(.borderless)
            .font(.system(size: 12, weight: .medium))
            
            Button {
                onDismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10))
                    .foregroundColor(Theme.tertiaryTextColor)
            }
            .buttonStyle(.borderless)
        }
        .padding(.horizontal, Theme.mediumPadding)
        .padding(.vertical, Theme.smallPadding)
        .background(Theme.secondaryBackgroundColor)
    }
}
```

When user clicks "Change to .env":
1. Rename file from .md to .env
2. Update document.documentType to .env
3. Set suggestEnvExtension = false

When user dismisses:
1. Set suggestEnvExtension = false

### Task 10: Enable extension change during rename
- Add `selectedType: DocumentType?` to `FileNamingDialogState`
- Show file type picker in rename mode (remove `if isCreateMode` guard)
- Initialize `selectedType` from current file extension in rename mode
- Use `selectedType.fileExtension` in `confirmRename()` instead of preserving original

---

## Files to Modify

1. `DocumentType.swift` — add `from(content:)` and `looksLikeEnv(content:)`
2. `DocumentManager.swift` — add scratchpad methods, `newDocumentFromClipboard()`
3. `OpenDocument` (in DocumentManager.swift) — add `needsRenamePrompt`, `suggestEnvExtension`
4. `DocumentTabBar.swift` — show badge when `needsRenamePrompt`
5. `EnvSuggestionBanner.swift` — NEW: inline banner for .env suggestion
6. `ContentView.swift` or editor view — show EnvSuggestionBanner when needed
7. `FileNamingDialogState.swift` — add `selectedType`
8. `FileNamingDialog.swift` — show type picker in rename mode
9. `MarkjasonApp.swift` — add Cmd+Shift+N shortcut
10. Help/Shortcuts menu — add entry

---

## Testing Checklist

- [ ] Cmd+Shift+N with plain text → creates .md in ~/Documents/markjason/
- [ ] Cmd+Shift+N with valid JSON → creates .json
- [ ] Cmd+Shift+N with invalid JSON → creates .md
- [ ] Cmd+Shift+N with empty clipboard → shows alert
- [ ] Cmd+Shift+N with image in clipboard → shows alert
- [ ] Cmd+Shift+N twice in same second → different filenames
- [ ] "Rename me" badge appears on new scratch files
- [ ] Badge clears when file is renamed
- [ ] Badge clears when clicked
- [ ] Rename allows changing extension (.md → .json)
- [ ] Scratchpad folder created if doesn't exist
- [ ] Permission denied handled gracefully
- [ ] Cmd+Shift+N with ENV-like content (KEY=value lines) → shows .env suggestion banner
- [ ] Clicking "Change to .env" renames file and updates type
- [ ] Dismissing banner hides it permanently for that file
