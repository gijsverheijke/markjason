import XCTest

final class MarkjasonUITests: XCTestCase {
    var app: XCUIApplication!
    
    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }
    
    override func tearDownWithError() throws {
        app.terminate()
        app = nil
    }
    
    // MARK: - Core Tests (keep minimal)
    
    /// App launches and shows a window
    func testAppLaunches() throws {
        launchApp()
        XCTAssertTrue(app.windows.count > 0, "App should have at least one window")
    }
    
    /// Can toggle sidebar with keyboard shortcut
    func testSidebarToggle() throws {
        launchApp()
        app.typeKey("s", modifierFlags: [.command, .control])
        Thread.sleep(forTimeInterval: 0.5)
        app.typeKey("s", modifierFlags: [.command, .control])
    }
    
    /// Keyboard shortcuts overlay opens and closes
    func testKeyboardShortcutsGuide() throws {
        launchApp()
        app.typeKey("/", modifierFlags: .command)
        Thread.sleep(forTimeInterval: 0.5)
        app.typeKey(.escape, modifierFlags: [])
    }

    /// External file change updates focused RAW editor (case 1a)
    func testExternalChangeUpdatesFocusedRaw() throws {
        let fileURL = try makeTempMarkdownFile(contents: "Initial\n")
        launchApp(arguments: ["--open-file", fileURL.path])
        focusMainWindow()
        let textView = ensureRawMode()
        waitForText(textView, contains: "Initial")

        try "Initial\nUpdated\n".write(to: fileURL, atomically: true, encoding: .utf8)
        waitForText(textView, contains: "Updated")
    }

    /// Atomic save (replace) triggers reload (case 4)
    func testExternalChangeUpdatesAtomicSave() throws {
        let fileURL = try makeTempMarkdownFile(contents: "Alpha\n")
        launchApp(arguments: ["--open-file", fileURL.path])
        focusMainWindow()
        let textView = ensureRawMode()
        waitForText(textView, contains: "Alpha")

        try atomicReplace(fileURL: fileURL, contents: "Alpha\nAtomic\n")
        waitForText(textView, contains: "Atomic")
    }

    // MARK: - Helpers

    private func launchApp(arguments: [String] = []) {
        app.launchArguments = ["--ui-test"] + arguments
        app.launch()
    }

    private func focusMainWindow() {
        let window = app.windows.firstMatch
        if window.exists {
            window.click()
        }
    }

    @discardableResult
    private func ensureRawMode() -> XCUIElement {
        let textView = app.textViews["editorTextView"]
        if textView.waitForExistence(timeout: 0.5) {
            return textView
        }
        app.typeKey("e", modifierFlags: .command)
        XCTAssertTrue(textView.waitForExistence(timeout: 2), "Editor text view should appear in Raw mode")
        return textView
    }

    private func waitForText(_ element: XCUIElement, contains substring: String, timeout: TimeInterval = 5) {
        let predicate = NSPredicate { _, _ in
            let value = element.value as? String ?? ""
            return value.contains(substring)
        }
        expectation(for: predicate, evaluatedWith: element)
        waitForExpectations(timeout: timeout)
    }

    private func makeTempMarkdownFile(contents: String) throws -> URL {
        let tempDir = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("markjason-uitests", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        let fileURL = tempDir.appendingPathComponent(UUID().uuidString + ".md")
        try contents.write(to: fileURL, atomically: true, encoding: .utf8)
        return fileURL
    }

    private func atomicReplace(fileURL: URL, contents: String) throws {
        let tempURL = fileURL.deletingLastPathComponent()
            .appendingPathComponent(UUID().uuidString + ".tmp")
        try contents.write(to: tempURL, atomically: true, encoding: .utf8)
        _ = try FileManager.default.replaceItemAt(fileURL, withItemAt: tempURL)
    }
}
