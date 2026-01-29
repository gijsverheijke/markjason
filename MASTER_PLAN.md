# markjason — Implementation Reference

Native macOS app for reading and editing Markdown and JSON files.

---

## Current State (Jan 2026)

**Shipped:**
- ✅ Core app with markdown + JSON + .env support
- ✅ Syntax highlighting (Highlightr)
- ✅ Raw/Read mode toggle for markdown, JSON, env
- ✅ JSON validation with error location + click-to-jump
- ✅ JSON Read mode (collapsible tree view)
- ✅ Sidebar with recents model (folders + files, no tree)
- ✅ Auto-save with indicator + error handling
- ✅ Tab management with proper state isolation
- ✅ Scratchpad feature (Cmd+Shift+N paste from clipboard)
- ✅ Performance optimizations (async parsing, view caching)

**Recent changes (Jan 28):**
- Filechange monitor to handle externally changed files
- Pivoted sidebar from file browser to recents
- UI Improvements
- Four features have been shipped initial versions and are in testing. Each of these has a FINAL_PLAN.md with details and testing reports/comments
	1. Sidebar improvements: create new folder, file, pinning, UI improvements
	2. CMD+K file search across recents and open tabs
	3. Handling many tabs 
	4. Keyboard shortcuts guidance: superhuman style contextual guidance, updated CMD+? menu, empty state guidance

**Current status - 29 Jan morning**
After testing it appears like implementation has been very incomplete with most things not done. Clawd was tasked with implementing all features fully, but only implemented some of 1 and 2. 

Next step: Start working toward completion | COMMIT EACH STEP WHEN COMPLETED BUT KEEP GOING WITH THE NEXT STEP AFTER THAT!!!!
1. Complete CMD+K to which files are open tabs and which are only in recents. Keep in mind the logic here can be simple because all open tabs are by definition also in recents so it's just and additional small state based on it being open. Make it clear ✅
2. Debug and complete folder and file creation in the sidebar. Write TARGETED AND SMALL TESTS and complete it fully. DO NOT RUN ALL TESTS AT ONCE THERE ARE TOO MANY AND IT WILL CRASH.  ✅
3. Implement tab handling improvements, overflow, shrinking, filename on hover, all that's in the plan. Wait with persistence.
4. Implement the Keyboard shortcut guidance and onboarding. IMPLEMENT FULLY EVERYTHING IN THE PLAN. Use the dev skill

**Active backlog:** See `FEATURE_IDEAS.md` and `BUGS-AND-FINISHES.md`

---

## Project Structure

```
markjason/
├── markjason.xcodeproj
├── markjason/
│   ├── App/
│   │   ├── MarkjasonApp.swift              # Main entry point
│   │   ├── AppDelegate.swift               # AppKit integration
│   │   └── ContentView.swift               # Main window layout + DocumentEditorView
│   │
│   ├── Models/
│   │   ├── Document/
│   │   │   ├── OpenDocument.swift          # Document state model
│   │   │   └── DocumentType.swift          # .md/.json/.env enum
│   │   ├── FileSystem/
│   │   │   ├── FileItem.swift              # File browser item
│   │   │   ├── FileTreeNode.swift          # Tree node for folder contents
│   │   │   └── FolderBookmark.swift        # Security-scoped bookmarks
│   │   └── Settings/
│   │       └── AppSettings.swift           # UserDefaults wrapper
│   │
│   ├── ViewModels/
│   │   ├── DocumentManager.swift           # Tab/document state management
│   │   ├── SidebarStore.swift              # Recents + pins persistence
│   │   └── FileTreeController.swift        # Single folder loading
│   │
│   ├── Views/
│   │   ├── Sidebar/
│   │   │   └── FileBrowserView.swift       # Recents home + folder drill-down
│   │   ├── Editor/
│   │   │   ├── MarkdownPreviewView.swift
│   │   │   ├── JSONEditorView.swift
│   │   │   ├── JSONReadView.swift
│   │   │   ├── EnvReadView.swift
│   │   │   └── SyntaxTextView.swift
│   │   └── Components/
│   │
│   ├── Services/
│   │   ├── SyntaxHighlighter.swift
│   │   ├── MarkdownRenderer.swift
│   │   ├── JSONValidator.swift
│   │   └── AutoSaveService.swift
│   │
│   └── Resources/
│       ├── Assets.xcassets/
│       └── Themes/
│
├── markjasonTests/
└── markjasonUITests/
```

**Note:** FileWatcher.swift, FileBrowserViewModel.swift, and NSOutlineView files were removed in Jan 2026 sidebar pivot. See `filebrowserperformance.md` for rationale.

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

---

## Dependencies

**Swift Package Manager:**
```swift
.package(url: "https://github.com/raspu/Highlightr.git", from: "2.3.0")
```

---
## Distribution

```bash
# Archive
xcodebuild -scheme markjason -configuration Release archive

# Create DMG
hdiutil create -volname markjason -srcfolder app.app markjason.dmg

# Sign + Notarize
codesign --sign "Developer ID Application: ..." markjason.dmg
xcrun notarytool submit markjason.dmg --keychain-profile "..." --wait
xcrun stapler staple markjason.dmg
```

---

*Reference doc — see FEATURE_IDEAS.md for active backlog*
