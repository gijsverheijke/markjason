# markjason: Next Big Feature — Discussion

Three potential directions for the next major feature. Each builds on markjason's core identity (".md and .json, nothing else") in a different way.

---

## Option 1: Agent Bridge (CLI + Notifications)

**Status:** Spec exists → `docs/PLAN_AGENT_BRIDGE.md`

**What:** Two-way file awareness between humans and agents. Agents edit files, humans see diffs and get notified. Humans edit files, agents get triggered via hooks. Plus a CLI companion (`markjason notify`, `markjason watch`).

**Why it's compelling:**
- Builds directly on what markjason already does well (live file sync)
- Nobody else has a lightweight human-agent notification layer
- Unique positioning: "markjason is the human interface for agent workflows"
- CLI gives agents a reason to integrate with markjason
- Foundation for other features (remote editing could layer on top of the hook/CLI system)

**Phases (from existing spec):**
1. Enhanced external change detection (diffs, not just "reload?")
2. Outbound hooks (JSONL, shell exec, webhooks on save, with debounce/hotkey trigger)
3. Agent-optimized views (richer rendering for task registry JSON files)
4. CLI companion

**Risk:** Could over-engineer the hook system. Keep Phase 1 tight and ship it.

**Audience:** Anyone using AI coding agents (Claude Code, Codex, Cursor, OpenClaw setups)

---

## Option 2: Remote File Editing (Tailscale / SSH)

**Status:** No spec yet. Idea stage.

**What:** Edit .md/.json/.env files on a remote machine directly from markjason on your laptop. Connect via Tailscale (or SSH) to browse and edit files on a headless server, Raspberry Pi, Mac mini, VPS, etc.

**Why it's compelling:**
- Every OpenClaw user has a headless machine full of markdown files they can't easily edit
- Currently people SSH in and use vim/nano, or set up SMB shares, or just don't edit those files
- markjason could be the "nice editor for your remote config files" that doesn't exist
- Tailscale makes this dead simple (machines already on the same network, no port forwarding)
- Stays true to the identity: still just .md/.json/.env, but now also on remote machines

**Implementation approaches:**
- **A: Mount-based** — User mounts remote filesystem (SMB/NFS/SSHFS via Tailscale), markjason opens files normally. Zero app changes, but setup friction.
- **B: Built-in SSH/SFTP** — markjason connects to remote hosts directly. Browse files, open, edit, save back. Richer UX but significant engineering.
- **C: Companion agent** — Small daemon on the remote machine that syncs files to a local folder. markjason edits locally, daemon pushes changes back. Combines with Agent Bridge hooks.
- **D: Tailscale API** — Use Tailscale's file sending or Taildrop. Limited but zero-config.

**Risk:** Approach B is a lot of work and edges toward IDE territory. Approach C is more aligned with markjason's philosophy (stay lightweight, delegate the heavy lifting).

**Audience:** OpenClaw users, self-hosters, devs with home labs, anyone SSHing into machines to edit configs

---

## Option 3: CMUX / Embedded Terminal

**Status:** No spec. Idea stage.

**What:** Bring a terminal pane into markjason. A version of CMUX (the terminal multiplexer concept) embedded in the app, so you can run commands alongside your files.

**Why it's compelling:**
- Removes the context switch between editor and terminal entirely
- For the "I just need to run one command and check a file" workflow, this is perfect
- Could be very narrow: not a full terminal emulator, but a command palette or single-pane runner

**Why it's risky:**
- "No plugins, no extensions, that's how you become VS Code" is in the anti-features list
- A terminal is the slipperiest of slopes toward becoming an IDE
- Terminal emulation in SwiftUI is non-trivial (need proper PTY handling, ANSI escape codes, scrollback)
- Competes with iTerm2, Warp, native Terminal.app which are all excellent

**If we do it, keep it narrow:**
- Single pane, not tabs/splits
- Optimized for "run a command, see output" not "live in the terminal"
- Maybe even just a command palette that shows output inline
- Or: read-only terminal output viewer (tail a log file, watch a build)

**Audience:** Power users who want everything in one window

---

## Recommendation

~~**Ship order if doing all three:** Agent Bridge → Remote Editing → Terminal (maybe never)~~

### Decision (2026-03-25): Fork cmux

**All three options collapse into one move:** fork cmux (manaflow-ai/cmux), merge markjason's editor into it as a panel type, go open source under AGPL.

- **Terminal:** Done. cmux IS a Ghostty-powered terminal multiplexer.
- **Agent Bridge:** Builds on cmux's existing Unix socket API + markjason's file watching.
- **Remote Editing:** Future phase, not blocked by this decision.

See **`PLAN_CMUX_FORK.md`** for the full plan.

Key factors:
- Ghostty is MIT licensed — fork freely
- cmux is AGPL — our fork must also be AGPL, which is fine (markjason is not a business)
- cmux has 206K lines of battle-tested Swift we'd otherwise reimplement
- An actual markjason user already runs cmux + markjason + lazygit + yazi — this merges their workflow

---

*Created: 2026-03-16*
*Decision: Fork cmux (2026-03-25)*
