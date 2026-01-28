# User Guidance & Discoverability Specification

> **Document Version:** 1.0  
> **Created:** January 2026  
> **Purpose:** Detailed specifications for markjason's user guidance features

---

## Executive Summary

markjason is a keyboard-first editor, but users can't discover what they don't know exists. This spec defines three interconnected features that guide users from first launch to shortcut mastery—without tutorials, modals, or friction.

**The Three Pillars:**
1. **Keyboard Shortcut Hints** — Contextual "next time" toasts (Superhuman-style)
2. **Empty State Guidance** — Purposeful use of blank canvas real estate
3. **First-Run Onboarding** — Brief, skippable introduction for new users

---

# Feature 1: Keyboard Shortcut Hints

## Problem Statement

### The Core Issue

Users perform actions via mouse clicks that have faster keyboard equivalents. They never learn the shortcuts because:

1. **The `⌘/` shortcut guide is invisible** — Users don't know it exists
2. **Documentation is disconnected from action** — Reading a list ≠ learning by doing
3. **No feedback loop** — Clicking works, so users have no reason to change

### User Impact

- **Missed efficiency:** Users click the Raw/Read toggle 50+ times instead of using `⌘E`
- **Incomplete experience:** markjason's speed advantage is unrealized
- **Perception gap:** Users see "a markdown editor" not "a keyboard-first power tool"

### Business Impact

- Users don't experience the product's key differentiator
- Word-of-mouth focuses on features, not the magical speed
- Competitive advantage over VS Code/Obsidian goes unnoticed

---

## Solution: "Next Time" Contextual Toasts

### Concept

When a user performs a mouse action that has a keyboard shortcut, show a subtle, non-blocking toast:

```
╭───────────────────────────────────╮
│  💡 Next time, press ⌘E          │
╰───────────────────────────────────╯
```

**Key Principle:** Teach at the moment of action, not before. This mirrors how humans learn—through immediate feedback and spaced repetition.

### Why This Works

1. **Contextual relevance** — The lesson arrives when the user is thinking about that action
2. **Low friction** — No modal, no dismissal required, no workflow interruption
3. **Self-limiting** — Stops once the user demonstrates mastery
4. **Positive framing** — "Next time" is helpful, not condescending

---

## UI/UX Specification

### Visual Design

**Toast Appearance:**

```
┌─────────────────────────────────────────────────────────────┐
│                                                             │
│                                     ╭──────────────────╮    │
│                                     │ 💡 Next time,    │    │
│                                     │    press ⌘E      │    │
│                                     ╰──────────────────╯    │
│                                                      [⌘/]   │
└─────────────────────────────────────────────────────────────┘
         Position: Bottom-right, 16px margin from edges
```

**Styling (aligned with Theme.swift and BRAND.md):**

| Property | Value | Notes |
|----------|-------|-------|
| Background | `Theme.secondaryBackgroundColor` (95% opacity) | `#1a1a1a` with translucency |
| Border | 1px `Theme.accentColor` at 20% opacity | Subtle definition |
| Corner radius | `Theme.mediumRadius` (8px) | Consistent with app |
| Shadow | `color: black/30%, radius: 12px, y: 6px` | Floating effect |
| Font | `Theme.uiFont` (iA Writer Quattro, 13pt) | App consistency |
| Text color | `Theme.secondaryTextColor` | `#a0a0a0` |
| Shortcut color | `Theme.accentColor` | `#60a5fa` (blue) |
| Icon | SF Symbol `lightbulb.fill` | `Theme.warningColor` |
| Padding | 16px horizontal, 12px vertical | Comfortable touch targets |

**Animation Timeline:**

```
t=0ms      User clicks mouse
t=0ms      Toast begins fade-in (opacity 0→1, y: +10→0)
t=150ms    Toast fully visible
t=2500ms   Toast begins fade-out (opacity 1→0, y: 0→+5)
t=2650ms   Toast removed from view hierarchy
```

**Interaction:**
- Click to dismiss immediately (registers as "user finds this annoying")
- No swipe gestures (keep it simple)
- Escape key doesn't dismiss (not a modal)

