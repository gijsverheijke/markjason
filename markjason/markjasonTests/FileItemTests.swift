import XCTest
import AppKit
@testable import markjason

final class FileItemTests: XCTestCase {
    private let documentManager = DocumentManager.shared

    override func setUp() {
        super.setUp()
        resetDocumentManagerState()
    }

    override func tearDown() {
        resetDocumentManagerState()
        super.tearDown()
    }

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

    func testCodeFileDetectionUsesGenericTextType() {
        let tempDir = FileManager.default.temporaryDirectory

        let swiftURL = tempDir.appendingPathComponent("Feature.swift")
        FileManager.default.createFile(atPath: swiftURL.path, contents: nil)
        defer { try? FileManager.default.removeItem(at: swiftURL) }

        let item = FileItem(url: swiftURL)

        XCTAssertEqual(item.fileType, .text)
        XCTAssertTrue(item.isSupportedFile)
        XCTAssertEqual(DocumentType.openableType(for: swiftURL), .text)
    }

    func testSpecialTextFilenameDetection() {
        let tempDir = FileManager.default.temporaryDirectory

        let dockerfileURL = tempDir.appendingPathComponent("Dockerfile")
        let gitignoreURL = tempDir.appendingPathComponent(".gitignore")
        FileManager.default.createFile(atPath: dockerfileURL.path, contents: nil)
        FileManager.default.createFile(atPath: gitignoreURL.path, contents: nil)
        defer {
            try? FileManager.default.removeItem(at: dockerfileURL)
            try? FileManager.default.removeItem(at: gitignoreURL)
        }

        let item = FileItem(url: dockerfileURL)
        let dotfileItem = FileItem(url: gitignoreURL)

        XCTAssertEqual(item.fileType, .text)
        XCTAssertTrue(item.isSupportedFile)
        XCTAssertEqual(DocumentType.from(url: dockerfileURL), .text)
        XCTAssertEqual(dotfileItem.fileType, .text)
        XCTAssertTrue(dotfileItem.isSupportedFile)
        XCTAssertEqual(DocumentType.openableType(for: gitignoreURL), .text)
    }

    func testTextNamingPreservesSupportedExtensionAndNormalizesUnsupportedExtension() {
        XCTAssertEqual(DocumentType.text.defaultNamingInput, "Untitled.txt")
        XCTAssertEqual(DocumentType.text.editableFilename(for: URL(fileURLWithPath: "/tmp/server.py")), "server.py")
        XCTAssertEqual(DocumentType.text.resolvedFilename(from: "server.py"), "server.py")
        XCTAssertEqual(DocumentType.text.resolvedFilename(from: "notes"), "notes.txt")
        XCTAssertEqual(DocumentType.text.resolvedFilename(from: "Dockerfile"), "Dockerfile")
        XCTAssertEqual(DocumentType.text.resolvedFilename(from: "payload.xyz"), "payload.txt")
        XCTAssertEqual(DocumentType.openableType(for: URL(fileURLWithPath: "/tmp/payload.txt")), .text)
    }

