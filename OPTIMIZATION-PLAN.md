# Markjason Performance Optimization Plan (Canonical)

> **Generated:** 2026-03-18  
> **Sources:** Independent analyses by Claude Code and Codex  
> **Scope:** Optimization only — no new features, no functionality changes  
> **Codebase:** ~17.5k lines Swift, SwiftUI + AppKit, macOS

---

## Implementation Order (by impact)

### Phase 1: Critical Hot Path Fixes (HIGH impact)

These are the biggest wins — they affect every keystroke, every save, every tab switch.

#### 1.1 Move file writes off the main thread
- **Files:** `DocumentManager.swift:575-627`, `ContentView.swift:474-493, 707-728`
- **Problem:** `text.write(to:atomically:encoding:)` is synchronous on main. Blocks UI 200-500ms on large files or slow volumes. File *reads* are already correctly backgrounded — writes should match.
- **Fix:** Snapshot text, write via `Task.detached(priority: .userInitiated)`, hop back to main only for `hasUnsavedChanges` and `originalHash` updates. For autosave, use last-write-wins semantics so stale closures can't overwrite newer text.
- **Impact:** Eliminates save/autosave UI freezes.

#### 1.2 Remove dual Observable/ObservableObject on OpenDocument
- **File:** `DocumentManager.swift:722`
- **Problem:** `@Observable class OpenDocument: Identifiable, ObservableObject` installs two independent observation pipelines. Every property mutation fires both, causing double re-renders on every keystroke.
- **Fix:** Remove `ObservableObject` conformance. Audit call sites for `objectWillChange.send()` and replace with direct property mutation.
- **Impact:** Halves re-render frequency for all editor views during typing.

#### 1.3 Fix @State wrapper around singletons causing double observation
- **Files:** `MarkjasonApp.swift:10`, `ContentView.swift:4`
- **Problem:** `@State private var documentManager = DocumentManager.shared` creates independent observation registrations per view around the same singleton. Both fire on every change.
- **Fix:** Inject via `.environment(DocumentManager.shared)` at the root, read via `@Environment(DocumentManager.self)` in child views.
- **Impact:** Eliminates ~50% of spurious re-renders on document mutations.

#### 1.4 Background syntax highlighting for first render
- **Files:** `SyntaxHighlighter.swift:161-214`, `SyntaxTextView.swift:913-968`
- **Problem:** 20+ regex sweeps run synchronously on main thread for uncached content. A 50KB file with many code blocks can stall 200ms+. The LRU cache helps on repeat renders, but first render (and after cache flush) hits hard.
- **Fix:** Separate parsing/tokenization from AppKit mutation. Highlight an immutable text snapshot on a background executor, apply only dirty ranges on main. Prefer incremental highlighting around the edited region.
- **Impact:** Eliminates typing jank on large documents; initial file load becomes smooth.

#### 1.5 Debounce + background find/search in Markdown preview
- **File:** `MarkdownPreviewView.swift:74-89`
- **Problem:** `findRanges` runs regex synchronously on main thread on every keystroke via `.onChange(of: searchQuery)`. 50-200ms per evaluation on large documents.
- **Fix:** Cancel-and-replace `Task` pattern with 150ms debounce, regex runs via `Task.detached`.
- **Impact:** Eliminates find-bar lag.

#### 1.6 Stop flushing all render/highlight caches on every tab close
- **Files:** `DocumentManager.swift:468-476`, `MarkdownRenderer.swift:15-20`
- **Problem:** Closing ANY tab calls `clearCache()` on MarkdownRenderer, CodeBlockHighlighter, and SyntaxHighlighter. This destroys warm caches for all remaining open tabs.
- **Fix:** Remove the global cache clears. Let existing LRU policies evict naturally. If per-document cleanup is needed, namespace cache keys by document and evict only those entries.
- **Impact:** Preserves warm caches across tab operations; prevents re-highlighting already-cached content.

#### 1.7 JSON validation/formatting off main thread
- **File:** `JSONValidator.swift:35-50, 126-141`
- **Problem:** `JSONSerialization` runs synchronously on main. Format call does parse + re-serialize. 150-300ms stall on 500KB payload.
- **Fix:** Async variants with `Task.detached(priority: .userInitiated)`.
- **Impact:** JSON paste/format operations no longer freeze the editor.

