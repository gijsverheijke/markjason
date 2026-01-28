# Discoverability & User Guidance Implementation Plan

*Final plan based on Claude + Codex spec synthesis*
*Date: Jan 28, 2026*

---

## Overview

Three features to teach users about keyboard shortcuts:

1. **Shortcut Hint Toasts** — "Next time, press ⌘E" on mouse actions
2. **Empty State Quick Start** — Shortcuts visible on welcome screen
3. **First-Run Onboarding** — One-time overlay for new users

**Simplifications from original specs:**
- ❌ No mastery tracking (users who master use keyboard anyway)
- ❌ No filtering in ⌘/ guide (just grouping)
- ✅ Grouping shortcuts by task in ⌘/ guide

---

## Feature 1: Shortcut Hint Toasts (P0)

### Concept

When user performs mouse action that has a keyboard shortcut, show subtle toast:

```
╭───────────────────────────────╮
│  💡 Next time, press ⌘E      │
╰───────────────────────────────╯
```

### Visual Design
- Position: Bottom-right, 16px margin
- Background: `Theme.secondaryBackgroundColor` (95% opacity)
- Border: 1px `Theme.accentColor` at 20%
- Text: `Theme.secondaryTextColor`, shortcut in `Theme.accentColor`
- Icon: SF Symbol `lightbulb.fill` in `Theme.warningColor`
- Animation: 150ms fade in, 2.5s visible, 150ms fade out

### Triggering Actions

| Mouse Action | Shortcut | Priority |
|-------------|----------|----------|
| Click Raw/Read toggle | ⌘E | Critical |
| Click tab close (×) | ⌘W | High |
| Click tab to switch | ⌘1-9 | High |
| Click sidebar toggle | ⌘⌃S | Medium |
| Click "New Document" | ⌘N | Medium |

### Suppression Rules (Simplified)
- Same toast shown in last 60 seconds → suppress
- Any toast shown in last 3 seconds → suppress (global cooldown)
- User is actively typing → suppress
- Modal/dialog is open → suppress
- App just activated (within 500ms) → suppress

**Note:** No mastery tracking. If user finds it annoying, we can add "Don't show hints" preference later.

### Implementation

**New files:**
- `Views/Components/ShortcutHintToast.swift` — Toast UI component
- `Services/ShortcutHintService.swift` — Show/suppress logic

**Modified files:**
- `ContentView.swift` — Add toast overlay layer
- `Views/Components/ModeToggle.swift` — Trigger toast on click
- `Views/Components/DocumentTabBar.swift` — Trigger toast on tab actions

---

## Feature 2: Empty State Quick Start (P1)

### Concept

Add shortcuts section to welcome screen:

```
        ┌─────────────────────────────┐
        │          markjason          │
        │  Markdown & JSON, beautifully│
        │                             │
        │     [New Document]          │
        │      [Open Folder]          │
        │    or drag files here       │
        │                             │
        │  ─────── Quick Start ─────  │
        │                             │
        │  ⌘E    Toggle preview       │
        │  ⌘⇧N   New from clipboard   │
        │  ⌘O    Open file            │
        │  ⌘/    All shortcuts        │
        │                             │
        └─────────────────────────────┘
```

### Visual Design
- Section header: "Quick Start" with horizontal rules
- Shortcut key: 12pt monospaced, `Theme.accentColor`
- Description: 12pt, `Theme.tertiaryTextColor`
- Optional: Subtle stagger animation on appear

### Implementation

**New file:**
- `Views/Components/QuickStartSection.swift`

**Modified files:**
- `ContentView.swift` — Add to WelcomeView

---

## Feature 3: First-Run Onboarding (P2)

### Concept

One-time overlay on first launch:

```
┌─────────────────────────────────────┐
│                                     │
│     Welcome to markjason            │
│                                     │
│  A keyboard-first editor for        │
│  markdown and JSON.                 │
│                                     │
│  Three shortcuts to know:           │
│                                     │
│  ⌘E    Toggle between Raw and Read  │
│  ⌘/    See all shortcuts            │
│  ⌘N    Create new document          │
│                                     │
│           [Get Started]             │
│                                     │
│      Skip — I know my way           │
│                                     │
└─────────────────────────────────────┘
```

### Behavior
- Shows only once (tracked in AppSettings)
- "Get Started" or "Skip" dismisses permanently
- Escape dismisses
- Click outside dismisses

### Implementation

**New file:**
- `Views/Overlays/FirstRunOnboarding.swift`

**Modified files:**
- `Models/Settings/AppSettings.swift` — Add `hasSeenOnboarding`
- `ContentView.swift` — Show overlay on first launch

---

## Feature 4: ⌘/ Guide Improvements (P1)

### Changes

Group shortcuts by task (no filtering):

**Sections:**
1. **Most Used** — ⌘E, ⌘N, ⌘W, ⌘/
2. **Navigation** — Tab switching, sidebar
3. **Editing** — Bold, italic, link, code
4. **Files** — Open, save, close
5. **View** — Toggle modes, find

### Implementation

**Modified files:**
- `Views/Components/KeyboardShortcutsGuideView.swift` — Reorganize into sections

---

## Feature 5: Help Anchor (P2)

### Concept

Subtle persistent "⌘/" hint in bottom-right:

```
        ┌─────┐
        │ ⌘/  │  (very subtle, brightens on hover)
        └─────┘
```

### Behavior
- Click opens shortcut guide
- Hidden when guide is open
- Positioned above toast area

### Implementation

**New file:**
- `Views/Components/HelpAnchor.swift`

**Modified files:**
- `ContentView.swift` — Add to overlay

---

## Implementation Phases

### Phase 1: MVP (3-4 hrs)
- ShortcutHintToast component
- ShortcutHintService with basic suppression
- Toast trigger for ⌘E (mode toggle)
- Toast overlay in ContentView

### Phase 2: Empty State (2 hrs)
- QuickStartSection component
- Integration into WelcomeView

### Phase 3: Extended Hints (3 hrs)
- Toast triggers for ⌘W, tab switch, sidebar
- HelpAnchor component
- ⌘/ guide grouping

### Phase 4: First-Run (2 hrs)
- FirstRunOnboarding overlay
- hasSeenOnboarding persistence

**Total estimate:** 10-11 hours

---

## Testing Checklist

### Toasts
- [ ] Click Raw/Read shows "⌘E" toast
- [ ] Toast auto-dismisses after 2.5s
- [ ] No toast when typing
- [ ] No toast spam (cooldowns work)
- [ ] Toast doesn't overlap banners

### Empty State
- [ ] Quick Start shows on welcome screen
- [ ] Shortcuts are readable
- [ ] Layout works on small windows

### Onboarding
- [ ] Shows on first launch
- [ ] Doesn't show on second launch
- [ ] "Get Started" works
- [ ] "Skip" works
- [ ] Escape works

### Help Anchor
- [ ] Visible in bottom-right
- [ ] Click opens ⌘/ guide
- [ ] Hidden when guide is open

---

*Plan ready for implementation*
