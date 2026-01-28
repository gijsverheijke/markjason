import AppKit
import SwiftUI

class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        let arguments = ProcessInfo.processInfo.arguments
        let isUITest = arguments.contains("--ui-test")

        // Configure main window appearance and size
        DispatchQueue.main.async {
            self.configureMainWindow()
        }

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

        // Dark appearance
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = .black

        // Transparent title bar with standard controls
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .visible
        window.styleMask.insert(.fullSizeContentView)
        window.isMovableByWindowBackground = true  // Easier window dragging

        // Maximize to fill screen
        if let screen = window.screen ?? NSScreen.main {
            window.setFrame(screen.visibleFrame, display: true, animate: false)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }

    func application(_ sender: NSApplication, openFiles filenames: [String]) {
        for filename in filenames {
            let url = URL(fileURLWithPath: filename)
            let ext = url.pathExtension.lowercased()

            // Only open supported file types
            if ext == "md" || ext == "markdown" || ext == "json" {
                // Post notification to open the document
                NotificationCenter.default.post(name: .openDocument, object: url)
            }
        }

        NSApp.reply(toOpenOrPrint: .success)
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
        alert.informativeText = "Would you like to set markjason as your default app for opening Markdown and JSON files?"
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
        guard ext == "md" || ext == "markdown" || ext == "json" || ext == "env" else {
            return nil
        }
        return url
    }
}
