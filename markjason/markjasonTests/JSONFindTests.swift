import XCTest
@testable import markjason

final class JSONFindTests: XCTestCase {

    func testMatchesSearchWithKey() {
        let node = FlatJSONNode(
            id: 0,
            depth: 0,
            key: "username",
            display: .string("alice"),
            ancestorIds: [], pathComponents: []
        )

        XCTAssertTrue(node.matchesSearch("username"))
        XCTAssertTrue(node.matchesSearch("user"))
        XCTAssertTrue(node.matchesSearch("name"))
        XCTAssertFalse(node.matchesSearch("email"))
    }

    func testMatchesSearchWithValue() {
        let node = FlatJSONNode(
            id: 0,
            depth: 0,
            key: "name",
            display: .string("Alice Johnson"),
            ancestorIds: [], pathComponents: []
        )

        XCTAssertTrue(node.matchesSearch("Alice"))
        XCTAssertTrue(node.matchesSearch("Johnson"))
        XCTAssertTrue(node.matchesSearch("alice johnson"))
        XCTAssertFalse(node.matchesSearch("Bob"))
    }

    func testMatchesSearchCaseInsensitive() {
        let node = FlatJSONNode(
            id: 0,
            depth: 0,
            key: "Name",
            display: .string("ALICE"),
            ancestorIds: [], pathComponents: []
        )

        XCTAssertTrue(node.matchesSearch("name"))
        XCTAssertTrue(node.matchesSearch("NAME"))
        XCTAssertTrue(node.matchesSearch("alice"))
        XCTAssertTrue(node.matchesSearch("ALICE"))
        XCTAssertTrue(node.matchesSearch("AlIcE"))
    }

    func testMatchesSearchWithNumber() {
        let node = FlatJSONNode(
            id: 0,
            depth: 0,
            key: "age",
            display: .number("42"),
            ancestorIds: [], pathComponents: []
        )

        XCTAssertTrue(node.matchesSearch("42"))
        XCTAssertTrue(node.matchesSearch("age"))
        XCTAssertFalse(node.matchesSearch("43"))
    }

    func testMatchesSearchWithBoolean() {
        let trueNode = FlatJSONNode(
            id: 0,
            depth: 0,
            key: "enabled",
            display: .bool(true),
            ancestorIds: [], pathComponents: []
        )

        let falseNode = FlatJSONNode(
            id: 1,
            depth: 0,
            key: "disabled",
            display: .bool(false),
            ancestorIds: [], pathComponents: []
        )

        XCTAssertTrue(trueNode.matchesSearch("true"))
        XCTAssertTrue(trueNode.matchesSearch("enabled"))
        XCTAssertFalse(trueNode.matchesSearch("false"))

        XCTAssertTrue(falseNode.matchesSearch("false"))
        XCTAssertTrue(falseNode.matchesSearch("disabled"))
        XCTAssertFalse(falseNode.matchesSearch("true"))
    }

    func testMatchesSearchWithNull() {
        let node = FlatJSONNode(
            id: 0,
            depth: 0,
            key: "metadata",
            display: .null,
            ancestorIds: [], pathComponents: []
        )

        XCTAssertTrue(node.matchesSearch("null"))
        XCTAssertTrue(node.matchesSearch("metadata"))
        XCTAssertFalse(node.matchesSearch("undefined"))
    }

    func testMatchesSearchWithObject() {
        let node = FlatJSONNode(
            id: 0,
            depth: 0,
            key: "settings",
            display: .object(count: 5),
            ancestorIds: [], pathComponents: []
        )

        XCTAssertTrue(node.matchesSearch("settings"))
        XCTAssertTrue(node.matchesSearch("{ 5 }"))
        XCTAssertTrue(node.matchesSearch("5"))
        XCTAssertFalse(node.matchesSearch("10"))
    }

    func testMatchesSearchWithArray() {
        let node = FlatJSONNode(
            id: 0,
            depth: 0,
            key: "items",
            display: .array(count: 3),
            ancestorIds: [], pathComponents: []
        )

        XCTAssertTrue(node.matchesSearch("items"))
        XCTAssertTrue(node.matchesSearch("[ 3 ]"))
        XCTAssertTrue(node.matchesSearch("3"))
        XCTAssertFalse(node.matchesSearch("10"))
    }

    func testMatchesSearchWithNoKey() {
        let node = FlatJSONNode(
            id: 0,
            depth: 0,
            key: nil,
            display: .string("root value"),
            ancestorIds: [], pathComponents: []
        )

        XCTAssertTrue(node.matchesSearch("root"))
        XCTAssertTrue(node.matchesSearch("value"))
        XCTAssertFalse(node.matchesSearch("key"))
    }

    func testMatchesSearchDiacriticInsensitive() {
        let node = FlatJSONNode(
            id: 0,
            depth: 0,
            key: "café",
            display: .string("naïve"),
            ancestorIds: [], pathComponents: []
        )

        XCTAssertTrue(node.matchesSearch("cafe"))
        XCTAssertTrue(node.matchesSearch("naive"))
        XCTAssertTrue(node.matchesSearch("café"))
        XCTAssertTrue(node.matchesSearch("naïve"))
    }

    func testMatchesSearchEmptyQuery() {
        let node = FlatJSONNode(
            id: 0,
            depth: 0,
            key: "test",
            display: .string("value"),
            ancestorIds: [], pathComponents: []
        )

        // Empty string should not match (scheduleSearch guards against empty queries)
        XCTAssertFalse(node.matchesSearch(""))
    }

    func testMatchesSearchPartialMatch() {
        let node = FlatJSONNode(
            id: 0,
            depth: 0,
            key: "firstName",
            display: .string("value"),
            ancestorIds: [], pathComponents: []
        )

        XCTAssertTrue(node.matchesSearch("first"))
        XCTAssertTrue(node.matchesSearch("Name"))
        XCTAssertTrue(node.matchesSearch("stNa"))
        XCTAssertFalse(node.matchesSearch("lastName"))
    }
}
