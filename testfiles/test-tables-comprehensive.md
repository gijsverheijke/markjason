# Comprehensive Table Rendering Tests

## 1. Minimal Table

| A | B |
|---|---|
| 1 | 2 |

## 2. Single Column Table

| Item |
|------|
| Apple |
| Banana |
| Cherry |

## 3. Single Row Table (header + one data row)

| Key | Value |
|-----|-------|
| name | MarkJason |

## 4. Header Only (no body rows)

| Col A | Col B | Col C |
|-------|-------|-------|

## 5. Column Alignment

### Left-aligned (default)

| Name | Score |
|------|-------|
| Alice | 95 |
| Bob | 87 |

### Explicit left-aligned

| Name | Score |
|:-----|:------|
| Alice | 95 |
| Bob | 87 |

### Right-aligned

| Name | Score |
|-----:|------:|
| Alice | 95 |
| Bob | 87 |

### Center-aligned

| Name | Score |
|:----:|:-----:|
| Alice | 95 |
| Bob | 87 |

### Mixed alignment

| Left | Center | Right | Default |
|:-----|:------:|------:|---------|
| L1 | C1 | R1 | D1 |
| L2 | C2 | R2 | D2 |
| Longer text | Centered | 12345 | Default |

## 6. Empty Cells

| A | B | C |
|---|---|---|
| 1 |   | 3 |
|   | 2 |   |
| 1 | 2 | 3 |

## 7. Wide Content (truncation test)

| Short | This is a very long column header that should be truncated | Also short |
|-------|-------------------------------------------------------------|------------|
| ok | This cell contains a very long piece of text that will need to be truncated to fit within the maximum column width | ok |
| x | Short | This cell also has quite a lot of text that might cause truncation issues |

## 8. Many Columns (overflow test)

| A | B | C | D | E | F | G | H | I | J |
|---|---|---|---|---|---|---|---|---|---|
| 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
| a | b | c | d | e | f | g | h | i | j |

## 9. Emoji in Tables

| Emoji | Description | Category |
|-------|-------------|----------|
| 😀 | Grinning face | Smiley |
| 🚀 | Rocket | Travel |
| ❤️ | Red heart | Emotion |
| 👨‍👩‍👧‍👦 | Family | People |
| 🇳🇱 | Flag: Netherlands | Flags |
| 🏳️‍🌈 | Rainbow flag | Flags |

## 10. CJK Characters

| English | 日本語 | 中文 | 한국어 |
|---------|--------|------|--------|
| Hello | こんにちは | 你好 | 안녕하세요 |
| Goodbye | さようなら | 再见 | 안녕히가세요 |
| Thanks | ありがとう | 谢谢 | 감사합니다 |

## 11. Inline Formatting in Cells

