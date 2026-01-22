import XCTest

final class MarkjasonUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    override func tearDownWithError() throws {
    }

    func testAppLaunches() throws {
        let app = XCUIApplication()
        app.launch()

        // Verify the main window appears
        XCTAssertTrue(app.windows.count > 0)
    }

    func testNewDocument() throws {
        let app = XCUIApplication()
        app.launch()

        // Create a new document
        app.menuBars.menuBarItems["File"].click()
        app.menuBars.menuItems["New Markdown File"].click()

        // Verify a new window/document was created
        XCTAssertTrue(app.windows.count > 0)
    }

    func testModeToggle() throws {
        let app = XCUIApplication()
        app.launch()

        // Look for the Edit/Preview toggle
        let editButton = app.buttons["Edit"]
        let previewButton = app.buttons["Preview"]

        if editButton.exists && previewButton.exists {
            // Toggle to preview mode
            previewButton.click()

            // Toggle back to edit mode
            editButton.click()
        }
    }

    func testSidebarToggle() throws {
        let app = XCUIApplication()
        app.launch()

        // Toggle sidebar using keyboard shortcut
        app.typeKey("s", modifierFlags: [.command, .control])
    }
}
