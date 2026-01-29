# Shortcut Discoverability System

## The Problem

Markjason is a keyboard-first editor, but users don't know the shortcuts exist. The `⌘/` guide is comprehensive but invisible. Result: users click around, never experiencing the speed and delight the shortcuts provide.

## Design Philosophy

**"Teach by doing, not telling."**

Rather than front-loading education (tutorials, onboarding flows), we teach shortcuts *in context, at the moment of relevance*. This mirrors how humans actually learn: through spaced repetition and immediate feedback.

Inspired by Superhuman's approach: every mouse action that could have been a keyboard shortcut is a missed teaching opportunity.

---

## System Overview

### Three Pillars

1. **"Next time" Toasts** — Contextual hints after mouse actions (Superhuman-style)
2. **Persistent Help Anchor** — Always-visible `⌘/` hint for discoverability
3. **Welcome Screen Enhancement** — Key shortcuts visible at first launch

### Design Constraints

- **Non-blocking** — Never modal, never requires dismissal to continue
- **Respectful** — Stops after the user demonstrates mastery
- **Consistent** — Matches the warm, calm aesthetic (Theme.swift)
- **Fast** — Zero performance impact, animations under 300ms

---

## Feature 1: "Next Time" Contextual Toasts

### Concept

When a user performs a mouse action that has a keyboard equivalent, show a subtle toast:

```
┌──────────────────────────────────┐
│  💡 Next time, press ⌘E         │
└──────────────────────────────────┘
```

Toast appears in bottom-right corner, auto-dismisses after 2.5 seconds, with a gentle fade-in/out.

### Visual Design

```
╔════════════════════════════════════╗
║                                    ║
║  ┌────────────────────────────┐    ║
║  │  💡  Next time, press ⌘E   │    ║
║  └────────────────────────────┘    ║
╚════════════════════════════════════╝
        ↑ Bottom-right, 16px margin
```

**Styling (matching Theme.swift):**
- Background: `Theme.secondaryBackgroundColor` with 95% opacity
- Border: 1px `Theme.accentColor.opacity(0.3)` 
- Text: `Theme.primaryTextColor` (main), `Theme.accentColor` (shortcut)
- Font: `Theme.uiFont` (iA Writer Quattro, 13pt)
- Radius: `Theme.mediumRadius` (8px)
- Shadow: Subtle, matching existing overlays
- Icon: System SF Symbol `lightbulb.fill` in `Theme.warningColor`

### Triggering Events

| Mouse Action | Shortcut to Teach | Priority |
|-------------|-------------------|----------|
| Click Raw/Read toggle (Markdown) | `⌘E` | High |
| Click Raw/Read toggle (JSON) | `⌘E` | High |
| Click Raw/Read toggle (Env) | `⌘E` | High |
| Click close button on tab | `⌘W` | High |
| Click tab to switch | `⌘1-9` or `⌘⇧[` / `⌘⇧]` | Medium |
| Click sidebar toggle | `⌘⌃S` | Medium |
| Click "New Document" button | `⌘N` | Low |
| Click filename to rename | `⌘⇧R` | Low |

### Smart Suppression

To avoid annoyance, toasts are suppressed when:

1. **Mastery detected**: User has used the keyboard shortcut 3+ times for that action
2. **Recent show**: Same toast shown in last 60 seconds
3. **User dismissed early**: User clicked toast to dismiss (indicates annoyance)
4. **Keyboard focus**: User is actively typing in editor
5. **Rapid actions**: User is performing many actions quickly (batch work)

### Tracking State

```swift
// In AppSettings.swift
struct ShortcutHintState: Codable {
    var keyboardUsageCount: Int = 0      // Times user used keyboard for this action
    var toastShowCount: Int = 0          // Times we've shown the toast
    var lastShownDate: Date? = nil       // When we last showed it
    var userDismissedEarly: Bool = false // User clicked to dismiss
}

var shortcutHints: [String: ShortcutHintState] // Keyed by shortcut like "cmd-e"
```

### Implementation Files

**New files:**
- `Views/Components/ShortcutHintToast.swift` — The toast view
- `Services/ShortcutHintService.swift` — Logic for when/what to show
- `Models/Settings/ShortcutHintState.swift` — Persistence model

**Modified files:**
- `ContentView.swift` — Add toast overlay layer
- `Views/Components/ModeToggle.swift` — Trigger toast on click
- `Views/Components/DocumentTabBar.swift` — Trigger toast on tab close/switch
- `Models/Settings/AppSettings.swift` — Add hint state persistence

