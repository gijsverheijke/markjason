# Research: libghostty / Terminal Integration for markjason

Research date: 2026-03-25

This document evaluates whether markjason should embed a terminal, and if so, which stack is the best fit for a native macOS 14+ markdown/JSON editor that already mixes SwiftUI with long-lived AppKit views.

Short version:

- `libghostty-spm` is promising and the rendering stack is strong, but the package is very new and sits on top of an upstream embedding API that is still effectively "internal".
- `SwiftTerm` is materially more mature as a dependency for shipping a v1 terminal inside markjason.
- Building a terminal on top of raw PTY + `NSTextView` is not realistic unless the goal is a fake console, not a real terminal emulator.

---

## Executive Summary

If markjason wants the safest path to "an embedded terminal that actually works" in the next feature cycle, use **SwiftTerm** first.

If markjason wants the best long-term rendering quality and Ghostty compatibility, run a **parallel prototype** with `libghostty-spm`, but do not depend on it as an unowned external package without either:

1. vendoring/forking it, or
2. replacing it with a thin in-repo bridge over upstream Ghostty's C API.

Recommended decision:

- **Ship v1 with SwiftTerm** if priority is delivery confidence, stable PTY support, and lower integration risk.
- **Prototype Ghostty-based integration in a branch** if terminal quality is strategically important.
- **Do not build a custom emulator on `NSTextView`**.

---

## markjason Context

Relevant constraints from `AGENTS.md` and `MASTER_PLAN.md`:

- Deployment target is **macOS 14.0+**.
- markjason already uses **AppKit views bridged into SwiftUI** (`SyntaxTextView`, `MarkdownRenderedText`).
- The app is **performance-sensitive** and keeps document views alive in a `ZStack` for instant switching.
- Keyboard handling in the editor is protected and must not be broken:
  - `SyntaxTextView.performKeyEquivalent`
  - `CommandGroup(replacing: .textFormatting) { }`
- The app is dark-mode only and keyboard-first.

That means the right terminal integration shape is:

- an **AppKit-native terminal view**,
- hosted inside SwiftUI via `NSViewRepresentable`,
- with explicit focus/first-responder management,
- and with hidden/offscreen surfaces handled carefully so they do not keep rendering forever.

---

## 1. GhosttyKit / libghostty-spm Analysis

## 1.1 What `libghostty-spm` is

Repository analyzed: `Lakr233/libghostty-spm`

Current signals as of 2026-03-25:

- Repo created on **2026-03-12**
- Last push seen: **2026-03-23**
- License: **MIT**
- Stars: **6**
- Forks: **5**
- Version in README examples: `from: "0.1.0"`

Interpretation:

- This is not vaporware. It has source targets, examples, tests, a CI build pipeline, and a rebuild path from upstream Ghostty.
- It is also **very early**. The age of the repo matters more than the presence of examples.

## 1.2 Package structure

`Package.swift` exposes four products:

| Product | Purpose |
|---|---|
| `GhosttyKit` | Thin Swift target that re-exports the C module from the xcframework |
| `GhosttyTerminal` | Swift wrapper layer: AppKit/UIKit views, SwiftUI bridge, controller, input, display link |
| `GhosttyTheme` | Bundled terminal themes |
| `ShellCraftKit` | Sandboxed shell/session layer built on top of `GhosttyTerminal` |

Important detail: the **xcframework itself is not the Swift integration layer**. The Swift ergonomics live in source targets in the package.

## 1.3 What `GhosttyKit.xcframework` actually exposes

The downloaded xcframework contains:

- static library slices only
- `ghostty.h`
- `module.modulemap`
- no `.swiftmodule`
- no `.swiftinterface`
- no Objective-C classes

Available slices:

- `macos-arm64_x86_64`
- `ios-arm64`
- `ios-arm64_x86_64-simulator`
- `ios-arm64_x86_64-maccatalyst`

So the xcframework is a **C API package**, not a binary Swift framework.

`module.modulemap` is just:

```module.modulemap
module libghostty {
    umbrella header "ghostty.h"
    export *
}
```

And `Sources/GhosttyKit/GhosttyKit.swift` is just:

```swift
@_exported import libghostty
```

### What that means in practice

From Swift:

- you get imported C types like `ghostty_app_t`, `ghostty_surface_t`, `ghostty_surface_config_s`
- you call C functions directly

From Objective-C:

- you can consume the raw C header/module
- but you do **not** get Objective-C objects, delegates, or Cocoa wrappers from the xcframework itself

