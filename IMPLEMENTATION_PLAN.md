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

**Recent changes (Jan 27):**
- Pivoted sidebar from NSOutlineView tree to recents-based model
- Fixed critical tab-switch document mismatch bug
- Fixed silent save failures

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

## Key Files Reference

### Document Model
- `MarkjasonDocument.swift` — FileDocument conformance, read/write
- `DocumentType.swift` — Enum for .md/.json/.env with content detection

### Editor
- `SyntaxTextView.swift` — NSViewRepresentable wrapping NSTextView + Highlightr
- `JSONReadView.swift` — Collapsible tree view for JSON

### Info.plist
- UTIs: `net.daringfireball.markdown`, `public.json`
- LSHandlerRank: Alternate

### Entitlements
- `com.apple.security.app-sandbox: true`
- `com.apple.security.files.user-selected.read-write: true`
- `com.apple.security.files.bookmarks.app-scope: true`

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
