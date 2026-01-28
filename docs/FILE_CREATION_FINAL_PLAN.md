# File Creation UX — Final Implementation Plan

*Date: Jan 28, 2026*

---

## Problem

CMD+N creates files in ~/Documents with no visibility or control over location. The location picker UI exists but is hidden in create mode.

---

## Solution

Enable the existing location picker in create mode + add intelligent defaulting.

---

## Changes

### 1. FileNamingDialog.swift
- Remove the `!isCreateMode` guard on location section
- Show location path + "Change..." button in create mode (same as rename mode)
- Location displays resolved default, user can change via folder picker

### 2. DocumentManager.swift
- Update `startFileCreation()` to use intelligent default:
  ```
  Priority: sidebar folder → last-used folder → ~/Documents
  ```
- Update `confirmFileCreation()` to use `targetFolderURL`
- After successful creation, persist folder as "last-used"

### 3. AppSettings.swift
- Add `lastCreatedFolderBookmark: Data?` for persistence
- Resolve bookmark on app launch for default fallback

### 4. FileNamingState.swift
- No changes needed — `targetFolderURL` already exists

---

## UX Flow

1. User presses CMD+N
2. Dialog shows with:
   - Type picker (.md / .json / .env)
   - Filename field
   - Location: `~/Projects/markjason` (or resolved default)
   - "Change..." button
3. User can change location via NSOpenPanel
4. Enter creates file, opens in editor

---

## Keyboard

- CMD+N — Open dialog (filename focused)
- Tab — Cycle through fields
- Enter — Create
- Escape — Cancel

---

## Edge Cases

- **Folder doesn't exist** — Show error, keep dialog open
- **No write permission** — Show error, allow location change
- **Name collision** — Existing validation handles this
- **Bookmark stale** — Fall back to ~/Documents

---

## Estimate

4-6 hours

---

## Testing

- [ ] CMD+N from Recents home → Shows ~/Documents or last-used
- [ ] CMD+N from folder view → Shows current folder
- [ ] Change location → Updates path display
- [ ] Create file → File in correct location
- [ ] Restart app → Last-used folder persists