### API surface categories in `ghostty.h`

The public C surface is enough to embed a real terminal:

**Runtime / app lifecycle**
- `ghostty_init`
- `ghostty_app_new`
- `ghostty_app_free`
- `ghostty_app_tick`
- `ghostty_app_update_config`
- `ghostty_app_set_color_scheme`

**Configuration**
- `ghostty_config_new`
- `ghostty_config_load_file`
- `ghostty_config_load_default_files`
- `ghostty_config_finalize`
- `ghostty_config_get`
- diagnostics accessors

**Surface lifecycle**
- `ghostty_surface_config_new`
- `ghostty_surface_new`
- `ghostty_surface_free`
- `ghostty_surface_update_config`
- `ghostty_surface_set_size`
- `ghostty_surface_set_content_scale`
- `ghostty_surface_set_focus`
- `ghostty_surface_set_occlusion`
- `ghostty_surface_set_color_scheme`
- `ghostty_surface_size`

**Input**
- `ghostty_surface_key`
- `ghostty_surface_key_is_binding`
- `ghostty_surface_text`
- `ghostty_surface_preedit`
- `ghostty_surface_mouse_button`
- `ghostty_surface_mouse_pos`
- `ghostty_surface_mouse_scroll`
- `ghostty_surface_mouse_pressure`
- `ghostty_surface_ime_point`

**Rendering**
- `ghostty_surface_refresh`
- `ghostty_surface_draw`

**Selection / text access**
- `ghostty_surface_has_selection`
- `ghostty_surface_read_selection`
- `ghostty_surface_read_text`
- `ghostty_surface_free_text`

**Actions**
- `ghostty_surface_binding_action`
- split and close APIs

**Apple-specific helpers**
- `ghostty_surface_set_display_id`
- `ghostty_surface_quicklook_font`
- `ghostty_surface_quicklook_word`

**Inspector**
- `ghostty_surface_inspector`
- `ghostty_inspector_*`

### Important package-specific additions

`libghostty-spm` carries a patch that adds a host-managed transport mode:

- `GHOSTTY_SURFACE_IO_BACKEND_EXEC`
- `GHOSTTY_SURFACE_IO_BACKEND_HOST_MANAGED`
- `ghostty_surface_write_buffer`
- `ghostty_surface_process_exit`

That is useful because it allows the host app to own the PTY/SSH transport and feed bytes into Ghostty, rather than forcing Ghostty to spawn the child process itself.

This is a real strength of the package.

## 1.4 What the Swift wrapper layer (`GhosttyTerminal`) adds

This is the part that makes the package interesting for app integration.

Key types:

| Type | Role |
|---|---|
| `TerminalController` | owns `ghostty_app_t`, config resolution, color scheme updates |
| `AppTerminalView` / `TerminalView` | `NSView` backed by `CAMetalLayer` |
| `TerminalSurfaceCoordinator` | surface lifecycle, metrics sync, display-link driven rendering |
| `TerminalSurfaceView` | SwiftUI wrapper for macOS 14+ |
| `TerminalViewState` | `@Observable` SwiftUI-facing state |
| `InMemoryTerminalSession` | host-managed byte transport |
| `TerminalSurfaceOptions` | backend, font size, cwd, surface context |

Notable implementation details:

- AppKit rendering uses a **plain `CAMetalLayer`**, not `MTKView`.
- `viewDidMoveToWindow()` creates/frees surfaces and starts/stops the display link.
- `layout`, `setFrameSize`, and backing-scale changes call back into `ghostty_surface_set_size`.
- Keyboard handling is custom AppKit event translation, including IME.

This is exactly the kind of integration markjason would want structurally.

## 1.5 How Ghostty itself uses `GhosttyKit` in its macOS app

Upstream repo analyzed: `ghostty-org/ghostty`

Important point: upstream Ghostty does **not** use `libghostty-spm`'s `GhosttyTerminal` layer. It uses `GhosttyKit` directly and builds its own Swift-side integration.

Main pieces:

### Global app wrapper

`macos/Sources/Ghostty/Ghostty.App.swift`

- owns global `ghostty_app_t`
- creates runtime callbacks for:
  - wakeups
  - actions
  - clipboard reads/writes
  - close-surface callbacks
- calls `ghostty_app_new`
- calls `ghostty_app_tick`
- updates config and focus state

### Surface wrapper

`macos/Sources/Ghostty/Ghostty.Surface.swift`

