# markjason — Implementation Reference

Native macOS app for reading and editing Markdown and JSON files.

---

## Current State (Jan 2026)

**Shipped:**
- ✅ Core app with markdown + JSON + .env support
- ✅ Syntax highlighting (Highlightr)
- ✅ Raw/Read mode/Users/gijsmini/projects/markjason/BRAND.md toggle for markdow/Users/gijsmini/projects/markjason/LEARNINGS.mdn, JSON, env
- ✅ JSON validation with error location + click-to-jump
- ✅ JSON Read mode (collapsible tree view)
- ✅ Sidebar with recents model (folders + files, no tree)
- ✅ Auto-save with indicator + error handling
- ✅ Tab management with proper state isolation
- ✅ Scratchpad feature (Cmd+Shift+N paste from clipboard)
- ✅ Performance optimizations (async parsing, view caching)

**Recent changes (Jan 29):**
- Filechange monitor to handle externally changed files
- Pivoted sidebar from file browser to recents
- UI Improvements
- Four features have been shipped initial versions and are in testing. Each of these has a FINAL_PLAN.md with details and testing reports/comments
	1. Sidebar improvements: create new folder, file, pinning, UI improvements
	2. CMD+K file search across recents and open tabs
	3. Handling many tabs 
	4. Keyboard shortcuts guidance: superhuman style contextual guidance, updated CMD+? menu, empty state guidance
- Architecture change in autoSave to resolve a list of fundamental problems with failing silently

**Current status - 29 Jan afternoon**
Completed all remaining features: 
- Tab bar fixes, 
- Shortcut guidance
- Remove recents from sidebar
- Create new folder/file fixes
- UI improvements, Apollo stype indicators
- Fixed Read mode block quotes
- Fixed auto-save, refactored system to have one source of truth
- Tab bar improvements, shrinking, counter
- Copy as image from readview for markdown
- Cleared build warnings

Next steps: 
1. Simplify and optimize code without changing any functionality or UI
2. Improve performance of the app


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

## Platform

**Deployment Target:** macOS 14.0 (Sonoma)
**Architectures:** Universal (Intel + Apple Silicon)

Decision: Stick with macOS 14 rather than bumping to 15. The app uses macOS 14 APIs (`@Bindable`, two-parameter `onChange`, Observation framework) but nothing 15-specific. Broader compatibility with no functional tradeoff.

---

## Dependencies

**Swift Package Manager:**
```swift
.package(url: "https://github.com/raspu/Highlightr.git", from: "2.3.0")
```

---
## Distribution

**Landing page:** https://markjason.sh (GitHub Pages from `markjason-landing` repo)
**Domains:** markjason.sh (main), markjason.app (redirects to .sh)

### Prerequisites

1. **Apple Developer Program** ($99/year)
   - Enroll at https://developer.apple.com/programs/
   - Required for: Developer ID certificate, notarization, distribution outside App Store
   - Takes 24-48 hours for approval

2. **Developer ID Certificate**
   - In Xcode: Settings → Accounts → Manage Certificates → + → Developer ID Application
   - Or via Apple Developer portal: Certificates, Identifiers & Profiles

3. **App-specific password** (for notarization)
   - Generate at https://appleid.apple.com → Security → App-Specific Passwords
   - Store in Keychain: `xcrun notarytool store-credentials "markjason-notary" --apple-id YOUR_APPLE_ID --team-id YOUR_TEAM_ID`

### Local Build & Sign (Manual)

```bash
# 1. Archive the app
xcodebuild -project markjason/markjason.xcodeproj \
  -scheme markjason \
  -configuration Release \
  -archivePath build/markjason.xcarchive \
  archive

# 2. Export the app
xcodebuild -exportArchive \
  -archivePath build/markjason.xcarchive \
  -exportPath build/ \
  -exportOptionsPlist ExportOptions.plist

# 3. Create DMG
hdiutil create -volname "markjason" \
  -srcfolder build/markjason.app \
  -ov -format UDZO \
  build/markjason.dmg

# 4. Sign the DMG
codesign --sign "Developer ID Application: Your Name (TEAM_ID)" \
  --options runtime \
  build/markjason.dmg

# 5. Notarize
xcrun notarytool submit build/markjason.dmg \
  --keychain-profile "markjason-notary" \
  --wait

# 6. Staple the ticket
xcrun stapler staple build/markjason.dmg
```

### ExportOptions.plist

Create `ExportOptions.plist` in repo root:
```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key>
    <string>developer-id</string>
    <key>teamID</key>
    <string>YOUR_TEAM_ID</string>
    <key>signingStyle</key>
    <string>automatic</string>
</dict>
</plist>
```

### GitHub Actions (Automated)

Once local signing works, automate with GitHub Actions:

1. **Add secrets to repo** (Settings → Secrets):
   - `APPLE_CERTIFICATE_BASE64` — Developer ID cert exported as .p12, base64 encoded
   - `APPLE_CERTIFICATE_PASSWORD` — password for the .p12
   - `APPLE_ID` — your Apple ID email
   - `APPLE_TEAM_ID` — 10-char team ID
   - `APPLE_APP_PASSWORD` — app-specific password
   - `KEYCHAIN_PASSWORD` — random password for temp keychain

2. **Create workflow** `.github/workflows/release.yml`:
   - Trigger on version tag push (`v*`)
   - Build, sign, notarize, create DMG
   - Upload to GitHub Release

3. **Release flow**:
   ```bash
   # Bump version in Xcode, commit
   git tag v1.0.0
   git push origin v1.0.0
   # → Actions builds DMG → Creates Release with DMG attached
   ```

### GitHub Releases

- DMGs hosted via GitHub Releases (free, even on private repos)
- Download URL pattern: `https://github.com/gijsverheijke/markjason/releases/latest/download/markjason.dmg`
- Landing page download button points to this URL

### Next Steps (TODO)

- [ ] Enroll in Apple Developer Program
- [ ] Generate Developer ID certificate
- [ ] Create app-specific password and store in Keychain
- [ ] Test local build + sign + notarize flow
- [ ] Create ExportOptions.plist
- [ ] Set up GitHub secrets
- [ ] Create release workflow
- [ ] Update landing page download button with release URL
- [ ] Test end-to-end: tag push → DMG → download → install

---

*Reference doc — see FEATURE_IDEAS.md for active backlog*
