# Agent Bridge Progress

Last updated: 2026-04-24

## Current State

Agent Bridge V1 is implemented as a local file-awareness layer for supported AI working files: markdown, JSON/JSONC, env, and plain text-like files already accepted by Markjason.

The implementation is intentionally local and file-based:

- `AgentBridgeService` tracks open supported documents and agent-watched paths.
- `BridgeHistoryStore` writes bounded local history, snapshots, unified diffs, and JSONL bridge events.
- `outbox.jsonl`, `inbox.jsonl`, and `history/` live under the app-owned Agent Bridge folder.
- Inbound JSONL commands support `notify`, `open`, and `watch`.
- Outbound JSONL events include `file_changed`, `change_accepted`, `change_kept_local`, and `human_saved`.

## UX Decisions From Testing

The first implementation used a floating diff panel above the editor. That was wrong for Markjason: it made the diff feel detached from the document and occupied the toolbar/read-edit area.

The current implementation renders pending external changes inside the actual editor content:

- Deleted lines are shown inline in muted red with a `- ` prefix.
- Inserted lines are shown inline in muted green with a `+ ` prefix.
- The review buffer is read-only while the external change is pending.
- Markdown, JSON/JSONC, and env read modes yield to the inline review when a bridge diff is pending.
- A compact action strip appears above the editor content with `Keep Local`, `Accept External`, and dismiss.
- `Cmd+Return` accepts the external change.
- `Esc` dismisses the pending bridge diff.

The per-file Bridge watch toolbar icon was removed. It created a misleading second model: open files were already tracked, so toggling it off did not stop inline diffs. The main UI should not expose that control. Open supported files are bridge-tracked by default, and the tab marker is the per-file signal.

## Tab Behavior

Tabs show a subtle warning LED when a pending bridge change exists for that file. This is the intended indication for background file changes.

The marker now reflects actionable pending changes rather than a stale changed-path flag. Dismissing a bridge diff clears the marker.

## Test File

Manual test coverage lives in:

- `testfiles/agent-bridge-v1-test-cases.md`

Use it to verify:

- External edit to an active watched markdown file shows an inline diff.
- `Accept External` reloads the external file content.
- `Keep Local` keeps the editor content and records a bridge event.
- Background changed tabs get a subtle marker.
- Inbound JSONL `notify`, `open`, and `watch` commands work for valid supported paths.

## Verification

Commands run successfully during implementation:

```sh
xcodebuild -project markjason/markjason.xcodeproj -scheme markjason -destination 'platform=macOS' build CODE_SIGNING_ALLOWED=NO
xcodebuild -project markjason/markjason.xcodeproj -scheme markjason -destination 'platform=macOS' test -only-testing:markjasonTests/AgentBridgeHistoryStoreTests CODE_SIGNING_ALLOWED=NO
```

Focused tests cover:

- Unified diff content.
- History event and snapshot writing.
- Inline review display text and line roles.

## Next Follow-Ups

- Decide whether background open-file detection should move from Agent Bridge polling to multi-file DispatchSource watchers for faster tab markers.
- Consider whether the hidden agent `watch` command should be renamed or scoped now that the user-facing watch control is gone.
- Add UI automation for the inline review action strip once the UX is stable.
- Consider a small bridge state readout in file info, not the main toolbar, if discoverability is needed later.