- wraps `ghostty_surface_t`
- provides Swift methods like:
  - `sendText`
  - `sendKeyEvent`
  - `sendMouseButton`
  - `perform(action:)`

### AppKit surface view

`macos/Sources/Ghostty/Surface View/SurfaceView_AppKit.swift`

This is the real integration work:

- subclasses `NSView`
- creates/frees `ghostty_surface_t`
- forwards AppKit keyboard, mouse, IME, pasteboard, accessibility, drag/drop, focus, and resize events
- reads terminal text for accessibility and selection
- maintains view-local state like title, pwd, health, hover URL, search state, bell state, and readonly state

### Practical conclusion from upstream

The upstream architecture proves the C API is powerful enough for a production macOS terminal, but it also proves something else:

**the embedding API still expects substantial host-side integration work.**

That aligns with the comment at the top of `ghostty.h`, which effectively says the API is not yet positioned as a polished general-purpose embedding layer.

## 1.6 Minimum viable integration to get terminal rendering in an `NSView`

There are really two MVPs:

### MVP A: Use `GhosttyTerminal` from `libghostty-spm`

This is the true shortest path.

```swift
import AppKit
import GhosttyTerminal

final class TerminalHostViewController: NSViewController {
    private let terminalView = TerminalView(frame: .zero)
    private let controller = TerminalController {
        $0.withBackgroundOpacity(0)
        $0.withFontSize(13)
    }

    override func loadView() {
        view = NSView()
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        terminalView.controller = controller
        terminalView.configuration = TerminalSurfaceOptions(
            backend: .exec,
            workingDirectory: NSHomeDirectory(),
            context: .window
        )

        terminalView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(terminalView)

        NSLayoutConstraint.activate([
            terminalView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            terminalView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            terminalView.topAnchor.constraint(equalTo: view.topAnchor),
            terminalView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        view.window?.makeFirstResponder(terminalView)
    }
}
```

What this gives you:

- an AppKit view
- GPU rendering through Ghostty
- local exec backend, or host-managed backend if you provide `InMemoryTerminalSession`

### MVP B: Use raw `GhosttyKit` directly

This is the minimum raw stack:

1. call `ghostty_init`
2. build `ghostty_config_t`
3. create `ghostty_app_t`
4. subclass `NSView`
5. attach a `CAMetalLayer`
6. create `ghostty_surface_t` with:
   - `platform_tag = GHOSTTY_PLATFORM_MACOS`
   - `platform.macos.nsview = self`
7. on resize:
   - `ghostty_surface_set_content_scale`
   - `ghostty_surface_set_size`
8. on each frame:
   - `ghostty_app_tick`
   - `ghostty_surface_refresh`
   - `ghostty_surface_draw`
9. forward focus, keyboard, mouse, IME, appearance changes, and clipboard callbacks

That raw path is viable, but it is not a small amount of code.

## 1.7 Maturity assessment

### What is good

- The package is thoughtfully structured.
- The wrapper is source-based, so you can inspect and patch it.
- Host-managed I/O is a meaningful addition for real apps.
- Build scripts are serious: rebuild from upstream Ghostty, merge xcframework slices, test package.
- The GitHub Actions pipeline auto-resolves current upstream Ghostty refs and rebuilds.

### What is risky

- The repo is extremely new.
- It is **not official Ghostty packaging**.
- It carries local patches against upstream Ghostty.
- Upstream embedding API is still not stabilized as a consumer SDK.
- markjason would be depending on a third-party wrapper for a performance-critical feature.

### Bottom line

`libghostty-spm` is a strong prototype dependency, but still a weak production dependency unless markjason is willing to own the integration via vendoring/forking.

---

## 2. Terminal Alternatives Research

## 2.1 SwiftTerm

Repository analyzed: `migueldeicaza/SwiftTerm`

Current signals as of 2026-03-25:

- Created in 2019
- MIT license
- Stars: **1429**
- Used by real apps, including:
  - Secure Shellfish
  - La Terminal
  - CodeEdit

### What it offers

- VT100 / xterm emulator in pure Swift
- AppKit `NSView` terminal view
- UIKit terminal view
- headless engine
- selection, search, hyperlinks
- ANSI/256/truecolor
- image protocols: sixel, imgcat, kitty graphics
- local process support
- optional Metal renderer on Apple platforms

### PTY story

This is where SwiftTerm is materially stronger for markjason than `libghostty-spm` today:

- it already includes `LocalProcess`
- it already includes `LocalProcessTerminalView`
- it already wires terminal view <-> PTY <-> shell