    func testGenericHighlightingDoesNotTreatCommentMarkersInsideStringsAsComments() {
        let source = #"const endpoint = "https://example.com/api";"#
        let highlighted = SyntaxHighlighter.shared.highlight(code: source, language: "javascript")
        let stringRange = (source as NSString).range(of: #""https://example.com/api""#)
        let expectedColor = highlighted.attribute(.foregroundColor, at: stringRange.location, effectiveRange: nil) as? NSColor

        for index in stringRange.location..<NSMaxRange(stringRange) {
            XCTAssertEqual(highlighted.attribute(.foregroundColor, at: index, effectiveRange: nil) as? NSColor, expectedColor)
        }
    }

    func testCSSHexColorIsNotHighlightedAsAHashComment() {
        let source = "color: #fff;"
        let highlighted = SyntaxHighlighter.shared.highlight(code: source, language: "css")
        let hashIndex = (source as NSString).range(of: "#").location
        let hashColor = highlighted.attribute(.foregroundColor, at: hashIndex, effectiveRange: nil) as? NSColor
        let propertyColor = highlighted.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor

        XCTAssertEqual(hashColor, propertyColor)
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

    func testUnknownExtensionUsesJSONBehaviorForValidJSONContent() {
        let url = URL(fileURLWithPath: "/tmp/settings.custom-config")

        XCTAssertNil(DocumentType.openableType(for: url))
        XCTAssertEqual(
            DocumentType.typeForOpenedContent(at: url, text: #"{"enabled":true}"#),
            .json
        )
        XCTAssertEqual(DocumentType.typeForOpenedContent(at: url, text: "42"), .json)
    }

    func testUnknownExtensionUsesTextBehaviorForOrdinaryUTF8Content() {
        let url = URL(fileURLWithPath: "/tmp/notes.custom-format")

        XCTAssertEqual(
            DocumentType.typeForOpenedContent(at: url, text: "ordinary UTF-8 text \u{2014} 你好"),
            .text
        )
        XCTAssertEqual(
            DocumentType.decodeOpenedText(from: Data("first\tcolumn\nsecond\r\n".utf8)),
            "first\tcolumn\nsecond\r\n"
        )
    }

    func testUTF8BinaryControlPayloadIsNotOrdinaryText() {
        XCTAssertNil(DocumentType.decodeOpenedText(from: Data([0x01, 0x02, 0x03])))
        XCTAssertNil(DocumentType.decodeOpenedText(from: Data([0x7F])))
    }

    func testKnownExtensionBehaviorWinsOverContentSniffing() {
        let markdownURL = URL(fileURLWithPath: "/tmp/readme.md")
        let textURL = URL(fileURLWithPath: "/tmp/example.swift")

        XCTAssertEqual(DocumentType.typeForOpenedContent(at: markdownURL, text: #"{"json":true}"#), .markdown)
        XCTAssertEqual(DocumentType.typeForOpenedContent(at: textURL, text: #"{"json":true}"#), .text)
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

    func testEnvFilenameDetectionMatchesCanonicalPatterns() {
        XCTAssertTrue(DocumentType.isEnvFilename(".env"))
        XCTAssertTrue(DocumentType.isEnvFilename(".env.local"))
        XCTAssertTrue(DocumentType.isEnvFilename(".env.development"))
        XCTAssertTrue(DocumentType.isEnvFilename("server.env"))

        XCTAssertFalse(DocumentType.isEnvFilename(".environment"))
        XCTAssertFalse(DocumentType.isEnvFilename(".envrc"))
        XCTAssertFalse(DocumentType.isEnvFilename("env"))
    }

    func testEnvNamingUsesFullFilenameInput() {
        XCTAssertEqual(DocumentType.env.defaultNamingInput, ".env")
        XCTAssertEqual(DocumentType.env.resolvedFilename(from: ".env.production"), ".env.production")
        XCTAssertEqual(DocumentType.env.resolvedFilename(from: "server"), "server.env")
        XCTAssertNil(DocumentType.env.validateNamingInput(".env.local"))
    }

    func testMarkdownNamingStillUsesStemValidation() {
        XCTAssertEqual(DocumentType.markdown.defaultNamingInput, "Untitled")
        XCTAssertEqual(DocumentType.markdown.resolvedFilename(from: "notes"), "notes.md")
        XCTAssertEqual(
            DocumentType.markdown.validateNamingInput(".env"),
            "Filename cannot start with a dot"
        )
    }

    func testFileItemDoesNotTreatNonEnvDotfilesAsEnv() {
        let tempDir = FileManager.default.temporaryDirectory
        let dotfileURL = tempDir.appendingPathComponent(".environment")

        FileManager.default.createFile(atPath: dotfileURL.path, contents: nil)
        defer { try? FileManager.default.removeItem(at: dotfileURL) }

        let item = FileItem(url: dotfileURL)

        XCTAssertNil(item.fileType)
        XCTAssertFalse(item.isSupportedFile)
    }

    func testDocumentManagerCreatesEnvDotfileWithoutAppendingSuffix() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("env-create-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        documentManager.startFileCreation(type: .env, folderURL: tempDir)
        documentManager.confirmFileCreation(filename: ".env.production")

        let createdURL = tempDir.appendingPathComponent(".env.production")
        XCTAssertTrue(FileManager.default.fileExists(atPath: createdURL.path))
        XCTAssertEqual(documentManager.openDocuments.last?.url, createdURL)
        XCTAssertEqual(documentManager.openDocuments.last?.documentType, .env)
        XCTAssertFalse(documentManager.fileNamingState.isPresented)
    }

    func testDocumentManagerRejectsTrulyInvalidEnvFilename() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("env-invalid-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        documentManager.startFileCreation(type: .env, folderURL: tempDir)
        documentManager.confirmFileCreation(filename: "bad/name")

        XCTAssertEqual(documentManager.fileNamingState.errorMessage, "Filename contains invalid characters")
        XCTAssertFalse(FileManager.default.fileExists(atPath: tempDir.appendingPathComponent("bad/name").path))
    }

    func testCoordinatedFileReadLoadsHydratedTextFile() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("coordinated-read-\(UUID().uuidString).md")
        try "# Cloud file".write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }
        let completed = expectation(description: "coordinated read")

        let operation = CoordinatedFileReadOperation(url: url) { result in
            guard case .success(let output) = result else {
                XCTFail("Expected coordinated read to succeed")
                completed.fulfill()
                return
            }
            XCTAssertEqual(String(data: output.data, encoding: .utf8), "# Cloud file")
            if output.securityScopedAccess {
                url.stopAccessingSecurityScopedResource()
            }
            if output.fileDescriptor >= 0 {
                close(output.fileDescriptor)
            }
            completed.fulfill()
        }
        OperationQueue().addOperation(operation)
        wait(for: [completed], timeout: 2)
    }

    func testCoordinatedFileReadReportsUnavailableFile() {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("unavailable-\(UUID().uuidString).md")
        let completed = expectation(description: "failed coordinated read")

        let operation = CoordinatedFileReadOperation(url: url) { result in
            guard case .failure = result else {
                XCTFail("Expected unavailable file to fail")
                completed.fulfill()
                return
            }
            completed.fulfill()
        }
        OperationQueue().addOperation(operation)
        wait(for: [completed], timeout: 2)
    }

    func testInvalidUTF8OpenClosesPreparedFileDescriptor() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("invalid-utf8-\(UUID().uuidString).md")
        try Data([0xFF, 0xFE, 0xFD]).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        func openDescriptorsForTestFile() -> Int {
            let entries = (try? FileManager.default.contentsOfDirectory(atPath: "/dev/fd")) ?? []
            return entries.filter { entry in
                let descriptorPath = "/dev/fd/\(entry)"
                return (try? FileManager.default.destinationOfSymbolicLink(atPath: descriptorPath)) == url.path
            }.count
        }
        let descriptorsBefore = openDescriptorsForTestFile()

        documentManager.openDocument(at: url)
        let failed = expectation(description: "invalid UTF-8 rejected")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            XCTAssertEqual(self.documentManager.openDocuments.first?.loadError, "This file isn’t valid UTF-8 text.")
            failed.fulfill()
        }
        wait(for: [failed], timeout: 2)
        XCTAssertEqual(openDescriptorsForTestFile(), descriptorsBefore)
    }

    func testUnknownExtensionValidJSONOpensAsJSON() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("custom-json-\(UUID().uuidString).widget")
        try #"{"name":"markjason"}"#.write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }

        documentManager.openDocument(at: url)
        let opened = expectation(description: "unknown extension JSON opens")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            let document = self.documentManager.openDocuments.first
            XCTAssertNil(document?.loadError)
            XCTAssertEqual(document?.documentType, .json)
            XCTAssertEqual(document?.text, #"{"name":"markjason"}"#)
            opened.fulfill()
        }
        wait(for: [opened], timeout: 2)
    }

    func testUnknownExtensionUTF8TextOpensAsText() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("custom-text-\(UUID().uuidString).widget")
        try "plain text".write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }

        documentManager.openDocument(at: url)
        let opened = expectation(description: "unknown extension text opens")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            let document = self.documentManager.openDocuments.first
            XCTAssertNil(document?.loadError)
            XCTAssertEqual(document?.documentType, .text)
            XCTAssertEqual(document?.text, "plain text")
            opened.fulfill()
        }
        wait(for: [opened], timeout: 2)
    }

