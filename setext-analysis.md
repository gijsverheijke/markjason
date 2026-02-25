# Setext vs thematic-break analysis (edit-mode highlighter)

## What the current highlighter does

`SyntaxHighlighter.highlightMarkdown(_:)` is a whole-document regex pipeline that applies styles in sequence to an `NSMutableAttributedString` (`markjason/markjason/Services/SyntaxHighlighter.swift:157`).

Relevant pieces:

- The thematic-break regex is compiled as:
  - `^[\s]*[-*_]{3,}[\s]*$` (`markjason/markjason/Services/SyntaxHighlighter.swift:103`)
- It is applied unconditionally near the end of markdown highlighting:
  - `applyRegex(mdHorizontalRule, ...)` (`markjason/markjason/Services/SyntaxHighlighter.swift:209`)
- There is no line-context/state check (previous line, code-fence state, YAML frontmatter state, etc.) in the markdown path.

This means edit mode currently treats any line of `---`, `***`, `___` (and incorrectly `===`) as a horizontal rule purely by local line shape.

## Verification of the proposed logic

Proposed logic (paraphrased): `---`/`===` becomes setext only when the previous line is plain paragraph text (not blank, not heading, not list item, not inside code block, not first line for `---` because frontmatter).

### Verdict

This is directionally correct, but too strict / slightly inaccurate as stated.

### What is correct

- A setext underline (`---` or `===`) only works when it directly follows paragraph content (no blank line in between).
- It is not a setext heading on the first line (there is no preceding paragraph line).
- It should not be treated as setext inside fenced/indented code blocks.
- In this app specifically, line-1 `---` is also ambiguous with YAML frontmatter (read mode explicitly extracts frontmatter starting at line 1) (`markjason/markjason/Services/MarkdownRenderer.swift:33`).

### What needs correction

- `plain paragraph text` is too narrow.
  - CommonMark setext headings are based on a preceding **paragraph block**, not “plain text” only.
  - The paragraph can contain inline markup (emphasis, links, code spans, etc.).
- `not a list item` is too broad.
  - A setext heading can exist **inside a list item** if the preceding line is paragraph content in that list context.
  - What matters is whether the previous line is a paragraph line, not whether the surrounding container is a list.
- `===` is never a thematic break in CommonMark.
  - The current regex includes `=` incorrectly. `===` should only be considered as a possible setext underline (or just plain text if not valid context), never an HR.

## Simplest implementation approaches

### Simplest possible fix (lowest complexity, less feature-complete)

Stop highlighting ambiguous dash/equals lines as horizontal rules in edit mode.

- Change HR regex to only match unambiguous forms (`***` / `___`), or at minimum remove `=` immediately.
- Result:
  - No more false HR highlight for `===` setext underlines (and `===` is currently wrong regardless).
  - No more `---` setext mismatch, at the cost of not highlighting legitimate `---` thematic breaks in edit mode.

This is the smallest change and keeps the highlighter regex-only.

### Recommended minimal fix (still simple, better behavior)

Split handling into:

- Keep regex-based HR highlighting for unambiguous thematic breaks (`***`, `___`).
- Handle `---` / `===` with a tiny line-by-line pass that checks immediate context before applying HR color.

Heuristic (good enough for edit mode):

1. Identify candidate lines that are only `---...` or `===...` (with optional leading/trailing spaces).
2. If line is first line, do not mark as setext (and consider suppressing line-1 `---` HR because of frontmatter ambiguity in this app).
3. If previous line is blank, treat candidate as HR only for `---` (never `===`).
4. If previous line looks like paragraph content, do **not** apply HR color (let it remain plain text so it visually aligns with setext behavior).
5. If inside fenced code block, do not apply HR color.

Why this is the best tradeoff here:

- It avoids full CommonMark block parsing in edit mode.
- It fixes the specific read/edit mismatch users notice (`text` + `---/===`).
- It preserves `---` HR highlighting in common cases where there is a blank line before the rule.

## Important note on “full setext detection” vs practical edit-mode highlighting

You do not need full CommonMark setext parsing to solve the UX mismatch.

The practical requirement is simpler: **avoid styling `---`/`===` as HR when they are likely acting as a setext underline**. A small contextual suppression rule is enough.

## Recommendation

Implement the recommended minimal fix in two steps:

1. Immediate correctness fix: remove `=` from `mdHorizontalRule` matching (because `===` is not an HR in CommonMark).
2. Add a lightweight contextual suppression pass for `---` (and `===` if you choose to style it specially later), based on previous-line paragraph detection and fenced-code state.

If you want the absolute lowest-risk patch first, temporarily stop HR-highlighting `---` in edit mode and keep only `***` / `___` as thematic breaks.
