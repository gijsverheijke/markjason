import XCTest
@testable import markjason

final class FileItemTests: XCTestCase {

    func testFileItemCreation() {
        let tempDir = FileManager.default.temporaryDirectory
        let fileURL = tempDir.appendingPathComponent("test.md")

        // Create a temp file
        FileManager.default.createFile(atPath: fileURL.path, contents: nil)
        defer { try? FileManager.default.removeItem(at: fileURL) }

        let item = FileItem(url: fileURL)

        XCTAssertEqual(item.name, "test.md")
        XCTAssertFalse(item.isDirectory)
        XCTAssertEqual(item.fileType, .markdown)
        XCTAssertTrue(item.isSupportedFile)
    }

    func testDirectoryItem() {
        let tempDir = FileManager.default.temporaryDirectory
        let folderURL = tempDir.appendingPathComponent("testFolder")

        try? FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folderURL) }

        let item = FileItem(url: folderURL)

        XCTAssertEqual(item.name, "testFolder")
        XCTAssertTrue(item.isDirectory)
        XCTAssertNil(item.fileType)
        XCTAssertTrue(item.hasChildren)
    }

    func testMarkdownFileDetection() {
        let tempDir = FileManager.default.temporaryDirectory

        let mdURL = tempDir.appendingPathComponent("file.md")
        FileManager.default.createFile(atPath: mdURL.path, contents: nil)
        defer { try? FileManager.default.removeItem(at: mdURL) }

        let mdItem = FileItem(url: mdURL)
        XCTAssertEqual(mdItem.fileType, .markdown)
    }

    func testJSONFileDetection() {
        let tempDir = FileManager.default.temporaryDirectory

        let jsonURL = tempDir.appendingPathComponent("config.json")
        FileManager.default.createFile(atPath: jsonURL.path, contents: nil)
        defer { try? FileManager.default.removeItem(at: jsonURL) }

        let item = FileItem(url: jsonURL)

        XCTAssertEqual(item.fileType, .json)
        XCTAssertTrue(item.isSupportedFile)
    }

    func testUnsupportedFile() {
        let tempDir = FileManager.default.temporaryDirectory

        let pngURL = tempDir.appendingPathComponent("image.png")
        FileManager.default.createFile(atPath: pngURL.path, contents: nil)
        defer { try? FileManager.default.removeItem(at: pngURL) }

        let item = FileItem(url: pngURL)

        XCTAssertNil(item.fileType)
        XCTAssertFalse(item.isSupportedFile)
    }

    func testLazyLoadChildren() {
        let tempDir = FileManager.default.temporaryDirectory
        let folderURL = tempDir.appendingPathComponent("lazyTestFolder")

        try? FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folderURL) }

        // Create a test file inside
        let fileURL = folderURL.appendingPathComponent("test.md")
        FileManager.default.createFile(atPath: fileURL.path, contents: nil)

        let item = FileItem(url: folderURL)

        // Children should be nil before loading
        XCTAssertNil(item.children)

        // Load children
        item.loadChildren()

        // Now children should be loaded
        XCTAssertNotNil(item.children)
        XCTAssertEqual(item.children?.count, 1)
        XCTAssertEqual(item.children?.first?.name, "test.md")
    }

    func testLazyLoadChildrenIncludesSupportedHiddenFiles() throws {
        let tempDir = FileManager.default.temporaryDirectory
        let folderURL = tempDir.appendingPathComponent("hiddenFiles-\(UUID().uuidString)")

        try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folderURL) }

        FileManager.default.createFile(atPath: folderURL.appendingPathComponent("visible.md").path, contents: nil)
        FileManager.default.createFile(atPath: folderURL.appendingPathComponent(".env").path, contents: nil)
        FileManager.default.createFile(atPath: folderURL.appendingPathComponent(".DS_Store").path, contents: nil)

        let item = FileItem(url: folderURL)
        item.loadChildren()

        XCTAssertEqual(item.children?.map(\.name), ["visible.md", ".env"])
    }

    func testFileTreeNodeLoadsHiddenEntriesAfterVisibleEntries() throws {
        let tempDir = FileManager.default.temporaryDirectory
        let folderURL = tempDir.appendingPathComponent("hiddenTree-\(UUID().uuidString)")

        try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folderURL) }

        try FileManager.default.createDirectory(
            at: folderURL.appendingPathComponent("VisibleFolder"),
            withIntermediateDirectories: false
        )
        try FileManager.default.createDirectory(
            at: folderURL.appendingPathComponent(".hidden-folder"),
            withIntermediateDirectories: false
        )
        FileManager.default.createFile(atPath: folderURL.appendingPathComponent("visible.md").path, contents: nil)
        FileManager.default.createFile(atPath: folderURL.appendingPathComponent(".env.local").path, contents: nil)
        FileManager.default.createFile(atPath: folderURL.appendingPathComponent(".DS_Store").path, contents: nil)

        let node = FileTreeNode(url: folderURL)
        node.loadChildrenIfNeeded()

        XCTAssertEqual(
            node.children?.map(\.name),
            ["VisibleFolder", ".hidden-folder", "visible.md", ".env.local"]
        )
    }
}
