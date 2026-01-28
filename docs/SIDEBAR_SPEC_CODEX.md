# Sidebar & File Management Specs (Codex)

Context: Recents-based sidebar model (no recursive tree, no file watcher). Performance and dark-mode constraints apply. These specs focus on user clarity, speed, and low memory footprint.

---

## 1) New Folder Functionality

### Problem statement
- The current “New folder” option creates a folder without any visible naming step and the destination is unclear. This causes user confusion and violates the app’s “predictable, one action = one outcome” principle.

### Proposed solution
- **Primary flow (inside a folder view):**
  - When the sidebar is showing a folder, “New Folder” creates a folder **inside the currently viewed folder**.
  - Present an **inline name field** at the top of the folder list (like a temporary row), pre-filled with `Untitled Folder` and auto-selected for quick typing.
  - Pressing Enter confirms; Esc cancels and removes the temporary row.
  - On confirm, create the directory with `FileManager.createDirectory` and refresh the folder listing (no file watcher).
- **Secondary flow (home/recents view):**
  - If the user is on the Recents home screen, clicking “New Folder” opens a **folder location picker** (NSOpenPanel configured for folder selection) and then inserts the inline name field in that selected folder view.
  - If the user cancels, nothing is created.

### UI/UX considerations
- **Keyboard-first:**
  - `Cmd+Shift+N` or a dedicated menu item triggers the flow; the name field is focused immediately.
  - Enter = create, Esc = cancel. Tab should move to “Create” / “Cancel” controls if a modal is used in the home view.
- **Visual feedback:**
  - In folder view: show a subtle highlight row with the new name field; no shadows; use theme grays.
  - On error (e.g., name collision), show inline error text under the field and keep focus.
- **Naming rules:**
  - Allow standard macOS folder naming (no explicit extra restrictions beyond file system constraints).
  - If `Untitled Folder` exists, auto-increment (`Untitled Folder 2`, etc.).

### Code architecture
- **Where:**
  - `Views/Sidebar/FileBrowserView.swift` handles the inline creation UI.
  - `ViewModels/FileTreeController.swift` handles create operation + refresh.
  - `ViewModels/SidebarStore.swift` updates recents if the new folder is opened or pinned.
- **Suggested structure:**
  - Add a `@State` or `@Observable` flag for `isCreatingFolder` + `pendingFolderName` in `FileBrowserView`.
  - Introduce a `createFolder(at url: URL, name: String)` method in `FileTreeController` that validates, creates, and returns a `Result<URL, Error>`.

### Edge cases
- Attempting to create a folder where permissions are missing → show inline error and keep edit field alive.
- Folder name collision → auto-increment or show error with suggested available name.
- User navigates away while creation is active → cancel creation and remove inline field.
- Sandboxed access: if the target folder isn’t bookmarked, create should fail with a clear error.

---

## 2) Pinning Items in Sidebar

### Problem statement
- Pinning currently does not change UI or behavior, so users don’t trust or understand the feature.

### Proposed solution
- **Pinned section** at the top of the sidebar (both on Recents home and in folder view).
- Pins can be applied to **files or folders**.
- Pinning affects ordering but does not affect recents state.
- Pinned items persist across launches using `UserDefaults` + security-scoped bookmarks.

### UI/UX considerations
- **Discoverability:**
  - Pin icon appears on hover for each item.
  - Context menu: “Pin / Unpin”.
  - Pinned items show a filled pin icon and subtle label “Pinned”.
- **Ordering:**
  - Pins sorted by `pinnedAt` (most recent first). Optionally add drag reorder later, but not required for v1.
- **Visual separation:**
  - Clear section header “Pinned” above “Recents.” Use minimal divider line or extra padding (no shadow).
- **Behavior:**
  - Clicking a pinned folder opens it in sidebar; clicking a pinned file opens in a tab.
  - Pinned items are **not removed** when they fall out of recent history.

### Code architecture
- **Where:**
  - `ViewModels/SidebarStore.swift` should own `pinnedItems` plus persistence.
  - `Models/FileSystem/FolderBookmark.swift` for security-scoped persistence.
  - `Views/Sidebar/FileBrowserView.swift` renders a pinned section.
- **Data model:**
  - `PinnedItem` struct: `{ id, url, name, type, pinnedAt, bookmarkData }`.
  - Persist array in `SidebarStore` via `AppSettings` or direct `UserDefaults`.
- **Bookmarking:**
  - On pin, create a security-scoped bookmark for folders or files.
  - On app start, resolve bookmarks and degrade gracefully if not resolvable.

### Edge cases
- Missing file/folder: show a “Missing” badge and provide “Remove Pin” in context menu.
- Renamed/moved file: bookmark resolution fails; show missing state.
- Duplicate pin attempts: if already pinned, do nothing.
- Too many pins: allow vertical scroll, no additional UI.

---

## 3) Opening Existing Files From Within the App

### Problem statement
- Users cannot open arbitrary files directly from the app, which is a major workflow blocker.

### Proposed solution
- Add **File → Open…** menu (and toolbar button if needed) using `NSOpenPanel`.
- Accept `.md`, `.json`, `.env` and optionally any text file (if content detection exists).
- Allow multiple selection for power users.
- When a file is opened:
  - Add to `SidebarStore` recents.
  - Open in a new tab via `DocumentManager`.
  - Track last-opened directory for faster repeat use.
