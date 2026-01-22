import AppKit
import SwiftUI

class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Check if this is first launch
        if !UserDefaults.standard.bool(forKey: "hasLaunchedBefore") {
            UserDefaults.standard.set(true, forKey: "hasLaunchedBefore")
            // Show default app prompt after a short delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                self.showDefaultAppPrompt()
            }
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
}
