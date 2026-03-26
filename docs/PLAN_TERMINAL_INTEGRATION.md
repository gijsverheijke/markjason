# Terminal Integration Plan (SUPERSEDED)

> **⚠️ This plan is superseded by `PLAN_CMUX_FORK.md`.** The new approach forks cmux directly instead of integrating libghostty from scratch. Keeping this file for reference on the C API details and research findings.

**Feature:** Embedded terminal multiplexer in markjason
**Status:** Superseded → see PLAN_CMUX_FORK.md
**Date:** 2026-03-25
**Target:** macOS 14+ (Sonoma)

---

## Executive Summary

Embed a full GPU-accelerated terminal emulator into markjason using libghostty (the same engine powering the Ghostty terminal). Phase 1 adds a toggleable split-pane terminal alongside the editor. Phase 2 adds multi-session management with a session list in the sidebar.

The integration strategy: use libghostty's C API via a bridging header, wrap it in a `GhosttyNSView` (NSView subclass with CAMetalLayer + NSTextInputClient), then bridge that into SwiftUI via `NSViewRepresentable`. PTY spawning, Metal rendering, and shell integration are handled by libghostty—the host app only provides a surface.

**Estimated scope:** ~2,000 lines of new Swift code for Phase 1, ~600 for Phase 2.

---

## Research Findings

### libghostty Architecture

libghostty is a **Zig-compiled C-ABI static library** powering Ghostty's terminal emulation. Key facts:

- Zero external dependencies (self-contained C library)
- macOS 14+ required (as of libghostty 1.4+)
- Owns PTY spawning, shell integration, Metal rendering, keyboard protocol
- Host app only provides: an NSView surface, keyboard events, mouse events, clipboard callbacks
- API is still unstable (pre-1.0), but viable for integration now

### Available Integration Paths

**Option A (Recommended): libghostty-spm prebuilt xcframework**
- Community Swift Package distributing prebuilt `GhosttyKit.xcframework`
- Add as SPM dependency → link xcframework → write C bridging header → done
- Avoids building Zig from source

**Option B (Reference): cmux pattern (manaflow-ai/cmux)**
- Production Swift/AppKit terminal multiplexer using libghostty
- Embeds ghostty as a git submodule
- Uses `cmux-Bridging-Header.h` for C API access
- Open source (AGPL); study their NSView wrapper and PTY code

**Option C: Build ghostty from source**
- Full control, always latest API
- Requires Zig toolchain in CI—overkill for initial integration

Use **Option A** for initial implementation, reference **Option B** for code patterns.

### GhosttyKit C API Surface (Key symbols)

```c
// Terminal lifecycle
ghostty_surface_t   ghostty_surface_new(ghostty_app_t app, ghostty_surface_config_s *cfg);
void                ghostty_surface_free(ghostty_surface_t surface);

// Input
void ghostty_surface_key(ghostty_surface_t, ghostty_input_key_s);
void ghostty_surface_mouse_button(ghostty_surface_t, ghostty_input_mouse_button_s);
void ghostty_surface_mouse_pos(ghostty_surface_t, ghostty_input_mouse_pos_s);
void ghostty_surface_mouse_scroll(ghostty_surface_t, ghostty_input_mouse_scroll_s);

// Text input (IME/paste)
void ghostty_surface_text(ghostty_surface_t, ghostty_input_text_s);

// Clipboard
void ghostty_surface_complete_clipboard_request(ghostty_surface_t, const char*, ghostty_clipboard_request_t);

// Resize
void ghostty_surface_set_size(ghostty_surface_t, uint32_t width, uint32_t height, double xscale, double yscale);

// App/config
ghostty_app_t ghostty_app_new(const ghostty_runtime_config_s *rt, ghostty_config_t cfg);
ghostty_config_t ghostty_config_new(void);
```

### Required Linker Flags

```
-framework Metal
-framework CoreText
-framework Carbon
-framework AppKit
```

### Keyboard Shortcut Conflicts

Existing protected shortcuts in `SyntaxTextView.performKeyEquivalent`:
- Cmd+B, Cmd+I, Cmd+K (markdown formatting)

Terminal pane toggle will use **Cmd+\\** (backslash). This does not conflict.

New terminal-specific shortcuts (handled at `GhosttyNSView` level, only when terminal has focus):
- Cmd+C / Cmd+V — copy/paste (libghostty handles these internally)
- Shift+PageUp/Down — scrollback
- Cmd+T — new terminal session (Phase 2)
- Cmd+W — close terminal session (Phase 2)

**Do not touch `SyntaxTextView.performKeyEquivalent` or the `CommandGroup(replacing: .textFormatting)` in `MarkjasonApp.swift`.**

---

## Phase 1: Basic Terminal Embedding

### 1.1 New File Structure