### Toast Component

```swift
struct ShortcutHintToast: View {
    let shortcut: String     // e.g., "⌘E"
    let action: String       // e.g., "toggle preview"
    @Binding var isVisible: Bool
    
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "lightbulb.fill")
                .foregroundColor(Theme.warningColor)
                .font(.system(size: 14))
            
            Text("Next time, press ")
                .foregroundColor(Theme.secondaryTextColor)
            + Text(shortcut)
                .foregroundColor(Theme.accentColor)
                .fontWeight(.semibold)
        }
        .font(Theme.uiFont)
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
        .onTapGesture {
            // Early dismiss - user found it annoying
            withAnimation(Theme.quickAnimation) {
                isVisible = false
            }
            ShortcutHintService.shared.recordEarlyDismiss(shortcut: shortcut)
        }
    }
}
```

---

## Feature 2: Persistent Help Anchor

### Concept

A subtle, always-visible indicator that help exists:

```
                                    ┌─────┐
                                    │ ⌘/  │
                                    └─────┘
```

Positioned bottom-right corner, just above the toast area.

### Visual Design

**Default state:**
- Very subtle: `Theme.tertiaryTextColor` at 60% opacity
- Small: 11pt monospaced font
- Background: `Theme.tertiaryBackgroundColor` at 40% opacity
- Rounded corners: `Theme.smallRadius`

**Hover state:**
- Brightens to full `Theme.secondaryTextColor`
- Background becomes `Theme.tertiaryBackgroundColor` at 80%
- Shows tooltip: "Keyboard shortcuts"

**Click behavior:**
- Opens `KeyboardShortcutsGuideView` (existing)

### Placement & Behavior

- Position: Fixed bottom-right, 16px from edges
- Z-index: Above content, below overlays/dialogs
- Hides when:
  - Keyboard shortcuts guide is open
  - User is in fullscreen typing mode (optional future feature)
  - Another modal is present

### Implementation

**New file:**
- `Views/Components/HelpAnchor.swift`

**Modified:**
- `ContentView.swift` — Add to ZStack, manage visibility

```swift
struct HelpAnchor: View {
    @Binding var showShortcutsGuide: Bool
    @State private var isHovered = false
    
    var body: some View {
        Button {
            showShortcutsGuide = true
        } label: {
            Text("⌘/")
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(isHovered ? Theme.secondaryTextColor : Theme.tertiaryTextColor.opacity(0.6))
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: Theme.smallRadius)
                        .fill(Theme.tertiaryBackgroundColor.opacity(isHovered ? 0.8 : 0.4))
                )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(Theme.quickAnimation) {
                isHovered = hovering
            }
        }
        .help("Keyboard shortcuts")
    }
}
```

---

## Feature 3: Enhanced Welcome Screen

### Current State

The WelcomeView shows:
- Logo
- "markjason" title
- "Markdown & JSON, beautifully" subtitle
- New Document / Open Folder buttons
- "or drag files here"

### Proposed Enhancement

Add a "Quick Start" section showing the top 5 shortcuts:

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

### Visual Design

**Section styling:**
- Divider with subtle label "Quick Start" 
- Shortcuts in two columns (shortcut | description)
- Muted colors, doesn't compete with main buttons
- Uses `Theme.tertiaryTextColor` for descriptions
- Uses `Theme.accentColor` for shortcut keys

**Animation (optional delight):**
- Shortcuts fade in with 100ms stagger when view appears
- Subtle, not distracting

### Implementation

**Modified file:**
- `ContentView.swift` — Update `WelcomeView`

```swift
struct WelcomeView: View {
    // ... existing properties ...
    
    private let quickStartShortcuts = [
        ("⌘E", "Toggle preview"),
        ("⌘N", "New document"),
        ("⌘W", "Close tab"),
        ("⌘/", "All shortcuts"),
    ]
    
    var body: some View {
        VStack(spacing: 32) {
            // ... existing content ...
            
            // Quick Start section
            VStack(spacing: 16) {
                // Divider with label
                HStack {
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
                    ForEach(quickStartShortcuts, id: \.0) { shortcut, description in
                        HStack {
                            Text(shortcut)
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundColor(Theme.accentColor)
                                .frame(width: 40, alignment: .trailing)
                            
                            Text(description)
                                .font(.system(size: 12))
                                .foregroundColor(Theme.tertiaryTextColor)
                                .frame(width: 120, alignment: .leading)
                        }
                    }
                }
            }
            .padding(.top, 16)
            
            Spacer()
        }
    }
}
```

