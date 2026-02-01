# Refactoring Plan: DRY, Simplification, and Performance

## Overview
Three workstreams prioritized by impact and risk.

---

## Phase 1: DRY Quick Wins (Low Risk)

### 1.1 Create FileTypeHelper Utility
**Files to create:** `Utilities/FileTypeHelper.swift`
**Files to update:**
- `Views/Components/SearchResultRow.swift` (lines 66-86)
- `Views/Sidebar/FileBrowserView.swift` (lines 302-319, 501-519)
- `Views/Sidebar/PinnedItemRow.swift` (lines 77-95)

Extract duplicated file type detection (8+ instances):
```swift
enum FileTypeHelper {
    static func iconName(for url: URL, isDirectory: Bool) -> String
    static func iconColor(for url: URL, isDirectory: Bool) -> Color
}
```

### 1.2 Consolidate LED Gradient Functions
**File:** `Utilities/Theme.swift` (lines 120-157)

Replace 4 nearly identical functions with single parameterized version:
```swift
static func ledGradient(color: LEDColor = .warm, radius: CGFloat = 20) -> RadialGradient
enum LEDColor { case warm, error, success, warning }
```

### 1.3 Consolidate Button Styles
**Create:** `Utilities/ButtonStyles.swift`
**Move from:**
- `Views/Onboarding/DefaultAppPromptView.swift` (PrimaryButtonStyle, SecondaryButtonStyle)
- `Views/Components/UnsavedChangesDialog.swift` (DestructiveButtonStyle)
- `Views/Components/FileNamingDialog.swift` (CancelButton styles)

### 1.4 Create CardBackground Modifier
**File:** `Utilities/Theme.swift`

Extract repeated RoundedRectangle+border pattern (40+ instances):
```swift
extension View {
    func cardBackground(fill: some ShapeStyle, stroke: Color, cornerRadius: CGFloat) -> some View
}
```

---

## Phase 2: Performance Fixes (Medium Risk, High Impact)

### 2.1 Document View Memory Leak - DO NOT CHANGE!!!
**File:** `App/ContentView.swift` (lines 70-77)

**Problem:** ForEach keeps ALL document views alive (20 docs = 200-600MB hidden).
**Solution:** This is deliberate for instant switching. Markdown is tiny, the RAM savings are not worth the loss in performance:
```swift
if let doc = documentManager.selectedDocument {
    DocumentEditorView(document: doc, isSelected: true)
        .id(doc.id)
}
```

### 2.2 Add Dictionary Index to DocumentManager
**File:** `ViewModels/DocumentManager.swift`

Replace O(n) linear searches with O(1) dictionary lookup:
```swift
private var documentsById: [UUID: OpenDocument] = [:]
func document(byId id: UUID) -> OpenDocument? { documentsById[id] }
```

### 2.3 Cache Search Overlay Sets
**File:** `ViewModels/SearchOverlayViewModel.swift` (lines 139-186)

Cache pinnedPaths and openTabPaths Sets instead of recreating on every keystroke.

### 2.4 Memoize Token Estimation
**File:** `ViewModels/DocumentManager.swift` (OpenDocument.estimatedTokenCount)

Store computed value, invalidate on text change instead of computing every render.

### 2.5 Remove Redundant File Watcher Polling
**File:** `Services/FileWatcherService.swift` (lines 114-123)

DispatchSource already monitors files - remove 500ms polling backup.

---

## Phase 3: View Decomposition (Low Risk)

### 3.1 Extract from ContentView.swift (1,159 lines)
**Create:**
- `Views/Editor/DocumentEditorView.swift` (lines 350-674, 324 lines)
- `Views/Editor/DocumentToolbar.swift` (lines 676-948, 272 lines)
- `Views/Components/WelcomeView.swift` (lines 951-1021)

### 3.2 Extract from SyntaxTextView.swift (923 lines)
**Create:**
- `Views/Editor/SyntaxTextViewCoordinator.swift` (Coordinator class)
- `Views/Editor/SyntaxHighlightingTextView.swift` (NSTextView subclass)

### 3.3 Extract from MarkdownPreviewView.swift (706 lines)
**Create:**
- `Views/Editor/MarkdownPreviewCoordinator.swift`
- `Views/Editor/MarkdownRenderedText.swift`

### 3.4 Refactor JSONReadView.swift (494 lines, 14 state vars)
**Create:**
- `ViewModels/JSONReadViewModel.swift` (consolidate 14 state variables)
- `Models/JSON/FlatJSONNode.swift`
- `Views/Editor/JSONRowView.swift`

---

## Implementation Order

```
Week 1: Phase 1 (DRY)
├── 1.1 FileTypeHelper (no deps)
├── 1.2 LED Gradients (no deps)
├── 1.3 Button Styles (no deps)
└── 1.4 CardBackground (no deps)

Week 2: Phase 2 (Performance)
├── 2.2 DocumentManager Dictionary
├── 2.3 Search Cache
├── 2.4 Token Memoization
├── 2.5 FileWatcher Polling
└── 2.1 Document View Memory (behind flag initially)

Week 3-4: Phase 3 (Decomposition)
├── 3.1 Extract from ContentView
├── 3.2 Extract from SyntaxTextView
├── 3.3 Extract from MarkdownPreviewView
└── 3.4 Refactor JSONReadView
```

---

## Critical Files

| File | Lines | Issue |
|------|-------|-------|
| `App/ContentView.swift` | 1,159 | Memory leak (lines 70-77), embedded views |
| `ViewModels/DocumentManager.swift` | ~700 | O(n) lookups, token estimation |
| `Views/Editor/SyntaxTextView.swift` | 923 | Embedded classes |
| `Views/Editor/MarkdownPreviewView.swift` | 706 | Embedded classes |
| `Views/Editor/JSONReadView.swift` | 494 | 14 state variables |
| `Utilities/Theme.swift` | 200 | LED gradients, CardBackground |

---

## Verification

### Phase 1 Testing
- Visual regression: icons, buttons, LED indicators unchanged
- Build succeeds with no warnings

### Phase 2 Testing
- Memory profiling with Instruments (before/after Phase 2.1)
- Open 20+ documents, measure RAM usage
- Tab switching latency measurement
- Search overlay keystroke-to-results timing

### Phase 3 Testing
- All existing functionality preserved
- No new compiler warnings
- Unit tests pass (if any exist)

---

## Risk Mitigation

1. **Phase 2.1** (memory fix): Implement behind feature flag initially
2. Each extraction as separate commit for easy rollback
3. Tag releases before major changes