Its local-process implementation uses:

- `openpty` / `login_tty`
- or `forkpty`
- `DispatchIO` for reads/writes
- process exit monitoring
- `ioctl(TIOCSWINSZ)` for resize

### Integration shape

For markjason, the easiest path is:

- embed `LocalProcessTerminalView` or `TerminalView`
- wrap it in `NSViewRepresentable`
- optionally own PTY/session management yourself if you want tab/session control separate from the view

### Downsides

- Rendering quality is not the same strategic bet as Ghostty.
- The API surface is older and broader, which means some rough edges.
- Command-key behavior and app-command interplay still need testing in markjason.

## 2.2 Raw PTY + `NSTextView`

This is only attractive if the goal is "show command output in a styled text view", not "embed a real terminal".

### What you get

- complete control over theming and text layout
- easy integration with markjason's existing editor patterns

### What you do not get for free

- terminal emulation
- alternate screen buffer
- cursor addressing
- ANSI parser
- bracketed paste
- mouse reporting
- IME correctness
- hyperlink protocols
- shell prompt integration
- terminal graphics
- scrollback semantics matching real terminals

### Bottom line

Raw PTY + `NSTextView` is only reasonable for:

- a fake console,
- a read-only command runner,
- or an output pane that explicitly does **not** claim to be a terminal.

It is not a sane route for a real embedded terminal feature.

## 2.3 Other Swift terminal options

### TermKit

Repository analyzed: `migueldeicaza/TermKit`

- MIT
- mature project
- but it is a **console UI toolkit**, not an embeddable AppKit terminal surface

Useful as prior art, not as markjason's embedded terminal dependency.

### Other Ghostty-based Swift apps

Examples found:

- `manaflow-ai/cmux`
- `eriklangille/clauntty`
- `blaine/fantastty`

These are useful as architecture references, but not reusable terminal libraries.

What they demonstrate:

- there is real appetite for building native Swift apps on top of Ghostty rendering
- serious apps are already doing this
- most of them still own significant app-side integration logic

### Web-based alternatives

Not Swift-native, but worth mentioning as a boundary:

- `xterm.js` inside `WKWebView`

This would be easier than writing an emulator, but it works against markjason's "native, fast, minimal" positioning and adds a web runtime into a performance-sensitive macOS editor.

Not recommended.

## 2.4 Comparison table

| Approach | Rendering quality | PTY support | Maturity | License | SwiftUI/AppKit fit | Integration effort | Risk |
|---|---|---|---|---|---|---|---|
| `libghostty-spm` | Excellent | Good (`.exec` + host-managed) | Low | MIT | Good | Medium for MVP, Hard for production | High dependency risk |
| Raw upstream Ghostty C API | Excellent | Good, but host owns more | Medium as a codebase, low as an SDK | MIT | Good | Hard | High implementation risk |
| `SwiftTerm` | Good to very good | Excellent | High | MIT | Good | Medium | Medium-low |
| PTY + `NSTextView` | Poor as a real terminal | PTY only, no emulator | N/A | N/A | Excellent structurally | Very Hard / open-ended | Very high |
| `WKWebView` + web terminal | Good | Usually host-managed | High | varies | Fair | Medium | Medium-high product mismatch |

---

## 3. PTY Management in Swift

## 3.1 Which PTY API to use

### `forkpty`

Best when you want the shortest path.

Pros:

- one call for PTY allocation + fork + controlling TTY setup
- least boilerplate

Cons:

- less flexible than split allocation/setup

Recommended for:

- v1 local-shell implementation on macOS

### `openpty` + `login_tty`

Best when you want explicit control.

Pros:

- more explicit lifecycle
- easier if you want to inspect both ends or do extra child setup

Cons:

- more boilerplate

Recommended for:

- production session managers that want clear child/parent behavior

### `posix_openpt` + `grantpt` + `unlockpt` + `ptsname_r`

Most POSIX-shaped, most plumbing.

Pros:

- standards-aligned

Cons:

- more steps
- not better than `openpty` on macOS for this use case

Recommended for:

- not much, unless you specifically want the explicit POSIX sequence

## 3.2 Recommended markjason PTY pattern

For markjason on macOS:

- use **`forkpty` for the first implementation**
- keep the PTY/session manager **separate from the terminal view**
- make the terminal renderer replaceable

That separation matters. The model should be:

```text
PTYSession (transport/process lifecycle)
    <- bytes -> TerminalRendererView
```

not:

