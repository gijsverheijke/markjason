# v0.28 Release Notes

## JSON Mode — Sprint 1

Major upgrade to JSON editing and reading. markjason is no longer just a viewer — it's becoming a proper JSON workbench.

### New Features

**Sort JSON Keys (⇧⌘K)**
Recursively sorts all object keys A→Z throughout the entire document. Handles nested objects and preserves array order. Even works on slightly broken JSON (trailing commas, etc.) — it'll repair first, then sort.

**Breadcrumb Navigation**
Click any node in JSON read view and a breadcrumb bar appears at the top showing the full path (e.g. `users > 0 > address > city`). Click any segment to jump to that ancestor.

**Copy JSON Pointer**
Right-click any value in read view → "Copy JSON Pointer" to copy the path (e.g. `/users/0/address/city`) to your clipboard.

**Smart Paste**
Paste JSON into the editor or create a new file from clipboard (⌘⇧N), and markjason will:
- Auto-format minified JSON with 2-space indentation
- Repair broken JSON: trailing commas, single quotes, unquoted keys
- Show a green banner telling you exactly what was fixed

**Multi-line String Editor**
In JSON read mode, click a string value to edit it in a proper multi-line editor. Escape to cancel, ⌘Enter to commit. Great for editing long strings without fighting with escape characters.

### UI Improvements

**Wider content area** — Max content width increased from 700px to 800px, with the content area now using 75% of window width (up from 70%) for more breathing room on wider screens.

**Tighter markdown typography** — Reduced line height multiplier (1.8→1.65), paragraph spacing (18→14), heading spacing, and thematic break spacing for a more compact, less airy feel while keeping readability.

### Bug Fixes

- Fixed setext heading highlighting: `---` after a blank line is now correctly treated as a thematic break, not a heading underline
