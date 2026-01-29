import XCTest
@testable import markjason

final class AutoSaveServiceTests: XCTestCase {

    func testInitialState() {
        let service = AutoSaveService()
        XCTAssertFalse(service.isSaving)
    }

    func testDisabling() {
        let service = AutoSaveService()
        service.isEnabled = false
        XCTAssertFalse(service.isEnabled)
    }

    func testEnabling() {
        let service = AutoSaveService()
        service.isEnabled = false
        service.isEnabled = true
        XCTAssertTrue(service.isEnabled)
    }

    func testDocumentChangeDoesNotSaveWhenDisabled() {
        let service = AutoSaveService()
        service.isEnabled = false

        var saveCalled = false
        service.documentDidChange {
            saveCalled = true
        }

        // Should not trigger save when disabled
        XCTAssertFalse(saveCalled)
        XCTAssertFalse(service.isSaving)
    }

    func testSavingComplete() {
        let service = AutoSaveService()
        service.isSaving = true
        XCTAssertTrue(service.isSaving)
        
        service.savingComplete()
        XCTAssertFalse(service.isSaving)
    }

    func testCancelPendingSaveWithReset() {
        let service = AutoSaveService()
        service.isSaving = true
        
        service.cancelPendingSave(resetState: true)
        XCTAssertFalse(service.isSaving)
    }
}