### Triggering Actions

| Mouse Action | Shortcut Shown | Priority | Notes |
|-------------|---------------|----------|-------|
| Click Raw/Read toggle | `⌘E` | **Critical** | Most valuable shortcut |
| Click tab close (×) | `⌘W` | High | Common action |
| Click tab to switch | `⌘1-9` or `⌘⇧[/]` | High | Based on tab count |
| Click sidebar toggle | `⌘⌃S` | Medium | Less frequent |
| Click "New Document" | `⌘N` | Medium | Welcome screen action |
| Click filename to rename | `⌘⇧R` | Low | Rare action |
| Use menu for Bold | `⌘B` | Low | Power user path |
| Use menu for Italic | `⌘I` | Low | Power user path |

### Smart Suppression Rules

To avoid becoming annoying, toasts are suppressed when:

| Condition | Threshold | Rationale |
|-----------|-----------|-----------|
| User mastery | 3+ keyboard uses | They've learned it |
| Recent show | Same toast in last 60s | Prevent spam |
| User dismissed | Clicked to close toast | Sign of annoyance |
| Rapid actions | 3+ actions in 5 seconds | Batch work in progress |
| Typing active | Editor has focus | Don't interrupt writing |
| Modal open | Any dialog visible | Not the time |
| App just activated | Within 500ms | User is orienting |
| Same toast shown 5x | With no keyboard use | Respect preference |

---

## Code Architecture

### New Files

**`Views/Components/ShortcutHintToast.swift`**

```swift
import SwiftUI

struct ShortcutHintToast: View {
    let shortcut: String        // e.g., "⌘E"
    let action: String          // e.g., "toggle preview"
    @Binding var isVisible: Bool
    var onEarlyDismiss: (() -> Void)? = nil
    
    @State private var opacity: Double = 0
    @State private var offsetY: CGFloat = 10
    
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "lightbulb.fill")
                .foregroundColor(Theme.warningColor)
                .font(.system(size: 14))
            
            Group {
                Text("Next time, press ")
                    .foregroundColor(Theme.secondaryTextColor)
                + Text(shortcut)
                    .foregroundColor(Theme.accentColor)
                    .fontWeight(.semibold)
            }
            .font(Theme.uiFont)
        }
        .padding(.horizontal, Theme.largePadding)
        .padding(.vertical, Theme.mediumPadding)
        .background(
            RoundedRectangle(cornerRadius: Theme.mediumRadius)
                .fill(Theme.secondaryBackgroundColor.opacity(0.95))
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.mediumRadius)
                        .stroke(Theme.accentColor.opacity(0.2), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.3), radius: 12, y: 6)
        )
        .opacity(opacity)
        .offset(y: offsetY)
        .onTapGesture {
            dismissEarly()
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.15)) {
                opacity = 1
                offsetY = 0
            }
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                guard isVisible else { return }
                withAnimation(.easeIn(duration: 0.15)) {
                    opacity = 0
                    offsetY = 5
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    isVisible = false
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Tip: Next time, press \(shortcut)")
        .accessibilityAddTraits(.isStaticText)
    }
    
    private func dismissEarly() {
        withAnimation(Theme.quickAnimation) {
            opacity = 0
            isVisible = false
        }
        onEarlyDismiss?()
    }
}
```

**`Services/ShortcutHintService.swift`**