#### 1.8 Gate hidden-tab observers behind isSelected
- **Files:** `ContentView.swift:34-74`, `SyntaxTextView.swift:315-420, 572-591`, `MarkdownPreviewView.swift:307-489`, `EditorFindOverlay.swift:45-107`
- **Problem:** All open tabs keep full editor/preview views alive with broad `NotificationCenter` observers (`object: nil`). Event fan-out grows linearly with open tab count.
- **Fix:** Deactivate expensive observer paths (scroll tracking, find highlighting, reload) for non-selected tabs. Scope observers to concrete objects. Gate heavyweight work behind `isSelected`.
- **Impact:** Prevents linear scaling of background work with tab count.

### Phase 2: Architecture Improvements (MEDIUM impact)

#### 2.1 Replace hash-based invalidation with explicit text revisions
- **Files:** `DocumentManager.swift:775-797, 857-862`, `ContentView.swift:695-703`, `HeadingExtractor.swift:11-45`, `TokenEstimator.swift:6-8`
- **Problem:** `text.hashValue` used to guard heading extraction, token count, dirty state. Hash computation is O(n) on every check. `components(separatedBy:)` used just for line count.
- **Fix:** Add `textRevision` counter to `OpenDocument`, increment on mutation. Derive `hasUnsavedChanges` from revision comparison. Cache line count, headings, token estimate — recompute on background queue after debounce.
- **Impact:** Large CPU reduction in edit loop for long documents.

#### 2.2 Split DocumentManager observable scope
- **File:** `DocumentManager.swift:6-35`
- **Problem:** 15+ properties on one `@Observable` class. Dialog state changes cascade to editor. Typing invalidates sidebar.
- **Fix:** Split into focused observables: `DocumentManager` (tabs + selection), `DialogManager` (naming/unsaved states), `RecentFilesStore`. Inject each separately.
- **Impact:** Isolates unrelated state changes from causing cross-view re-renders.

#### 2.3 O(1) node lookup via path index in FileTreeController
- **File:** `FileTreeNode.swift:123-138`
- **Problem:** `findNode(for:)` is O(n) depth-first search, called from sidebar refreshes, file change notifications, selection restoration. On 5000-node tree with 10 events/sec = 50,000 URL comparisons/sec.
- **Fix:** Maintain `[String: FileTreeNode]` dictionary in `FileTreeController`. Populate during tree build, maintain on insertions/deletions.
- **Impact:** O(n) → O(1) sidebar lookups.

#### 2.4 Incremental document index instead of full rebuild
- **File:** `DocumentManager.swift:10-14`
- **Problem:** `openDocuments.didSet` calls `rebuildDocumentIndex()` — full O(n) dictionary rebuild on every tab open/close.
- **Fix:** Replace `didSet` with explicit `addDocument`/`removeDocument` methods that maintain the dictionary incrementally.
- **Impact:** O(n) → O(1) per tab operation.

#### 2.5 JSON read-mode incremental visible nodes
- **Files:** `JSONReadView.swift:114-123, 136-161, 270-318, 320-357`
- **Problem:** Every collapse/expand refilters ALL nodes. Search scans all nodes. Value edits reparse + reserialize full document on main thread.
- **Fix:** Precompute child spans for incremental splice on collapse/expand. Cache lowercase searchable strings at parse time. Build `nodesById` and visible-row state off main.
- **Impact:** Much faster expand/collapse and search for large JSON files.

#### 2.6 Cancel renderTask in MarkdownPreviewView.Coordinator.deinit
- **File:** `MarkdownPreviewView.swift:245-288`
- **Problem:** In-flight render tasks keep NSTextStorage alive during rapid tab switching. 5-10 document render contexts can pile up.
- **Fix:** Add `renderTask?.cancel()` as first line of `deinit`.
- **Impact:** Prevents memory pile-up during rapid document switching.

#### 2.7 Replace full-string comparison in updateNSView with revision check
- **File:** `SyntaxTextView.swift:151-157`
- **Problem:** `textView.currentText != text` is an O(n) string comparison during every SwiftUI reconciliation.
- **Fix:** Use the `textRevision` counter from 2.1 — cache last applied revision in coordinator.
- **Impact:** Eliminates O(n) string comparisons during frequent SwiftUI updates.