---

## Feature 4: First-Run Onboarding (Future Enhancement)

### Concept

For first-time users only, show a brief, skippable overlay introducing the top shortcuts. This is a **future phase** feature—lower priority than the contextual system.

### Design Sketch

```
┌─────────────────────────────────────────────┐
│                                             │
│        Welcome to markjason                 │
│                                             │
│   A few shortcuts to get you started:       │
│                                             │
│   ┌─────────────────────────────────────┐   │
│   │  ⌘E    Toggle between Raw and Read  │   │
│   │  ⌘B    Bold selected text           │   │
│   │  ⌘/    See all shortcuts            │   │
│   └─────────────────────────────────────┘   │
│                                             │
│              [Get Started]                  │
│                                             │
│        Skip · I know my shortcuts           │
│                                             │
└─────────────────────────────────────────────┘
```

### Behavior

- Shows only once, ever (tracked in `AppSettings.hasSeenOnboarding`)
- Skippable with "Skip" link or Escape key
- "Get Started" dismisses and never shows again

---

## Implementation Plan

### Phase 1: MVP (Core Value)

**Goal:** Get contextual learning working for the most important shortcut.

**Scope:**
1. ✅ `ShortcutHintToast.swift` — Basic toast component
2. ✅ `ShortcutHintService.swift` — Simple show/hide logic
3. ✅ `ModeToggle.swift` — Trigger toast when clicking Raw/Read
4. ✅ `ContentView.swift` — Add toast overlay

**Success Metric:** Users start pressing `⌘E` instead of clicking toggle.

**Estimated effort:** 2-3 hours

### Phase 2: Expand Coverage

**Goal:** Cover all high-value shortcuts.

**Scope:**
1. Add toast triggers for:
   - Tab close (`⌘W`)
   - Tab switching (`⌘1-9`, `⌘⇧[/]`)
   - Sidebar toggle (`⌘⌃S`)
2. Add `HelpAnchor.swift` — persistent `⌘/` indicator
3. Implement smart suppression (mastery tracking)

**Estimated effort:** 3-4 hours

### Phase 3: Polish & Delight

**Goal:** Make it feel crafted, not bolted on.

**Scope:**
1. Enhance `WelcomeView` with Quick Start shortcuts
2. Add subtle entrance/exit animations
3. Add toast for markdown formatting (`⌘B`, `⌘I`, `⌘K`) when user uses menu/right-click
4. Consider haptic feedback (if user has Force Touch trackpad)

**Estimated effort:** 2-3 hours

### Phase 4: First-Run Onboarding (Optional)

**Goal:** Accelerate learning for brand new users.

**Scope:**
1. Design and implement onboarding overlay
2. Track `hasSeenOnboarding` in `AppSettings`
3. Integrate with app launch flow

**Estimated effort:** 3-4 hours

---

## Edge Cases & UX Considerations

### 1. Toast Collision with Banners

**Issue:** `EnvSuggestionBanner` appears at bottom. Toast could overlap.

**Solution:** Toast appears above any bottom banners. Use a toast container that accounts for banner height:

```swift
VStack {
    Spacer()
    if document.suggestEnvExtension {
        EnvSuggestionBanner(...)
    }
    ShortcutHintToast(...)
        .padding(.bottom, 16)
}
```

### 2. Multiple Documents Open

**Issue:** User switches tabs rapidly. Should we show toast for each?

**Solution:** Global cooldown. Only one toast per 3 seconds, regardless of which action triggered it. Prevents toast spam.

### 3. User Doesn't Use Keyboard At All

**Issue:** Some users genuinely prefer mouse. Constant toasts would annoy them.

**Solution:** After showing the same toast 5 times with no keyboard usage, stop showing it for that action. Respect user preference.

### 4. Accessibility

**Issue:** Toasts must work with VoiceOver.

**Solution:** 
- Mark toast as `accessibilityAddTraits(.isStaticText)`
- Use `accessibilityAnnouncement()` for screen readers
- Ensure sufficient contrast (Theme colors are already accessible)

### 5. System Preferences Conflict

