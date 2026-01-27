import XCTest

final class MarkjasonUITestsLaunchTests: XCTestCase {
    
    // Disabled: this runs tests twice (Light + Dark mode)
    // override class var runsForEachTargetApplicationUIConfiguration: Bool { true }
    
    func testLaunch() throws {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.windows.count > 0)
        app.terminate()
    }
}