- Add **File → Open Folder…** to populate the sidebar with a single folder view (still recents-based; no tree).

### UI/UX considerations
- **Keyboard-first:** Cmd+O for “Open…”, Cmd+Shift+O for “Open Folder…” (or standard macOS mapping).
- **Fast path:** default open panel directory = last used folder or current sidebar folder.
- **Feedback:** if invalid file type is selected, show a non-blocking warning, but still allow content detection if desired.

### Code architecture
- `App/MarkjasonApp.swift` or `ContentView.swift` should route the open panel results to `DocumentManager`.
- `DocumentManager` opens files and ensures tabs are unique (no duplicate open by URL).
- `SidebarStore` receives updates (recent file entry with timestamp and optional folder parent).

### Edge cases
- User selects a file without read permission → show alert, do not open, do not add to recents.
- File already open in another tab → focus existing tab.
- Sandbox: ensure security-scoped access for each selected file; store bookmark if needed.

---

## 4) Cmd+N File Location Picker UX

### Problem statement
- Cmd+N creates a new file in a fixed location (Documents), which is often wrong. Users need a fast way to decide where the new file should live.

### Proposed solution
- Extend the **FileNamingDialog** to include a **location picker** with clear defaulting.
- Default location logic (priority order):
  1. If a folder is currently open in the sidebar, default to that folder.
  2. Else, use last-used creation folder (persisted in `AppSettings`).
  3. Else, fallback to `~/Documents`.
- Provide a **“Change…” button** that opens a folder-only `NSOpenPanel`.
- On confirmation, create the file in the chosen directory, open it, and add to recents.

### UI/UX considerations
- **Dialog layout:**
  - Field 1: File name
  - Field 2: File type (dropdown: Markdown / JSON / Env)
  - Field 3: Location path + “Change…” button
- **Keyboard-first:**
  - `Cmd+N` opens dialog with the name field focused.
  - Tab order: name → type → location → Create.
  - `Cmd+Shift+N` remains Scratchpad flow (existing behavior).
- **Validation:**
  - Show inline error if filename empty or already exists.
  - Option to auto-append extension based on chosen type.

### Code architecture
- `Views/Components/FileNamingDialog.swift` (or similar) handles UI.
- `ViewModels/DocumentManager.swift` creates the file and opens it.
- `Models/Settings/AppSettings.swift` stores `lastCreatedFolderBookmark`.

### Edge cases
- Selected folder not writable → show error and keep dialog open.
- Filename conflicts → auto-suggest `filename 2.md` or show error.
- Sandbox bookmark resolution fails → prompt for location again.

---

## 5) Cmd+K Search for Recents

### Problem statement
- Users need a fast search across recent files/folders. The app currently has no search, forcing manual scanning and undermining speed.

### Proposed solution
- Implement a **Cmd+K command palette** focused on Recents.
- Search scope:
  1. **Pinned items** (files + folders)
  2. **Recent files**
  3. **Recent folders**
  4. **Optional: current folder contents** if a folder is open
- **One-level deep search (optional, async):**
  - When query length >= 2, asynchronously scan top-level contents of recent folders (max N folders, e.g., 10), no recursion.
  - Cache results for 30–60 seconds to avoid repeated disk scans.

### UI/UX considerations
- Overlay panel centered, dark background, no shadow.
- Results show icon + name + path hint (muted).
- Enter opens selected item; Esc closes.
- Use arrow keys to navigate.
- Show a thin divider between sections (Pinned / Recents / Matches in folders).

### Code architecture
- New `SearchOverlayView` in `Views/Components/`.
- `SidebarStore` exposes indexed list of recents + pins.
- Async folder scan implemented in `FileTreeController` with a dedicated method, but strictly **one-level**.
- Use debounced search (e.g., 150–200ms) to avoid overloading disk.

### Edge cases
- Search query empty → show placeholder “Search recents…”.
- No results → show empty state with hint.
- Missing pinned item → still appears but opens an error on selection.
- Performance constraint: if disk scan exceeds time budget, stop and show “Refine search” hint.

---

## 6) “Show in Finder” Button

### Problem statement
- Without a full file browser, users need a quick way to jump to the file’s location in Finder.

### Proposed solution
- Add “Show in Finder” action for the currently open document.
- Place it in:
  - Toolbar or document header action menu
  - File menu (Cmd+Shift+R as a possible shortcut)
- Use `NSWorkspace.shared.activateFileViewerSelecting([url])`.

### UI/UX considerations
- Disabled state when no file is open or the doc is unsaved.
- If the file is a temp/scratch file, show tooltip: “Save file to reveal in Finder.”
- Keep the action discoverable but not visually heavy.

### Code architecture
- `DocumentManager` exposes `currentDocumentURL`.
- `ContentView` or toolbar action calls a small utility function in `Utilities/` to open Finder.

### Edge cases
- File missing or moved → show alert “File not found.”
- Sandbox restrictions: ensure security-scoped bookmark access before attempting to reveal.

---

## Notes & Constraints
- **No file watcher**: all updates happen on explicit user actions (open, create, refresh).
- **Performance**: avoid recursive folder scans; prefer lazy, cached, or one-level scans only.
- **Dark mode only**: no light-mode adjustments; use existing theme grays and avoid shadows.
- **Keyboard-first**: every primary action needs a shortcut or keyboard-friendly control.

