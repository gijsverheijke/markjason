# markjason Testing Guide

## Quick Start

### Prerequisites

1. **Select Xcode** (one-time setup):
   ```bash
   sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
   ```

2. **Resolve dependencies**:
   ```bash
   cd markjason
   xcodebuild -resolvePackageDependencies -scheme markjason -project markjason.xcodeproj
   ```

## Running Tests

### From Command Line

**All tests:**
```bash
cd markjason
xcodebuild test -scheme markjason -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO
```

**Unit tests only:**
```bash
xcodebuild test -scheme markjason -destination 'platform=macOS' -only-testing:markjasonTests CODE_SIGNING_ALLOWED=NO
```

**UI tests only:**
```bash
xcodebuild test -scheme markjason -destination 'platform=macOS' -only-testing:markjasonUITests CODE_SIGNING_ALLOWED=NO
```

### From Xcode

1. Open `markjason/markjason.xcodeproj`
2. Press `⌘U` to run all tests
3. Or use Test Navigator (`⌘6`) to run specific tests

## Test Structure

```
markjason/
├── markjasonTests/           # Unit tests
│   ├── AutoSaveServiceTests.swift
│   ├── FileItemTests.swift
│   ├── JSONValidatorTests.swift
│   └── SnapshotTests.swift   # Visual regression (needs setup)
│
└── markjasonUITests/         # E2E/UI tests
    ├── MarkjasonUITests.swift
    └── MarkjasonUITestsLaunchTests.swift
```

## Test Categories

### Unit Tests (`markjasonTests`)

- **AutoSaveServiceTests** - Auto-save state machine and triggers
- **FileItemTests** - File detection, directory handling, lazy loading
- **JSONValidatorTests** - JSON validation and formatting
- **SnapshotTests** - Visual regression (see setup below)

### UI Tests (`markjasonUITests`)

- **App launch** - Window creation, welcome view
- **Document creation** - New markdown/JSON files, naming dialog
- **Mode toggle** - Raw/Read switching, keyboard shortcuts
- **Tab management** - Multiple docs, navigation, closing
- **Menu commands** - File, View, Help menu items
- **Accessibility** - VoiceOver labels, keyboard navigation
- **Performance** - Launch time, document creation speed

## Adding Snapshot Testing

To enable visual regression tests:

1. **Add swift-snapshot-testing package in Xcode:**
   - File > Add Package Dependencies
   - URL: `https://github.com/pointfreeco/swift-snapshot-testing`
   - Add to `markjasonTests` target

2. **Uncomment code in `SnapshotTests.swift`**

3. **Record reference snapshots:**
   ```swift
   override func setUp() {
       super.setUp()
       isRecording = true  // Set to true once to record
   }
   ```

4. **Run tests to generate snapshots**, then set `isRecording = false`

5. **Commit `__Snapshots__` folder** to version control

## CI/CD

GitHub Actions workflow is configured in `.github/workflows/tests.yml`:

- Runs on push to `main`/`develop` and PRs
- Builds and runs unit tests
- Runs UI tests (with `continue-on-error` for flakiness)
- Uploads test results as artifacts

### Required Secrets

None required - tests run without code signing.

## Accessibility Identifiers

Key views have accessibility identifiers for reliable UI testing:

| View | Identifier |
|------|------------|
| Welcome view | `welcomeView` |
| New Document button | `newDocumentButton` |
| Open Folder button | `openFolderButton` |
| Mode toggle | `modeToggle` |
| Raw mode button | `rawModeButton` |
| Read mode button | `readModeButton` |

## Troubleshooting

### "xcodebuild requires Xcode"
```bash
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
```

### UI tests failing in CI
UI tests can be flaky due to timing. The workflow has `continue-on-error: true` for UI tests. For critical flows, consider:
- Adding explicit waits (`waitForExistence`)
- Using accessibility identifiers instead of text matching
- Running tests multiple times locally before committing

### Snapshot tests failing after UI changes
1. Review the diff in `__Snapshots__/__Snapshots__/` folder
2. If changes are intentional, set `isRecording = true` and re-run
3. Commit new reference snapshots
