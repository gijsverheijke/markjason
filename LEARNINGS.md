# AGENT LEARNINGS
- Recents in sidebar are rendered via custom `ScrollView` + `LazyVStack` with context menus; removal UX should avoid List-only gestures or require extra view rebuilds.
- Tab bar sizing should be driven by available width (GeometryReader) rather than tab count so tabs stay at 150px until space forces shrink.
- Shortcut hint toasts are implemented (service + overlay), but only Markdown `ModeToggle` triggers `ShortcutHintService.showHint`; JSON/Env toggles and other actions never call it, so hints often appear "broken."
- Recents rows can reuse the pinned-row hover pattern (overlay trailing X) without changing row styling or adding keyboard delete.
- For recents, using a dedicated row view with internal hover state avoids parent Button taps leaking through the remove X.
- When using GeometryReader to constrain content, apply `.frame(width: geometry.size.width, alignment: .leading).clipped()` to the inner content HStack to prevent overflow - a trailing `Spacer()` alone won't contain the content within bounds.
- SwiftUI `.help()` tooltips can be unreliable when applied to views with `.onHover` and gesture handlers; using a `Color.clear` overlay with `.help()` provides more reliable tooltip display.