```text
TerminalView owns everything forever
```

Why:

- easier tab/session persistence
- easier hidden-tab throttling
- easier future renderer swap (`SwiftTerm` now, Ghostty later)

## 3.3 Minimal Swift PTY example

This is the shape markjason should use, regardless of renderer:

```swift
import Foundation
import Darwin

final class PTYSession {
    private(set) var pid: pid_t = 0
    private(set) var masterFD: Int32 = -1

    private var readSource: DispatchSourceRead?
    private var processSource: DispatchSourceProcess?

    var onData: @Sendable (Data) -> Void = { _ in }
    var onExit: @Sendable (Int32) -> Void = { _ in }

    func start(shell: String = "/bin/zsh", cwd: String? = nil) throws {
        var size = winsize(ws_row: 24, ws_col: 80, ws_xpixel: 0, ws_ypixel: 0)
        var fd: Int32 = -1

        let child = forkpty(&fd, nil, nil, &size)
        guard child >= 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }

        if child == 0 {
            if let cwd { chdir(cwd) }
            setenv("TERM", "xterm-256color", 1)
            setenv("COLORTERM", "truecolor", 1)
            setenv("TERM_PROGRAM", "markjason", 1)
            execl(shell, "-zsh", nil)
            _exit(127)
        }

        pid = child
        masterFD = fd

        let read = DispatchSource.makeReadSource(fileDescriptor: fd, queue: .global(qos: .userInitiated))
        read.setEventHandler { [weak self] in
            guard let self else { return }
            var buffer = [UInt8](repeating: 0, count: 64 * 1024)
            let count = Darwin.read(fd, &buffer, buffer.count)
            if count > 0 {
                self.onData(Data(buffer.prefix(count)))
            }
        }
        read.setCancelHandler {
            close(fd)
        }
        read.resume()
        readSource = read

        let proc = DispatchSource.makeProcessSource(identifier: child, eventMask: .exit, queue: .main)
        proc.setEventHandler { [weak self] in
            guard let self else { return }
            var status: Int32 = 0
            waitpid(child, &status, WNOHANG)
            self.onExit(status)
        }
        proc.resume()
        processSource = proc
    }

    func write(_ data: Data) {
        data.withUnsafeBytes { buffer in
            _ = Darwin.write(masterFD, buffer.baseAddress, buffer.count)
        }
    }

    func resize(cols: UInt16, rows: UInt16, width: UInt16 = 0, height: UInt16 = 0) {
        var size = winsize(ws_row: rows, ws_col: cols, ws_xpixel: width, ws_ypixel: height)
        ioctl(masterFD, TIOCSWINSZ, &size)
    }

    func terminate() {
        if pid > 0 { kill(pid, SIGHUP) }
        readSource?.cancel()
        processSource?.cancel()
    }
}
```

Notes:

- If markjason later uses Ghostty host-managed I/O, `onData` feeds `InMemoryTerminalSession.receive(_:)`.
- If markjason uses SwiftTerm, `onData` feeds the terminal view/engine.

## 3.4 Shell spawning details

For a good local shell experience, set:

- `TERM`
- `COLORTERM=truecolor`
- `TERM_PROGRAM=markjason`
- optionally `TERM_PROGRAM_VERSION`

### TERM choice

If using Ghostty rendering:

- ideal: `TERM=xterm-ghostty`
- but only if markjason bundles or installs matching terminfo

If not bundling Ghostty terminfo yet:

- use `TERM=xterm-256color`

That is the safer default.

Ghostty itself defaults `term` to `xterm-ghostty` and uses shell-integration features to fall back more safely when remote terminfo is missing.

### Login shell vs interactive shell

Options:

- exec `/bin/zsh -l`
- or exec `zsh` with argv[0] set to `-zsh`

For a user-facing embedded terminal, use the user's normal shell behavior, not a stripped-down non-login process.

## 3.5 Session lifecycle management

markjason should model each terminal tab/pane as:

- stable session id
- PTY master fd
- child pid
- renderer attachment state
- current cwd if detectable
- title if supported
- scrollback snapshot if desired

Lifecycle recommendations:

### Start

- create PTY
- spawn shell/process
- attach renderer
- send initial resize after the view reports real metrics

### While running

- stream bytes off main thread
- debounce UI work if renderer does not already do it
- propagate resize on every column/row change

### Hide / switch tabs

- keep the PTY alive
- **do not necessarily keep the renderer fully active**
- if using Ghostty, pause or occlude hidden surfaces
- if using SwiftTerm, at least avoid unnecessary redraws