```
markjason/markjason/
├── Terminal/                           ← NEW top-level group (peer to App/, Views/)
│   ├── GhosttyNSView.swift             ← NSView subclass wrapping libghostty surface
│   ├── TerminalViewRepresentable.swift ← NSViewRepresentable bridging NSView → SwiftUI
│   ├── TerminalPaneView.swift          ← SwiftUI container (chrome: resize handle, close btn)
│   └── GhosttyBridge.h                ← Bridging header importing libghostty C headers
│
├── ViewModels/
│   └── TerminalManager.swift          ← NEW: terminal lifecycle + state ViewModel
│
└── Models/
    └── Terminal/
        └── TerminalSession.swift      ← NEW: session data model (used in Phase 2 too)
```

> **Xcode integration note:** When adding Swift files via CLI, manually add each to `project.pbxproj`:
> 1. `PBXBuildFile` entry
> 2. `PBXFileReference` entry
> 3. Add to parent group's `children` array
> 4. Add to `PBXSourcesBuildPhase` files array
> See LEARNINGS.md (Multi-line String Editor section) for the exact pattern.

### 1.2 SPM Dependency

In `markjason.xcodeproj`, add the package via Xcode → File → Add Package Dependency:

```
https://github.com/<libghostty-spm-repo>/libghostty-spm
```

Then in the target's "Link Binary With Libraries" build phase, add:
- `GhosttyKit.xcframework` (from the SPM package)
- `Metal.framework`
- `CoreText.framework`
- `Carbon.framework`

If the SPM package is not available or unstable, alternative: download the prebuilt xcframework from a Ghostty release artifact and add it as a local xcframework dependency.

### 1.3 Bridging Header

**File:** `markjason/markjason/Terminal/GhosttyBridge.h`

```objc
#ifndef GhosttyBridge_h
#define GhosttyBridge_h

// Import the libghostty C API
// Adjust the path to match where GhosttyKit.xcframework exposes its headers
#import <GhosttyKit/ghostty.h>

#endif
```

In Xcode target build settings:
- `Objective-C Bridging Header` → `markjason/Terminal/GhosttyBridge.h`

### 1.4 GhosttyNSView.swift

This is the core of the integration — ~800 lines. Key responsibilities:
- Provides a `CAMetalLayer`-backed NSView surface for libghostty
- Forwards keyboard/mouse events via the C API
- Implements `NSTextInputClient` for IME (CJK, emoji, dead keys)
- Manages clipboard callbacks

