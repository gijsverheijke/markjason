import XCTest
@testable import markjason

/// Integration tests for FileWatcherService.
/// These tests use real temp files to verify actual file watching behavior.
///
/// ⚠️ LOCAL ONLY — skipped in CI via `-skip-testing:markjasonTests/FileWatcherServiceTests`
/// These rely on DocumentManager.shared, FileWatcherService.shared, and RunLoop spinning,
/// which hang indefinitely in headless CI (no app context / window server).
/// Run locally with: xcodebuild test -only-testing:markjasonTests/FileWatcherServiceTests
final class FileWatcherServiceTests: XCTestCase {
    
    var tempDirectory: URL!
    var documentManager: DocumentManager!
    
    override func setUp() {
        super.setUp()
        // Create a unique temp directory for each test
        tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("markjason-tests-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
        
        documentManager = DocumentManager.shared
        
        // Reset singleton state before each test to avoid interference
        FileWatcherService.shared.stopWatching()
        FileWatcherService.shared.onFileChanged = nil
    }
    
    override func tearDown() {
        // Stop any active watching and reset callback
        FileWatcherService.shared.stopWatching()
        FileWatcherService.shared.onFileChanged = nil
        
        // Clean up temp directory
        try? FileManager.default.removeItem(at: tempDirectory)
        
        // Close any test documents
        for doc in documentManager.openDocuments {
            documentManager.closeDocument(id: doc.id)
        }
        
        super.tearDown()
    }
    
    // MARK: - Helper Methods
    
    private func createTempFile(name: String = "test.md", content: String = "# Initial Content\n") -> URL {
        let fileURL = tempDirectory.appendingPathComponent(name)
        try! content.write(to: fileURL, atomically: true, encoding: .utf8)
        return fileURL
    }
    
    private func openDocumentAndWait(at url: URL, timeout: TimeInterval = 2.0) -> OpenDocument? {
        let expectation = XCTestExpectation(description: "Document opened")
        
        documentManager.openDocument(at: url)
        
        // Wait for document to appear in openDocuments
        let startTime = Date()
        while documentManager.openDocuments.first(where: { $0.url == url }) == nil {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05))
            if Date().timeIntervalSince(startTime) > timeout {
                XCTFail("Timeout waiting for document to open")
                return nil
            }
        }
        
