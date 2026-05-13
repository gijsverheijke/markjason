import AppKit
import SwiftUI
import os.log

private let logger = Logger(subsystem: "sh.markjason", category: "AppDelegate")

class AppDelegate: NSObject, NSApplicationDelegate {
    /// URLs that were requested to open before the app finished launching
    private var pendingURLsFromLaunch: [URL] = []

    func applicationWillFinishLaunching(_ notification: Notification) {
        logger.info("🚀 applicationWillFinishLaunching")
        // Configure window appearance as early as possible to prevent grey title bar
        configureMainWindow()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        logger.info("🚀 applicationDidFinishLaunching")

        // Process any URLs that were queued during launch
        if !pendingURLsFromLaunch.isEmpty {
            logger.info("📂 Processing \(self.pendingURLsFromLaunch.count) pending URLs from launch")
            let urls = pendingURLsFromLaunch
            pendingURLsFromLaunch = []
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                self.openFilesWhenReady(urls: urls)
            }
        }
        let arguments = ProcessInfo.processInfo.arguments
        let isUITest = arguments.contains("--ui-test")

        // Configure main window appearance and size (also called in willFinishLaunching,
        // but window may not exist yet, so we retry here)
        configureMainWindow()

        // Check if this is first launch
        if !isUITest && !UserDefaults.standard.bool(forKey: "hasLaunchedBefore") {
            UserDefaults.standard.set(true, forKey: "hasLaunchedBefore")
            // Show default app prompt after a short delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                self.showDefaultAppPrompt()
            }
        }

        // UI-test hook: open a file on launch
        if let openURL = launchOpenURL(from: arguments) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                NotificationCenter.default.post(name: .openDocument, object: openURL)
            }
        }
    }

    private func configureMainWindow() {
        guard let window = NSApp.windows.first(where: { $0.isVisible || $0.canBecomeMain }) else {
            // Retry if window not ready yet
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                self.configureMainWindow()
            }
            return
        }

        ensureWindowAppearance(window)
    }

    /// Ensures the window has the correct dark appearance configuration.
    /// Safe to call multiple times - idempotent operation.
    private func ensureWindowAppearance(_ window: NSWindow) {
        // Dark appearance
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = .black

        // Transparent title bar with standard controls
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .visible
        window.styleMask.insert(.fullSizeContentView)
        window.isMovableByWindowBackground = true  // Easier window dragging
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }
    
    func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool {
        // Prevent creating new windows - we handle file opening as tabs
        return false
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        logger.info("📥 application(open:) called with \(urls.count) urls: \(urls.map { $0.path })")
        handleOpen(urls: urls, source: "openURLs")
    }

    private func handleOpen(urls: [URL], source: String) {
        let urlsToOpen = urls.filter { isSupportedFileURL($0) }

        guard !urlsToOpen.isEmpty else {
            logger.info("⚠️ No supported files to open from \(source)")
            return
        }

        if NSApp.windows.isEmpty {
            logger.info("⏳ App still launching, queueing \(urlsToOpen.count) URLs from \(source)")
            pendingURLsFromLaunch.append(contentsOf: urlsToOpen)
            return
        }

        logger.info("📤 Opening \(urlsToOpen.count) files from \(source)")
        openFilesWhenReady(urls: urlsToOpen)
    }

    private func isSupportedFileURL(_ url: URL) -> Bool {
        guard url.isFileURL else {
            logger.info("⚠️ Ignoring non-file URL: \(url.absoluteString)")
            return false
        }

        let ext = url.pathExtension.lowercased()
        let filename = url.lastPathComponent.lowercased()

        if ext == "md" || ext == "markdown" || ext == "json" || ext == "env" {
            logger.info("✅ Accepted file: \(url.path)")
            return true
        }

        if DocumentType.isEnvFilename(filename) {
            logger.info("✅ Accepted env-style file: \(url.path)")
            return true
        }

        logger.info("❌ Rejected file (unsupported extension '\(ext)'): \(url.path)")
        return false
    }

    /// Opens files once the main window is ready, with retries for app launch scenarios
    private func openFilesWhenReady(urls: [URL], attempts: Int = 0) {
        logger.info("🔄 openFilesWhenReady attempt \(attempts) for \(urls.count) files")

        // Find the main window
        if let window = NSApp.windows.first(where: { $0.isVisible || $0.canBecomeMain }) {
            logger.info("✅ Found window: \(window.title), isVisible=\(window.isVisible), canBecomeMain=\(window.canBecomeMain)")
            // Ensure window appearance is configured (handles race conditions when opening from Finder)
            ensureWindowAppearance(window)
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)

            // Post notifications for each file
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                for url in urls {
                    logger.info("📨 Posting .openDocument notification for: \(url.path)")
                    NotificationCenter.default.post(name: .openDocument, object: url)
                }
            }
        } else if attempts < 20 {
            // Window not ready yet - retry (happens during app launch)
            logger.info("⏳ Window not ready, retrying in 0.1s (attempt \(attempts))")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [self] in
                openFilesWhenReady(urls: urls, attempts: attempts + 1)
            }
        } else {
            logger.error("❌ Failed to find window after 20 attempts!")
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            // Reopen the main window if it was closed
            for window in NSApp.windows {
                if !window.isVisible {
                    window.makeKeyAndOrderFront(self)
                    return false
                }
            }
        }
        return true
    }

    private func showDefaultAppPrompt() {
        guard let window = NSApp.keyWindow else { return }

        let alert = NSAlert()
        alert.messageText = "Set markjason as Default"
        alert.informativeText = "Would you like to set markjason as your default app for opening Markdown, JSON, and Env files?"
        alert.addButton(withTitle: "Set as Default")
        alert.addButton(withTitle: "Not Now")
        alert.alertStyle = .informational

        alert.beginSheetModal(for: window) { response in
            if response == .alertFirstButtonReturn {
                DefaultAppService.shared.setAsDefaultApp()
            }
        }
    }

    private func launchOpenURL(from arguments: [String]) -> URL? {
        guard let openIndex = arguments.firstIndex(of: "--open-file"),
              openIndex + 1 < arguments.count else {
            return nil
        }
        let path = arguments[openIndex + 1]
        let url = URL(fileURLWithPath: path)
        let ext = url.pathExtension.lowercased()
        let filename = url.lastPathComponent.lowercased()
        guard ext == "md" || ext == "markdown" || ext == "json" || ext == "env" || DocumentType.isEnvFilename(filename) else {
            return nil
        }
        return url
    }
}