```swift
// markjason/markjason/Terminal/GhosttyNSView.swift

import AppKit
import Metal

/// NSView subclass that wraps a single libghostty terminal surface.
/// libghostty owns: PTY spawning, shell integration, Metal rendering, scrollback.
/// This view owns: event forwarding, CAMetalLayer sizing, clipboard bridge.
final class GhosttyNSView: NSView, NSTextInputClient {

    // MARK: - Properties

    private var surface: ghostty_surface_t?
    private var app: ghostty_app_t?
    private var markedText: NSAttributedString = NSAttributedString()

    // Callbacks surfaced to TerminalManager
    var onTitleChange: ((String) -> Void)?
    var onBell: (() -> Void)?

    // MARK: - Init

    init(app: ghostty_app_t) {
        self.app = app
        super.init(frame: .zero)
        wantsLayer = true
        setupSurface()
    }

    required init?(coder: NSCoder) { fatalError("use init(app:)") }

    // MARK: - Layer Setup

    override func makeBackingLayer() -> CALayer {
        let layer = CAMetalLayer()
        layer.pixelFormat = .bgra8Unorm
        layer.framebufferOnly = true
        layer.contentsScale = window?.backingScaleFactor ?? 2.0
        return layer
    }

    // MARK: - Surface Lifecycle

    private func setupSurface() {
        guard let app else { return }
        var cfg = ghostty_surface_config_s()
        // cfg.userdata = Unmanaged.passRetained(self).toOpaque()
        // Wire up callbacks: wakeup, title_change, clipboard_read, clipboard_write
        // See libghostty docs for callback signatures
        surface = ghostty_surface_new(app, &cfg)
    }

    func teardown() {
        if let surface {
            ghostty_surface_free(surface)
            self.surface = nil
        }
    }

    // MARK: - Resize

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        updateSurfaceSize()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        if let metalLayer = layer as? CAMetalLayer {
            metalLayer.contentsScale = window?.backingScaleFactor ?? 2.0
        }
        updateSurfaceSize()
    }

    private func updateSurfaceSize() {
        guard let surface, let metalLayer = layer as? CAMetalLayer else { return }
        let scale = metalLayer.contentsScale
        let pixelWidth = UInt32(bounds.width * scale)
        let pixelHeight = UInt32(bounds.height * scale)
        metalLayer.drawableSize = CGSize(width: CGFloat(pixelWidth), height: CGFloat(pixelHeight))
        ghostty_surface_set_size(surface, pixelWidth, pixelHeight, scale, scale)
    }

    // MARK: - Keyboard Input

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        // Strip Caps Lock from modifiers (matches SyntaxTextView pattern)
        let mods = event.modifierFlags.intersection([.command, .shift, .option, .control])

        // Let libghostty handle all key input including Cmd+C/V
        var key = ghostty_input_key_s()
        key.key = translateKeyCode(event.keyCode)
        key.mods = translateModifiers(mods)
        key.action = GHOSTTY_ACTION_PRESS
        if let surface { ghostty_surface_key(surface, key) }
    }

    override func keyUp(with event: NSEvent) {
        var key = ghostty_input_key_s()
        key.key = translateKeyCode(event.keyCode)
        key.mods = translateModifiers(event.modifierFlags)
        key.action = GHOSTTY_ACTION_RELEASE
        if let surface { ghostty_surface_key(surface, key) }
    }

    override func flagsChanged(with event: NSEvent) {
        var key = ghostty_input_key_s()
        key.key = translateKeyCode(event.keyCode)
        key.mods = translateModifiers(event.modifierFlags)
        key.action = GHOSTTY_ACTION_PRESS
        if let surface { ghostty_surface_key(surface, key) }
    }

    // MARK: - Mouse Input

    override func mouseDown(with event: NSEvent) {
        var input = ghostty_input_mouse_button_s()
        input.button = GHOSTTY_MOUSE_LEFT
        input.action = GHOSTTY_MOUSE_PRESS
        input.mods = translateModifiers(event.modifierFlags)
        let pt = convert(event.locationInWindow, from: nil)
        input.x = Float(pt.x)
        input.y = Float(bounds.height - pt.y)
        if let surface { ghostty_surface_mouse_button(surface, input) }
    }

    override func mouseUp(with event: NSEvent) {
        var input = ghostty_input_mouse_button_s()
        input.button = GHOSTTY_MOUSE_LEFT
        input.action = GHOSTTY_MOUSE_RELEASE
        input.mods = translateModifiers(event.modifierFlags)
        let pt = convert(event.locationInWindow, from: nil)
        input.x = Float(pt.x)
        input.y = Float(bounds.height - pt.y)
        if let surface { ghostty_surface_mouse_button(surface, input) }
    }

    override func mouseMoved(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        var input = ghostty_input_mouse_pos_s()
        input.x = Float(pt.x)
        input.y = Float(bounds.height - pt.y)
        if let surface { ghostty_surface_mouse_pos(surface, input) }
    }

    override func scrollWheel(with event: NSEvent) {
        var input = ghostty_input_mouse_scroll_s()
        input.delta_x = Float(event.scrollingDeltaX)
        input.delta_y = Float(event.scrollingDeltaY)
        input.mods = translateModifiers(event.modifierFlags)
        if let surface { ghostty_surface_mouse_scroll(surface, input) }
    }

    // MARK: - NSTextInputClient (IME support)

    func insertText(_ string: Any, replacementRange: NSRange) {
        let text: String
        if let attrStr = string as? NSAttributedString {
            text = attrStr.string
        } else {
            text = string as? String ?? ""
        }
        markedText = NSAttributedString()
        text.withCString { ptr in
            var input = ghostty_input_text_s()
            input.data = ptr
            if let surface { ghostty_surface_text(surface, input) }
        }
    }

    func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
        if let attrStr = string as? NSAttributedString {
            markedText = attrStr
        } else {
            markedText = NSAttributedString(string: string as? String ?? "")
        }
    }

    func unmarkText() {
        markedText = NSAttributedString()
    }

    func selectedRange() -> NSRange { NSRange(location: NSNotFound, length: 0) }
    func markedRange() -> NSRange {
        markedText.length > 0
            ? NSRange(location: 0, length: markedText.length)
            : NSRange(location: NSNotFound, length: 0)
    }
    func hasMarkedText() -> Bool { markedText.length > 0 }
    func attributedSubstring(forProposedRange range: NSRange, actualRange: NSRangePointer?) -> NSAttributedString? { nil }
    func validAttributesForMarkedText() -> [NSAttributedString.Key] { [] }
    func firstRect(forCharacterRange range: NSRange, actualRange: NSRangePointer?) -> NSRect { .zero }
    func characterIndex(for point: NSPoint) -> Int { 0 }

    // MARK: - Translation Helpers

    private func translateKeyCode(_ keyCode: UInt16) -> ghostty_input_key_e {
        // Map NSEvent keycodes to ghostty_input_key_e constants
        // See ghostty source: pkg/input/key.zig for the full mapping
        switch keyCode {
        case 0x00: return GHOSTTY_KEY_A
        case 0x01: return GHOSTTY_KEY_S
        // ... full mapping table (~100 entries)
        default:   return GHOSTTY_KEY_INVALID
        }
    }

    private func translateModifiers(_ flags: NSEvent.ModifierFlags) -> ghostty_input_mods_e {
        var mods: ghostty_input_mods_e = GHOSTTY_MODS_NONE
        if flags.contains(.shift)   { mods = ghostty_input_mods_e(mods.rawValue | GHOSTTY_MODS_SHIFT.rawValue) }
        if flags.contains(.control) { mods = ghostty_input_mods_e(mods.rawValue | GHOSTTY_MODS_CTRL.rawValue) }
        if flags.contains(.option)  { mods = ghostty_input_mods_e(mods.rawValue | GHOSTTY_MODS_ALT.rawValue) }
        if flags.contains(.command) { mods = ghostty_input_mods_e(mods.rawValue | GHOSTTY_MODS_SUPER.rawValue) }
        return mods
    }
}
```

