# File Creation UX Upgrade Specification

> Generated for **markjason** — the lightning-fast markdown & JSON editor for Mac.
> This spec aligns with the brand philosophy: fast, dark, keyboard-first, zero friction.

---

## Table of Contents

1. [Problem Statement](#1-problem-statement)
2. [Proposed Solution](#2-proposed-solution)
3. [UI/UX Considerations](#3-uiux-considerations)
4. [Code Architecture](#4-code-architecture)
5. [Edge Cases and Error Handling](#5-edge-cases-and-error-handling)
6. [Implementation Estimate](#6-implementation-estimate)

---

## 1. Problem Statement

### Current Behavior

When a user presses `Cmd+N` to create a new file:

1. The `FileNamingDialog` appears with filename input and file type picker
2. The file location **silently defaults to `~/Documents`** or the currently viewed folder in the sidebar
3. Users have **no visibility or control** over where the file will be created
4. The dialog shows the target path in small muted text, but provides **no way to change it in create mode**

**Current code path:**
```swift
// DocumentManager.swift
func startFileCreation(type: DocumentType, folderURL: URL? = nil) {
    let folder = folderURL 
        ?? FileTreeController.shared?.targetFolderForNewFile 
        ?? defaultDocumentsURL()  // Falls back to ~/Documents
    // ... dialog setup with no location picker for create mode
}
```

**Current dialog limitations (in FileNamingDialog.swift):**
- Location picker buttons only appear in **rename mode** (`!isCreateMode`)
- In create mode, users see the path but cannot change it
- The "Choose folder..." button is hidden during file creation

### User Impact

| Impact | Severity | Description |
|--------|----------|-------------|
| **File organization chaos** | High | Files created in unexpected locations pollute `~/Documents` or wrong project folders |
| **Workflow interruption** | Medium | Users must manually move files after creation, breaking flow |
| **Mental overhead** | Medium | Users can't trust where files go, reducing confidence in the tool |
| **Violates core principle** | High | "Zero friction" is broken when users must clean up after simple file creation |

### User Expectations vs. Reality

| User Expectation | Current Reality |
|------------------|-----------------|
| "I want to create a file in my current project" | File may go to `~/Documents` if no folder is open |
| "I want to choose where this file goes" | Location is predetermined with no way to change |
| "The workflow should be fast and obvious" | Extra mental load: "Where will this actually go?" |

### Evidence from TODO.md

> "CMD+N works (falls back to ~/Documents)"
> "Need better UX for choosing file location on create"
> "Location picker in FileNamingDialog needed"

---

## 2. Proposed Solution

### Solution Overview

**Enable location selection in create mode** by:
1. Showing the same location picker UI that already exists for rename mode
2. Adding contextual "quick destination" buttons for common locations
3. Ensuring the default location is intelligent and predictable

### Detailed UX Flow

#### Flow A: Create File When Folder is Open (Primary)

When user has navigated into a folder in the sidebar:

```
1. User presses Cmd+N
2. FileNamingDialog appears with:
   - File type picker (.md / .json / .env)
   - Filename input field (default: "Untitled")
   - Location display: "/Users/me/projects/markjason" ← current folder
   - Location picker buttons:
     [Documents] [Choose folder...]
   - [Cancel] [Create] buttons
3. User can optionally change location with picker buttons
4. User types filename, presses Enter or clicks Create
5. File is created at displayed location
6. File opens in editor, sidebar refreshes if visible
```

**Visual mockup:**
```
┌──────────────────────────────────────────────────────┐
│            # New File                                │
├──────────────────────────────────────────────────────┤
│  [.md] [.json] [.env]                               │
│                                                      │
│  ┌───────────────────────────────────────────┐      │
│  │ MyDocument                            .md │      │
│  └───────────────────────────────────────────┘      │
│                                                      │
│  📁 ~/Projects/markjason                            │
│  [Documents] [Choose folder...]                     │
│                                                      │
│            [Cancel]  [Create]                       │
└──────────────────────────────────────────────────────┘
```

#### Flow B: Create File From Recents Home (Secondary)

When user is on the Recents home view (no folder open):

```
1. User presses Cmd+N
2. FileNamingDialog appears with:
   - File type picker
   - Filename input field
   - Location display: "~/Documents" ← default fallback
   - Location picker buttons:
     [Recent: my-project] [Documents] [Choose folder...]
   - Recent folder shortcuts if available
3. User can select from recent folders OR choose new location
4. User types filename, presses Enter
5. File is created, opens in editor
```

#### Flow C: Create File From Context Menu (Tertiary)

When user right-clicks a folder in sidebar:

```
1. User right-clicks folder → "New File Here..."
2. FileNamingDialog appears with location pre-filled to that folder
3. Location picker still available to change if needed
4. Standard creation flow continues
```

### Quick Destination Buttons

The dialog should show intelligent quick-access buttons based on context:

| Context | Quick Buttons Shown |
|---------|---------------------|
| Folder view open | `[Documents]` `[Choose folder...]` |
| Recents home | `[Recent: <last folder>]` `[Documents]` `[Choose folder...]` |
| After using folder picker | `[Reset to <original>]` `[Documents]` `[Choose folder...]` |

**Button behavior:**
- **Recent folder button**: Only shown if `SidebarStore.shared.recentFolders` has entries; uses most recently visited folder
- **Documents button**: Always available; quick jump to `~/Documents`
- **Choose folder...**: Opens `NSOpenPanel` to select any folder
- **Reset button**: Only shown if user changed from original location; reverts to context-appropriate default

### Default Location Logic

The default location should follow this priority:

```swift
func defaultLocationForNewFile() -> URL {
    // 1. Currently viewed folder in sidebar (if any)
    if let currentFolder = FileTreeController.shared?.currentFolderURL {
        return currentFolder
    }
    
    // 2. Most recently visited folder
    if let recentFolder = SidebarStore.shared.recentFolders.first {
        return recentFolder.url
    }
    
    // 3. Documents fallback
    return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
}
```

### Keyboard-First Interaction

| Shortcut | Action |
|----------|--------|
| `Cmd+N` | Open create dialog |
| `Tab` | Cycle through: type picker → filename → location buttons → action buttons |
| `1` / `2` / `3` | Select file type when type picker is focused (.md / .json / .env) |
| `Enter` | Create file (when filename focused or any button focused) |
| `Escape` | Cancel dialog |
| `Cmd+Shift+D` | Jump to Documents location (mnemonic: **D**ocuments) |
| `Cmd+Shift+O` | Open folder picker (mnemonic: **O**pen) |

---

## 3. UI/UX Considerations

### Design Principles Applied

From `BRAND.md` and `AGENTS.md`:

| Principle | Application |
|-----------|-------------|
| **Dark mode only** | Use Theme colors; no light mode considerations |
| **Keyboard-first** | Every action accessible via keyboard; focus management critical |
| **Performance is everything** | Dialog appears instantly; no async loading for location display |
| **Typography matters** | Use Theme fonts; generous spacing; calm feel |
| **Zero friction** | Sensible defaults; minimal required input |

### Visual Design Specification

#### Dialog Layout

```
Width: 340pt (matches current)
Padding: Theme.largePadding * 1.5 (36pt)
Spacing between sections: Theme.largePadding (24pt)
```

#### File Type Picker (existing)

No changes needed — current segmented control works well.

#### Filename Input (existing)

No changes needed — current monospaced input with extension suffix works well.

#### Location Section (NEW)

**Container:**
```swift
VStack(alignment: .leading, spacing: Theme.smallPadding) {
    // Path display row
    // Quick action buttons row
}
.frame(width: 280, alignment: .leading)
```

**Path Display:**
```swift
HStack(spacing: Theme.smallPadding) {
    Image(systemName: "folder")
        .font(.system(size: 11))
        .foregroundColor(hasChangedLocation ? Theme.accentColor : Theme.tertiaryTextColor)
    Text(displayPath)  // e.g., "~/Projects/markjason"
        .font(.system(size: 11))
        .foregroundColor(hasChangedLocation ? Theme.accentColor : Theme.tertiaryTextColor)
        .lineLimit(1)
        .truncationMode(.middle)
}
```

**Quick Action Buttons:**
```swift
HStack(spacing: Theme.smallPadding) {
    // Recent folder button (conditional)
    if let recentFolder = mostRecentFolder {
        LocationQuickButton(
            icon: "clock",
            label: recentFolder.lastPathComponent,
            isSelected: targetFolderURL == recentFolder,
            action: { targetFolderURL = recentFolder }
        )
    }
    
    // Documents button
    LocationQuickButton(
        icon: "doc.text",
        label: "Documents",
        isSelected: targetFolderURL == documentsURL,
        action: { targetFolderURL = documentsURL }
    )
    
    // Choose folder button
    LocationQuickButton(
        icon: "folder.badge.plus",
        label: "Choose...",
        isSelected: false,
        action: { chooseFolder() }
    )
    
    // Reset button (conditional)
    if hasChangedLocation {
        Button { resetLocation() } label: {
            Image(systemName: "arrow.uturn.backward")
                .font(.system(size: 10))
                .foregroundColor(Theme.tertiaryTextColor)
                .padding(5)
                .background(
                    RoundedRectangle(cornerRadius: Theme.smallRadius)
                        .fill(Theme.tertiaryBackgroundColor)
                )
        }
        .buttonStyle(.plain)
        .help("Reset to default location")
    }
}
```

**Button Component (reusable):**
```swift
struct LocationQuickButton: View {
    let icon: String
    let label: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10))
                Text(label)
                    .font(.system(size: 11))
                    .lineLimit(1)
            }
            .foregroundColor(isSelected ? Theme.primaryTextColor : Theme.secondaryTextColor)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: Theme.smallRadius)
                    .fill(isSelected ? Theme.accentColor.opacity(0.2) : Theme.tertiaryBackgroundColor)
            )
        }
        .buttonStyle(.plain)
    }
}
```

### Dark Mode Considerations

From `designguide/darkmodetips.md`:

| Guideline | Application |
|-----------|-------------|
| **Avoid pure colors** | Using Theme's warm grays, not #000 or #FFF |
| **Leverage negative space** | Generous padding in dialog; buttons have breathing room |
| **No shadows** | Using subtle background fills instead for button states |
| **Careful saturation** | Accent color is muted blue (#6b9fcc), not neon |
| **Use highlights/gradients sparingly** | Selected state uses `Theme.accentColor.opacity(0.2)` |

### Animation

| Element | Animation | Duration |
|---------|-----------|----------|
| Location change | Path text color transition | Theme.quickAnimation (150ms) |
| Button selection | Background fill transition | Theme.quickAnimation (150ms) |
| Reset button appear/disappear | Opacity + scale | Theme.quickAnimation (150ms) |
| Error message | Opacity + slide down | Theme.quickAnimation (150ms) |

### Accessibility

- All buttons have `.help()` tooltips
- Location path uses `.accessibilityLabel("Save location: \(fullPath)")`
- Focus ring visible on all interactive elements
- VoiceOver announces location changes

---

## 4. Code Architecture

### Files to Modify

#### 1. `Views/Components/FileNamingDialog.swift`

**Changes:**
- Remove the `!isCreateMode` guard on location picker section
- Add `@State private var hasChangedLocation: Bool = false` 
- Add computed property for most recent folder
- Add keyboard shortcuts for location actions
- Extract `LocationQuickButton` as reusable component

**Key code changes:**

```swift
// REMOVE this guard (line ~140)
// if !isCreateMode { ... }

// REPLACE with unified location section:
// Location picker section (for both create and rename modes)
VStack(alignment: .leading, spacing: Theme.smallPadding) {
    // Current location display
    locationPathDisplay
    
    // Location action buttons
    locationPickerButtons
}
.frame(width: 280, alignment: .leading)
```

**Add computed properties:**
```swift
private var hasChangedLocation: Bool {
    state.targetFolderURL != nil && state.targetFolderURL != defaultLocation
}

private var defaultLocation: URL {
    if isCreateMode {
        return state.folderURL ?? documentsURL
    } else {
        return state.folderURL ?? documentsURL
    }
}

private var mostRecentFolder: URL? {
    // Get most recent folder that isn't the current default
    SidebarStore.shared.recentFolders
        .first(where: { $0.url != defaultLocation })?.url
}

private func resetLocation() {
    withAnimation(Theme.quickAnimation) {
        state.targetFolderURL = nil
    }
}
```

#### 2. `Models/FileNamingState.swift`

**Changes:**
- Update documentation to clarify `targetFolderURL` usage
- No structural changes needed — model already supports this

```swift
struct FileNamingDialogState {
    // ... existing properties ...
    
    /// Target folder for file creation/move.
    /// - Create mode: Where the new file will be created
    /// - Rename mode: Where the file will be moved to (if different from original)
    /// - nil means use folderURL (original/default location)
    var targetFolderURL: URL? = nil
}
```

#### 3. `ViewModels/DocumentManager.swift`

**Changes:**
- Update `startFileCreation()` to use improved default location logic
- Update `confirmFileCreation()` to use `targetFolderURL`
- Add helper for intelligent default location

```swift
/// Start file creation flow - shows the naming dialog
func startFileCreation(type: DocumentType, folderURL: URL? = nil) {
    let folder = folderURL ?? intelligentDefaultLocation()
    fileNamingState.mode = .create(type: type)
    fileNamingState.filename = "Untitled"
    fileNamingState.folderURL = folder
    fileNamingState.targetFolderURL = nil  // Will use folderURL unless user changes
    fileNamingState.errorMessage = nil
    fileNamingState.isPresented = true
}

/// Determine the most sensible default location for a new file
private func intelligentDefaultLocation() -> URL {
    // 1. Currently viewed folder in sidebar
    if let currentFolder = FileTreeController.shared?.currentFolderURL {
        return currentFolder
    }
    
    // 2. Most recently visited folder
    if let recentFolder = SidebarStore.shared.recentFolders.first {
        return recentFolder.url
    }
    
    // 3. Documents fallback
    return defaultDocumentsURL()
}

/// Confirm file creation - validates and creates the file on disk
func confirmFileCreation(filename: String) {
    guard case .create(let type) = fileNamingState.mode else { return }

    // Validate filename (existing)
    if let error = validateFilename(filename) {
        fileNamingState.errorMessage = error
        return
    }

    // Use targetFolderURL if set, otherwise use default folderURL
    let folder = fileNamingState.targetFolderURL 
        ?? fileNamingState.folderURL 
        ?? defaultDocumentsURL()
    
    // ... rest of existing implementation
}
```

#### 4. `ViewModels/SidebarStore.swift`

**Changes:**
- Ensure `recentFolders` is accessible for the dialog
- Add convenience accessor if needed

```swift
/// Most recently accessed folders (for quick-access in file creation)
var recentFolders: [RecentItem] {
    // Assuming RecentItem has a url property and isDirectory flag
    recents.filter { $0.isDirectory }
}
```

### New Components to Create

#### `Views/Components/LocationQuickButton.swift` (optional extraction)

If the button pattern is reused elsewhere, extract to separate file:

```swift
import SwiftUI

/// A compact button for quick location selection in file dialogs
struct LocationQuickButton: View {
    let icon: String
    let label: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10))
                Text(label)
                    .font(.system(size: 11))
                    .lineLimit(1)
            }
            .foregroundColor(isSelected ? Theme.primaryTextColor : Theme.secondaryTextColor)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: Theme.smallRadius)
                    .fill(isSelected ? Theme.accentColor.opacity(0.2) : Theme.tertiaryBackgroundColor)
            )
        }
        .buttonStyle(.plain)
    }
}
```

### Data Flow Diagram

```
┌─────────────────┐     Cmd+N      ┌──────────────────────┐
│   User Input    │ ──────────────▶│   DocumentManager    │
└─────────────────┘                │  startFileCreation() │
                                   └──────────────────────┘
                                            │
                                            │ sets
                                            ▼
                                   ┌──────────────────────┐
                                   │ FileNamingDialogState │
                                   │  - mode: .create      │
                                   │  - folderURL: default │
                                   │  - targetFolderURL: nil│
                                   └──────────────────────┘
                                            │
                                            │ binds to
                                            ▼
┌─────────────────┐               ┌──────────────────────┐
│  SidebarStore   │◀──── reads ───│   FileNamingDialog   │
│ (recentFolders) │               │   (location picker)  │
└─────────────────┘               └──────────────────────┘
                                            │
                                            │ user action
                                            ▼
                                   ┌──────────────────────┐
                                   │   DocumentManager    │
                                   │confirmFileCreation() │
                                   └──────────────────────┘
                                            │
                                            │ creates
                                            ▼
                                   ┌──────────────────────┐
                                   │   File on Disk +     │
                                   │   OpenDocument       │
                                   └──────────────────────┘
```

---

## 5. Edge Cases and Error Handling

### File System Errors

| Error | Detection | User Feedback |
|-------|-----------|---------------|
| **Folder doesn't exist** | Check before creation | "The selected folder no longer exists. Please choose another location." |
| **No write permission** | Catch write error | "You don't have permission to create files here. Please choose another location." |
| **Disk full** | Catch write error | "Not enough disk space. Please free up space or choose another location." |
| **File exists** | Check before creation | "A file with this name already exists." (existing behavior) |
| **Path too long** | Validate combined path | "The file path would be too long. Please choose a shorter name or different location." |

### Folder Picker Errors

| Scenario | Handling |
|----------|----------|
| User cancels folder picker | No change; keep previous location |
| Selected folder is not writable | Show error, don't update location |
| Selected folder is inside app sandbox restricted area | Show error explaining restriction |

### State Synchronization

| Scenario | Handling |
|----------|----------|
| Folder deleted while dialog open | Check existence on confirm; show error if missing |
| Recent folder no longer exists | Filter out stale recents before displaying |
| Sidebar folder changes while dialog open | Dialog keeps its state; not updated dynamically |

### Permission Handling (Sandboxing)

For App Store distribution, markjason uses security-scoped bookmarks:

```swift
private func chooseFolder() {
    let panel = NSOpenPanel()
    panel.canChooseFiles = false
    panel.canChooseDirectories = true
    panel.allowsMultipleSelection = false
    panel.canCreateDirectories = true
    panel.prompt = "Choose"
    panel.message = "Select a folder for the new file"
    panel.directoryURL = targetFolderURL

    if panel.runModal() == .OK, let url = panel.url {
        // Verify we can write to this location
        let testFile = url.appendingPathComponent(".markjason-test-\(UUID().uuidString)")
        do {
            try "test".write(to: testFile, atomically: true, encoding: .utf8)
            try FileManager.default.removeItem(at: testFile)
            
            // Success - update location
            withAnimation(Theme.quickAnimation) {
                state.targetFolderURL = url
            }
        } catch {
            // Show permission error
            state.errorMessage = "Cannot write to this folder. Please choose another location."
        }
    }
}
```

### Input Validation

Existing validation in `DocumentManager.validateFilename()` covers:
- Empty filename
- Invalid characters (`/`, `\`, `:`, `*`, `?`, `"`, `<`, `>`, `|`)
- Leading dot (`.`)

**Additional validation for path:**
```swift
private func validateFullPath(folder: URL, filename: String, ext: String) -> String? {
    let fullPath = folder.appendingPathComponent("\(filename).\(ext)").path
    
    // macOS path limit is typically 1024 characters
    if fullPath.count > 1024 {
        return "The file path would be too long"
    }
    
    // Check for existing file
    if FileManager.default.fileExists(atPath: fullPath) {
        return "A file with this name already exists"
    }
    
    return nil
}
```

---

## 6. Implementation Estimate

### Task Breakdown

| Task | Estimate | Complexity | Dependencies |
|------|----------|------------|--------------|
| Update FileNamingDialog to show location picker in create mode | 2 hours | Low | None |
| Add LocationQuickButton component | 30 min | Low | Theme |
| Implement recent folder quick-access | 1 hour | Low | SidebarStore |
| Update DocumentManager default location logic | 1 hour | Low | FileTreeController, SidebarStore |
| Add keyboard shortcuts for location actions | 1 hour | Medium | None |
| Implement permission checking for folder picker | 1 hour | Medium | None |
| Handle edge cases and error messages | 1.5 hours | Medium | None |
| Testing and refinement | 2 hours | Medium | All above |

### Total Estimate

| Scenario | Time |
|----------|------|
| **Optimistic** (minimal changes work first try) | 6 hours |
| **Realistic** (some iteration needed) | 8-10 hours |
| **Pessimistic** (permission/sandbox issues) | 12 hours |

### Implementation Order

1. **Phase 1: Core functionality** (4 hours)
   - Remove `!isCreateMode` guard in FileNamingDialog
   - Add location picker buttons to create mode
   - Update DocumentManager to use targetFolderURL

2. **Phase 2: Intelligence** (2 hours)
   - Implement intelligent default location logic
   - Add recent folder quick-access button
   - Wire up SidebarStore for recents

3. **Phase 3: Polish** (2-4 hours)
   - Add keyboard shortcuts
   - Implement permission validation
   - Handle edge cases
   - Refine animations and transitions
   - Test all flows

### Testing Checklist

- [ ] `Cmd+N` from Recents home view → Dialog shows Documents as default
- [ ] `Cmd+N` from folder view → Dialog shows current folder as default
- [ ] Click "Documents" button → Path updates, button shows selected state
- [ ] Click "Choose folder..." → NSOpenPanel opens, selection updates path
- [ ] Click "Choose folder..." then Cancel → No change to location
- [ ] Change location then click reset → Returns to original default
- [ ] Create file at new location → File created in correct place
- [ ] Create file with existing name → Error shown
- [ ] Select folder without write permission → Error shown
- [ ] Type filename and press Enter → File created
- [ ] Press Escape → Dialog dismissed, no file created
- [ ] Tab through all controls → Focus order is logical
- [ ] VoiceOver announces all elements correctly

---

## Appendix: Before/After Comparison

### Before

```
┌──────────────────────────────────────────────────────┐
│            # New File                                │
├──────────────────────────────────────────────────────┤
│  [.md] [.json] [.env]                               │
│                                                      │
│  ┌───────────────────────────────────────────┐      │
│  │ Untitled                              .md │      │
│  └───────────────────────────────────────────┘      │
│                                                      │
│  📁 ~/Documents  ← visible but NOT changeable       │
│                                                      │
│            [Cancel]  [Create]                       │
└──────────────────────────────────────────────────────┘
```

### After

```
┌──────────────────────────────────────────────────────┐
│            # New File                                │
├──────────────────────────────────────────────────────┤
│  [.md] [.json] [.env]                               │
│                                                      │
│  ┌───────────────────────────────────────────┐      │
│  │ Untitled                              .md │      │
│  └───────────────────────────────────────────┘      │
│                                                      │
│  📁 ~/Projects/markjason                            │
│  [🕐 my-project] [📄 Documents] [📁+ Choose...]     │
│                                                      │
│            [Cancel]  [Create]                       │
└──────────────────────────────────────────────────────┘
```

---

*Document version: 1.0 — January 2025*
*Author: Claude (specification agent)*
