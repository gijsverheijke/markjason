# Sparkle Auto-Update Integration

## Overview

Integrate [Sparkle 2](https://sparkle-project.org/) for automatic updates in markjason. Users downloading the DMG will get prompted when new versions are available.

## Architecture

```
┌─────────────────┐     checks      ┌──────────────────────┐
│   markjason     │ ───────────────▶│  GitHub Releases     │
│   (user's Mac)  │                 │  - appcast.xml       │
│                 │ ◀─────────────  │  - markjason-X.Y.dmg │
│   [Sparkle]     │   downloads     └──────────────────────┘
└─────────────────┘
```

## Implementation Steps

### 1. Add Sparkle Package (Xcode)

In Xcode:
1. File → Add Package Dependencies
2. Enter: `https://github.com/sparkle-project/Sparkle`
3. Version: `2.0.0` up to next major
4. Add `Sparkle` framework to markjason target

### 2. Generate EdDSA Keys

Sparkle uses EdDSA signatures to verify updates are authentic.

```bash
# One-time setup - generates key pair
# Run from markjason project directory
cd /Users/gijsmini/projects/markjason

# Download and run Sparkle's key generator
curl -L https://github.com/sparkle-project/Sparkle/releases/download/2.6.4/Sparkle-2.6.4.tar.xz | tar xJ
./Sparkle-2.6.4/bin/generate_keys

# This outputs:
# - Private key: stored in Keychain (KEEP SECRET, never commit)
# - Public key: a base64 string to add to Info.plist
```

Save the public key output - you'll need it for step 4.

### 3. Create Updater Controller

Create new file: `Services/UpdaterController.swift`

```swift
import Foundation
import Sparkle

final class UpdaterController: ObservableObject {
    private let updaterController: SPUStandardUpdaterController
    
    var updater: SPUUpdater {
        updaterController.updater
    }
    
    init() {
        // Create updater with default UI
        updaterController = SPUStandardUpdaterController(
            startingUpdater: true,
            updaterDelegate: nil,
            userDriverDelegate: nil
        )
    }
    
    func checkForUpdates() {
        updater.checkForUpdates()
    }
}
```

### 4. Update Info.plist

Add these keys to `markjason/Info.plist`:

```xml
<!-- Sparkle Configuration -->
<key>SUFeedURL</key>
<string>https://github.com/gijsverheijke/markjason/releases/latest/download/appcast.xml</string>

<key>SUPublicEDKey</key>
<string>YOUR_PUBLIC_EDKEY_HERE</string>

<!-- Optional: Check for updates automatically -->
<key>SUEnableAutomaticChecks</key>
<true/>

<!-- Optional: Download updates automatically in background -->
<key>SUAutomaticallyUpdate</key>
<false/>
```

### 5. Integrate into App

Update `MarkjasonApp.swift`:

```swift
import SwiftUI
import Sparkle  // Add import

@main
struct MarkjasonApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @State private var documentManager = DocumentManager.shared
    
    // Add updater controller
    private let updaterController = UpdaterController()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 800, minHeight: 500)
                .preferredColorScheme(.dark)
        }
        .defaultSize(width: 1200, height: 800)
        .commands {
            // ... existing commands ...
            
            // Add after help commands or in new app menu group
            CommandGroup(after: .appInfo) {
                Button("Check for Updates...") {
                    updaterController.checkForUpdates()
                }
            }
        }
        
        Settings {
            SettingsView(updater: updaterController.updater)
        }
    }
}
```

Update `SettingsView`:

```swift
import Sparkle

struct SettingsView: View {
    @AppStorage("autoSaveEnabled") private var autoSaveEnabled = true
    
    private let updater: SPUUpdater
    @State private var automaticallyChecks: Bool = true
    
    init(updater: SPUUpdater) {
        self.updater = updater
    }

    var body: some View {
        Form {
            Section("General") {
                Toggle("Auto-save documents", isOn: $autoSaveEnabled)
            }
            
            Section("Updates") {
                Toggle("Automatically check for updates", isOn: $automaticallyChecks)
                    .onChange(of: automaticallyChecks) { _, newValue in
                        updater.automaticallyChecksForUpdates = newValue
                    }
                    .onAppear {
                        automaticallyChecks = updater.automaticallyChecksForUpdates
                    }
            }
        }
        .padding()
        .frame(width: 350)
    }
}
```

### 6. Release Workflow

Create `.github/scripts/create-release.sh`:

```bash
#!/bin/bash
set -e

VERSION=$1
if [ -z "$VERSION" ]; then
    echo "Usage: ./create-release.sh 1.0.0"
    exit 1
fi

# Build release
xcodebuild -project markjason/markjason.xcodeproj \
    -scheme markjason \
    -configuration Release \
    -archivePath build/markjason.xcarchive \
    archive

# Export app
xcodebuild -exportArchive \
    -archivePath build/markjason.xcarchive \
    -exportPath build/export \
    -exportOptionsPlist ExportOptions.plist

# Create DMG
create-dmg \
    --volname "markjason" \
    --window-size 600 400 \
    --icon-size 100 \
    --icon "markjason.app" 150 200 \
    --app-drop-link 450 200 \
    "build/markjason-${VERSION}.dmg" \
    "build/export/markjason.app"

# Sign the update for Sparkle
./Sparkle-2.6.4/bin/sign_update "build/markjason-${VERSION}.dmg"

# Output the signature - add this to appcast.xml
echo "Add this edSignature to appcast.xml"
```

### 7. Appcast Template

Create `appcast.xml` template (update with each release):

```xml
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>markjason Updates</title>
    <language>en</language>
    
    <item>
      <title>Version 1.1.0</title>
      <pubDate>Mon, 27 Jan 2026 10:00:00 +0800</pubDate>
      <sparkle:version>2</sparkle:version>
      <sparkle:shortVersionString>1.1.0</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>13.0</sparkle:minimumSystemVersion>
      <description><![CDATA[
        <h2>What's New</h2>
        <ul>
          <li>Feature 1</li>
          <li>Bug fix 2</li>
        </ul>
      ]]></description>
      <enclosure 
        url="https://github.com/gijsverheijke/markjason/releases/download/v1.1.0/markjason-1.1.0.dmg"
        sparkle:edSignature="SIGNATURE_FROM_SIGN_UPDATE"
        length="12345678"
        type="application/octet-stream"/>
    </item>
    
  </channel>
</rss>
```

## File Changes Summary

| File | Change |
|------|--------|
| `markjason.xcodeproj` | Add Sparkle package dependency |
| `Info.plist` | Add SUFeedURL, SUPublicEDKey |
| `Services/UpdaterController.swift` | New file |
| `App/MarkjasonApp.swift` | Add "Check for Updates" menu, pass updater to Settings |
| `App/SettingsView.swift` | Add automatic updates toggle |
| `.github/scripts/create-release.sh` | Release automation |
| `appcast.xml` | Release feed (in releases) |

## Release Checklist

1. [ ] Bump version in Xcode (CFBundleShortVersionString + CFBundleVersion)
2. [ ] Archive and export notarized app
3. [ ] Create DMG with create-dmg
4. [ ] Run `sign_update` on DMG, copy signature
5. [ ] Update appcast.xml with new entry
6. [ ] Create GitHub release, upload DMG + appcast.xml
7. [ ] Test update flow on a machine with old version

## Notes

- **No sandbox**: markjason isn't sandboxed, so Sparkle works normally
- **EdDSA key**: Private key stays in Keychain, never commit it
- **GitHub hosting**: Free, reliable, works with Sparkle
- **Notarization**: Still needed for Gatekeeper; Sparkle handles updates after that

## Resources

- [Sparkle Documentation](https://sparkle-project.org/documentation/)
- [Sparkle GitHub](https://github.com/sparkle-project/Sparkle)
- [create-dmg](https://github.com/create-dmg/create-dmg) - `brew install create-dmg`
