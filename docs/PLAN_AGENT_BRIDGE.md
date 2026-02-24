# Agent Bridge: Two-Way File Awareness for AI Workflows

## Vision

markjason sits at the intersection of human and AI agent workflows. Developers already use it to read and edit the files agents care about (CLAUDE.md, AGENTS.md, memory files, task registries). The opportunity: make markjason the **notification and control layer** between humans and agents.

Right now both sides are blind:
- Agent edits a file → human has no idea until they happen to open it
- Human edits a file → agent has no idea until it happens to read it
- Multiple agents edit adjacent files → total chaos, no visibility

markjason already has live file sync. The next step is making file changes **visible and actionable** in both directions.

## Core Feature: Two-Way File Notifications

### Agent → Human (inbound changes)

When an external process (agent, script, CI) modifies a file that's open or watched in markjason:

1. **Surface the change visually** — highlight that the file was modified externally
2. **Show the diff** — what exactly changed, not just "file was modified"
3. **Notification** — subtle but visible, like a badge on the sidebar item or a toast
4. **History** — keep a short log of recent external changes so the human can catch up

This already partially exists (filechange monitor), but the key additions are: **diff view** and **proactive notification** rather than silent reload.

### Human → Agent (outbound hooks)

When a human saves a file in markjason, fire a configurable hook:

```json
// Example: ~/.markjason/hooks.json
{
  "hooks": [
    {
      "pattern": "*/CLAUDE.md",
      "on": "save",
      "action": "exec",
      "command": "echo 'CLAUDE.md updated' >> /tmp/markjason-events.log"
    },
    {
      "pattern": "*/active-tasks.json",
      "on": "save", 
      "action": "webhook",
      "url": "http://localhost:8080/file-changed"
    },
    {
      "pattern": "*.md",
      "on": "save",
      "action": "write",
      "target": "/tmp/markjason-changes.jsonl",
      "format": "jsonl"
    }
  ]
}
```

Hook types (in order of complexity):
1. **File append** — write a JSONL line to a known location (simplest, agents can tail this)
2. **Shell exec** — run a command on save
3. **Webhook** — POST to a URL with the file path, diff, and timestamp
4. **Debounce** - Markjason auto-saves. We should debounce the hook to not fire at every save, and probably even disconnect it from saving, and allow the user a hotkey to trigger the hook

The JSONL approach is the most agent-friendly — any agent can watch a single file for changes:

```jsonl
{"ts":1740268800,"event":"save","path":"/Users/me/project/CLAUDE.md","diff":"+Added new rule\n-Removed old rule"}
{"ts":1740268900,"event":"save","path":"/Users/me/project/active-tasks.json","diff":"..."}
```

## Use Case: Live Agent Task Dashboard

This is where it gets interesting. Combine two-way notifications with a structured JSON file:

### The Setup

1. Agent maintains `active-tasks.json` — a registry of running tasks with status, PR numbers, CI results
2. Monitoring script updates this file as tasks progress (zero AI tokens — pure bash)
3. markjason watches this file and shows changes in real-time

### The Flow

```
Agent starts task
  → writes to active-tasks.json: {"id": "feat-x", "status": "running"}
  → markjason highlights: new task appeared

CI fails
  → monitoring script updates: {"status": "ci-failed", "error": "type error in auth.ts"}
  → markjason highlights the diff: human sees what failed

Human adds a note in markjason
  → edits active-tasks.json: {"note": "skip tests, just ship it"}
  → hook fires → agent picks up the instruction

PR ready
  → script updates: {"status": "review", "pr": 341, "checks": "all passed"}
  → markjason highlights: human sees PR is ready, clicks through to review
```

No chat messages, no heartbeat polls, no token-burning status checks. Just a JSON file that both sides read and write, with markjason as the visual layer.

## Use Case: Agent Draft Review

Agents often produce content that needs human review before it lands (blog drafts, config changes, marketing copy).

1. Agent writes draft to a known location (e.g., `drafts/` folder)
2. markjason surfaces new drafts as an "inbox" or notification
3. Human reviews, edits in markjason
4. On save, hook fires — agent knows the draft was reviewed and proceeds

This replaces the current flow of: agent writes file → messages human "hey check this file" → human has to find and open it → human messages back "looks good."

## Use Case: Multi-Agent Coordination

When multiple agents work on the same project:

1. Agent A edits `CLAUDE.md` → markjason shows the change
2. Agent B gets triggered on the changes via the hook
3. Agent B starts working on the file
4. Every Ralph-loop like system is enabled with markjason as the dashboard and switchbox

## Implementation Phases

### Phase 1: Enhanced External Change Detection
- Diff view for externally modified files (not just "reload?")
- Notification badge/toast when watched files change
- Change history log (last N changes per file)

### Phase 2: Outbound Hooks
- `hooks.json` config file
- JSONL append (simplest hook type)
- Shell exec hooks
- Basic UI in preferences to configure hooks

### Phase 3: Agent-Optimized Views
- JSON files with known schemas (like `active-tasks.json`) get richer rendering
- Status badges, color coding for task states
- Clickable links (PR URLs, file paths)

### Phase 4: CLI Companion
- `markjason notify "message"` — send a notification to the markjason UI
- `markjason watch <file>` — start watching a file for changes
- `markjason diff <file>` — show recent external changes

## Positioning

This isn't "markjason becomes an IDE" or "markjason becomes a task manager." It's:

**markjason is the human interface for agent workflows.**

Every agent framework (OpenClaw, Claude Code, Codex, Cursor, custom setups) works with markdown and JSON config files. markjason is already the best app for editing those files. Adding two-way awareness makes it the bridge between human intent and agent execution.

The tagline writes itself: humans edit files, agents watch. Agents edit files, humans see.

## Prior Art / Inspiration

- Elvis (@elvissun) runs a similar workflow with tmux + Telegram notifications + JSON task registry. The gap: no visual layer, relies on chat messages for status, hard to observe agent work in progress.
- Stripe's "Minions" system uses centralized orchestration with parallel agents. Same pattern: orchestrator tracks tasks, agents report status. Missing: human-friendly visibility layer.
- Cursor/Windsurf show inline agent changes but are full IDEs. markjason's advantage: lightweight, focused, works with any agent framework.