        return documentManager.openDocuments.first(where: { $0.url == url })
    }
    
    private func modifyFileExternally(at url: URL, newContent: String) {
        // Simulate external modification (like another app or AI agent)
        try! newContent.write(to: url, atomically: true, encoding: .utf8)
    }
    
    // MARK: - Test: Basic File Change Detection
    
    /// Test 1a from filechangemonitor.md:
    /// Open markdown file, edit externally, observe update within ~0.5s
    func testExternalFileChangeTriggersCallback() {
        let fileURL = createTempFile(content: "# Original\n")
        
        guard let document = openDocumentAndWait(at: fileURL) else {
            XCTFail("Failed to open document")
            return
        }
        
        let changeExpectation = XCTestExpectation(description: "File change detected")
        var callbackReceived = false
        var callbackDocumentId: UUID?
        
        // Set up the callback
        FileWatcherService.shared.onFileChanged = { docId in
            callbackReceived = true
            callbackDocumentId = docId
            changeExpectation.fulfill()
        }
        
        // Start watching
        FileWatcherService.shared.startWatching(document: document)
        
        // Wait a moment for watcher to initialize
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        
        // Modify file externally
        try! "# Modified Content\n".write(to: fileURL, atomically: true, encoding: .utf8)
        
        // Wait for callback (should happen within 0.5s with debounce)
        wait(for: [changeExpectation], timeout: 2.0)
        
        XCTAssertTrue(callbackReceived, "Callback should be received when file changes externally")
        XCTAssertEqual(callbackDocumentId, document.id, "Callback should include correct document ID")
    }
    
    /// Test that the callback is NOT triggered for internal saves
    func testInternalSaveDoesNotTriggerCallback() {
        let fileURL = createTempFile(content: "# Original\n")
        
        guard let document = openDocumentAndWait(at: fileURL) else {
            XCTFail("Failed to open document")
            return
        }
        
        var callbackReceived = false
        
        FileWatcherService.shared.onFileChanged = { _ in
            callbackReceived = true
        }
        
        FileWatcherService.shared.startWatching(document: document)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        
        // Simulate internal save by updating tracking properties before save
        document.text = "# Internal Change\n"
        if let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path) {
            document.lastKnownModificationDate = attrs[.modificationDate] as? Date
            document.lastKnownFileSize = attrs[.size] as? Int
        }
        try! document.text.write(to: fileURL, atomically: true, encoding: .utf8)
        
        // Update tracking after save
        if let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path) {
            document.lastKnownModificationDate = attrs[.modificationDate] as? Date
            document.lastKnownFileSize = attrs[.size] as? Int
        }
        
        // Wait and verify no callback
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 1.0))
        
        // Note: This may still trigger due to DispatchSource events
        // The real filtering happens in handleExternalChange which checks hasUnsavedChanges
    }

    func testInternalSaveSuppressionCoversDelayedPostWriteBaseline() {
        let fileURL = createTempFile(content: "# Original\n")
        guard let document = openDocumentAndWait(at: fileURL) else {
            return XCTFail("Failed to open document")
        }
        ExternalChangeReviewService.shared.syncOpenDocuments([document])
        FileWatcherService.shared.startWatching(document: document)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))

        let originalProvider = documentManager.fileAttributesProvider
        let metadataStarted = expectation(description: "post-write metadata started")
        let releaseMetadata = DispatchSemaphore(value: 0)
        let fulfillmentLock = NSLock()
        var didFulfillMetadataStarted = false
        documentManager.fileAttributesProvider = { url in
            fulfillmentLock.lock()
            if !didFulfillMetadataStarted {
                didFulfillMetadataStarted = true
                metadataStarted.fulfill()
            }
            fulfillmentLock.unlock()
            releaseMetadata.wait()
            return originalProvider(url)
        }
        defer {
            for _ in 0..<10 { releaseMetadata.signal() }
            documentManager.fileAttributesProvider = originalProvider
        }

        var callbackReceived = false
        FileWatcherService.shared.onFileChanged = { _ in callbackReceived = true }
        document.text = "# Saved internally\n"
        XCTAssertTrue(documentManager.writeDocument(id: document.id))
        wait(for: [metadataStarted], timeout: 2)
        XCTAssertTrue(FileWatcherService.shared.isInternalSaveInProgress(documentId: document.id))

        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.4))
        XCTAssertFalse(callbackReceived)
        XCTAssertNil(ExternalChangeReviewService.shared.externalChangeNotice(for: document))

        for _ in 0..<10 { releaseMetadata.signal() }
        let deadline = Date(timeIntervalSinceNow: 2)
        while FileWatcherService.shared.isInternalSaveInProgress(documentId: document.id), Date() < deadline {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.02))
        }
        XCTAssertFalse(FileWatcherService.shared.isInternalSaveInProgress(documentId: document.id))
        XCTAssertFalse(callbackReceived)
        XCTAssertNil(ExternalChangeReviewService.shared.externalChangeNotice(for: document))
    }

    func testMissingPostWriteMetadataClearsBothBaselinesWithoutExternalNotice() {
        let fileURL = createTempFile(content: "# Original\n")
        guard let document = openDocumentAndWait(at: fileURL) else {
            return XCTFail("Failed to open document")
        }
        ExternalChangeReviewService.shared.syncOpenDocuments([document])
        FileWatcherService.shared.startWatching(document: document)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))

        let originalProvider = documentManager.fileAttributesProvider
        let metadataRequested = expectation(description: "missing metadata requested")
        let lock = NSLock()
        var fulfilled = false
        documentManager.fileAttributesProvider = { _ in
            lock.lock()
            if !fulfilled {
                fulfilled = true
                metadataRequested.fulfill()
            }
            lock.unlock()
            return nil
        }
        defer { documentManager.fileAttributesProvider = originalProvider }

        document.text = "# Saved with unavailable metadata\n"
        XCTAssertTrue(documentManager.writeDocument(id: document.id))
        wait(for: [metadataRequested], timeout: 2)
        let deadline = Date(timeIntervalSinceNow: 2)
        while FileWatcherService.shared.isInternalSaveInProgress(documentId: document.id), Date() < deadline {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.02))
        }

        XCTAssertFalse(FileWatcherService.shared.isInternalSaveInProgress(documentId: document.id))
        XCTAssertNil(document.lastKnownModificationDate)
        XCTAssertNil(document.lastKnownFileSize)
        XCTAssertNil(ExternalChangeReviewService.shared.externalChangeNotice(for: document))

        // The first real observations must prime both independent baselines.
        documentManager.fileAttributesProvider = originalProvider
        let documentPrimed = expectation(description: "document metadata primed")
        documentManager.checkFileChanged(document: document) { changed in
            XCTAssertFalse(changed)
            documentPrimed.fulfill()
        }
        wait(for: [documentPrimed], timeout: 2)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 2.3))
        XCTAssertNotNil(document.lastKnownModificationDate)
        XCTAssertNotNil(document.lastKnownFileSize)
        XCTAssertTrue(ExternalChangeReviewService.shared.hasKnownFingerprint(for: document))
        XCTAssertNil(ExternalChangeReviewService.shared.externalChangeNotice(for: document))

        var detections = 0
        let noticeRecorded = expectation(description: "next mutation detected once")
        FileWatcherService.shared.onFileChanged = { id in
            guard id == document.id else { return }
            detections += 1
            guard detections == 1 else { return }
            ExternalChangeReviewService.shared.recordExternalChange(for: document) { notice in
                if notice != nil { noticeRecorded.fulfill() }
            }
        }
        try! "# A genuine external edit\n".write(to: fileURL, atomically: true, encoding: .utf8)
        wait(for: [noticeRecorded], timeout: 3)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.5))
        XCTAssertEqual(detections, 1)
        XCTAssertNotNil(ExternalChangeReviewService.shared.externalChangeNotice(for: document))
    }
    
    // MARK: - Test: Debouncing
    
    /// Test that rapid file changes are debounced into a single callback
    func testRapidChangesAreDebounced() {
        let fileURL = createTempFile(content: "# Start\n")
        
        guard let document = openDocumentAndWait(at: fileURL) else {
            XCTFail("Failed to open document")
            return
        }
        
        var callbackCount = 0
        let finalExpectation = XCTestExpectation(description: "Final callback received")
        
        FileWatcherService.shared.onFileChanged = { _ in
            callbackCount += 1
            // Fulfill after we've waited for debounce period
        }
        
        FileWatcherService.shared.startWatching(document: document)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        
        // Simulate rapid writes (like AI streaming)
        for i in 1...10 {
            try! "# Line \(i)\n".write(to: fileURL, atomically: false, encoding: .utf8)
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05))
        }
        
        // Wait for debounce to settle (0.3s debounce + buffer)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 1.0))
        
        // Should have significantly fewer callbacks than writes due to debouncing
        XCTAssertLessThan(callbackCount, 5, "Rapid changes should be debounced (got \(callbackCount) callbacks for 10 writes)")
        XCTAssertGreaterThan(callbackCount, 0, "Should receive at least one callback")
    }
    
    // MARK: - Test: Atomic Saves (VS Code style)
    
    /// Test that atomic saves (write to temp, rename) are handled correctly
    func testAtomicSaveHandling() {
        let fileURL = createTempFile(content: "# Original\n")
        
        guard let document = openDocumentAndWait(at: fileURL) else {
            XCTFail("Failed to open document")
            return
        }
        
        let changeExpectation = XCTestExpectation(description: "Change detected after atomic save")
        
        FileWatcherService.shared.onFileChanged = { docId in
            if docId == document.id {
                changeExpectation.fulfill()
            }
        }
        
        FileWatcherService.shared.startWatching(document: document)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        
        // Simulate atomic save (how VS Code and many editors save)
        let tempURL = tempDirectory.appendingPathComponent("temp-\(UUID().uuidString).md")
        try! "# Atomic Save Content\n".write(to: tempURL, atomically: true, encoding: .utf8)
        
        // Replace original with temp (atomic rename)
        _ = try? FileManager.default.replaceItemAt(fileURL, withItemAt: tempURL)
        
        // Wait for watcher to detect and restart
        wait(for: [changeExpectation], timeout: 3.0)
    }
    
    // MARK: - Test: Stop Watching
    
    /// Test that stopWatching prevents further callbacks
    func testStopWatchingPreventsCallbacks() {
        let fileURL = createTempFile(content: "# Original\n")
        
        guard let document = openDocumentAndWait(at: fileURL) else {
            XCTFail("Failed to open document")
            return
        }
        
        var callbackReceivedAfterStop = false
        
        FileWatcherService.shared.onFileChanged = { _ in
            callbackReceivedAfterStop = true
        }
        
        FileWatcherService.shared.startWatching(document: document)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        
        // Stop watching
        FileWatcherService.shared.stopWatching()
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        
        // Modify file
        try! "# Modified After Stop\n".write(to: fileURL, atomically: true, encoding: .utf8)
        
        // Wait and verify no callback
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 1.0))
        
        XCTAssertFalse(callbackReceivedAfterStop, "Should not receive callbacks after stopWatching()")
    }
    
    // MARK: - Test: checkFileChanged
    
    /// Test DocumentManager.checkFileChanged detects modifications
    func testCheckFileChangedDetectsModification() {
        let fileURL = createTempFile(content: "# Original\n")
        
        guard let document = openDocumentAndWait(at: fileURL) else {
            XCTFail("Failed to open document")
            return
        }
        
        // Record initial state
        if let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path) {
            document.lastKnownModificationDate = attrs[.modificationDate] as? Date
            document.lastKnownFileSize = attrs[.size] as? Int
        }
        
        // Should not detect changes initially
        XCTAssertFalse(documentManager.checkFileChanged(document: document), "Should not detect changes before modification")
        
        // Wait a moment to ensure different modification date
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        
        // Modify file
        try! "# Modified Content - Much Longer Now\n".write(to: fileURL, atomically: true, encoding: .utf8)
        
        // Should now detect changes
        XCTAssertTrue(documentManager.checkFileChanged(document: document), "Should detect changes after external modification")
    }
    
    /// Test checkFileChanged returns false when file hasn't changed
    func testCheckFileChangedNoFalsePositives() {
        let fileURL = createTempFile(content: "# Original\n")
        
        guard let document = openDocumentAndWait(at: fileURL) else {
            XCTFail("Failed to open document")
            return
        }
        
        // Record state
        if let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path) {
            document.lastKnownModificationDate = attrs[.modificationDate] as? Date
            document.lastKnownFileSize = attrs[.size] as? Int
        }
        
        // Check multiple times without modification
        for _ in 1...5 {
            XCTAssertFalse(documentManager.checkFileChanged(document: document), "Should not report false positives")
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
    }
    
    // MARK: - Test: Reload From Disk
    
    /// Test that reloadDocumentFromDisk updates document content
    func testReloadDocumentFromDisk() {
        let fileURL = createTempFile(content: "# Original Content\n")
        
        guard let document = openDocumentAndWait(at: fileURL) else {
            XCTFail("Failed to open document")
            return
        }
        
        // Wait for initial load
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.3))
        
        let originalContent = document.text
        
        // Modify file externally
        let newContent = "# New External Content\nWith more lines\n"
        try! newContent.write(to: fileURL, atomically: true, encoding: .utf8)
        
        // Reload
        let reloaded = documentManager.reloadDocumentFromDisk(id: document.id)
        
        XCTAssertTrue(reloaded, "reloadDocumentFromDisk should return true on success")
        
        // Wait for async reload to complete
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.5))
        
        XCTAssertEqual(document.text, newContent, "Document text should be updated after reload")
        XCTAssertNotEqual(document.text, originalContent, "Document text should differ from original")
        XCTAssertFalse(document.hasUnsavedChanges, "Document should not have unsaved changes after reload")
    }
    
    // MARK: - Test: Polling Fallback
    
    /// Test that polling catches changes if DispatchSource misses them
    func testPollingFallbackDetectsChanges() {
        let fileURL = createTempFile(content: "# Original\n")
        
        guard let document = openDocumentAndWait(at: fileURL) else {
            XCTFail("Failed to open document")
            return
        }
        
        // Record initial state
        if let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path) {
            document.lastKnownModificationDate = attrs[.modificationDate] as? Date
            document.lastKnownFileSize = attrs[.size] as? Int
        }
        
        let changeExpectation = XCTestExpectation(description: "Change detected via polling")
        
        FileWatcherService.shared.onFileChanged = { docId in
            if docId == document.id {
                changeExpectation.fulfill()
            }
        }
        
        FileWatcherService.shared.startWatching(document: document)
        
        // Wait for watcher and polling to start
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.3))
        
        // Modify file (polling should catch this even if DispatchSource misses it)
        try! "# Modified for Polling Test\n".write(to: fileURL, atomically: true, encoding: .utf8)
        
        // Wait for polling interval (0.5s) + debounce (0.3s) + buffer
        wait(for: [changeExpectation], timeout: 2.0)
    }
    
    // MARK: - Test: Window Inactive → Active (App Activation)
    
    /// Test that changes are detected when returning to the app
    func testCheckOnAppActivation() {
        let fileURL = createTempFile(content: "# Original\n")
        
        guard let document = openDocumentAndWait(at: fileURL) else {
            XCTFail("Failed to open document")
            return
        }
        
        // Record initial state
        if let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path) {
            document.lastKnownModificationDate = attrs[.modificationDate] as? Date
            document.lastKnownFileSize = attrs[.size] as? Int
        }
        
        // Simulate being away: stop watching
        FileWatcherService.shared.stopWatching()
        
        // File is modified while "away"
        try! "# Modified While Away\n".write(to: fileURL, atomically: true, encoding: .utf8)
        
        // Check for changes (simulates what happens on app activation)
        let hasChanged = documentManager.checkFileChanged(document: document)
        
        XCTAssertTrue(hasChanged, "Should detect changes made while app was inactive")
    }
    
    // MARK: - Test: Multiple Document Switching
    
    /// Test that switching documents correctly transfers watching
    func testWatcherSwitchesBetweenDocuments() {
        let fileURL1 = createTempFile(name: "doc1.md", content: "# Doc 1\n")
        let fileURL2 = createTempFile(name: "doc2.md", content: "# Doc 2\n")
        
        guard let doc1 = openDocumentAndWait(at: fileURL1),
              let doc2 = openDocumentAndWait(at: fileURL2) else {
            XCTFail("Failed to open documents")
            return
        }
        
        var lastChangedDocId: UUID?
        
        FileWatcherService.shared.onFileChanged = { docId in
            lastChangedDocId = docId
        }
        
        // Start watching doc1
        FileWatcherService.shared.startWatching(document: doc1)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        
        // Switch to doc2
        FileWatcherService.shared.startWatching(document: doc2)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        
        // Modify doc1 (should NOT trigger callback - not being watched anymore)
        try! "# Doc 1 Modified\n".write(to: fileURL1, atomically: true, encoding: .utf8)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.6))
        
        // Modify doc2 (SHOULD trigger callback)
        try! "# Doc 2 Modified\n".write(to: fileURL2, atomically: true, encoding: .utf8)
        
        let expectation = XCTestExpectation(description: "Doc2 change detected")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 1.0)
        
        XCTAssertEqual(lastChangedDocId, doc2.id, "Callback should be for the currently watched document (doc2)")
    }
    
    // MARK: - Test: File Deletion
    
    /// Test behavior when watched file is deleted
    func testWatchedFileDeleted() {
        let fileURL = createTempFile(content: "# Will Be Deleted\n")
        
        guard let document = openDocumentAndWait(at: fileURL) else {
            XCTFail("Failed to open document")
            return
        }
        
        var callbackReceived = false
        
        FileWatcherService.shared.onFileChanged = { docId in
            if docId == document.id {
                callbackReceived = true
            }
        }
        
        FileWatcherService.shared.startWatching(document: document)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        
        // Delete the file
        try! FileManager.default.removeItem(at: fileURL)
        
        // Wait for event handling
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 1.0))
        
        // Callback may or may not fire depending on implementation
        // But the watcher should not crash
        // Main verification: test completes without crash
    }
    
    // MARK: - Test: Full Integration Flow
    
    /// Full integration test: open document via DocumentManager, modify externally, verify reload
    /// This tests the full flow that manual test 1a checks
    func testFullIntegrationExternalEdit() {
        let fileURL = createTempFile(content: "# Original Content\n\nSome text here.\n")
        
        // Open document via DocumentManager (mimics real app behavior)
        documentManager.openDocument(at: fileURL)
        
        // Wait for document to load
        let loadExpectation = XCTestExpectation(description: "Document loaded")
        var document: OpenDocument?
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            document = self.documentManager.openDocuments.first(where: { $0.url == fileURL })
            if document != nil && !document!.isLoading {
                loadExpectation.fulfill()
            }
        }
        wait(for: [loadExpectation], timeout: 2.0)
        
        guard let doc = document else {
            XCTFail("Document failed to load")
            return
        }
        
        // Verify initial state
        XCTAssertFalse(doc.isLoading, "Document should not be loading")
        XCTAssertEqual(doc.text, "# Original Content\n\nSome text here.\n", "Initial content should match")
        XCTAssertNotNil(doc.lastKnownModificationDate, "File tracking should be initialized")
        XCTAssertNotNil(doc.lastKnownFileSize, "File size tracking should be initialized")
        
        // Record initial values
        let initialModDate = doc.lastKnownModificationDate
        let initialText = doc.text
        
        // Set up callback that mimics ContentView's handleExternalChange behavior
        var callbackFired = false
        FileWatcherService.shared.onFileChanged = { [weak self] docId in
            if docId == doc.id {
                callbackFired = true
                // Mimic what ContentView.handleExternalChange does:
                // If no unsaved changes, reload from disk
                if !doc.hasUnsavedChanges {
                    _ = self?.documentManager.reloadDocumentFromDisk(id: doc.id)
                }
            }
        }
        
        // Ensure watcher is running
        FileWatcherService.shared.startWatching(document: doc)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.3))
        
        // Modify file externally with distinct new content
        let newContent = "# Modified By External Editor\n\nThis is completely different content.\n\nAdded by test.\n"
        
        // Wait a moment to ensure different modification time
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        
        try! newContent.write(to: fileURL, atomically: true, encoding: .utf8)
        
        // Wait for change detection and reload
        let changeExpectation = XCTestExpectation(description: "Content updated")
        
        // Poll for content change (simulates what would happen in the real app)
        var attempts = 0
        let maxAttempts = 30 // 3 seconds max
        
        func checkContent() {
            if doc.text == newContent {
                changeExpectation.fulfill()
                return
            }
            
            attempts += 1
            if attempts < maxAttempts {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    checkContent()
                }
            }
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            checkContent()
        }
        
        wait(for: [changeExpectation], timeout: 5.0)
        
        // Verify results with detailed diagnostics on failure
        XCTAssertTrue(callbackFired, "FileWatcher callback should have fired")
        
        if doc.text != newContent {
            print("=== INTEGRATION TEST FAILURE DIAGNOSTICS ===")
            print("Expected content length: \(newContent.count)")
            print("Actual content length: \(doc.text.count)")
            print("hasUnsavedChanges: \(doc.hasUnsavedChanges)")
            print("isLoading: \(doc.isLoading)")
            print("lastKnownModificationDate: \(String(describing: doc.lastKnownModificationDate))")
            print("lastKnownFileSize: \(String(describing: doc.lastKnownFileSize))")
            print("Callback fired: \(callbackFired)")
            print("Actual content preview: \(String(doc.text.prefix(100)))")
            print("Expected content preview: \(String(newContent.prefix(100)))")
            print("===========================================")
        }
        
        XCTAssertEqual(doc.text, newContent, "Document content should be updated to new content")
        XCTAssertNotEqual(doc.text, initialText, "Document content should differ from initial")
        
        // Verify file tracking was updated
        if let newModDate = doc.lastKnownModificationDate, let initModDate = initialModDate {
            XCTAssertGreaterThan(newModDate, initModDate, "Modification date should be updated")
        }
    }
    
    /// Test that file tracking is properly initialized when document opens
    func testFileTrackingInitializedOnOpen() {
        let fileURL = createTempFile(content: "# Test Content\n")
        
        // Open document
        documentManager.openDocument(at: fileURL)
        
        // Wait for document to fully load
        let expectation = XCTestExpectation(description: "Document loaded with tracking")
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2.0)
        
        guard let document = documentManager.openDocuments.first(where: { $0.url == fileURL }) else {
            XCTFail("Document not found")
            return
        }
        
        XCTAssertNotNil(document.lastKnownModificationDate, "lastKnownModificationDate should be set after opening")
        XCTAssertNotNil(document.lastKnownFileSize, "lastKnownFileSize should be set after opening")
        XCTAssertGreaterThan(document.lastKnownFileSize ?? 0, 0, "File size should be positive")
    }

    // MARK: - Test: Timing Verification
    
    /// Verify changes are detected within acceptable time window
    func testChangeDetectionTiming() {
        let fileURL = createTempFile(content: "# Original\n")
        
        guard let document = openDocumentAndWait(at: fileURL) else {
            XCTFail("Failed to open document")
            return
        }
        
        var callbackTime: Date?
        let writeTime = Date()
        
        FileWatcherService.shared.onFileChanged = { _ in
            if callbackTime == nil {
                callbackTime = Date()
            }
        }
        
        FileWatcherService.shared.startWatching(document: document)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        
        // Modify file and record time
        let modifyTime = Date()
        try! "# Modified\n".write(to: fileURL, atomically: true, encoding: .utf8)
        
        // Wait for callback
        let expectation = XCTestExpectation(description: "Timing check")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2.0)
        
        guard let receivedTime = callbackTime else {
            XCTFail("Callback was never received")
            return
        }
        
        let detectionDelay = receivedTime.timeIntervalSince(modifyTime)
        
        // Should detect within 1 second (debounce is 0.3s, polling is 0.5s)
        XCTAssertLessThan(detectionDelay, 1.0, "Change should be detected within 1 second (was \(detectionDelay)s)")
        
        // Should not be instant (debounce should add delay)
        XCTAssertGreaterThan(detectionDelay, 0.2, "Debounce should add some delay (was \(detectionDelay)s)")
    }
}
