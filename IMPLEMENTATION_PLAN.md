# markjason — Implementation Reference

Native macOS app for reading and editing Markdown and JSON files.

---

## Current State (Jan 2026)

**Shipped:**
- ✅ Core app with markdown + JSON support
- ✅ Syntax highlighting (Highlightr)
- ✅ Raw/Read mode toggle for markdown
- ✅ JSON validation with error location + click-to-jump
- ✅ JSON Read mode (collapsible tree view)
- ✅ File browser sidebar
- ✅ Auto-save with indicator
- ✅ Tab management
- ✅ Scratchpad feature (Cmd+Shift+N paste from clipboard)
- ✅ Performance optimizations (async parsing, view caching)

**Active backlog:** See `FEATURE_IDEAS.md`

---

## Project Structure

```
markjason/
├── markjason.xcodeproj
├── markjason/
│   ├── App/
│   │   ├── MarkjasonApp.swift              # Main entry point
│   │   ├── AppDelegate.swift               # AppKit integration
│   │   └── ContentView.swift               # Main window layout
│   │
│   ├── Models/
│   │   ├── Document/
│   │   │   ├── MarkjasonDocument.swift     # FileDocument conformance
│   │   │   └── DocumentType.swift          # .md/.json/.env enum
│   │   ├── FileSystem/
│   │   │   ├── FileItem.swift              # File browser item
│   │   │   ├── FolderBookmark.swift        # Security-scoped bookmarks
│   │   │   └── FileWatcher.swift           # FSEvents monitoring
│   │   └── Settings/
│   │       └── AppSettings.swift           # UserDefaults wrapper
│   │
│   ├── ViewModels/
│   │   ├── DocumentViewModel.swift
│   │   ├── FileBrowserViewModel.swift
│   │   └── EditorViewModel.swift
│   │
│   ├── Views/
│   │   ├── MainWindow/
│   │   ├── Sidebar/
│   │   ├── Editor/
│   │   │   ├── MarkdownEditorView.swift
│   │   │   ├── MarkdownPreviewView.swift
│   │   │   ├── JSONEditorView.swift
│   │   │   ├── JSONReadView.swift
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