**Issue:** User may have different keyboard shortcuts set in System Preferences.

**Solution:** For MVP, ignore this. The shortcuts shown are what the app responds to. If we detect the shortcut doesn't work, we could suppress the toast.

### 6. Power Users

**Issue:** Power users already know shortcuts. Toasts waste their time.

**Solution:** The mastery tracking handles this naturally. After 3 keyboard uses, toast stops appearing. Additionally, could add a "Don't show shortcut hints" toggle in Preferences (future).

### 7. Toast Appears During Dialog

**Issue:** File naming dialog is open, user shouldn't see toast.

**Solution:** Suppress toasts when any modal is active:

```swift
// In ShortcutHintService
func canShowToast() -> Bool {
    !documentManager.fileNamingState.isPresented &&
    !showMarkdownGuide &&
    !showKeyboardShortcutsGuide
}
```

### 8. App in Background

**Issue:** User clicks back to markjason from another app. Could trigger a toast incorrectly.

**Solution:** Don't show toasts within 500ms of app activation. User is orienting, not performing actions.

---

## Metrics & Validation

### How We Know It's Working

1. **Qualitative:** Ask beta users if they learned shortcuts they didn't know
2. **Quantitative (if we add telemetry):**
   - % of mode toggles done via keyboard vs mouse over time
   - Time from first toast to first keyboard shortcut use
   - Toast dismissal rate (high = annoying)

### Definition of Success

- Users report "I didn't know about `⌘E`!" followed by habitual use
- No complaints about toasts being annoying
- Shortcut guide (`⌘/`) usage increases

---

## Visual Mockups (ASCII)

### Toast Appearance

```
Window:
┌────────────────────────────────────────────────────────────────┐
│ [Untitled.md]  [README.md]  [+]                                │
├────────────────────────────────────────────────────────────────┤
│ sidebar │                                                      │
│         │  # Hello World                                       │
│ - file  │                                                      │
│ - file  │  Some markdown content here...                       │
│ - file  │                                                      │
│         │                                                      │
│         │                          ╭───────────────────────╮   │
│         │                          │ 💡 Next time, press ⌘E│   │
│         │                          ╰───────────────────────╯   │
│         │                                              [⌘/]   │
└────────────────────────────────────────────────────────────────┘
```

### Toast Animation Timeline

```
t=0ms    User clicks "Read" button
t=0ms    Toast starts fade-in (opacity 0 → 1, y: +10 → 0)
t=150ms  Toast fully visible
t=2500ms Toast starts fade-out (opacity 1 → 0, y: 0 → +5)
t=2650ms Toast removed from view hierarchy
```

### Help Anchor States

```
Default:                    Hovered:
┌─────┐                    ┌─────┐
│ ⌘/  │  (very subtle)     │ ⌘/  │  (more visible)
└─────┘                    └─────┘
    ↑                          ↑
Theme.tertiaryTextColor    Theme.secondaryTextColor
at 60% opacity             at 100% opacity
```

---

## File Structure (Final State)

```
markjason/
├── Views/
│   └── Components/
│       ├── ShortcutHintToast.swift      ← NEW
│       ├── HelpAnchor.swift             ← NEW
│       ├── ModeToggle.swift             ← MODIFIED
│       ├── DocumentTabBar.swift         ← MODIFIED
│       └── ...
├── Services/
│   ├── ShortcutHintService.swift        ← NEW
│   └── ...
├── Models/
│   └── Settings/
│       ├── AppSettings.swift            ← MODIFIED
│       └── ShortcutHintState.swift      ← NEW
└── App/
    └── ContentView.swift                ← MODIFIED
```

---

## Summary

This system teaches shortcuts through three complementary approaches:

1. **"Next time" toasts** — In-the-moment contextual learning
2. **Help anchor** — Persistent but subtle discoverability
3. **Welcome enhancements** — First-impression shortcuts

The key insight is that **interruption-based tutorials fail** because they disconnect learning from doing. Our approach teaches *at the moment of action*, making the connection between mouse click and keyboard shortcut immediate and memorable.

The system is also **self-limiting**: it stops teaching once the user has learned, respecting power users and avoiding the "yes I know" fatigue that plagues many apps.

Built right, this transforms markjason from "an editor with some shortcuts" to "an editor that *teaches you* to be fast."

---

*Plan created for markjason shortcut discoverability system*
*Inspired by Superhuman's approach to keyboard-first interfaces*