    func testUnknownExtensionBinaryContentFailsCleanly() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("binary-\(UUID().uuidString).widget")
        try Data([0x01, 0x02, 0x03]).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        documentManager.openDocument(at: url)
        let failed = expectation(description: "binary content rejected")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            let document = self.documentManager.openDocuments.first
            XCTAssertEqual(document?.loadError, "This file isn’t valid UTF-8 text.")
            XCTAssertEqual(document?.text, "")
            failed.fulfill()
        }
        wait(for: [failed], timeout: 2)
    }

    func testFailedOpenCanRetryAfterFileBecomesAvailable() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("retry-cloud-\(UUID().uuidString).md")
        defer { try? FileManager.default.removeItem(at: url) }
        documentManager.openDocument(at: url)
        let initiallyFailed = expectation(description: "initial open fails")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            XCTAssertNotNil(self.documentManager.openDocuments.first?.loadError)
            initiallyFailed.fulfill()
        }
        wait(for: [initiallyFailed], timeout: 2)

        try "# Available now".write(to: url, atomically: true, encoding: .utf8)
        guard let failedID = documentManager.openDocuments.first?.id else {
            return XCTFail("Expected failed document")
        }
        documentManager.retryOpenDocument(id: failedID)
        let retried = expectation(description: "retry succeeds")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            let document = self.documentManager.openDocuments.first
            XCTAssertNil(document?.loadError)
            XCTAssertEqual(document?.text, "# Available now")
            retried.fulfill()
        }
        wait(for: [retried], timeout: 2)
    }

    func testCancelledCoordinatedFileReadDoesNotDeliverAResult() {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("cancelled-\(UUID().uuidString).md")
        let completed = expectation(description: "cancelled coordinated read does not call back")
        completed.isInverted = true
        let operation = CoordinatedFileReadOperation(url: url) { result in
            XCTFail("Cancelled operation unexpectedly delivered \(String(describing: result))")
            completed.fulfill()
        }
        operation.cancel()
        OperationQueue().addOperation(operation)
        wait(for: [completed], timeout: 0.2)
    }

    func testInFlightCoordinatedFileReadCancellationDoesNotDeliverResources() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("in-flight-cancel-\(UUID().uuidString).md")
        try "cancel me".write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }
        let enteredRead = expectation(description: "entered coordinated accessor")
        let releaseRead = DispatchSemaphore(value: 0)
        let completed = expectation(description: "cancelled in-flight operation completes")

        let operation = CoordinatedFileReadOperation(
            url: url,
            beforeReading: {
                enteredRead.fulfill()
                releaseRead.wait()
            },
            completion: { result in
                XCTAssertNil(result)
                completed.fulfill()
            }
        )
        OperationQueue().addOperation(operation)
        wait(for: [enteredRead], timeout: 2)
        operation.cancel()
        releaseRead.signal()
        wait(for: [completed], timeout: 2)
    }

    func testDocumentManagerRenamesEnvFileToDotfileVariant() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("env-rename-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let oldURL = tempDir.appendingPathComponent(".env")
        try "".write(to: oldURL, atomically: true, encoding: .utf8)

        let document = OpenDocument(url: oldURL, text: "", documentType: .env)
        documentManager.openDocuments = [document]
        documentManager.selectedDocumentId = document.id

        documentManager.startRename(document: document)
        documentManager.confirmRename(newFilename: ".env.local")

        let renamedURL = tempDir.appendingPathComponent(".env.local")
        XCTAssertFalse(FileManager.default.fileExists(atPath: oldURL.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: renamedURL.path))
        XCTAssertEqual(document.url, renamedURL)
        XCTAssertEqual(document.documentType, .env)
    }

    private func resetDocumentManagerState() {
        documentManager.closeAllDocuments()
        documentManager.cancelFileNaming()
        documentManager.selectedDocumentId = nil
    }
}
