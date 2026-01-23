# Implementation Plan: markjason

A native macOS app for reading and editing Markdown and JSON files.

---

## TODO

**Editing:**
- Editing currently is weird. When typing the font is different (smaller) and then it changes after a while. Typing experience should be improved -- fast, smooth perfect. ✅ DONE

**File creation:** ✅ DONE
- When creating a new file, we need to give it a filename that should be the first step:

	- Create file ✅
	- Type for filename ✅
	- Enter ✅
	- Start typing content ✅ (fixed - now focuses editor after naming)

**small things**
- For some reason Autosave was off when the app first opened. Double check that it's on by default ✅
- For some reason it is sometimes hard to switch between render and raw. Button seems not always to respond ✅

**Logic to swith raw and render** ✅ DONE
- It should remember the last choice ✅
- When I'm in reader mode, and I click anywhere in the file it should just switch to raw mode and allow me to edit ✅
- Hotkey to switch: CMD+E ✅ 

**Additional functions to add:**
- close all, close saved buttons in the tabs bar (what UI? Familiar pattern from VS Code) ✅
- Ability to move files in the file browser ✅
- Create and rename files in the file browser ✅
- Rename files in the tabs bar ✅
- A simple, nice looking markdown syntax guide that opens up. Easily accessible ✅
- Keyboard shortcuts to switch tabs, what are they? Create another simple keyboard shortcut guide under "CMD+?" ✅
  - Tab navigation: Cmd+Shift+] (next), Cmd+Shift+[ (previous), Cmd+1-9 (switch to tab)
  - Keyboard shortcuts guide accessible via Cmd+/ or Help menu ✅
- We should be able to use common shortcuts like CMD+B to make bold text. It should immediately create the syntax with the cursor in the right place, so that the user can just keep typing, e.g. for bold: **{cursor}** ✅

## Bugs
- Content from one file got saved into a different file (via tabs I think when switching tabs fast). It caused a loss of content in the latter file, obviously this should be impossible
- The app crashed once
- It's not FAST ENOUGH'


## Project Structure

```
markjason/
├── markjason.xcodeproj
├── markjason/
│   ├── App/
│   │   ├── MarkjasonApp.swift              # Main entry point with DocumentGroup
│   │   ├── AppDelegate.swift               # AppKit integration for file associations
│   │   └── ContentView.swift               # Main window layout
│   │
│   ├── Models/
│   │   ├── Document/
│   │   │   ├── MarkjasonDocument.swift     # FileDocument conformance
│   │   │   └── DocumentType.swift          # Enum for .md/.json
│   │   ├── FileSystem/
│   │   │   ├── FileItem.swift              # File browser item model
│   │   │   ├── FolderBookmark.swift        # Security-scoped bookmark storage
│   │   │   └── FileWatcher.swift           # FSEvents monitoring
│   │   └── Settings/
│   │       └── AppSettings.swift           # UserDefaults wrapper
│   │
│   ├── ViewModels/
│   │   ├── DocumentViewModel.swift
│   │   ├── FileBrowserViewModel.swift
│   │   ├── EditorViewModel.swift
│   │   └── JSONValidationViewModel.swift
│   │
│   ├── Views/
│   │   ├── MainWindow/
│   │   │   ├── MainWindowView.swift        # NavigationSplitView layout
│   │   │   └── ToolbarView.swift
│   │   ├── Sidebar/
│   │   │   ├── FileBrowserView.swift
│   │   │   ├── FileRowView.swift
│   │   │   └── FolderRowView.swift
│   │   ├── Editor/
│   │   │   ├── EditorContainerView.swift
│   │   │   ├── MarkdownEditorView.swift
│   │   │   ├── MarkdownPreviewView.swift
│   │   │   ├── JSONEditorView.swift
│   │   │   └── SyntaxTextView.swift        # NSViewRepresentable wrapper
│   │   ├── Components/
│   │   │   ├── AutoSaveIndicator.swift
│   │   │   ├── JSONValidityBadge.swift
│   │   │   ├── ModeToggle.swift
│   │   │   └── EmptyStateView.swift
│   │   └── Onboarding/
│   │       └── DefaultAppPromptView.swift
│   │
│   ├── Services/
│   │   ├── SyntaxHighlighter.swift         # Highlightr wrapper
│   │   ├── MarkdownRenderer.swift          # MD -> AttributedString
│   │   ├── JSONValidator.swift
│   │   ├── AutoSaveService.swift
│   │   └── DefaultAppService.swift
│   │
│   ├── Utilities/
│   │   ├── Constants.swift
│   │   ├── Theme.swift
│   │   └── Extensions/
│   │
│   ├── Resources/
│   │   ├── Assets.xcassets/
│   │   └── Themes/
│   │       └── markjason-dark.css          # Custom Highlightr theme
│   │
│   ├── Info.plist
│   └── markjason.entitlements
│
├── markjasonTests/
└── markjasonUITests/
```

---

## Architecture: MVVM

```
┌─────────────────────────────────────────────────────────────────┐
│  App Layer: MarkjasonApp.swift (DocumentGroup + WindowGroup)    │
└─────────────────────────────────────────────────────────────────┘
                                │
┌─────────────────────────────────────────────────────────────────┐
│  View Layer: SwiftUI Views (declarative, stateless)             │
└─────────────────────────────────────────────────────────────────┘
                                │ @StateObject / @ObservedObject
┌─────────────────────────────────────────────────────────────────┐
│  ViewModel Layer: @Observable classes (state + business logic)  │
└─────────────────────────────────────────────────────────────────┘
                                │
┌─────────────────────────────────────────────────────────────────┐
│  Service Layer: Stateless utilities (highlighting, validation)  │
└─────────────────────────────────────────────────────────────────┘
                                │
┌─────────────────────────────────────────────────────────────────┐
│  Model Layer: Data structures (FileDocument, FileItem, etc.)    │
└─────────────────────────────────────────────────────────────────┘
```

**Key decisions:**
- Use `DocumentGroup` with `FileDocument` for native macOS document behavior
- Use `@Observable` macro (macOS 14+) for simpler state management
- Wrap `NSTextView` via `NSViewRepresentable` for syntax highlighting (SwiftUI's `TextEditor` lacks hooks)

---

## Implementation Phases

### Phase 1: Project Setup & Core Infrastructure
- Create Xcode project with SwiftUI App lifecycle
- Configure `Info.plist` for file type associations (UTIs for .md, .json)
- Set up entitlements for sandbox + file system access
- Add Highlightr via Swift Package Manager
- Create dark theme infrastructure (`Theme.swift`)
- Implement basic `MarkjasonDocument` (FileDocument conformance)

**Deliverable:** App launches, opens .md and .json files from Finder

### Phase 2: Text Editor with Syntax Highlighting
- Build `SyntaxTextView` (NSViewRepresentable wrapping NSTextView)
- Integrate Highlightr for live syntax highlighting
- Create custom dark theme CSS for highlight.js
- Implement JSON and Markdown highlighting
- Add basic editing functionality with proper keyboard handling

**Deliverable:** Can edit files with live syntax highlighting

### Phase 3: Markdown Preview Mode
- Build Markdown renderer using `AttributedString` (or MarkdownUI if needed)
- Create `MarkdownPreviewView` for formatted display
- Implement raw/preview toggle with smooth animation
- Style preview with serif typography for readability

**Deliverable:** Toggle between raw editing and formatted preview for Markdown

### Phase 4: JSON Validation
- Implement `JSONValidator` service using `JSONSerialization`
- Create error model with line/column information
- Build `JSONValidityBadge` component (green checkmark / red X)
- Show inline error markers in editor
- Add instant validation (debounced on keystroke)

**Deliverable:** Real-time JSON validity feedback

### Phase 5: File Browser Sidebar
- Implement `FileItem` model with recursive children
- Build folder tree traversal
- Create `FileBrowserView` with `OutlineGroup`
- Add security-scoped bookmarks for persistent folder access
- Implement folder selection via `NSOpenPanel`
- Add file type color coding (blue for .md, orange for .json)
- Add file watching for external changes (FSEvents)

**Deliverable:** Collapsible sidebar showing folder contents

### Phase 6: Auto-Save and Undo/Redo
- Implement `AutoSaveService` with 500ms debouncing
- Create `AutoSaveIndicator` UI (saved/saving/unsaved states)
- Add toggle in toolbar to enable/disable auto-save
- Integrate with `NSUndoManager`
- Add undo/redo keyboard shortcuts (Cmd+Z, Cmd+Shift+Z)

**Deliverable:** Auto-save with clear status, robust undo/redo

### Phase 7: Drag-and-Drop and Polish
- Implement `onDrop` for file URLs on window
- Support dropping files onto Dock icon
- Add smooth animations throughout (state transitions, toggles)
- Add loading states and empty states
- Polish typography and spacing

**Deliverable:** Files can be dropped to open, polished feel

### Phase 8: Default App Prompt and Distribution
- Build first-launch onboarding flow
- Implement default app registration (`LSSetDefaultRoleHandlerForContentType`)
- Create DMG packaging script
- Set up code signing with Developer ID
- Implement notarization workflow with `notarytool`
- Staple notarization ticket to DMG

**Deliverable:** Distributable, notarized DMG

---

## Critical Files to Create

### 1. MarkjasonDocument.swift
```swift
struct MarkjasonDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .markdown] }
    var text: String
    var documentType: DocumentType

    init(configuration: ReadConfiguration) throws {
        // Read file content, detect type from contentType
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        // Write as UTF-8
    }
}
```

### 2. SyntaxTextView.swift
- NSViewRepresentable wrapping NSTextView
- Highlightr integration for live highlighting
- Coordinator as NSTextViewDelegate
- Dark theme colors for background, text, cursor

### 3. Info.plist - Document Types
```xml
<key>CFBundleDocumentTypes</key>
- Markdown: net.daringfireball.markdown, .md/.markdown extensions
- JSON: public.json, .json extension
- LSHandlerRank: Alternate (not claiming ownership)
```

### 4. markjason.entitlements
```xml
- com.apple.security.app-sandbox: true
- com.apple.security.files.user-selected.read-write: true
- com.apple.security.files.bookmarks.app-scope: true
```

---

## Dependencies

**Swift Package Manager:**
```swift
.package(url: "https://github.com/raspu/Highlightr.git", from: "2.3.0")
```

Highlightr wraps highlight.js, supports 185 languages and 89 themes. Uses JavaScriptCore.

---

## Testing Strategy

**Unit Tests:**
- `JSONValidatorTests`: Valid/invalid JSON, error location extraction
- `MarkdownRendererTests`: Various markdown inputs
- `FileItemTests`: Tree building, filtering
- `AutoSaveServiceTests`: Debouncing, state transitions

**UI Tests:**
- Open file from Finder
- Drag-and-drop to open
- Toggle raw/preview mode
- Sidebar collapse/expand
- Undo/redo actions

**Manual Testing:**
- App opens in under 1 second
- Memory usage under 50MB
- Large files (10MB+) don't freeze UI
- Smooth 60fps animations

---

## Distribution

**Build and notarize script:**
```bash
# 1. Archive
xcodebuild -scheme markjason -configuration Release archive

# 2. Export with Developer ID
xcodebuild -exportArchive -exportOptionsPlist ExportOptions.plist

# 3. Create DMG
hdiutil create -volname markjason -srcfolder app.app markjason.dmg

# 4. Sign DMG
codesign --sign "Developer ID Application: ..." markjason.dmg

# 5. Notarize
xcrun notarytool submit markjason.dmg --keychain-profile "..." --wait

# 6. Staple
xcrun stapler staple markjason.dmg
```

**Requirements:**
- Apple Developer Program ($99/year)
- Developer ID Application certificate
- App-specific password for notarytool

---

## Verification Plan

1. **Build and launch**: `Cmd+R` in Xcode, verify app opens instantly
2. **Open files**: Double-click .md and .json files in Finder
3. **Drag-drop**: Drop files onto app window and Dock icon
4. **Syntax highlighting**: Type in editor, verify colors update
5. **Markdown preview**: Toggle mode, verify formatted rendering
6. **JSON validation**: Edit JSON, verify validity badge updates
7. **File browser**: Open folder, navigate, verify color coding
8. **Auto-save**: Edit file, verify indicator, close and reopen
9. **Undo/redo**: Make changes, Cmd+Z / Cmd+Shift+Z
10. **Performance**: Open 10MB file, verify no freeze
11. **Distribution**: Build DMG, install on clean Mac, verify notarization