> **Note on exact C API symbol names:** The names above (`ghostty_input_key_s`, `ghostty_input_mods_e`, etc.) are illustrative. Verify exact names against `GhosttyKit.xcframework`'s public headers or the per-commit docs at `https://libghostty.tip.ghostty.org/`. The cmux bridging header (`cmux-Bridging-Header.h`) is the best reference for the exact symbols.

### 1.5 TerminalViewRepresentable.swift

```swift
// markjason/markjason/Terminal/TerminalViewRepresentable.swift

import SwiftUI
import AppKit

/// SwiftUI bridge for GhosttyNSView.
struct TerminalViewRepresentable: NSViewRepresentable {
    let session: TerminalSession

    func makeNSView(context: Context) -> GhosttyNSView {
        let view = GhosttyNSView(app: TerminalManager.shared.ghosttyApp)
        view.onTitleChange = { title in
            TerminalManager.shared.updateTitle(for: session.id, title: title)
        }
        view.onBell = {
            TerminalManager.shared.handleBell(for: session.id)
        }
        // Store view reference in session for lifecycle management
        context.coordinator.view = view
        return view
    }

    func updateNSView(_ nsView: GhosttyNSView, context: Context) {
        // libghostty drives its own rendering; nothing to push from SwiftUI side
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    static func dismantleNSView(_ nsView: GhosttyNSView, coordinator: Coordinator) {
        nsView.teardown()
    }

    class Coordinator {
        weak var view: GhosttyNSView?
    }
}
```

### 1.6 TerminalPaneView.swift

The SwiftUI chrome around the terminal: header bar with session title and close button.

```swift
// markjason/markjason/Terminal/TerminalPaneView.swift

import SwiftUI

struct TerminalPaneView: View {
    @Environment(TerminalManager.self) private var terminalManager
    let session: TerminalSession

    var body: some View {
        VStack(spacing: 0) {
            // Chrome bar — minimal, matches app aesthetic
            HStack {
                Text(session.title.isEmpty ? "Terminal" : session.title)
                    .font(Theme.monospacedFont.bold())
                    .foregroundColor(Theme.textSecondary)
                    .lineLimit(1)
                Spacer()
                Button {
                    withAnimation(Theme.quickAnimation) {
                        terminalManager.isVisible = false
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(Theme.textSecondary)
                }
                .buttonStyle(.plain)
                .help("Close Terminal (⌘\\)")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Theme.surfaceBackground)

            Divider()
                .background(Theme.divider)

            // Terminal surface — fills remaining space
            TerminalViewRepresentable(session: session)
                .id(session.id) // stable identity, never use a changing token here
        }
        .background(Color.black.opacity(0.85)) // Terminal bg: near-black, not pure black
    }
}
```

### 1.7 TerminalManager.swift

```swift
// markjason/markjason/ViewModels/TerminalManager.swift

import SwiftUI
import Observation

@Observable
@MainActor
final class TerminalManager {
    static let shared = TerminalManager()

    // App-level ghostty handle (one per process)
    private(set) var ghosttyApp: ghostty_app_t

    // Single session for Phase 1
    private(set) var currentSession: TerminalSession

    // Toggle state
    var isVisible: Bool = false

    private init() {
        // Initialize ghostty app with default config
        let cfg = ghostty_config_new()
        // Set dark theme, font, etc. on cfg before use
        var rtCfg = ghostty_runtime_config_s()
        // rtCfg.wakeup_cb = { /* trigger re-render */ }
        ghosttyApp = ghostty_app_new(&rtCfg, cfg)
        ghosttyApp_freeConfig(cfg) // config consumed by app_new

        currentSession = TerminalSession(
            id: UUID(),
            title: "",
            shellPath: Self.defaultShell()
        )
    }

    func toggle() {
        withAnimation(Theme.quickAnimation) {
            isVisible.toggle()
        }
    }

    func updateTitle(for id: UUID, title: String) {
        if currentSession.id == id {
            currentSession.title = title
        }
    }

    func handleBell(for id: UUID) {
        // Phase 2: badge the session; for Phase 1, NSSound.beep() or ignore
    }

    private static func defaultShell() -> String {
        ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh"
    }
}
```