| Format | Example | Notes |
|--------|---------|-------|
| **Bold** | **important** | Double asterisks |
| *Italic* | *emphasis* | Single asterisks |
| `Code` | `inline code` | Backticks |
| **Bold *and italic*** | **mixed *styles*** | Nested |
| [Link](https://example.com) | [MarkJason](https://example.com) | Markdown link |
| ~~Strikethrough~~ | ~~deleted~~ | Double tilde |

## 12. Numbers and Special Characters

| Symbol | Name | Unicode |
|--------|------|---------|
| & | Ampersand | U+0026 |
| < | Less than | U+003C |
| > | Greater than | U+003E |
| " | Double quote | U+0022 |
| \ | Backslash | U+005C |
| \| | Pipe (escaped) | U+007C |
| $ | Dollar | U+0024 |
| # | Hash | U+0023 |

## 13. Numeric Data with Alignment

| Metric | Q1 | Q2 | Q3 | Q4 | Total |
|:-------|---:|---:|---:|---:|------:|
| Revenue | 1,234 | 2,345 | 3,456 | 4,567 | 11,602 |
| Costs | 890 | 1,100 | 1,300 | 1,500 | 4,790 |
| Profit | 344 | 1,245 | 2,156 | 3,067 | 6,812 |
| Margin | 27.9% | 53.1% | 62.4% | 67.2% | 58.7% |

## 14. Rows With Fewer Columns Than Header

| A | B | C | D |
|---|---|---|---|
| 1 | 2 | 3 | 4 |
| 1 | 2 | 3 |
| 1 | 2 |
| 1 |

## 15. Consecutive Tables (no paragraph between)

| First | Table |
|-------|-------|
| a | b |

| Second | Table |
|--------|-------|
| c | d |

## 16. Table After Various Block Elements

### After a heading

| After | Heading |
|-------|---------|
| yes | works |

> After a blockquote

| After | Blockquote |
|-------|------------|
| yes | works |

- After a list item

| After | List |
|-------|------|
| yes | works |

---

| After | Horizontal Rule |
|-------|-----------------|
| yes | works |

```
After a code block
```

| After | Code Block |
|-------|------------|
| yes | works |

## 17. Table With Code Spans Containing Pipes

| Expression | Result |
|------------|--------|
| `a \| b` | or |
| `x > 0` | comparison |
| `arr[0]` | index |

## 18. Very Narrow Table

| X |
|---|
| 1 |
| 2 |
| 3 |

## 19. Table With Varying Cell Lengths

| ID | Name | Description |
|----|------|-------------|
| 1 | A | Short |
| 22 | Bob | A medium length description |
| 333 | Charlie Brown | This description is intentionally written to be much longer than the others |
| 4444 | Di | X |

## 20. Large Table (many rows)

| # | Letter | Lowercase | NATO Phonetic |
|---|--------|-----------|---------------|
| 1 | A | a | Alpha |
| 2 | B | b | Bravo |
| 3 | C | c | Charlie |
| 4 | D | d | Delta |
| 5 | E | e | Echo |
| 6 | F | f | Foxtrot |
| 7 | G | g | Golf |
| 8 | H | h | Hotel |
| 9 | I | i | India |
| 10 | J | j | Juliet |
| 11 | K | k | Kilo |
| 12 | L | l | Lima |
| 13 | M | m | Mike |
| 14 | N | n | November |
| 15 | O | o | Oscar |
| 16 | P | p | Papa |
| 17 | Q | q | Quebec |
| 18 | R | r | Romeo |
| 19 | S | s | Sierra |
| 20 | T | t | Tango |

## 21. Boolean/Status Table

| Feature | macOS | iOS | Web |
|---------|:-----:|:---:|:---:|
| Dark Mode | ✅ | ✅ | ❌ |
| Auto-save | ✅ | ❌ | ✅ |
| Offline | ✅ | ✅ | ❌ |
| Sync | ❌ | ❌ | ✅ |
| Tabs | ✅ | ❌ | ✅ |

## 22. Table With Whitespace Variations

|Compact|No Spaces|Around Pipes|
|---|---|---|
|cell1|cell2|cell3|

|  Lots  |  Of  |  Spaces  |
|---|---|---|
|  padded  |  cells  |  here  |

## 23. Mixed Content Around Tables

Here is a paragraph with **bold** and *italic* text before a table.

| Column 1 | Column 2 |
|----------|----------|
| Data 1 | Data 2 |

Here is text between two tables. It contains `inline code` and a [link](https://example.com).

| Column A | Column B |
|----------|----------|
| Data A | Data B |

And a final paragraph after the last table.

## 24. Table With Only Headers (wider separator)

| Very Long Header One | Very Long Header Two | Very Long Header Three |
|----------------------|----------------------|------------------------|

## 25. Nested Emphasis Combinations

| Combination | Rendered |
|-------------|----------|
| **bold** | **bold** |
| *italic* | *italic* |
| ***bold italic*** | ***bold italic*** |
| **bold with *italic* inside** | **bold with *italic* inside** |
| `code with **no bold**` | `code with **no bold**` |

## 26. Zero-Width Characters (clipboard paste bug test)

These cells contain invisible zero-width characters that can break column width calculation.

| File | Action | Description |
|------|--------|-------------|
| path/to/file​.swift | Cre​ate | New file with zero-width spaces |
| another‌file.md | Mo‍dify | ZWNJ and ZWJ inside cell text |
| ﻿normal.txt | Create | BOM at start of cell |

## 27. Combining Marks and Accents

| Name | Pronunciation | Language |
|------|--------------|----------|
| café | ka-fay | French |
| naïve | na-eev | French |
| über | oo-ber | German |
| résumé | rez-oo-may | French |
| Ångström | ong-strum | Swedish |

## 28. Variation Selectors

| Character | With Selector | Without |
|-----------|--------------|---------|
| ☺︎ | Text style | Emoji |
| ☺️ | Emoji style | Text |
| ♠︎ | Text style | Emoji |
| ♠️ | Emoji style | Text |

## 29. Soft Hyphens and Word Joiners

| Word | Contains | Notes |
|------|----------|-------|
| su­per­ca­li | Soft hyphens | Should render as "supercali" |
| no⁠break | Word joiner | Should render as "nobreak" |

## 30. Mixed Invisible Characters in Plan Table

This replicates the exact pattern that caused the reported bug.

| File | Action | Description |
|------|--------|-------------|
| hoover/scores/scoring_rubric_ae.md | *Create* | AE scoring rubric with 8 dimensions |
| src/components/​Dashboard​View.swift | *Modify* | Update dashboard layout with new scoring panel |
| tests/​ScoringTests​.swift | *Create* | Unit tests for scoring rubric validation |