```swift
import Foundation
import Combine

final class ShortcutHintService: ObservableObject {
    static let shared = ShortcutHintService()
    
    @Published var currentHint: ShortcutHint? = nil
    
    private var hintStates: [String: ShortcutHintState] = [:]
    private var lastShownTime: Date? = nil
    private var recentActionCount: Int = 0
    private var recentActionTimer: Timer? = nil
    
    private let userDefaults = UserDefaults.standard
    private let stateKey = "shortcutHintStates"
    
    struct ShortcutHint: Identifiable {
        let id = UUID()
        let shortcut: String
        let action: String
        let key: String  // Identifier for tracking
    }
    
    init() {
        loadStates()
    }
    
    // MARK: - Public API
    
    func recordMouseAction(_ actionKey: String, shortcut: String, action: String) {
        guard canShowHint(for: actionKey) else { return }
        
        // Track rapid actions
        recentActionCount += 1
        recentActionTimer?.invalidate()
        recentActionTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: false) { [weak self] _ in
            self?.recentActionCount = 0
        }
        
        // Show hint
        var state = hintStates[actionKey] ?? ShortcutHintState()
        state.toastShowCount += 1
        state.lastShownDate = Date()
        hintStates[actionKey] = state
        saveStates()
        
        currentHint = ShortcutHint(shortcut: shortcut, action: action, key: actionKey)
        lastShownTime = Date()
    }
    
    func recordKeyboardUse(_ actionKey: String) {
        var state = hintStates[actionKey] ?? ShortcutHintState()
        state.keyboardUsageCount += 1
        hintStates[actionKey] = state
        saveStates()
    }
    
    func recordEarlyDismiss(_ actionKey: String) {
        var state = hintStates[actionKey] ?? ShortcutHintState()
        state.userDismissedEarly = true
        hintStates[actionKey] = state
        saveStates()
    }
    
    func dismissCurrentHint() {
        currentHint = nil
    }
    
    // MARK: - Suppression Logic
    
    private func canShowHint(for actionKey: String) -> Bool {
        let state = hintStates[actionKey] ?? ShortcutHintState()
        
        // Rule: User mastery (3+ keyboard uses)
        if state.keyboardUsageCount >= 3 {
            return false
        }
        
        // Rule: User dismissed early (annoyed)
        if state.userDismissedEarly {
            return false
        }
        
        // Rule: Shown 5+ times with no keyboard use (respect preference)
        if state.toastShowCount >= 5 && state.keyboardUsageCount == 0 {
            return false
        }
        
        // Rule: Same toast in last 60 seconds
        if let lastShown = state.lastShownDate,
           Date().timeIntervalSince(lastShown) < 60 {
            return false
        }
        
        // Rule: Any toast in last 3 seconds (global cooldown)
        if let lastShown = lastShownTime,
           Date().timeIntervalSince(lastShown) < 3 {
            return false
        }
        
        // Rule: Rapid actions (3+ in 5 seconds)
        if recentActionCount >= 3 {
            return false
        }
        
        // Rule: Another hint is showing
        if currentHint != nil {
            return false
        }
        
        return true
    }
    
    // MARK: - Persistence
    
    private func loadStates() {
        if let data = userDefaults.data(forKey: stateKey),
           let states = try? JSONDecoder().decode([String: ShortcutHintState].self, from: data) {
            hintStates = states
        }
    }
    
    private func saveStates() {
        if let data = try? JSONEncoder().encode(hintStates) {
            userDefaults.set(data, forKey: stateKey)
        }
    }
}
```

**`Models/Settings/ShortcutHintState.swift`**

```swift
import Foundation

struct ShortcutHintState: Codable {
    var keyboardUsageCount: Int = 0
    var toastShowCount: Int = 0
    var lastShownDate: Date? = nil
    var userDismissedEarly: Bool = false
}
```

### Modified Files

**`Views/Components/ModeToggle.swift`** — Add toast trigger:

```swift
// In the button action for mouse click:
Button(action: {
    // Existing toggle logic...
    document.isReadMode.toggle()
    
    // NEW: Record mouse action for hint
    ShortcutHintService.shared.recordMouseAction(
        "toggle-mode",
        shortcut: "⌘E",
        action: "toggle preview"
    )
}) { ... }

// Somewhere keyboard shortcut is handled:
.keyboardShortcut("e", modifiers: .command)
.onReceive(NotificationCenter.default.publisher(for: .toggleModeViaKeyboard)) { _ in
    ShortcutHintService.shared.recordKeyboardUse("toggle-mode")
}
```

**`ContentView.swift`** — Add toast overlay:

