# File Browser Performance Plan

Goal: Remove beachballing by eliminating main-thread IO and full-tree rebuilds, then reduce redundant work. Each step is atomic and testable.

## Baseline (before changes)

- Add a simple timing log around the refresh path (start/end) to measure UI stalls.
- Reproduce: open a large folder, open file, observe for beachball.

---

## Step 1 — Move tree loading off the main thread (Critical)

**Why:** Synchronous `contentsOfDirectory` and node construction currently block the UI during open/refresh.

**Change (atomic):**
- Load `FileTreeNode.loadChildren()` and `FileTreeController.loadFolder()` on a background queue.
- Publish `rootNode` and `refreshCounter` back on the main thread only after data is ready.

**Files:**
- `markjason/markjason/ViewModels/FileTreeController.swift`
- `markjason/markjason/Models/FileSystem/FileTreeNode.swift`

**Test:**
- Open a large folder; UI should remain responsive while contents load.
- Trigger refresh via filesystem change; no beachball.

---

## Step 1b — Async document opening (Critical)

**Why:** Opening a file currently does a synchronous read, which blocks UI right when users click a file.

**Change (atomic):**
- Move `Data(contentsOf:)` off the main thread in `DocumentManager`.
- Set the document contents back on main after read completes.

**Files:**
- `markjason/markjason/ViewModels/DocumentManager.swift`

**Test:**
- Open a large markdown/JSON file; UI remains responsive and content appears once loaded.

---

## Step 2 — Stop full reloads during refresh (Critical)

**Why:** `outlineView.reloadData()` rebuilds the entire tree and forces row/view churn.

**Change (atomic):**
- Replace `outlineView.reloadData()` on refresh with a targeted update of the root item (or explicit diff if available).
- If diffing is not yet available, do a partial `reloadItem(root, reloadChildren: true)` to reduce churn.

**Files:**
- `markjason/markjason/Views/Sidebar/OutlineViewWrapper.swift`
- `markjason/markjason/ViewModels/FileTreeController.swift`

**Test:**
- Expand a deep tree, save a file, and check if expansion and selection remain stable and UI stays responsive.

---

## Step 3 — Remove duplicate expansion persistence (High)

**Why:** Using both `autosaveExpandedItems` and manual capture/restore doubles traversal and expansion work.

**Change (atomic):**
- Use NSOutlineView autosave and remove manual capture/restore in the controller.

**Files:**
- `markjason/markjason/Views/Sidebar/OutlineViewWrapper.swift`
- `markjason/markjason/ViewModels/FileTreeController.swift`

**Test:**
- Expand a few folders, restart app, confirm expansion persistence still works.

---

## Step 4 — Make selection sync non-recursive (High)

**Why:** `findNode()` recursively loads children, which does IO during UI updates.

**Change (atomic):**
- Maintain a map `[URL: FileTreeNode]` built during load (or a lazy cache) to resolve selection without tree walks.
- On refresh, rebuild the map on the background queue.

**Files:**
- `markjason/markjason/Models/FileSystem/FileTreeNode.swift`
- `markjason/markjason/ViewModels/FileTreeController.swift`
- `markjason/markjason/Views/Sidebar/OutlineViewWrapper.swift`

**Test:**
- Rapidly change selection and observe no disk IO spikes and no UI stalls.

---

## Step 5 — Reduce per-node filesystem calls (Medium)

**Why:** Each node calls `fileExists` to determine isDirectory even though attributes are already available.

**Change (atomic):**
- Pass `isDirectory` and extension info from `contentsOfDirectory` (resource values) into `FileTreeNode` init to avoid extra stat calls.

**Files:**
- `markjason/markjason/Models/FileSystem/FileTreeNode.swift`

**Test:**
- Load a large folder and compare timing logs to baseline.

---

## Step 6 — Reuse row views (Medium)

**Why:** Creating new `FileRowView` for every row is expensive on reloads and scroll.

**Change (atomic):**
- Return a view with identifier from `outlineView(_:viewFor: item:)` and update in-place.

**Files:**
- `markjason/markjason/Views/Sidebar/FileOutlineDelegate.swift`
- `markjason/markjason/Views/Sidebar/FileRowView.swift`

**Test:**
- Scroll a large tree and confirm smoothness; validate icon state updates on expand/collapse.

---

## Step 7 — Defer FileWatcher refresh to background, coalesce events (Critical)

**Why:** Frequent filesystem events lead to UI refresh storms.

**Change (atomic):**
- Coalesce events over a longer window (e.g., 1–2s) and schedule refresh on a background queue, only applying UI update on the main thread.

**Files:**
- `markjason/markjason/Models/FileSystem/FileWatcher.swift`
- `markjason/markjason/ViewModels/FileTreeController.swift`

**Test:**
- Save a file repeatedly; ensure refresh happens at a reasonable cadence without UI stalls.

---

## Step 8 — Remove unnecessary reloads on expand/collapse (Low)

**Why:** `reloadItem` on expand/collapse forces extra view work; icon state can be updated without reload.

**Change (atomic):**
- Track expansion state per row view and update only the icon (no reload) via delegate callbacks.

**Files:**
- `markjason/markjason/Views/Sidebar/FileOutlineDelegate.swift`
- `markjason/markjason/Views/Sidebar/FileRowView.swift`

**Test:**
- Expand/collapse folders rapidly; ensure icon updates correctly with no jank.

---

## Suggested execution order

1. Step 1 (background load)
2. Step 1b (async document opening)
3. Step 2 (stop full reloads)
4. Step 7 (coalesce watcher refresh)
5. Step 3 (remove duplicate expansion persistence)
6. Step 4 (selection cache)
7. Step 5 (avoid extra stats)
8. Step 6 (reuse row views)
9. Step 8 (remove reload on expand/collapse)