### 1.8 TerminalSession.swift

```swift
// markjason/markjason/Models/Terminal/TerminalSession.swift

import Foundation

/// Data model for a single terminal session. Lightweight — PTY state lives in libghostty.
struct TerminalSession: Identifiable {
    let id: UUID
    var title: String          // Set via OSC 2 (window title) from running process
    var shellPath: String      // e.g. "/bin/zsh"
    var status: SessionStatus = .running
    var hasUnseenActivity: Bool = false  // for Phase 2 badges

    enum SessionStatus {
        case running    // Shell/process active
        case idle       // Shell at prompt
        case done       // Process exited
        case error      // Exit code != 0
    }
}
```

### 1.9 ContentView Integration

The terminal pane slots into the existing `HStack(spacing: 0)` in ContentView. The left side (VStack containing tab bar + NavigationSplitView) stays unchanged. The terminal pane appears to its right, same level as `HelpSidepanelView`.

**Diff sketch for `ContentView.swift`:**

```swift
// Add to ContentView's @State:
@State private var terminalManager = TerminalManager.shared

// Inside body, modify the outer HStack:
HStack(spacing: 0) {
    // LEFT: Main content (sidebar + editor) — UNCHANGED
    VStack(spacing: 0) {
        DocumentTabBar(documentManager: documentManager)
        NavigationSplitView(columnVisibility: $columnVisibility) {
            // ... existing sidebar code unchanged
        } detail: {
            // ... existing detail code unchanged
        }
    }

    // RIGHT: Terminal pane (new) — shown when isVisible
    if terminalManager.isVisible {
        HStack(spacing: 0) {
            Divider()
                .background(Theme.divider)
            TerminalPaneView(session: terminalManager.currentSession)
                .frame(minWidth: 300, idealWidth: 500, maxWidth: .infinity)
                .environment(terminalManager)
        }
        .transition(.move(edge: .trailing))
    }

    // RIGHT: Help sidepanel (existing) — cannot both be shown simultaneously
    if activeHelpPanel != nil && !terminalManager.isVisible {
        HelpSidepanelView(activePanel: $activeHelpPanel)
            .transition(.move(edge: .trailing))
    }
}
.animation(Theme.quickAnimation, value: terminalManager.isVisible)
.animation(Theme.quickAnimation, value: activeHelpPanel != nil)
```

> When the terminal is visible, hide the HelpSidepanel to avoid triple-column crowding. Consider mutual exclusion in the toggle logic.

### 1.10 Keyboard Shortcut: Cmd+\

Add to `MarkjasonApp.swift` in the `.commands` block:

```swift
CommandGroup(after: .windowArrangement) {
    Button("Toggle Terminal") {
        TerminalManager.shared.toggle()
    }
    .keyboardShortcut("\\", modifiers: .command)
}
```

