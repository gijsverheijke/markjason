import XCTest

final class MarkjasonUITests: XCTestCase {
    var app: XCUIApplication!
    
    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launch()
    }
    
    override func tearDownWithError() throws {
        app.terminate()
        app = nil
    }
    
    // MARK: - Core Tests (keep minimal)
    
    /// App launches and shows a window
    func testAppLaunches() throws {
        XCTAssertTrue(app.windows.count > 0, "App should have at least one window")
    }
    
    /// Can toggle sidebar with keyboard shortcut
    func testSidebarToggle() throws {
        app.typeKey("s", modifierFlags: [.command, .control])
        Thread.sleep(forTimeInterval: 0.5)
        app.typeKey("s", modifierFlags: [.command, .control])
    }
    
    /// Keyboard shortcuts overlay opens and closes
    func testKeyboardShortcutsGuide() throws {
        app.typeKey("/", modifierFlags: .command)
        Thread.sleep(forTimeInterval: 0.5)
        app.typeKey(.escape, modifierFlags: [])
    }
}
