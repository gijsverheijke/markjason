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
}
