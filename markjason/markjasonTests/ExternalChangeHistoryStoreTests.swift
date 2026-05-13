import XCTest
@testable import markjason

final class ExternalChangeHistoryStoreTests: XCTestCase {
    func testUnifiedDiffIncludesChangedLines() {
        let diff = ExternalChangeUnifiedDiff.make(
            old: "one\ntwo\nthree\n",
            new: "one\nTWO\nthree\n",
            path: "/tmp/memory.md"
        )

        XCTAssertTrue(diff.contains("--- /tmp/memory.md"))
        XCTAssertTrue(diff.contains("+++ /tmp/memory.md"))
        XCTAssertTrue(diff.contains("-two"))
        XCTAssertTrue(diff.contains("+TWO"))
    }

    func testInlineReviewMarksChangedLines() {
        let review = ExternalChangeInlineDiffBuilder.make(
            path: "/tmp/memory.md",
            oldText: "one\ntwo\nthree\n",
            newText: "one\nTWO\nthree\n",
            eventId: UUID()
        )

        XCTAssertEqual(review.displayText, "one\n- two\n+ TWO\nthree")
        XCTAssertEqual(review.lineRoles, [.unchanged, .deleted, .inserted, .unchanged])
    }

    func testRecordChangeWritesHistoryAndSnapshot() throws {
        let baseURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("ExternalChangeHistoryStoreTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: baseURL) }

        let store = ExternalChangeHistoryStore(baseURL: baseURL)
        let event = store.recordChange(
            path: "/tmp/memory.md",
            oldText: "old\n",
            newText: "new\n",
            source: "external",
            retentionDays: 7
        )

        let events = try String(contentsOf: store.eventsURL, encoding: .utf8)
        XCTAssertTrue(events.contains(event.id.uuidString))
        XCTAssertTrue(events.contains("file_changed"))
        XCTAssertNotNil(event.snapshotFileName)

        if let snapshot = event.snapshotFileName {
            XCTAssertTrue(FileManager.default.fileExists(atPath: store.historyFolderURL.appendingPathComponent(snapshot).path))
        }
    }

    func testRecordExternalEditCreatesInspectionNotice() throws {
        let (service, document, baseURL) = try makeServiceWithExternalChangeNotice()
        defer { try? FileManager.default.removeItem(at: baseURL) }

        guard let notice = service.externalChangeNotice(for: document) else {
            return XCTFail("Expected external change notice")
        }

        XCTAssertEqual(notice.oldText, "old\n")
        XCTAssertEqual(notice.newText, "new\n")
        XCTAssertEqual(notice.inlineReview.displayText, "- old\n+ new")
    }

    func testLoadingExternalContentDoesNotClearInspectionNotice() throws {
        let (service, document, baseURL) = try makeServiceWithExternalChangeNotice()
        defer { try? FileManager.default.removeItem(at: baseURL) }

        guard let notice = service.externalChangeNotice(for: document) else {
            return XCTFail("Expected external change notice")
        }

        document.text = notice.newText
        service.markLatestExternalTextLoaded(for: document)

        XCTAssertEqual(service.externalChangeNotice(for: document)?.oldText, "old\n")
        XCTAssertEqual(service.externalChangeNotice(for: document)?.newText, "new\n")
    }

    func testExplicitAcceptCanCreateUndoForPreviousLocalText() throws {
        let (service, document, baseURL) = try makeServiceWithExternalChangeNotice()
        defer { try? FileManager.default.removeItem(at: baseURL) }

        guard let notice = service.externalChangeNotice(for: document) else {
            return XCTFail("Expected external change notice")
        }
        document.text = notice.newText

        service.acceptNotice(for: document, createUndo: true, undoShouldWriteImmediately: false)

        let undo = service.resolutionUndo(for: document)
        XCTAssertNil(service.externalChangeNotice(for: document))
        XCTAssertEqual(undo?.kind, .restoreLocalAfterAccept)
        XCTAssertEqual(undo?.restoreText, "old\n")
        XCTAssertEqual(undo?.shouldWriteImmediately, false)
    }

    func testDismissClearsInspectionNoticeWithoutUndo() throws {
        let (service, document, baseURL) = try makeServiceWithExternalChangeNotice()
        defer { try? FileManager.default.removeItem(at: baseURL) }

        service.dismissNotice(for: document)

        XCTAssertNil(service.externalChangeNotice(for: document))
        XCTAssertNil(service.resolutionUndo(for: document))
    }

    func testExplicitKeepLocalCanCreateUndoForExternalText() throws {
        let (service, document, baseURL) = try makeServiceWithExternalChangeNotice()
        defer { try? FileManager.default.removeItem(at: baseURL) }

        guard let notice = service.externalChangeNotice(for: document) else {
            return XCTFail("Expected external change notice")
        }
        document.text = notice.oldText

        service.keepLocalContent(
            for: document,
            createUndo: true,
            undoShouldWriteImmediately: true,
            undoRestoresCurrentDiskBaseline: false
        )

        let undo = service.resolutionUndo(for: document)
        XCTAssertNil(service.externalChangeNotice(for: document))
        XCTAssertEqual(undo?.kind, .restoreExternalAfterKeepLocal)
        XCTAssertEqual(undo?.restoreText, "new\n")
        XCTAssertEqual(undo?.shouldWriteImmediately, true)
    }

    func testSubsequentExternalEditSupersedesNoticeFromOriginalBaseline() throws {
        let (service, document, baseURL) = try makeServiceWithExternalChangeNotice()
        defer { try? FileManager.default.removeItem(at: baseURL) }

        document.text = "new\n"
        let fileURL = try XCTUnwrap(document.url)
        try "newest\n".write(to: fileURL, atomically: true, encoding: .utf8)

        let notice = try recordExternalChange(service: service, document: document)

        XCTAssertEqual(notice?.oldText, "old\n")
        XCTAssertEqual(notice?.newText, "newest\n")
        XCTAssertEqual(service.externalChangeNotice(for: document)?.oldText, "old\n")
        XCTAssertEqual(service.externalChangeNotice(for: document)?.newText, "newest\n")
    }

    func testUserEditDismissalClearsNoticeBeforeSaveTracking() throws {
        let (service, document, baseURL) = try makeServiceWithExternalChangeNotice()
        defer { try? FileManager.default.removeItem(at: baseURL) }

        document.text = "new\ncontinued\n"

        service.dismissNoticeAfterUserEdit(for: document)
        service.noteHumanSaved(document: document)

        XCTAssertNil(service.externalChangeNotice(for: document))
        XCTAssertNil(service.resolutionUndo(for: document))
        XCTAssertFalse(service.hasExternalChangeNotice(url: document.url))
    }

    private func makeServiceWithExternalChangeNotice() throws -> (ExternalChangeReviewService, OpenDocument, URL) {
        let baseURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("ExternalChangeReviewServiceTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: baseURL, withIntermediateDirectories: true)

        let fileURL = baseURL.appendingPathComponent("external.md")
        try "old\n".write(to: fileURL, atomically: true, encoding: .utf8)

        let store = ExternalChangeHistoryStore(baseURL: baseURL.appendingPathComponent("history", isDirectory: true))
        let service = ExternalChangeReviewService(store: store)
        let document = OpenDocument(url: fileURL, text: "old\n", documentType: .markdown)
        service.syncOpenDocuments([document])
        service.prime(document: document, force: true)

        try "new\n".write(to: fileURL, atomically: true, encoding: .utf8)

        _ = try recordExternalChange(service: service, document: document)

        return (service, document, baseURL)
    }

    private func recordExternalChange(
        service: ExternalChangeReviewService,
        document: OpenDocument
    ) throws -> ExternalChangeNotice? {
        let expectation = expectation(description: "record external change")
        var recordedNotice: ExternalChangeNotice?
        service.recordExternalChange(for: document) { notice in
            recordedNotice = notice
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2)
        return recordedNotice
    }
}
