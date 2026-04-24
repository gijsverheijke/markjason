# Agent Bridge V1 Test Cases

Use this file to verify the Agent Bridge flow in the debug build.

## Setup

1. Open Markjason Settings.
2. Enable `Agent Bridge enabled`.
3. Set `External changes` to `Show diff`.
4. Open this file in Markjason.
5. Click the Bridge watch icon in the toolbar, or use the tab context menu and choose `Watch in Bridge`.
6. In Settings, click `Reveal Bridge Folder`.

Expected bridge folder contents:

```text
inbox.jsonl
outbox.jsonl
history/
```

## Test 1: External Edit Shows Diff

Edit this section from another editor or shell. For example, change the line below.

Original line: bridge external edit target - changed externally at 2026-04-24 22:25

Expected:

- Markjason shows an external-change diff for this watched file.
- `outbox.jsonl` gets a `file_changed` event with this file path and a unified diff.
- `history/events.jsonl` gets a matching local history event.

## Test 2: Accept External Change

After Test 1, press `Command + Return` or click `Accept External`.

Expected:

- The editor reloads the external file contents.
- The diff panel disappears.
- `outbox.jsonl` gets a `change_accepted` event.
- Scroll and cursor should not jump because editor identity stays stable.

## Test 3: Keep Local

1. Make an unsaved local edit in this file inside Markjason.
2. Modify this same file outside Markjason.
3. Choose `Keep Local` from the conflict/diff UI.

Expected:

- Your local editor content remains.
- `outbox.jsonl` gets a `change_kept_local` event.
- The file tracking baseline updates so the same external change is not repeatedly prompted.

## Test 4: Inactive Tab Indicator

1. Open another markdown or JSON file as a second tab.
2. Select the other tab.
3. Modify this watched file externally.

Expected:

- This file's tab shows a subtle pending-change indicator.
- Selecting this tab shows the cached diff.

## Test 5: Auto-Accept Mode

1. In Settings, set `External changes` to `Auto-accept`.
2. Make sure this file has no unsaved local edits.
3. Modify this file externally.

Expected:

- Markjason reloads the external version without showing the diff panel.
- `outbox.jsonl` still gets `file_changed`.
- `outbox.jsonl` also gets `change_accepted`.

## Test 6: Inbound Notify Command

Append this JSON line to `inbox.jsonl`:

```json
{"type":"notify","title":"Agent waiting","body":"Review the bridge test file","path":"/Users/gijspro/devprojects/markjason/testfiles/agent-bridge-v1-test-cases.md"}
```

Expected:

- Markjason shows a restrained in-app notification.

## Test 7: Inbound Open Command

Append this JSON line to `inbox.jsonl`:

```json
{"type":"open","path":"/Users/gijspro/devprojects/markjason/testfiles/test-env.env"}
```

Expected:

- Markjason opens `test-env.env`.

## Test 8: Inbound Watch Command

Append this JSON line to `inbox.jsonl`:

```json
{"type":"watch","path":"/Users/gijspro/devprojects/markjason/testfiles/todo-list.md"}
```

Expected:

- `todo-list.md` becomes bridge-watched if the app can access it.
- External edits to `todo-list.md` produce `file_changed` events.

## Notes

- Only markdown, JSON, JSONC, `.env`, and `.env*` files participate.
- The bridge is local-only and file-based.
- The bridge does not recursively watch folders.
