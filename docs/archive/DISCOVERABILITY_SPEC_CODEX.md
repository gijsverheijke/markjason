# Shortcut Discoverability + User Guidance Spec (Codex)

Date: 2026-01-27
Audience: markjason contributors

This spec translates the current discoverability plan and brand principles /Users/gijspro/devprojects/test-3.envinto concrete, buildable UX that feels native, calm, and fast. It is written to align with:
- Dark mode only
- Performance-first UI
- Typography-forward aesthetic
- Keyboard-first workflows

All UI should use Theme.swift values and existing iA Writer fonts. No neon colors. No pure black or pure white. No heavy shadows. Avoid blocking the main thread and avoid any work in View bodies.

---

## 1) Keyboard Shortcut Hints (Superhuman-style "show shortcut when mouse is used")

### Problem statement
Users discover features via mouse clicks, but never learn faster keyboard paths. The current shortcut guide exists yet stays invisible. Markjason is keyboard-first; without contextual teaching, users miss the core value.

### Proposed solution
Show a subtle "Next time, press Cmd+X" toast when the user performs a mouse action that has a keyboard shortcut. The toast appears near the bottom-right, auto-dismisses, and stops showing after mastery is detected.

Core rules:
- Teach in context, never modal.
- Show only when a mouse action occurs that has a shortcut.
- Suppress once user demonstrates mastery.
- Be delightful, not nagging.

### UI/UX considerations
- Visual style: small, quiet, aligned to Theme secondary background and accent. No aggressive colors. No heavy shadow. Soft outline or subtle glow is ok if already in Theme.
- Copy tone: direct, short, dry. Example: "Next time, press Cmd+E".
- Animation: 150ms fade in, 150ms fade out, total visible time ~2.5s.
- Placement: bottom-right with 16px padding. Should stack above any bottom banners.
- Typography: use Theme.uiFont (iA Writer). Shortcut text can use monospaced if that already exists in the app.
- Accessibility: toasts should be readable at a glance and expose VoiceOver announcement.

Suggested triggers (ordered by value):
- Mode toggle: Raw/Read for Markdown/JSON/Env -> Cmd+E
- Tab close -> Cmd+W
- Tab switch -> Cmd+1-9 or Cmd+Shift+[ / Cmd+Shift+]
- Sidebar toggle -> Cmd+Ctrl+S
- New document button -> Cmd+N
- Rename file (if UI exists) -> Cmd+Shift+R

### Code architecture
- New model: ShortcutHintState (Codable) to persist mastery and suppression per action.
- New service: ShortcutHintService to centralize show/suppress logic and throttling.
- New view: ShortcutHintToast (stateless view with binding isVisible).
- ContentView: add a toast overlay layer above content but below modals.
- Interaction hooks: small one-line calls from UI components where mouse actions occur (ModeToggle, DocumentTabBar, Sidebar toggle, Welcome buttons, etc.).

State shape:
- shortcut key: string identifier ("cmd-e", "cmd-w", etc.)
- lastShownAt: Date
- timesShown: Int
- keyboardUsageCount: Int
- dismissedEarly: Bool

Suppression logic:
- if keyboardUsageCount >= 3, stop
- if timesShown >= 5 and keyboardUsageCount == 0, stop (mouse-only user)
- if lastShownAt within 60s, stop
- if any modal is active, stop
- if user is actively typing in the editor, stop
- if app just became active in last 500ms, stop

### Edge cases
- Toast overlaps Env suggestion or other bottom banners -> use a bottom stack with measured banner height.
- Rapid repeated actions (tab switching) -> global cooldown (1 toast per 3s).
- Multiple actions triggered in quick succession -> queue or replace with highest priority only.
- User clicks toast to dismiss -> treat as early dismiss for that shortcut for a long cooldown.
- System shortcut conflicts -> still show app shortcut (MVP). If we detect it does not work, suppress for that shortcut.
- VoiceOver -> announce "Next time, press Cmd+E" only once per display.

---

## 2) Cmd+? Help System Improvements

### Problem statement
The shortcut guide is powerful but invisible. Even after discovery, it is not organized for quick scanning or task-based learning.

### Proposed solution
Improve discoverability and utility of the Cmd+? guide through:
1) Entry points: make it reachable from a persistent hint (see spec 5) and from empty states.
2) Information architecture: group shortcuts by task (Navigation, Editing, View, Files, Validation).
3) Scannability: left-aligned list with aligned keycaps and brief action labels.
4) Contextual filtering: when a document type is active, highlight relevant shortcuts.

### UI/UX considerations
- Keep the guide non-modal if possible; if modal, it must be dismissible with Escape and Cmd+?.
- Visually light: do not overwhelm with borders. Use padding and typography hierarchy.
- Show a top "Most used" list (3-5) and then sections.
- Provide a subtle search/filter (optional) but avoid heavy UI.
- Highlight active document type (Markdown / JSON / Env) and hide irrelevant shortcuts by default with a toggle to show all.
- Include a short line: "Keyboard-first app. Use these to move fast." Tone should match brand (understated).

### Code architecture
- Keep KeyboardShortcutsGuideView but add data-driven layout:
  - ShortcutItem model with fields: keyCombo, action, category, docType.
  - Shortcuts catalog in a static struct (no JSON file; avoid file IO).
  - View renders sections in order; when doc type changes, recompute filtered list.
- Add lightweight search filter state in view (if implemented), but avoid heavy binding; use derived data in view model or computed property outside body.
- Hook into AppSettings or DocumentManager to know current doc type.