### Close

- send `SIGHUP` or `SIGTERM`
- cancel read source
- wait for exit
- close fd exactly once

### Crash-proofing

- treat `read == 0` as EOF
- guard against double-close and double-cancel
- do not rely on view deinit as your session owner

## 3.6 How existing Swift terminal apps handle this

### SwiftTerm

SwiftTerm's `LocalProcess` is the cleanest reference for a local PTY stack in Swift:

- owns PTY fd + child pid
- uses `DispatchIO`
- monitors exit
- exposes send/receive callbacks
- updates window size from terminal metrics

This is close to what markjason should do if it does not use SwiftTerm's built-in local-process view directly.

### cmux

`cmux` is a useful Ghostty-based macOS reference for application-level concerns:

- uses libghostty for rendering
- reads Ghostty config/themes
- stores layout and best-effort scrollback for restore
- explicitly does **not** promise full live process restore

That is the correct mental model for markjason too: terminal process state is not trivially serializable. Persist layout and optional scrollback, not "resume vim exactly where it was" unless you build around `tmux`/`zellij`/`dtach`/`rtach`.

### Clauntty

`clauntty` is useful as a host-managed Ghostty example:

- Ghostty for rendering
- SSH/rtach transport owned by the app
- no local PTY because iOS

It validates the architecture where the host owns transport and Ghostty only renders/parses terminal state.

---

## 4. Integration Considerations for markjason

## 4.1 macOS 14+ compatibility

This is favorable:

- markjason target: macOS 14+
- `libghostty-spm` package platform: macOS 13+
- `TerminalSurfaceView` SwiftUI wrapper: macOS 14+
- SwiftTerm package platform: macOS 13+

So both primary candidates fit without raising the deployment target.

## 4.2 SwiftUI hosting of AppKit terminal views

markjason already has the right pattern:

- `SyntaxTextView: NSViewRepresentable`
- long-lived AppKit view
- update-in-place semantics

The terminal should follow the same shape:

```swift
struct EmbeddedTerminalView: NSViewRepresentable {
    let session: TerminalSessionModel

    func makeNSView(context: Context) -> NSView {
        context.coordinator.makeTerminalView(session: session)
    }

    func updateNSView(_ view: NSView, context: Context) {
        context.coordinator.update(view: view, session: session)
    }
}
```

Important markjason-specific rule:

- keep **stable view identity**
- do not rebuild the terminal view on every resize/theme/session-state tick

This is the same category of mistake as the protected `reloadToken` bug in the editor.

## 4.3 Metal rendering inside a SwiftUI app

Ghostty's AppKit wrapper uses:

- `CAMetalLayer`
- one display-link-driven render loop per attached view
- IOSurface-backed rendering internally

This is not inherently a problem inside SwiftUI. The real issues are:

### Issue 1: Hidden surfaces

markjason currently keeps document views alive in a `ZStack` and toggles opacity.

That is good for text editors.
It is **not automatically good for terminals**.

If a hidden terminal surface stays attached and keeps rendering:

- it still consumes GPU time
- it still allocates IOSurface and layer resources
- it may still respond to session output

Recommendation:

- keep the **session** alive
- allow the **renderer** to sleep when hidden

For Ghostty:

- explicitly stop display link or mark the surface occluded when not visible

For SwiftTerm:

- still avoid needless redraws for hidden panes

### Issue 2: Many live terminals

One visible terminal is cheap enough.
Many live hidden terminals are not.

Recommendation:

- visible terminal pane: live render
- hidden tabs: keep PTY, drop or pause heavy view resources
- restore terminal view on selection

## 4.4 Keyboard input handling and protected shortcuts

This is the biggest markjason-specific integration concern.

Current protected behavior:

- markdown formatting shortcuts live in `SyntaxTextView.performKeyEquivalent`
- app-level format menu suppression prevents macOS from swallowing them

A terminal view introduces another first-responder domain.

### Risk

If the terminal is first responder:

- command-key events may go to terminal handling instead of markjason global commands

This is not automatically wrong. It just needs to be an explicit policy.

### Recommended policy

When terminal is focused:

- terminal-local input should win
- app-global commands should still work only if markjason intentionally reserves them

Examples:

- `Cmd+B/I/K` should probably stay terminal input when terminal is focused
- `Cmd+W` may need to remain an app-level close-tab/close-pane shortcut
- `Cmd+Shift+P`, search overlay, or tab switching should be decided deliberately

