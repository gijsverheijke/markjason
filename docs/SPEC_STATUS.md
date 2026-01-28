# markjason Spec Status Report
*Generated: Jan 28, 2026 00:38 SGT*

## ✅ Completed Specs

### Read Mode Analysis (COMPLETE - Two Independent Analyses)

**READMODE_ANALYSIS_CLAUDE.md** (14KB)
- Comprehensive typography analysis
- Comparison with iA Writer, Typora, Obsidian
- Specific value recommendations:
  - Line height: 1.75 → 1.85
  - Paragraph spacing: 20 → 28px
  - Font size: 17pt → 18pt for reading
  - Heading spacing: More generous "before" values
  - List item spacing: 10 → 16px

**READMODE_ANALYSIS_CODEX.md** (8KB)  
- Technical implementation review
- Concrete SwiftUI styling values
- New content width: 760 (from 700)
- Min content width: 520
- Performance considerations

### Sidebar/File Management Spec (COMPLETE - Codex)

**SIDEBAR_SPEC_CODEX.md** (11KB)
- New folder functionality
- Pinning items (data model, persistence, UI)
- Opening existing files (NSOpenPanel)
- CMD+N file location picker
- CMD+K search for recents
- Show in Finder button

### Discoverability/User Guidance Spec (COMPLETE - Codex)

**DISCOVERABILITY_SPEC_CODEX.md** (11KB)
- Superhuman-style shortcut hints
- CMD+? help system improvements
- Empty state guidance
- First-run tutorial
- Persistent UI hints

---

## ⏳ Pending/In Progress

### Claude Sidebar Spec (IN PROGRESS)
- Sub-agent `markjason-sidebar-claude` spawned
- Reading codebase, preparing to write

### Claude Discoverability Spec (IN PROGRESS)
- Sub-agent `markjason-discoverability-claude` spawned
- Reading files, preparing to write

---

## Key Consensus Points

### Read Mode Typography
Both Claude and Codex agree on:
1. **Line height needs increase** (1.75 → 1.85)
2. **Paragraph spacing too tight** (20 → 22-28px)
3. **Content width should be wider** (700 → 760px)
4. **Consistent vertical rhythm** is the key issue
5. **Code blocks need more breathing room**

### Sidebar Features
Codex spec covers all requested features with:
- Problem statements
- Implementation details
- UI/UX considerations
- Code architecture (which files to modify)
- Edge cases

### Discoverability
Codex spec includes:
- Toast-based shortcut hints (Superhuman-style)
- Mastery tracking (suppress after user learns)
- Empty state with keyboard-first guidance
- Lightweight onboarding

---

## Files Location
All specs in: `~/projects/markjason/docs/`

## Next Steps
1. Review the Codex specs (solid and actionable)
2. Wait for Claude specs to complete (will provide alternative perspectives)
3. Synthesize best ideas from both
4. Prioritize and implement