This fires at the app menu level and works even when NSTextView has focus (because it's in the Commands menu, not a SwiftUI `.keyboardShortcut()` on a view). No conflict with `performKeyEquivalent` — Cmd+\ is not used by any existing handler.

### 1.11 Entitlements

The sandboxed app needs a process entitlement to spawn child processes (the shell):

```xml
<!-- markjason/markjason.entitlements -->
<key>com.apple.security.app-sandbox</key>
<true/>

<!-- Required to spawn PTY/shell subprocess -->
<!-- NOTE: Verify this is sufficient; some terminal apps use a non-sandboxed helper -->
<key>com.apple.security.inherit</key>
<true/>
```

> **Sandbox warning:** macOS App Sandbox restricts `forkpty()`. If libghostty's PTY spawning fails under the sandbox, the standard solution is a non-sandboxed XPC helper process that handles PTY creation and passes the file descriptor back. cmux and iTerm2 both use this pattern. This is the highest-risk item in Phase 1.

> **Alternative:** Distribute outside App Store (direct DMG, which markjason already targets). In that case, set `com.apple.security.app-sandbox` to `false`. Given markjason's current non-App-Store distribution plan, this is the pragmatic choice.

---

## Phase 2: Multi-Session Management

### 2.1 Updated Data Model

Extend `TerminalSession.swift`:

```swift
struct TerminalSession: Identifiable, Codable {
    let id: UUID
    var title: String
    var shellPath: String
    var workingDirectory: URL?     // Last known CWD (from OSC 7)
    var status: SessionStatus
    var hasUnseenActivity: Bool
    var createdAt: Date
    var name: String?              // User-assigned label (optional)

    // Persistence: save metadata but NOT PTY state
    // On app restart: recreate sessions with same IDs/names, spawn fresh PTYs
    enum CodingKeys: CodingKey {
        case id, title, shellPath, workingDirectory, name, createdAt
        // status and hasUnseenActivity are ephemeral, not persisted
    }
}
```

### 2.2 TerminalStore.swift

Manages multiple sessions, persistence, notification badges. Mirrors the pattern of `SidebarStore.swift` for recents.

```swift
// markjason/markjason/ViewModels/TerminalStore.swift

import SwiftUI
import Observation

@Observable
@MainActor
final class TerminalStore {
    static let shared = TerminalStore()

    private(set) var sessions: [TerminalSession] = []
    var selectedSessionId: UUID?
    var isVisible: Bool = false

    private let persistenceKey = "terminalSessions"

    private init() {
        loadPersistedSessions()
        if sessions.isEmpty {
            createSession()
        }
    }

    // MARK: - Session CRUD

    @discardableResult
    func createSession(name: String? = nil) -> TerminalSession {
        let session = TerminalSession(
            id: UUID(),
            title: "",
            shellPath: defaultShell(),
            workingDirectory: nil,
            status: .running,
            hasUnseenActivity: false,
            createdAt: Date(),
            name: name
        )
        sessions.append(session)
        selectedSessionId = session.id
        persistSessions()
        return session
    }

    func closeSession(_ id: UUID) {
        sessions.removeAll { $0.id == id }
        if selectedSessionId == id {
            selectedSessionId = sessions.last?.id
        }
        persistSessions()
        if sessions.isEmpty {
            isVisible = false
        }
    }

    func renameSession(_ id: UUID, to name: String) {
        if let idx = sessions.firstIndex(where: { $0.id == id }) {
            sessions[idx].name = name.isEmpty ? nil : name
            persistSessions()
        }
    }

    // MARK: - Activity Tracking

    func markActivity(for id: UUID) {
        guard let idx = sessions.firstIndex(where: { $0.id == id }) else { return }
        if selectedSessionId != id {
            sessions[idx].hasUnseenActivity = true
        }
    }

    func clearActivity(for id: UUID) {
        guard let idx = sessions.firstIndex(where: { $0.id == id }) else { return }
        sessions[idx].hasUnseenActivity = false
    }

    func updateStatus(_ status: TerminalSession.SessionStatus, for id: UUID) {
        guard let idx = sessions.firstIndex(where: { $0.id == id }) else { return }
        sessions[idx].status = status
    }

    func updateCWD(_ url: URL, for id: UUID) {
        guard let idx = sessions.firstIndex(where: { $0.id == id }) else { return }
        sessions[idx].workingDirectory = url
    }

    // MARK: - Persistence

    private func persistSessions() {
        let metadata = sessions.compactMap { try? JSONEncoder().encode($0) }
        UserDefaults.standard.set(metadata, forKey: persistenceKey)
    }

    private func loadPersistedSessions() {
        guard let dataArray = UserDefaults.standard.array(forKey: persistenceKey) as? [Data] else { return }
        sessions = dataArray.compactMap { try? JSONDecoder().decode(TerminalSession.self, from: $0) }
        // Note: PTY is not restored; sessions are "shells to be re-spawned"
    }

    var totalUnseenCount: Int {
        sessions.filter { $0.hasUnseenActivity }.count
    }

    var selectedSession: TerminalSession? {
        sessions.first { $0.id == selectedSessionId }
    }

    private func defaultShell() -> String {
        ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh"
    }
}
```

### 2.3 Sidebar Integration

Add a terminal session list section below the file browser in `FileBrowserView.swift`. Keep it minimal: a section header ("Terminal") and a list of sessions.

**New file:** `Views/Terminal/TerminalSessionListView.swift`

```swift
import SwiftUI

struct TerminalSessionListView: View {
    @Environment(TerminalStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Section header
            HStack {
                Text("TERMINAL")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(Theme.textTertiary)
                    .tracking(0.8)
                Spacer()
                Button {
                    store.createSession()
                    store.isVisible = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(Theme.textSecondary)
                }
                .buttonStyle(.plain)
                .help("New Terminal (⌘T)")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)

            // Session rows
            ForEach(store.sessions) { session in
                TerminalSessionRow(session: session)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        store.selectedSessionId = session.id
                        store.clearActivity(for: session.id)
                        store.isVisible = true
                    }
            }
        }
    }
}

struct TerminalSessionRow: View {
    @Environment(TerminalStore.self) private var store
    let session: TerminalSession

    var isSelected: Bool { store.selectedSessionId == session.id }

    var body: some View {
        HStack(spacing: 8) {
            // Status indicator dot
            Circle()
                .fill(statusColor)
                .frame(width: 6, height: 6)

            // Session name/title
            Text(displayName)
                .font(Theme.uiFont)
                .foregroundColor(isSelected ? Theme.textPrimary : Theme.textSecondary)
                .lineLimit(1)

            Spacer()

            // Unseen activity badge
            if session.hasUnseenActivity {
                Circle()
                    .fill(Theme.accent)
                    .frame(width: 6, height: 6)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .background(isSelected ? Theme.selectedBackground : Color.clear)
        .cornerRadius(Theme.smallRadius)
        .padding(.horizontal, 4)
        .contextMenu {
            Button("Rename") { /* inline rename */ }
            Divider()
            Button("Close", role: .destructive) {
                store.closeSession(session.id)
            }
        }
    }

    private var displayName: String {
        if let name = session.name { return name }
        if !session.title.isEmpty { return session.title }
        return "Terminal"
    }

    private var statusColor: Color {
        switch session.status {
        case .running: return Theme.accent
        case .idle:    return Theme.textTertiary
        case .done:    return Theme.textTertiary
        case .error:   return Color.red.opacity(0.8)
        }
    }
}
```

**Modify `FileBrowserView.swift`** to add `TerminalSessionListView` at the bottom of the sidebar's ScrollView, below the existing file browser content. Keep it conditional on `store.sessions.count > 0 || store.isVisible`.

### 2.4 Multi-Session Terminal Pane

Update `TerminalPaneView.swift` for Phase 2 to show tabs or a top strip for session switching:

```swift
struct TerminalPaneView: View {
    @Environment(TerminalStore.self) private var store

    var body: some View {
        VStack(spacing: 0) {
            // Session strip (only shown if > 1 session)
            if store.sessions.count > 1 {
                TerminalTabStrip()
            }

            Divider().background(Theme.divider)

            // Active session surface
            if let session = store.selectedSession {
                TerminalViewRepresentable(session: session)
                    .id(session.id) // CRITICAL: stable ID, never tie to a changing token
            }
        }
        .background(Color(red: 0.08, green: 0.08, blue: 0.09)) // ~#141415
    }
}
```

### 2.5 Keyboard Shortcuts for Phase 2

Add to `MarkjasonApp.swift` in the Commands block:

```swift
// These only apply when terminal pane is focused — handled at menu level
Button("New Terminal Session") {
    TerminalStore.shared.createSession()
    TerminalStore.shared.isVisible = true
}
.keyboardShortcut("t", modifiers: .command)

Button("Close Terminal Session") {
    if let id = TerminalStore.shared.selectedSessionId {
        TerminalStore.shared.closeSession(id)
    }
}
.keyboardShortcut("w", modifiers: [.command, .shift])  // Cmd+Shift+W to avoid conflict with Cmd+W (close tab)
```

> **Shortcut conflict check:** Cmd+T is not currently used. Cmd+W is used by the document tab system (close document). Use Cmd+Shift+W for close-terminal to avoid conflict.

---

## Architecture Summary

### Where New Files Go

```
markjason/markjason/
├── Terminal/                      (NEW GROUP)
│   ├── GhosttyNSView.swift        AppKit NSView, libghostty surface wrapper
│   ├── TerminalViewRepresentable  NSViewRepresentable bridge to SwiftUI
│   ├── TerminalPaneView.swift     SwiftUI chrome container
│   ├── TerminalSessionListView.swift  Sidebar session list (Phase 2)
│   └── GhosttyBridge.h            Obj-C bridging header for C API
│
├── ViewModels/
│   ├── TerminalManager.swift      Phase 1: single-session lifecycle + toggle state
│   └── TerminalStore.swift        Phase 2: multi-session CRUD + persistence
│
└── Models/Terminal/
    └── TerminalSession.swift      Session data model (Identifiable, Codable)
```

### SPM Dependencies (additions)

```swift
// Package.swift / Xcode SPM panel
.package(url: "https://github.com/<libghostty-spm-repo>/libghostty-spm", branch: "main"),
```

Additional frameworks to link:
- `Metal.framework` — GPU rendering (libghostty owns the Metal renderer)
- `CoreText.framework` — Font glyph layout
- `Carbon.framework` — HID keyboard event translation

### How Terminal Interacts with DocumentManager / Tab System

The terminal is **fully independent** of DocumentManager. It does not open documents, does not appear in the tab bar, and does not interact with `OpenDocument`. The two systems share only:

1. `ContentView.swift` layout — the outer HStack hosts both
2. `AppSettings.swift` — Phase 2 could add a `terminalDefaultShell` preference
3. Keyboard shortcut registry in `MarkjasonApp.swift` — Cmd+\ toggle

No shared state between `TerminalStore`/`TerminalManager` and `DocumentManager`.

### Performance Considerations

**GPU rendering:** libghostty uses its own Metal renderer operating on a dedicated render thread. The CAMetalLayer in `GhosttyNSView` is the handoff point. The app's main thread is not involved in terminal rendering.

**View lifecycle:** Follow the existing ZStack+opacity pattern for session switching in Phase 2 — keep all session views alive and toggle opacity, rather than destroying and recreating. This preserves scrollback and avoids Metal surface re-init latency.

```swift
// Phase 2 — keep all session surfaces alive:
ZStack {
    ForEach(store.sessions) { session in
        TerminalViewRepresentable(session: session)
            .opacity(session.id == store.selectedSessionId ? 1 : 0)
            .allowsHitTesting(session.id == store.selectedSessionId)
    }
}
```

**Memory:** Each libghostty surface holds scrollback (configurable, default 10,000 lines). With 5 sessions, estimate ~50MB for scrollback buffers. This is acceptable; no action needed unless users report pressure.

**Startup:** Do not initialize `TerminalManager`/`ghostty_app_new` at app launch. Lazy-initialize on first Cmd+\ toggle. This keeps cold-start performance unaffected.

---

## macOS 14 Compatibility Notes

1. **CAMetalLayer sizing with SwiftUI `NSViewRepresentable`** is tricky. The `drawableSize` must be set explicitly in `setFrameSize` and `viewDidChangeBackingProperties` — do not rely on SwiftUI's geometry for Metal surface dimensions. See `updateSurfaceSize()` in `GhosttyNSView`.

2. **`@Observable` macro** is available (macOS 14+). Use it for `TerminalManager` and `TerminalStore`, consistent with the rest of the app.

3. **PTY / sandbox** (see §1.11). This is the most significant macOS-specific concern.

4. **`ghostty_app_new` thread safety:** Call only on the main thread (or a dedicated background thread with its own runloop). Do not call from a `@Observable` init that fires during view construction.

5. **Accessibility crash on Sonoma:** Known ghostty bug — if global keybinds exist and accessibility permission is revoked, it crashes. Since markjason uses no global keybinds, this is not a concern.

---

## Implementation Order

### Phase 1 (in order)

1. **Spike: Link xcframework** — Add SPM package, set bridging header, verify `ghostty_config_new()` compiles. No UI yet. 1-2 hours.
2. **GhosttyNSView skeleton** — CAMetalLayer backing, `setupSurface()`, `teardown()`. Render a blank terminal. 4-6 hours.
3. **Keyboard + mouse input** — Key translation table, `keyDown/Up`, mouse events, `NSTextInputClient`. Test with actual shell. 4-6 hours.
4. **ContentView integration** — Toggle state, HStack split, `TerminalPaneView` chrome, Cmd+\ shortcut. 2-3 hours.
5. **Sandbox testing** — Verify PTY spawning works. If it fails, implement non-sandboxed helper or flip the sandbox entitlement. 1-4 hours.
6. **Polish** — Resize handle, min/max widths, persistence of pane width (save to `AppSettings`), copy/paste.

### Phase 2 (in order)

1. `TerminalSession` model + `TerminalStore` ViewModel
2. `TerminalSessionListView` in sidebar
3. Multi-session view lifecycle (ZStack+opacity pattern)
4. Session persistence (UserDefaults save/load metadata, re-spawn on restore)
5. Status detection via OSC sequences (process exit codes, idle detection)
6. Badge system in sidebar row (`hasUnseenActivity` dot)
7. Rename inline (double-click session name in list)

---

## Anti-Scope (What This Is Not)

Per `NEXT_BIG_FEATURE.md`, the risk here is scope creep toward an IDE. Keep to:

- **One split pane, not detachable windows**
- **No vim/emacs keybindings modal** — ghostty handles its own keymap
- **No terminal themes UI** — read from `~/.config/ghostty/config` automatically (libghostty does this)
- **No integrated build system or task runner**
- **No terminal tab bar duplication** — session management lives in the left sidebar, not a second tab bar

The terminal is for "run a command alongside your file," not "live in the terminal."

---

## Open Questions

1. **libghostty-spm availability:** Confirm the exact GitHub URL and package structure before starting. If unavailable, use cmux's approach (git submodule + xcframework build script).

2. **Sandbox vs. helper process:** Decide early whether to drop the sandbox (pragmatic for current DMG distribution) or invest in an XPC helper. Dropping the sandbox is 1 hour vs. 1-2 days for a proper XPC helper.

3. **ghostty config reading:** libghostty reads `~/.config/ghostty/config` automatically for font/colors. Decide if markjason should respect this (likely yes — consistent with "use the user's existing ghostty setup") or override with its own theme (more cohesive but more work).

4. **Terminal in sidebar vs. full pane:** Phase 1 spec says "editor left, terminal right." Confirm this is still the desired layout vs. a bottom pane (more common in IDEs, more vertical space for terminal output).

---

*Plan authored: 2026-03-25*
*Research sources: Kytos blog (March 2026), libghostty Doxygen docs, cmux (manaflow-ai), ghostty-org/ghostty repo*