Do not try to make the terminal share the editor's shortcut handler. They are separate first-responder systems.

## 4.5 Working directory and file awareness

markjason is file-centric. A useful integrated terminal should be file-aware:

- default cwd = selected file's parent directory
- "Open terminal here" from sidebar/folder/document context
- optional sync-to-current-document-directory action

Do not over-couple this automatically on every tab switch. Users hate terminals that silently `cd` behind their back.

Good behavior:

- session starts in a chosen directory
- user can explicitly "reveal/open terminal here"
- cwd detection can update UI metadata, but should not force process changes

## 4.6 Performance and memory

For markjason specifically:

### What embedding a terminal adds

- a continuous output stream
- its own scrollback buffer
- another event-heavy AppKit view
- possibly a GPU render loop

### What to watch

- hidden surfaces still rendering
- large scrollback snapshots in memory
- repeated view destruction/recreation
- keyboard focus bugs between editor and terminal
- layout feedback loops when the terminal reports new cell metrics

### Practical guardrails

- cap scrollback
- do not keep unlimited terminal views alive
- separate session lifetime from view lifetime
- profile with 1, 5, and 10 live sessions
- test fast-output cases (`yes`, `cargo build`, `npm install`, long AI agent logs)

## 4.7 Sandboxing and filesystem access

If markjason is unsandboxed, local PTY is straightforward.

If markjason is sandboxed now or later:

- child shells inherit sandbox restrictions
- they will not magically gain broad filesystem access
- security-scoped bookmarks and user-selected file permissions matter

This is where Ghostty's host-managed backend is strategically attractive: it decouples rendering from how the process/session is hosted.

---

## 5. Recommendation

## 5.1 Recommended approach for markjason

### Recommendation: Ship v1 with SwiftTerm

Why:

1. **Maturity**: it is a much more proven dependency than `libghostty-spm`.
2. **PTY story**: local shell support is already solved.
3. **Integration speed**: markjason can get to a functional terminal pane faster.
4. **Risk profile**: lower dependency risk for a new feature in a productivity app.
5. **Future flexibility**: if markjason keeps PTY/session ownership separate, it can later swap the renderer.

This is the best choice if the product goal is:

- "add a terminal feature that users can rely on"

not:

- "bet the feature on the newest rendering stack immediately"

## 5.2 Secondary recommendation: prototype Ghostty in parallel

Ghostty is worth prototyping because:

- it is the best-looking native rendering option
- it aligns with markjason's "fast native Mac app" positioning
- host-managed I/O is a very good architectural match

But the production recommendation is:

- **do not consume `libghostty-spm` as a black-box dependency and hope it stays stable**

If markjason chooses the Ghostty route, the more serious version is:

- vendor/fork `libghostty-spm`, or
- build a thin in-repo wrapper directly over upstream Ghostty's C API

That lowers dependency risk by making the integration owned.

## 5.3 Not recommended

### Raw `NSTextView` terminal emulator

Not recommended because the complexity is wildly disproportionate to the feature value.

### Full custom raw Ghostty integration for v1

Possible, but only recommended if:

- terminal quality is a flagship differentiator, and
- markjason is willing to invest in infrastructure rather than feature speed

## 5.4 Complexity estimates

| Approach | Complexity | Why |
|---|---|---|
| SwiftTerm embedded terminal | Medium | Most pieces already exist; real work is UI/focus/session polish |
| `libghostty-spm` via `GhosttyTerminal` | Medium for spike, Hard for production | Easy MVP, harder dependency ownership and long-term maintenance |
| Raw upstream Ghostty C API bridge | Hard | You own AppKit event forwarding, lifecycle, callbacks, and maintenance |
| PTY + `NSTextView` custom emulator | Very Hard | You are effectively writing a terminal emulator |

## 5.5 Key risks by approach

### SwiftTerm

- renderer quality may feel less premium than Ghostty
- app-command vs terminal-command interactions still need careful testing
- optional Metal path needs profiling before enabling by default

### `libghostty-spm`

- package immaturity
- local patches against upstream Ghostty
- upstream embedding API instability
- offscreen render management is your responsibility

### Raw Ghostty C API

- implementation time
- maintenance burden
- input/IME/accessibility correctness work

### Raw `NSTextView`

- terminal correctness risk is near-total

---

## 6. Suggested Implementation Plan

If markjason follows the recommended path:

### Phase 1: SwiftTerm spike

- embed one terminal pane in AppKit/SwiftUI
- session starts in selected document's folder
- test focus, resizing, copy/paste, and tab switching