```swift
var body: some View {
    ZStack {
        // Existing content...
        
        // Toast overlay (bottom-right)
        VStack {
            Spacer()
            HStack {
                Spacer()
                if let hint = shortcutHintService.currentHint {
                    ShortcutHintToast(
                        shortcut: hint.shortcut,
                        action: hint.action,
                        isVisible: Binding(
                            get: { shortcutHintService.currentHint != nil },
                            set: { if !$0 { shortcutHintService.dismissCurrentHint() } }
                        ),
                        onEarlyDismiss: {
                            shortcutHintService.recordEarlyDismiss(hint.key)
                        }
                    )
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }
            .padding(16)
        }
    }
    .environmentObject(shortcutHintService)
}
```

---

## Edge Cases

### 1. Toast Collision with Banners

**Issue:** `EnvSuggestionBanner` appears at bottom; toast could overlap.

**Solution:** Toast container uses VStack with banner, toast stacks above:

```swift
VStack(spacing: 8) {
    ShortcutHintToast(...)  // Above banner
    if document.suggestEnvExtension {
        EnvSuggestionBanner(...)
    }
}
```

### 2. Multiple Rapid Tab Switches

**Issue:** User clicks through 5 tabs quickly.

**Solution:** The "rapid actions" suppression rule (3+ in 5s) prevents toast spam.

### 3. Accessibility (VoiceOver)

**Issue:** Screen reader users need toast content announced.

**Solution:** Toast uses `accessibilityLabel` and `accessibilityAddTraits(.isStaticText)`. Consider `UIAccessibility.post(notification: .announcement)` for proactive announcement.

### 4. System Keyboard Shortcut Conflicts

**Issue:** User has custom system shortcuts that override markjason's.

**Solution:** MVP ignores this. Future: detect if shortcut fails and suppress that hint.

### 5. Toast Appears During File Dialog

**Issue:** User is in file naming dialog; toast appears behind it.

**Solution:** Suppress toasts when `documentManager.fileNamingState.isPresented == true` or any modal is active.

### 6. App Backgrounded Then Foregrounded

**Issue:** User clicks Dock icon to activate app; first click could trigger toast.

**Solution:** 500ms grace period after app activation before showing toasts.

---

# Feature 2: Empty State Guidance

## Problem Statement

### The Core Issue

When markjason opens with no document, users see:
- Logo
- App name
- Tagline
- "New Document" / "Open Folder" buttons
- "or drag files here"

This is fine but **wastes valuable real estate** for teaching users about the keyboard-first philosophy.

### User Impact

- First impression doesn't communicate the product's unique value
- Users who open the app exploring don't learn it's shortcut-focused
- The "⌘/" shortcut guide remains undiscovered

### Opportunity

The empty state is **prime attention real estate**—users are looking at the screen, not yet focused on a task. This is the perfect moment for low-friction education.

---

## Solution: Quick Start Shortcuts Section

### Concept

Enhance the welcome screen with a "Quick Start" section showing the 4-5 most important shortcuts:

```
        ┌─────────────────────────────────┐
        │           (logo)                │
        │          markjason              │
        │   Markdown & JSON, beautifully  │
        │                                 │
        │   ┌─────────────────────────┐   │
        │   │     [New Document]      │   │
        │   │      [Open Folder]      │   │
        │   │    or drag files here   │   │
        │   └─────────────────────────┘   │
        │                                 │
        │   ─────── Quick Start ───────   │
        │                                 │
        │   ⌘E    Toggle preview          │
        │   ⌘N    New document            │
        │   ⌘W    Close tab               │
        │   ⌘/    All shortcuts           │
        │                                 │
        └─────────────────────────────────┘
```

---

## UI/UX Specification

### Visual Design

**Section Header:**
- Horizontal rule with centered "Quick Start" label
- Text: 11pt, uppercase, `Theme.tertiaryTextColor`, 1px letter spacing
- Rule: 1px `Theme.dividerColor`

**Shortcut Grid:**