### Edge cases
- No document open -> show general shortcuts + file actions only.
- User opens guide while toast is visible -> toast should hide to reduce noise.
- Shortcut conflicts with system preferences -> optionally show warning icon (future).
- Very small window -> guide becomes scrollable with no cut-off.

---

## 3) Empty State Guidance (no document open)

### Problem statement
When no document is open, users see unused space and no guidance about what the app is, what to do next, or that it is keyboard-first.

### Proposed solution
Enhance the empty state with a lightweight, informative panel that includes:
- A crisp value statement (Get inspired from @markjason-landing in projects)
- Primary actions: New Document, Open Folder, Open File
- Short list of top shortcuts (3-5) Inc. CMD+SHFT+N
- A hint to open the shortcut guide (Cmd+?)

### UI/UX considerations
- Centered, calm layout. Plenty of negative space.
- Keep the app name and small brand wink optional; avoid marketing fluff.
- Buttons should be primary but not huge. Avoid overly bright accents.
- Shortcuts list should be visually secondary; use muted text and aligned keycaps.
- Use an unobtrusive separator (thin line or small label) to separate actions from shortcuts.

Example copy:
- Title: "markjason"
- Subtitle: "Your markdown and JSON files, finally readable."
- Actions: "New Document", "Open Folder", "Open File"
- Shortcut hints: "Cmd+SHFT+N New document from clipboard", "Cmd+SHFT+[] switch tabs, Open file", "Cmd+E Toggle preview", "Cmd+/ Shortcuts"

### Code architecture
- Update Welcome/Empty state view to include an embedded Quick Start section.
- Keep layout in a dedicated view (e.g., EmptyStateView) for isolation and testing.
- Use a small static array for shortcuts (no dynamic IO).
- Defer any animations to onAppear, with a short stagger if desired (<= 300ms total).

### Edge cases
- Accessibility: ensure text is large enough and contrast is sufficient.
- Small window: layout should stack vertically and remain legible.
- When drag-and-drop is in progress: empty state should visually indicate drop target without hiding guidance.

---

## 4) First-run Tutorial / Onboarding

### Problem statement
Some users need a quick orientation before they can be effective. However, modal tutorials can be intrusive. We need a minimal, skippable, one-time layer that teaches the core shortcuts.

### Proposed solution
On first launch only, show a simple overlay with 3-4 key shortcuts and a single "Get Started" button, plus a small "Skip" link. No multi-step flow.

Key shortcuts to teach:
- Cmd+E Toggle Raw/Read
- CMD+SHIFT+N New doc from clipboard
- Cmd+B Bold (Markdown)
- Cmd+K Link (Markdown)
> we need to change this shortcut to something else, why not CMD+L does it conflict?
- Cmd+/ Shortcuts

### UI/UX considerations
- Non-blocking but attention-grabbing: dim background slightly (not full blackout), keep the layout centered.
- Tone: "A few shortcuts to get you started." Short, low-ego.
- Provide Escape to dismiss, and Cmd+/ to open guide.
- Avoid long text. Use aligned keycaps and one-line descriptions.
- The onboarding should feel like a welcome card, not a tutorial wizard.

### Code architecture
- Add AppSettings flag: hasSeenOnboarding.
- Add OnboardingOverlay view (ZStack above ContentView).
- Use a simple ViewModel or inline state to show/hide overlay based on AppSettings on app launch.
- Do not load any assets or perform heavy work.

### Edge cases
- App restarts mid-onboarding: if dismissed, never show again. If app closes while visible, show again on next launch.
- User opens a file via Finder on first launch: still show overlay but ensure it does not block document rendering or editing.
- If VoiceOver is enabled, ensure overlay content is accessible and focusable.

---

## 5) Persistent UI Hints

### Problem statement
Even after first launch, users need a persistent clue that keyboard shortcuts exist. The app currently lacks a stable, discoverable help anchor.

### Proposed solution
Add a small persistent "Cmd+/" hint in the bottom-right corner. It acts as a clickable help anchor and a gentle reminder.

### UI/UX considerations
- Very subtle by default; brighten on hover.
- Small monospaced text inside a rounded rectangle.
- Must not compete with the main UI.
- Hide when the shortcut guide is open or when a modal is presented.
- Position should not collide with the toast (stack with spacing).

Behavior:
- Click opens shortcut guide.
- Hover shows a tooltip "Keyboard shortcuts".
- Keyboard focus should not be stolen; button should be .plain.

### Code architecture
- Add HelpAnchor view in Views/Components.
- Place in ContentView ZStack overlay, aligned bottom-right.
- Bind to existing showShortcutsGuide flag.
- Reuse Theme colors and radii.

### Edge cases
- Fullscreen or compact window: anchor should remain visible but avoid overlapping key controls.
- If other overlays or banners appear at bottom-right, anchor should shift upward.
- When user drags a file into the window, anchor should remain visible but not interfere with drop target.

---

## Integration Notes (Design + Performance)

- Dark mode only: all hints must obey dark UI rules (no pure black/white; avoid heavy shadows).
- Performance: show/hide logic must be lightweight and use cached state. Avoid any expensive operations in view bodies.
- Keyboard-first: never block keyboard input. Hints should not steal focus.
- Typography: use existing fonts and spacing from Theme.swift. Shortcuts should be formatted consistently across all surfaces.

## Future Enhancements (Optional)
- Preference toggle: "Show shortcut hints" in Settings (default on).
- Personalized hints based on usage analytics (local-only).
- Haptic feedback on trackpad for successful shortcut usage.

