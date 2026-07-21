import AppKit
import XCTest
@testable import markjason

final class AppSettingsTests: XCTestCase {
    private var suiteName: String!
    private var userDefaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "AppSettingsTests.\(UUID().uuidString)"
        userDefaults = UserDefaults(suiteName: suiteName)
        userDefaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        userDefaults.removePersistentDomain(forName: suiteName)
        userDefaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testEditorFontSizeDefaultsAndPersists() {
        let settings = AppSettings(userDefaults: userDefaults)
        XCTAssertEqual(settings.editorFontSize, AppSettings.defaultEditorFontSize)

        settings.increaseEditorFontSize()

        let relaunchedSettings = AppSettings(userDefaults: userDefaults)
        XCTAssertEqual(
            relaunchedSettings.editorFontSize,
            AppSettings.defaultEditorFontSize + AppSettings.editorFontSizeStep
        )
    }

    func testEditorFontSizeHonorsBounds() {
        let settings = AppSettings(userDefaults: userDefaults)

        for _ in 0..<100 {
            settings.decreaseEditorFontSize()
        }
        XCTAssertEqual(settings.editorFontSize, AppSettings.minimumEditorFontSize)
        XCTAssertFalse(settings.canDecreaseEditorFontSize)

        for _ in 0..<100 {
            settings.increaseEditorFontSize()
        }
        XCTAssertEqual(settings.editorFontSize, AppSettings.maximumEditorFontSize)
        XCTAssertFalse(settings.canIncreaseEditorFontSize)
    }

    func testResetRestoresDefaultAndPersists() {
        let settings = AppSettings(userDefaults: userDefaults)
        settings.increaseEditorFontSize()
        settings.increaseEditorFontSize()

        settings.resetEditorFontSize()

        XCTAssertEqual(settings.editorFontSize, AppSettings.defaultEditorFontSize)
        XCTAssertEqual(
            AppSettings(userDefaults: userDefaults).editorFontSize,
            AppSettings.defaultEditorFontSize
        )
    }

    func testPersistedEditorFontSizeIsNormalized() {
        userDefaults.set(99.0, forKey: "editorFontSize")
        XCTAssertEqual(
            AppSettings(userDefaults: userDefaults).editorFontSize,
            AppSettings.maximumEditorFontSize
        )

        userDefaults.set(11.6, forKey: "editorFontSize")
        XCTAssertEqual(AppSettings(userDefaults: userDefaults).editorFontSize, 12)
    }

    func testSyntaxHighlightingUsesRequestedFontSize() {
        let requestedSize: CGFloat = 18
        let source = "# Heading\nbody"
        let highlighted = SyntaxHighlighter.highlight(
            code: source,
            language: "markdown",
            fontSize: requestedSize
        )

        let bodyLocation = (source as NSString).range(of: "body").location
        let bodyFont = highlighted.attribute(.font, at: bodyLocation, effectiveRange: nil) as? NSFont
        let headingFont = highlighted.attribute(.font, at: 0, effectiveRange: nil) as? NSFont

        XCTAssertEqual(bodyFont?.pointSize, requestedSize)
        XCTAssertNotNil(headingFont)
        XCTAssertEqual(headingFont!.pointSize, requestedSize * 1.6, accuracy: 0.01)
    }
}
