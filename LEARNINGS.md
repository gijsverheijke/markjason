# AGENT LEARNINGS
- Recents in sidebar are rendered via custom `ScrollView` + `LazyVStack` with context menus; removal UX should avoid List-only gestures or require extra view rebuilds.
- Tab bar sizing should be driven by available width (GeometryReader) rather than tab count so tabs stay at 150px until space forces shrink.
- Shortcut hint toasts are implemented (service + overlay), but only Markdown `ModeToggle` triggers `ShortcutHintService.showHint`; JSON/Env toggles and other actions never call it, so hints often appear "broken."
