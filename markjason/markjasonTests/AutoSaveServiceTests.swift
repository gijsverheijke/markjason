import XCTest
@testable import markjason

final class AutoSaveServiceTests: XCTestCase {

    func testInitialState() {
        let service = AutoSaveService()

        if service.isEnabled {
            XCTAssertEqual(service.state, .saved)
        } else {
            XCTAssertEqual(service.state, .disabled)
        }
    }

    func testDisabling() {
        let service = AutoSaveService()
        service.isEnabled = false

        XCTAssertEqual(service.state, .disabled)
    }

    func testEnabling() {
        let service = AutoSaveService()
        service.isEnabled = false
        service.isEnabled = true

        XCTAssertEqual(service.state, .saved)
    }

    func testDocumentChangeTriggersUnsaved() {
        let service = AutoSaveService()
        service.isEnabled = true

        let expectation = XCTestExpectation(description: "State changes to unsaved")

        service.documentDidChange {
            // Save action
        }

        XCTAssertEqual(service.state, .unsaved)
        expectation.fulfill()

        wait(for: [expectation], timeout: 1.0)
    }

    func testDisplayText() {
        XCTAssertEqual(AutoSaveState.saved.displayText, "Saved")
        XCTAssertEqual(AutoSaveState.saving.displayText, "Saving...")
        XCTAssertEqual(AutoSaveState.unsaved.displayText, "Unsaved")
        XCTAssertEqual(AutoSaveState.disabled.displayText, "Auto-save off")
    }

    func testIconNames() {
        XCTAssertEqual(AutoSaveState.saved.iconName, "checkmark.circle.fill")
        XCTAssertEqual(AutoSaveState.saving.iconName, "arrow.triangle.2.circlepath")
        XCTAssertEqual(AutoSaveState.unsaved.iconName, "circle")
        XCTAssertEqual(AutoSaveState.disabled.iconName, "xmark.circle")
    }
}