#### 2.8 File watchers: move verification off main queue
- **Files:** `FileWatcherService.swift:33-50, 75-143`, `FolderWatcherService.swift:29-46, 77-129`
- **Problem:** DispatchSource handlers run on main with synchronous `fileExists` calls. Double-check pattern (intentional for APFS resilience) means two kernel calls per event.
- **Fix:** Move dispatch source to utility queue. Push `fileExists`, attribute reads, and retry logic off main. Add small async delay between double-checks instead of back-to-back synchronous calls.
- **Impact:** Fewer UI interruptions during bulk file operations.

### Phase 3: Minor Optimizations (LOW impact)

#### 3.1 Hoist regex compilation to static lets
- **Files:** `SyntaxHighlighter.swift:313-338`, `DocumentType.swift:103-118`, `JSONPasteHelper.swift:37-109`
- **Problem:** `NSRegularExpression` compiled inside hot methods. Repeated allocation on every call.
- **Fix:** Move to `private static let` properties.

#### 3.2 Use Set for file extension lookups in FileTreeNode
- **File:** `FileTreeNode.swift:34-48`
- **Problem:** 8 sequential string equality checks for markdown extensions. Two `lowercased()` allocations per node.
- **Fix:** Static `Set<String>` for O(1) lookup. Single `lowercased()` call.

#### 3.3 Sidebar: maintain pinned paths Set in SidebarStore
- **Files:** `FileBrowserView.swift:108-112, 183-201`, `SidebarStore.swift:79-94`
- **Problem:** `Set(store.pins.map { $0.path })` rebuilt on every body evaluation. `isPinned` does linear scan.
- **Fix:** Maintain observed `Set<String>` of pinned paths. Expose prefiltered recents from store.

#### 3.4 GeometryReader margin: cache and update on width change only
- **File:** `MarkdownPreviewView.swift:25-27`
- **Problem:** Margin recalculated on every layout pass (60fps during window resize).
- **Fix:** Store in `@State`, update via `.onChange(of: geometry.size.width)`.

#### 3.5 Reduce double Data→String allocation on file open
- **File:** `DocumentManager.swift:76-110`
- **Problem:** `Data(contentsOf:)` then `String(data:encoding:)` creates two allocations.
- **Fix:** Use `String(contentsOf:encoding:)` for single-step read, or memory-map for large files.

#### 3.6 ENV read-mode: cache lowercased search forms
- **Files:** `EnvReadView.swift:55-72, 108-109, 142-194`
- **Problem:** `lowercased()` called on every entry for every filter keystroke.
- **Fix:** Store lowercased key/value at parse time. Reuse filtered results while query unchanged.

#### 3.7 Code block highlighting O(matches²) overlap check
- **File:** `CodeBlockHighlighter.swift:173-248`
- **Problem:** Every new match checks overlap against all prior matches linearly.
- **Fix:** Track highlighted ranges in sorted order, short-circuit by last end offset.

#### 3.8 Search overlay: precompute grouped sections in view model
- **Files:** `SearchOverlayView.swift:105-126`, `SearchOverlayViewModel.swift:133-209`
- **Problem:** `globalIndex(for:)` does linear scan. Category filtering repeated in view layer.
- **Fix:** Build grouped sections once when `results` changes. Precompute global indices.

---

## Constraints

- **No new features.** Every change must preserve existing behavior exactly.
- **No UI changes.** Visual output must be identical.
- **Branch:** `chore/performance-optimization`
- **Do NOT merge PRs** — only create them.
- **Build must pass** after every logical change group.
- **Run existing tests** to verify no regressions.

## Files NOT to touch (already well-optimized)

| Area | File | Notes |
|------|------|-------|
| File reads on background queue | `DocumentManager.swift:78` | Correctly dispatched |
| Markdown render cache | `MarkdownRenderer.swift:20` | LRU cache working |
| Syntax highlight cache | `SyntaxHighlighter.swift:11` | LRU cache working |
| FolderWatcher debounce | `FolderWatcherService.swift` | 300ms debounce correct |
| APFS false-negative guard | `FolderWatcherService.swift:94` | Double-check intentional |
| Scroll-position anchor early exit | `MarkdownRenderer.swift:667` | `stop.pointee = true` correct |
| Token count memoization | `DocumentManager.swift:789` | Hash-based cache working |
| Load token guard | `DocumentManager.swift:82` | Correctly discards stale loads |