| Element | Style |
|---------|-------|
| Shortcut key | 12pt monospaced, `Theme.accentColor` (#60a5fa), right-aligned |
| Description | 12pt system, `Theme.tertiaryTextColor` (#666666), left-aligned |
| Spacing | 8px between rows |
| Width | 200px total (40px shortcut column, 120px description) |

**Shortcuts to Display:**

| Shortcut | Description | Rationale |
|----------|-------------|-----------|
| `⌘E` | Toggle preview | Most valuable, used constantly |
| `⌘N` | New document | Immediate action they can take |
| `⌘O` | Open file | Common need |
| `⌘/` | All shortcuts | Gateway to full guide |

**Animation (Optional Delight):**
- Shortcuts fade in with 50-100ms stagger on view appear
- Subtle, not distracting
- Only on first render, not every time view appears

### Layout Hierarchy

```
VStack(spacing: 32) {
    // Logo + Title + Tagline
    VStack(spacing: 12) {
        Image("AppLogo")
        Text("markjason")
            .font(.system(size: 32, weight: .medium))
        Text("Markdown & JSON, beautifully")
            .font(Theme.uiFont)
            .foregroundColor(Theme.secondaryTextColor)
    }
    
    // Action Buttons
    VStack(spacing: 12) {
        Button("New Document") { ... }
        Button("Open Folder") { ... }
        Text("or drag files here")
            .font(.system(size: 12))
            .foregroundColor(Theme.tertiaryTextColor)
    }
    
    // Quick Start Section (NEW)
    QuickStartSection()
        .padding(.top, 24)
}
```

---

## Code Architecture

### New Component

**`Views/Components/QuickStartSection.swift`**

```swift
import SwiftUI

struct QuickStartSection: View {
    private let shortcuts: [(key: String, description: String)] = [
        ("⌘E", "Toggle preview"),
        ("⌘N", "New document"),
        ("⌘O", "Open file"),
        ("⌘/", "All shortcuts"),
    ]
    
    @State private var appeared = false
    
    var body: some View {
        VStack(spacing: 16) {
            // Divider with label
            HStack(spacing: 12) {
                Rectangle()
                    .fill(Theme.dividerColor)
                    .frame(height: 1)
                
                Text("Quick Start")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(Theme.tertiaryTextColor)
                    .textCase(.uppercase)
                    .tracking(1)
                
                Rectangle()
                    .fill(Theme.dividerColor)
                    .frame(height: 1)
            }
            .frame(width: 200)
            
            // Shortcuts grid
            VStack(spacing: 8) {
                ForEach(Array(shortcuts.enumerated()), id: \.offset) { index, shortcut in
                    HStack(spacing: 16) {
                        Text(shortcut.key)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundColor(Theme.accentColor)
                            .frame(width: 40, alignment: .trailing)
                        
                        Text(shortcut.description)
                            .font(.system(size: 12))
                            .foregroundColor(Theme.tertiaryTextColor)
                            .frame(width: 120, alignment: .leading)
                    }
                    .opacity(appeared ? 1 : 0)
                    .animation(
                        .easeOut(duration: 0.2).delay(Double(index) * 0.05),
                        value: appeared
                    )
                }
            }
        }
        .onAppear {
            // Only animate on first appear
            if !appeared {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    appeared = true
                }
            }
        }
    }
}
```

### Modified Files

**`ContentView.swift`** — Update WelcomeView:

```swift
struct WelcomeView: View {
    // ... existing properties ...
    
    var body: some View {
        VStack(spacing: 32) {
            // ... existing logo, title, buttons ...
            
            // NEW: Quick Start section
            QuickStartSection()
                .padding(.top, 8)
            
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.primaryBackgroundColor)
    }
}
```

---

## Edge Cases

### 1. Small Window Size

**Issue:** Quick Start section could get cut off on small windows.

**Solution:** Wrap in ScrollView if needed, or hide section below 400px height:

```swift
if geometry.size.height > 400 {
    QuickStartSection()
}
```

### 2. User Already Knows Shortcuts

**Issue:** Power users see basic info every time.

**Solution:** This is acceptable—it's passive information, not a modal. The section is subtle enough not to annoy. Future: could add "Hide Quick Start" preference.

### 3. Different File Types Have Different Shortcuts

**Issue:** `⌘E` toggles preview, but only for markdown/JSON/env files.

**Solution:** The listed shortcuts are universal. Preview toggle applies to all supported types.

### 4. Localization

**Issue:** Descriptions need translation.

**Solution:** Use `LocalizedStringKey`:

```swift
("⌘E", LocalizedStringKey("shortcut.toggle_preview"))
```

---

# Feature 3: First-Run Onboarding

## Problem Statement

### The Core Issue

First-time users have no context about markjason's keyboard-first philosophy. They open the app, maybe create a document, and use it like any text editor—missing the entire point.

### User Impact

- First session establishes habits; mouse-first habits are hard to break
- Users never experience the "delight" the app is designed for
- Churn risk: users think "it's just another markdown editor"

### The Balance

Onboarding must be:
- **Brief** — Respect user's time
- **Skippable** — Respect user's autonomy  
- **Non-blocking** — Don't prevent using the app
- **Memorable** — Communicate the key differentiator

---

## Solution: Single-Screen Welcome Overlay

### Concept

On first launch only, show a centered overlay introducing the keyboard-first concept:

```
┌─────────────────────────────────────────────────────────────┐
│                                                             │
│        ┌─────────────────────────────────────────┐          │
│        │                                         │          │
│        │       Welcome to markjason              │          │
│        │                                         │          │
│        │   A keyboard-first editor for           │          │
│        │   markdown and JSON.                    │          │
│        │                                         │          │
│        │   Three shortcuts to know:              │          │
│        │                                         │          │
│        │   ⌘E    Toggle between Raw and Read     │          │
│        │   ⌘/    See all shortcuts               │          │
│        │   ⌘N    Create new document             │          │
│        │                                         │          │
│        │             [Get Started]               │          │
│        │                                         │          │
│        │          Skip — I know my way           │          │
│        │                                         │          │
│        └─────────────────────────────────────────┘          │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

---

## UI/UX Specification

### Visual Design

**Overlay Container:**
- Background: `Theme.primaryBackgroundColor` with 85% opacity + blur
- Dismisses on click outside (same as "Skip")

**Card:**

| Property | Value |
|----------|-------|
| Background | `Theme.secondaryBackgroundColor` |
| Border | 1px `Theme.dividerColor` |
| Corner radius | `Theme.largeRadius` (12px) |
| Shadow | `color: black/50%, radius: 30px, y: 10px` |
| Width | 360px |
| Padding | 32px |

**Typography:**

| Element | Style |
|---------|-------|
| Title | 24pt, `Theme.primaryTextColor`, medium weight |
| Subtitle | 14pt, `Theme.secondaryTextColor`, regular |
| Shortcut key | 13pt monospaced, `Theme.accentColor` |
| Shortcut description | 13pt, `Theme.primaryTextColor` |
| Button | Standard markjason button style |
| Skip link | 12pt, `Theme.tertiaryTextColor`, underline on hover |

**Shortcut Display:**
- Vertical list with generous spacing (16px between items)
- Shortcut key and description on same line
- Key is bold/accent, description is normal weight

### Behavior

| Trigger | Action |
|---------|--------|
| "Get Started" button | Dismiss, mark as seen, never show again |
| "Skip" link | Dismiss, mark as seen, never show again |
| Click outside card | Same as "Skip" |
| Press Escape | Same as "Skip" |
| Press any shortcut (⌘E, ⌘N, ⌘/) | Perform action AND dismiss (reward learning) |

### Timing

- Shows after app window is fully rendered (300ms delay)
- Fade-in animation: 200ms ease-out
- No auto-dismiss (user must interact)

---

## Code Architecture

### New Files

**`Views/Overlays/FirstRunOnboarding.swift`**

```swift
import SwiftUI

struct FirstRunOnboarding: View {
    @Binding var isPresented: Bool
    var onComplete: () -> Void
    
    private let shortcuts: [(key: String, description: String)] = [
        ("⌘E", "Toggle between Raw and Read"),
        ("⌘/", "See all shortcuts"),
        ("⌘N", "Create new document"),
    ]
    
    var body: some View {
        ZStack {
            // Backdrop
            Color.black.opacity(0.5)
                .ignoresSafeArea()
                .onTapGesture {
                    dismiss()
                }
            
            // Card
            VStack(spacing: 24) {
                // Header
                VStack(spacing: 8) {
                    Text("Welcome to markjason")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundColor(Theme.primaryTextColor)
                    
                    Text("A keyboard-first editor for markdown and JSON.")
                        .font(.system(size: 14))
                        .foregroundColor(Theme.secondaryTextColor)
                        .multilineTextAlignment(.center)
                }
                
                // Shortcuts
                VStack(alignment: .leading, spacing: 4) {
                    Text("Three shortcuts to know:")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(Theme.secondaryTextColor)
                        .padding(.bottom, 8)
                    
                    ForEach(shortcuts, id: \.key) { shortcut in
                        HStack(spacing: 16) {
                            Text(shortcut.key)
                                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                .foregroundColor(Theme.accentColor)
                                .frame(width: 36, alignment: .leading)
                            
                            Text(shortcut.description)
                                .font(.system(size: 13))
                                .foregroundColor(Theme.primaryTextColor)
                        }
                        .padding(.vertical, 6)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                
                // Actions
                VStack(spacing: 12) {
                    Button {
                        dismiss()
                    } label: {
                        Text("Get Started")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(Theme.primaryBackgroundColor)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Theme.accentColor)
                            .cornerRadius(Theme.mediumRadius)
                    }
                    .buttonStyle(.plain)
                    
                    Button {
                        dismiss()
                    } label: {
                        Text("Skip — I know my way")
                            .font(.system(size: 12))
                            .foregroundColor(Theme.tertiaryTextColor)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(32)
            .frame(width: 360)
            .background(
                RoundedRectangle(cornerRadius: Theme.largeRadius)
                    .fill(Theme.secondaryBackgroundColor)
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.largeRadius)
                            .stroke(Theme.dividerColor, lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.5), radius: 30, y: 10)
            )
        }
        .transition(.opacity)
        .onExitCommand {
            dismiss()
        }
    }
    
    private func dismiss() {
        withAnimation(.easeOut(duration: 0.2)) {
            isPresented = false
        }
        onComplete()
    }
}
```

**`Models/Settings/AppSettings.swift`** — Add tracking:

```swift
// Add to existing AppSettings
@AppStorage("hasSeenOnboarding") var hasSeenOnboarding: Bool = false
```

### Modified Files

**`ContentView.swift`** — Add onboarding overlay:

```swift
struct ContentView: View {
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false
    @State private var showOnboarding = false
    
    var body: some View {
        ZStack {
            // Main content...
            
            // First-run onboarding (highest z-index)
            if showOnboarding {
                FirstRunOnboarding(
                    isPresented: $showOnboarding,
                    onComplete: {
                        hasSeenOnboarding = true
                    }
                )
            }
        }
        .onAppear {
            if !hasSeenOnboarding {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    showOnboarding = true
                }
            }
        }
    }
}
```

---

## Edge Cases

### 1. User Closes App Before Dismissing

**Issue:** User force-quits during onboarding.

**Solution:** Onboarding is marked seen when dismissed, not when shown. If they quit during, they'll see it again—that's fine.

### 2. User Upgrades from Previous Version

**Issue:** Existing user updates app; shouldn't see onboarding.

**Solution:** Check for existing user markers (e.g., existing recent files, settings modified). If found, set `hasSeenOnboarding = true` silently.

```swift
// In app initialization
if !hasSeenOnboarding && hasExistingUserData() {
    hasSeenOnboarding = true
}
```

### 3. User Wants to See Onboarding Again

**Issue:** User tells friend about the app and wants to demo onboarding.

**Solution:** Add "Show Welcome Screen" option in Help menu (low priority, future enhancement).

### 4. Keyboard Shortcuts Used During Onboarding

**Issue:** User presses ⌘E during onboarding—what happens?

**Solution:** Execute the shortcut AND dismiss onboarding. This rewards their initiative:

```swift
.onReceive(NotificationCenter.default.publisher(for: .shortcutUsed)) { _ in
    dismiss()  // They're already learning!
}
```

### 5. VoiceOver Accessibility

**Issue:** Onboarding must be fully accessible.

**Solution:**
- Card uses `accessibilityElement(children: .contain)`
- Proper focus order: title → description → shortcuts → buttons
- "Get Started" is the default action
- Escape (voice command) dismisses

---

# Implementation Phasing

## Phase 1: Foundation (MVP)

**Scope:**
- `ShortcutHintToast` component
- `ShortcutHintService` with basic suppression
- Toast trigger for `⌘E` (mode toggle)
- Toast overlay in `ContentView`

**Success Criteria:**
- Clicking Raw/Read toggle shows "Next time, press ⌘E"
- Using ⌘E 3+ times stops the toast
- No visual bugs, smooth animation

**Effort:** 3-4 hours

## Phase 2: Empty State

**Scope:**
- `QuickStartSection` component
- Integration into `WelcomeView`
- Staggered fade-in animation

**Success Criteria:**
- Welcome screen shows 4 shortcuts clearly
- Layout works on various window sizes
- Matches brand aesthetics

**Effort:** 2 hours

## Phase 3: Extended Hints

**Scope:**
- Toast triggers for: tab close (⌘W), tab switch (⌘1-9), sidebar (⌘⌃S)
- `HelpAnchor` component (persistent ⌘/ button)
- Full suppression logic (all rules implemented)

**Success Criteria:**
- All high-value shortcuts have hints
- Smart suppression prevents annoyance
- ⌘/ anchor visible and functional

**Effort:** 4 hours

## Phase 4: First-Run Onboarding

**Scope:**
- `FirstRunOnboarding` overlay
- `hasSeenOnboarding` persistence
- Upgrade detection (existing users skip)

**Success Criteria:**
- New users see onboarding on first launch
- Existing users (app update) don't see it
- Dismissal works all expected ways

**Effort:** 3 hours

## Phase 5: Polish

**Scope:**
- Accessibility audit and fixes
- Animation refinements
- Edge case handling
- Preferences toggle ("Don't show shortcut hints")

**Effort:** 2-3 hours

---

# Success Metrics

## Qualitative

- Users report discovering shortcuts they didn't know
- No complaints about hints being annoying
- Users describe app as "keyboard-friendly" or "fast"

## Quantitative (if telemetry added)

| Metric | Target |
|--------|--------|
| % mode toggles via keyboard (week 2 vs week 1) | +30% |
| Toast early-dismiss rate | <15% |
| Onboarding completion rate | >90% |
| `⌘/` guide opens per user | >0.5 |

---

# Appendix: File Changes Summary

## New Files

| File | Purpose |
|------|---------|
| `Views/Components/ShortcutHintToast.swift` | Toast UI component |
| `Views/Components/QuickStartSection.swift` | Welcome screen shortcuts |
| `Views/Components/HelpAnchor.swift` | Persistent ⌘/ button |
| `Views/Overlays/FirstRunOnboarding.swift` | Onboarding overlay |
| `Services/ShortcutHintService.swift` | Hint logic and state |
| `Models/Settings/ShortcutHintState.swift` | Persisted hint state |

## Modified Files

| File | Changes |
|------|---------|
| `ContentView.swift` | Add toast overlay, onboarding overlay, QuickStartSection |
| `Views/Components/ModeToggle.swift` | Trigger toast on click |
| `Views/Components/DocumentTabBar.swift` | Trigger toast on tab actions |
| `Models/Settings/AppSettings.swift` | Add `hasSeenOnboarding` |

---

# Design Principles (Summary)

1. **Teach by doing, not telling** — Contextual > front-loaded
2. **Respect mastery** — Stop teaching when learned
3. **Non-blocking always** — Never modal unless absolutely necessary
4. **Consistent aesthetics** — Match Theme.swift and BRAND.md
5. **Accessible by default** — VoiceOver, keyboard nav, contrast
6. **Performance invisible** — Animations <300ms, zero lag

---

*Specification complete. Ready for implementation.*
