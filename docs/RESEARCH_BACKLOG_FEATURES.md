# Backlog Feature Research

Research findings for backlog items from TODO.md. These are ideas that may be implemented in the future.

---

## 1. Scratchpad Browser

**Current state:** Scratchpad files save to `~/Documents/markjason/` with pattern `scratch-YYYY-MM-DD-HHmmss.md|json`. No way to browse these files directly in the app.

### What it entails
A dedicated sidebar section showing all files in the scratchpad folder (`~/Documents/markjason/`). Users would see their quick-paste history and be able to open, rename, or delete old scratchpad files.

### Implementation approaches

**Approach A: Extend SidebarStore**
- Add a `scratchpadFiles: [SidebarEntry]` property to `SidebarStore`
- Load files from `~/Documents/markjason/` on app launch
- Listen for file changes via `NotificationCenter` (existing `.fileBrowserShouldRefresh` pattern)
- Render as new section in `FileBrowserView.homeView` between Pinned and Recents

**Approach B: Dedicated ScratchpadStore**
- Create new `ScratchpadStore: @Observable` class
- Monitor folder using `FileWatcherService` or `DispatchSource`
- Separate persistence concerns from `SidebarStore`

**Approach C: Re-use FileTreeController**
- Point `FileTreeController` at scratchpad folder
- Problem: Conflicts with current "drill-down" folder model

### Complexity assessment
**Low-medium complexity**

- UI: ~50 lines of SwiftUI (section header + ForEach)
- Data: ~80 lines for store (file listing, deletion, refresh)
- No security-scoped bookmark needed (app's own ~/Documents folder)
- Existing patterns to follow: `SidebarStore`, `FileBrowserView.pinnedSection`

### Dependencies
- None — all existing infrastructure supports this

### UX considerations

1. **Section placement**: Between Pinned and Recents feels natural
2. **Naming**: "Scratchpad" vs "Quick Pastes" vs "Clipboard History"
3. **Empty state**: Show when folder is empty or doesn't exist
4. **Actions per file**:
   - Open (primary click)
   - Delete (context menu, hover X button)
   - Rename & Move (existing badge workflow)
5. **Sort order**: Most recent first (match filename timestamp)
6. **Scroll behavior**: If many files accumulate, consider collapse/limit
7. **Auto-cleanup**: Optional setting to delete files older than N days?

### Recommendation
Use **Approach A** (extend SidebarStore). Keeps code consolidated and follows existing patterns. The scratchpad folder is predictable and doesn't need the complexity of a separate store.

---

## 2. Tables with Local LLM

**Current state:** Tables render with box-drawing characters in read mode. Editing requires raw markdown syntax which is error-prone and hard to visualize.

### What it entails
Using a local LLM to assist with markdown table creation and editing. The exact UX is undefined — needs design thinking.

### Problem analysis

**Markdown table pain points:**
1. Column alignment requires manual pipe/dash counting
2. Adding/removing columns is tedious
3. Content longer than column width breaks formatting
4. No visual grid while editing
5. Converting data (CSV, lists) to tables is manual

### Potential LLM use cases

1. **Natural language to table**: "Create a table comparing React, Vue, and Svelte"
2. **Data conversion**: Paste CSV/TSV → LLM formats as markdown table
3. **Column operations**: "Add a 'Status' column with values Done, In Progress, Todo"
4. **Row operations**: "Add a row for Python with extension .py"
5. **Formatting fixes**: "Make all columns same width" or "Re-align this table"
6. **Content generation**: "Fill in the missing cells based on the headers"

### Implementation approaches

**Approach A: llama.cpp / MLX integration**
- Bundle a small model (Phi-3, TinyLlama, or Mistral 7B quantized)
- Direct Swift bindings via llama.cpp or Apple's MLX framework
- Pros: Offline, fast for small tasks, no API costs
- Cons: ~2-4GB model size, first-run download, memory pressure

**Approach B: Ollama integration**
- Require Ollama installed locally (user responsibility)
- HTTP API to localhost:11434
- Pros: User chooses model, no bundling, community support
- Cons: External dependency, user setup friction

**Approach C: System LLM (future)**
- macOS may expose system-level LLM APIs (rumored for macOS 26)
- Similar to how Siri Suggestions work
- Pros: Native, no bundling, Apple-optimized
- Cons: Doesn't exist yet, limited control

**Approach D: Optional cloud API**
- User provides their own OpenAI/Anthropic API key
- Pros: Best quality models, simple implementation
- Cons: Requires internet, API costs, privacy concerns

### Complexity assessment
**High complexity**

- **Model integration**: 200-500 lines for llama.cpp/MLX or 50-100 lines for HTTP API
- **Prompt engineering**: Need to handle markdown-specific formatting reliably
- **UX design**: Completely undefined — where does the UI live? Inline? Modal? Sidebar?
- **Error handling**: Model may produce invalid markdown
- **Performance**: Local inference can take seconds for complex requests

### Dependencies

For llama.cpp approach:
```swift
.package(url: "https://github.com/ggerganov/llama.cpp", branch: "master")
```

For Ollama approach:
- Just URLSession to localhost

### UX considerations

1. **Trigger mechanism**:
   - Keyboard shortcut (e.g., Cmd+Shift+T for "Table assist")
   - Right-click context menu when cursor in table
   - Floating button when table selected
   - Command palette (future Cmd+K extension)

2. **Input method**:
   - Natural language prompt ("Add a column for...")
   - Structured form (dropdown: "Add column", "Convert from CSV", etc.)
   - Hybrid: quick actions + freeform

3. **Preview before apply**:
   - Show diff/preview of changes
   - "Accept" / "Reject" / "Regenerate"
   - Risk: LLM output is unpredictable

4. **Scope**:
   - Start with one task: CSV-to-table conversion (most concrete)
   - Expand based on usage

5. **Loading state**:
   - Local inference: 1-5 seconds typical
   - Need clear "thinking..." indicator
   - Allow cancellation

6. **Model management** (if bundling):
   - First-run download (~2-4GB)
   - Settings to choose model size (tiny vs quality)
   - Memory management (unload when idle)

### Recommendation

**Defer until UX is clearer.** The technical integration is solvable (Ollama is simplest, MLX for premium feel), but the product question is undefined:

1. What specific task should this solve first?
2. Where does the UI live in the editing flow?
3. Is this a "power user" feature or core experience?

**Suggested next step**: Design a single, concrete use case with mockups before implementation. Recommend starting with "Paste CSV → Convert to markdown table" as it's:
- Most common need
- Deterministic input (easier to validate output)
- Can be implemented without AI first (regex/parsing), then upgraded

---

## Summary

| Feature | Complexity | Ready to implement? |
|---------|------------|---------------------|
| Scratchpad Browser | Low-medium | Yes — clear scope, existing patterns |
| Tables with Local LLM | High | No — needs UX design first |
