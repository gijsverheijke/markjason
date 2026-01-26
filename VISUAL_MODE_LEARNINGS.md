# Markjason Visual Mode Editing — Learnings

> **Date:** 2026-01-26
> **Outcome:** Abandoned. Reverted to read-only "Read" view.
> **Revert commit:** 8c465e562552fc8b7b6aa180067dfe64e8460ae1

---

## What We Tried

### Attempt 1: Direct Rendered Text Editing
- Enable `isEditable` on NSTextView showing rendered markdown
- Extract edited text, reverse-engineer markdown source
- **Failed:** Rendered text loses structure (can't tell `**bold**` from `__bold__`)

### Attempt 2: Block-Level Incremental Editing
- Track source line ranges per block
- When user edits, identify which block changed
- Re-parse only that block
- **Failed:** Cross-block edits (backspace merging paragraphs), cursor management nightmares

### Attempt 3: Full Document Model (Typora-style)
- Mutable AST as source of truth
- All edits go through AST, re-render to view
- Bidirectional mapping (node ↔ text range)
- **Abandoned before implementation** — too complex for the value

---

## Why It's Hard (Technical)

1. **NSTextView fights you** — It's designed for text editing, not as a dumb render target. Undo, IME, accessibility all assume standard text behavior.

2. **Bidirectional mapping is brutal** — Must map every cursor position to AST node + offset, and back. Any mismatch = broken selection.

3. **No incremental parsing** — swift-markdown parses whole document. Editing requires re-parse + diff + selective re-render.

4. **Format preservation** — Users care about `*` vs `_`, `###` vs underlines. Serializing AST back to markdown must preserve original style.

5. **Scope creep** — "Just make it editable" becomes a full editor engine. Typora took years with a team.

---

## Codex's Assessment

> "A full document model is absolutely feasible, but it is a **new editor engine**, not an incremental change."

Estimated: **5,000–7,000 LOC** for full implementation.

Top dealbreaker risks:
- Full rewrite scope (not incremental)
- Bidirectional mapping precision required
- Incremental rendering mandatory for performance
- Lossless serialization is tricky
- No fallback to text edits (all-or-nothing)

---

## The Simpler Alternative (Not Pursued)

Codex suggested: Keep markdown text model, add lightweight block renderer with inline styling overlays, reparse on block boundaries.

This would be ~80% of UX with ~20% of work. But decided not worth it for markjason's scope.

---

## Decision

Markjason is a **simple, fast markdown viewer/editor**. The "Read" view (Visual mode) stays **read-only**. Editing happens in "Raw" mode.

This is the same model as:
- **iA Writer** (preview is read-only)
- **MacDown** (split pane, preview is read-only)
- **Most markdown editors** (source + preview)

The Typora model is exceptional, not standard. Not worth the complexity for this project.

---

## Files Generated (for reference)

- `VISUAL_EDITING_LEARNINGS.md` — initial attempt documentation
- `EDITABLE_READ_MODE_PLAN.md` — block-level approach
- `FULL_DOCUMENT_MODEL_SPEC.md` — comprehensive Typora-style spec
- Various bugfix plans that didn't pan out

All removed in revert. This memory file preserves the knowledge.
