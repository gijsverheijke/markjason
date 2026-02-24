---

Files to Create/Modify

| File | Action | Description |
|------|--------|-------------|
| `markjason/Services/TableRenderer.swift` | Modify | Fix column width calculation for wide tables |
| `markjason/Services/MarkdownRenderer.swift` | Modify | Update table rendering pipeline to handle overflow |
| `markjason/Views/Editor/MarkdownPreviewView.swift` | Modify | Adjust text container width for table content |
| `testfiles/test-tables-comprehensive.md` | Create | Add comprehensive table test cases |

Implementation approach

1. Fix the column width scaling logic in `TableRenderer.swift`
2. Ensure box-drawing characters align when table exceeds content width
3. Add proper truncation for cells that exceed maximum column width
4. Test with various table sizes and content types
