# File Creation UX Upgrade Spec (Codex)

Scope: Improve Cmd+N and the FileNamingDialog so new files are created in the intended location with a clear, keyboard-first location picker. Keep it fast, dark-mode-only, and consistent with existing FileNamingDialog patterns.

---

## 1) Problem statement
- **Cmd+N defaults to ~/Documents**, even when a user is actively working in a different folder or recently created a file elsewhere.
- The **FileNamingDialog hides location controls in create mode**, so users can’t choose or confirm the destination folder.
- Result: accidental files in the wrong place, extra Finder moves, and a mismatch with Markjason’s “instant + predictable” UX.

---

## 2) Proposed solution with UX flow

### Overview
Expose a **location picker in create mode** and add **smarter defaulting** so the dialog starts in the folder the user expects.

### Default location logic (priority order)
1. **Current sidebar folder** (if a folder is open in the recents-based browser).
2. **Last-used creation folder** (persisted in AppSettings with a security-scoped bookmark).
3. **~/Documents** fallback.

### Cmd+N flow (global)
1. User presses **Cmd+N** (or File → New File).
2. FileNamingDialog opens with:
   - Filename prefilled (e.g. `Untitled`).
   - Type default = Markdown (existing behavior).
   - **Location row visible** (new), showing the resolved default folder.
3. User can:
   - Type name and press **Return** to create.
   - **Tab** to location and use **Change…** to pick a folder.
   - Press **Esc** to cancel.
4. On confirm:
   - File is created in chosen folder.
   - Document opens in a new tab.
   - Recents updated.
   - Last-used creation folder is persisted.

### “New File” from sidebar folder (plus menu)
1. User is viewing a folder in the sidebar and selects **New File**.
2. FileNamingDialog opens with location set to that folder (still editable).
3. If the user changes location, the file is created there, but **the sidebar stays on the current folder** (no auto navigation).

### Location picker behavior
- Location row shows folder icon + truncated path.
- **Change…** button opens a folder-only `NSOpenPanel` with:
  - `canChooseDirectories = true`, `canChooseFiles = false`, `canCreateDirectories = true`.
  - default directory = current target folder.
- If the user cancels, location is unchanged.

---

## 3) UI/UX considerations (keyboard-first, dark mode)

### Keyboard-first
- **Cmd+N** opens dialog with filename focused.
- **Tab order**: filename → type → location → Create.
- **Return** confirms when valid.
- **Esc** cancels (already implemented).
- Location **Change…** must be reachable by Tab and usable without mouse.

### Dark mode constraints
- Use Theme grays (no pure black/white, no shadows, no neon).
- Highlight “moving/changed” state using existing accent color, not a glow.
- Keep the location row visually lightweight (same styling as rename mode).

### Layout
- Keep the dialog width and spacing consistent with existing FileNamingDialog.
- Location row should be **always visible in create mode** and **unchanged in rename mode** (but shared component for consistency).

---

## 4) Code architecture (files to modify)

**Primary:**
- `markjason/markjason/Views/Components/FileNamingDialog.swift`
  - Show location section in create mode.
  - Add “Change…” button for create flow (reuse existing `chooseFolder()` logic).
  - Keep visual consistency with rename mode.

- `markjason/markjason/ViewModels/DocumentManager.swift`
  - Update `startFileCreation` to set `targetFolderURL` (not just `folderURL`).
  - Update `confirmFileCreation` to create using `targetFolderURL`.
  - Persist “last created folder” after success.

- `markjason/markjason/Models/FileNamingState.swift`
  - Ensure `targetFolderURL` is used for create mode (no new fields needed).

- `markjason/markjason/Models/Settings/AppSettings.swift`
  - Add `lastCreatedFolderBookmark` (or `lastCreatedFolderURL` if not sandboxed).
  - Resolve bookmark on launch for the default location fallback.

**Supporting:**
- `markjason/markjason/ViewModels/FileTreeController.swift`
  - Keep `targetFolderForNewFile` as top priority (current folder).
  - No behavior change required, but reference in default resolution order.

---

## 5) Edge cases

- **Invalid name**: empty or invalid characters → inline error, keep dialog open.
- **Filename collision**: show inline error (existing behavior). Optional: suggest incremented name.
- **Folder not writable**: show error; keep dialog open and allow location change.
- **Sandbox / security scope**:
  - If user selects a new folder, create a security-scoped bookmark and start access before writing.
  - If bookmark resolution fails later, fallback to open panel and re-prompt.
- **No folder open + no bookmark**: fallback to `~/Documents`.
- **User changes location while a folder is open in sidebar**: file is created in chosen location without switching sidebar context.
- **Extension handling**: preserve current behavior (append selected type extension). Avoid double-extension in a later refinement if needed.

---

## 6) Implementation notes

- **Default folder resolution (single helper):**
  - Add a helper in `DocumentManager` like `resolveDefaultCreateFolder()` to centralize priority ordering.
  - Use `FileTreeController.shared?.targetFolderForNewFile` first, then `AppSettings.shared.lastCreatedFolder` (bookmark), else Documents.

- **State usage:**
  - `folderURL` remains the “original/default” location shown.
  - `targetFolderURL` is the effective destination; if nil, it equals `folderURL`.
  - Always set `targetFolderURL` when opening the dialog in create mode to avoid hidden defaults.

- **Persistence:**
  - On successful create, persist the chosen folder (bookmark if sandboxed).
  - Do not overwrite if creation fails.

- **Performance:**
  - No new file system scans; only direct create operations.
  - Avoid blocking the main thread; prefer `NSOpenPanel.begin` if you touch the code (existing `runModal` is acceptable but not ideal).

- **Visual polish:**
  - Reuse the existing location row styling from rename mode.
  - Avoid new shadows or bright accents.

---

## Acceptance checklist
- Cmd+N opens dialog with location picker visible.
- Default location is current folder → last created → Documents.
- “Change…” opens folder picker and updates displayed path.
- File is created in the chosen folder and opened immediately.
- Last-used folder persists across sessions.
- No light-mode logic or performance regressions introduced.

