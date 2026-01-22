import XCTest
@testable import markjason

final class JSONValidatorTests: XCTestCase {
    let validator = JSONValidator.shared

    func testValidJSON() {
        let json = """
        {
            "name": "test",
            "version": 1
        }
        """
        let result = validator.validate(json)
        XCTAssertTrue(result.isValid)
        XCTAssertNil(result.error)
    }

    func testInvalidJSON() {
        let json = """
        {
            "name": "test"
            "version": 1
        }
        """
        let result = validator.validate(json)
        XCTAssertFalse(result.isValid)
        XCTAssertNotNil(result.error)
    }

    func testEmptyJSON() {
        let json = ""
        let result = validator.validate(json)
        XCTAssertFalse(result.isValid)
        XCTAssertNotNil(result.error)
    }

    func testWhitespaceOnlyJSON() {
        let json = "   \n\t   "
        let result = validator.validate(json)
        XCTAssertFalse(result.isValid)
    }

    func testValidArray() {
        let json = "[1, 2, 3]"
        let result = validator.validate(json)
        XCTAssertTrue(result.isValid)
    }

    func testValidPrimitive() {
        let json = "\"hello\""
        let result = validator.validate(json)
        XCTAssertTrue(result.isValid)
    }

    func testNestedJSON() {
        let json = """
        {
            "users": [
                {"name": "Alice", "age": 30},
                {"name": "Bob", "age": 25}
            ],
            "metadata": {
                "count": 2,
                "source": "test"
            }
        }
        """
        let result = validator.validate(json)
        XCTAssertTrue(result.isValid)
    }

    func testFormatting() {
        let json = "{\"a\":1,\"b\":2}"
        let formatted = validator.format(json)

        XCTAssertNotNil(formatted)
        XCTAssertTrue(formatted!.contains("\n"))
    }
}
