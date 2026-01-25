# Taole Rendering Test

## Simple Table

| Name | Age | City |
|------|-----|------|
| Alice | 30 | New York |
| Bob | 25 | San Francisco |
| Carol | 35 | Chicago |

## Table with Alignment

| Left | Center | Right |
|:-----|:------:|------:|
| L1 | C1 | R1 |
| L2 | C2 | R2 |
| L3 | C3 | R3 |

## Feature Comparison

| Feature | Raw Mode | Read Mode |
|---------|----------|-----------|
| Editable | Yes | No |
| Syntax Highlighting | Yes | No |
| Rendered Markdown | No | Yes |
| Selectable Text | Yes | Yes |
| Tables Rendered | No | Yes |

## Mixed Content

Here's a paragraph before the table.

| Language | Extension | Use Case |
|----------|-----------|----------|
| Swift | `.swift` | iOS/macOS apps |
| Python | `.py` | Scripts, ML |
| JavaScript | `.js` | Web development |
| Rust | `.rs` | Systems programming |

And here's a paragraph after the table with some **bold** and *italic* text.

## Code and Tables Together

```swift
let data = [
    ("Alice", 30),
    ("Bob", 25)
]
```

| Person | Score |
|--------|-------|
| Alice | 95 |
| Bob | 87 |

## Inline Formatting in Tables

| Style | Example | Markdown |
|-------|---------|----------|
| Bold | **text** | `**text**` |
| Italic | *text* | `*text*` |
| Code | `code` | `` `code` `` |
| Link | [link](url) | `[link](url)` |