### Phase 2: Session ownership cleanup

- move PTY/session lifecycle into a dedicated model/service
- keep renderer swappable
- add hidden-tab throttling policy

### Phase 3: Product polish

- keyboard policy
- terminal theme matching markjason
- open terminal here / reveal file in terminal
- scrollback limits and persistence policy

### Parallel spike: Ghostty branch

- prove `GhosttyTerminal` can live inside markjason without performance regressions
- measure hidden-surface GPU cost
- evaluate command-key conflicts
- decide whether the package is good enough to vendor

---

## 7. Sources

### markjason local sources

- `AGENTS.md`
- `MASTER_PLAN.md`
- `markjason/Views/Editor/SyntaxTextView.swift`
- `markjason/App/ContentView.swift`

### Ghostty / libghostty-spm

- `https://github.com/Lakr233/libghostty-spm`
- `https://raw.githubusercontent.com/Lakr233/libghostty-spm/main/README.md`
- `https://raw.githubusercontent.com/Lakr233/libghostty-spm/main/Package.swift`
- `https://raw.githubusercontent.com/Lakr233/libghostty-spm/main/Sources/GhosttyTerminal/Controller/TerminalController.swift`
- `https://raw.githubusercontent.com/Lakr233/libghostty-spm/main/Sources/GhosttyTerminal/Controller/TerminalController+Surface.swift`
- `https://raw.githubusercontent.com/Lakr233/libghostty-spm/main/Sources/GhosttyTerminal/Platform/AppKit/AppTerminalView.swift`
- `https://raw.githubusercontent.com/Lakr233/libghostty-spm/main/Sources/GhosttyTerminal/Platform/AppKit/AppTerminalView+Lifecycle.swift`
- `https://raw.githubusercontent.com/Lakr233/libghostty-spm/main/Sources/GhosttyTerminal/Platform/AppKit/TerminalKeyEventHandler@AppKit.swift`
- `https://raw.githubusercontent.com/Lakr233/libghostty-spm/main/Sources/GhosttyTerminal/Surface/TerminalSurfaceCoordinator.swift`
- `https://raw.githubusercontent.com/Lakr233/libghostty-spm/main/Patches/ghostty/0002-host-managed-io.patch`
- `https://raw.githubusercontent.com/Lakr233/libghostty-spm/main/Script/build-ghostty.sh`

### Upstream Ghostty

- `https://github.com/ghostty-org/ghostty`
- `https://raw.githubusercontent.com/ghostty-org/ghostty/main/macos/Sources/Ghostty/Ghostty.App.swift`
- `https://raw.githubusercontent.com/ghostty-org/ghostty/main/macos/Sources/Ghostty/Ghostty.Surface.swift`
- `https://raw.githubusercontent.com/ghostty-org/ghostty/main/macos/Sources/Ghostty/Surface%20View/SurfaceView_AppKit.swift`
- `https://raw.githubusercontent.com/ghostty-org/ghostty/main/src/config/Config.zig`

### SwiftTerm

- `https://github.com/migueldeicaza/SwiftTerm`
- `https://raw.githubusercontent.com/migueldeicaza/SwiftTerm/main/README.md`
- `https://raw.githubusercontent.com/migueldeicaza/SwiftTerm/main/Sources/SwiftTerm/LocalProcess.swift`
- `https://raw.githubusercontent.com/migueldeicaza/SwiftTerm/main/Sources/SwiftTerm/Mac/MacLocalTerminalView.swift`
- `https://raw.githubusercontent.com/migueldeicaza/SwiftTerm/main/Sources/SwiftTerm/Mac/MacTerminalView.swift`

### Example apps / prior art

- `https://github.com/manaflow-ai/cmux`
- `https://raw.githubusercontent.com/manaflow-ai/cmux/main/README.md`
- `https://raw.githubusercontent.com/manaflow-ai/cmux/main/docs/ghostty-fork.md`
- `https://raw.githubusercontent.com/manaflow-ai/cmux/main/Sources/GhosttyTerminalView.swift`
- `https://raw.githubusercontent.com/manaflow-ai/cmux/main/Sources/SessionPersistence.swift`
- `https://github.com/eriklangille/clauntty`
- `https://raw.githubusercontent.com/eriklangille/clauntty/main/README.md`

### PTY manpages

- local `man 3 forkpty`
- local `man 3 openpty`
- local `man 3 posix_openpt`
- local `man 4 pty`
