import XCTest
@testable import markjason

final class FolderCreationTests: XCTestCase {
    
    var controller: FileTreeController!
    let testFolderURL = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("markjason-test-\(UUID().uuidString)")
    
    override func setUp() {
        super.setUp()
        controller = FileTreeController()
        
        // Create a temporary test folder
        try? FileManager.default.createDirectory(at: testFolderURL, withIntermediateDirectories: true)
    }
    
    override func tearDown() {
        // Clean up test folder
        try? FileManager.default.removeItem(at: testFolderURL)
        controller = nil
        super.tearDown()
    }
    
    // MARK: - Initial State Tests
    
    func testInitialFolderCreationState() {
        XCTAssertFalse(controller.isCreatingFolder)
        XCTAssertEqual(controller.pendingFolderName, "")
        XCTAssertNil(controller.folderCreationError)
    }
    
    // MARK: - Begin Folder Creation Tests
    
    func testBeginFolderCreationWithNoCurrentFolder() {
        // No folder is open
        XCTAssertNil(controller.currentFolderURL)
        
        controller.beginFolderCreation()
        
        // Should not start creation without a current folder
        XCTAssertFalse(controller.isCreatingFolder)
    }
    
    func testBeginFolderCreationWithCurrentFolder() {
        // Open the test folder
        controller.openFolder(testFolderURL)
        
        controller.beginFolderCreation()
        
        XCTAssertTrue(controller.isCreatingFolder)
        XCTAssertEqual(controller.pendingFolderName, "New Folder")
        XCTAssertNil(controller.folderCreationError)
    }
    
    // MARK: - Cancel Folder Creation Tests
    
    func testCancelFolderCreationResetsState() {
        controller.openFolder(testFolderURL)
        controller.beginFolderCreation()
        controller.pendingFolderName = "My Test Folder"
        
        controller.cancelFolderCreation()
        
        XCTAssertFalse(controller.isCreatingFolder)
        XCTAssertEqual(controller.pendingFolderName, "")
        XCTAssertNil(controller.folderCreationError)
    }
    
    // MARK: - Confirm Folder Creation Tests
    
    func testConfirmFolderCreationWithValidName() {
        controller.openFolder(testFolderURL)
        controller.beginFolderCreation()
        controller.pendingFolderName = "ValidFolderName"
        
        controller.confirmFolderCreation()
        
        // Should succeed and reset state
        XCTAssertFalse(controller.isCreatingFolder)
        XCTAssertNil(controller.folderCreationError)
        
        // Folder should exist
        let createdURL = testFolderURL.appendingPathComponent("ValidFolderName")
        var isDir: ObjCBool = false
        XCTAssertTrue(FileManager.default.fileExists(atPath: createdURL.path, isDirectory: &isDir))
        XCTAssertTrue(isDir.boolValue)
    }
    
    func testConfirmFolderCreationWithEmptyName() {
        controller.openFolder(testFolderURL)
        controller.beginFolderCreation()
        controller.pendingFolderName = "   " // Whitespace only
        
        controller.confirmFolderCreation()
        
        // Should show error
        XCTAssertTrue(controller.isCreatingFolder) // Still in creation mode
        XCTAssertEqual(controller.folderCreationError, "Folder name cannot be empty")
    }
    
    func testConfirmFolderCreationWithInvalidSlash() {
        controller.openFolder(testFolderURL)
        controller.beginFolderCreation()
        controller.pendingFolderName = "invalid/name"
        
        controller.confirmFolderCreation()
        
        // Should show error
        XCTAssertTrue(controller.isCreatingFolder)
        XCTAssertEqual(controller.folderCreationError, "Name contains invalid characters")
    }
    
    func testConfirmFolderCreationWithInvalidColon() {
        controller.openFolder(testFolderURL)
        controller.beginFolderCreation()
        controller.pendingFolderName = "invalid:name"
        
        controller.confirmFolderCreation()
        
        // Should show error
        XCTAssertTrue(controller.isCreatingFolder)
        XCTAssertEqual(controller.folderCreationError, "Name contains invalid characters")
    }
    
    func testConfirmFolderCreationWithDuplicateName() {
        // Create an existing folder
        let existingURL = testFolderURL.appendingPathComponent("ExistingFolder")
        try? FileManager.default.createDirectory(at: existingURL, withIntermediateDirectories: false)
        
        controller.openFolder(testFolderURL)
        controller.beginFolderCreation()
        controller.pendingFolderName = "ExistingFolder"
        
        controller.confirmFolderCreation()
        
        // Should show error
        XCTAssertTrue(controller.isCreatingFolder)
        XCTAssertEqual(controller.folderCreationError, "A folder with this name already exists")
    }
    
    func testConfirmFolderCreationTrimsWhitespace() {
        controller.openFolder(testFolderURL)
        controller.beginFolderCreation()
        controller.pendingFolderName = "  TrimmedName  "
        
        controller.confirmFolderCreation()
        
        // Should succeed with trimmed name
        XCTAssertFalse(controller.isCreatingFolder)
        
        let createdURL = testFolderURL.appendingPathComponent("TrimmedName")
        XCTAssertTrue(FileManager.default.fileExists(atPath: createdURL.path))
    }
    
    // MARK: - Multiple Operations
    
    func testCanCreateMultipleFolders() {
        controller.openFolder(testFolderURL)
        
        // Create first folder
        controller.beginFolderCreation()
        controller.pendingFolderName = "Folder1"
        controller.confirmFolderCreation()
        
        // Create second folder
        controller.beginFolderCreation()
        controller.pendingFolderName = "Folder2"
        controller.confirmFolderCreation()
        
        // Both should exist
        XCTAssertTrue(FileManager.default.fileExists(atPath: testFolderURL.appendingPathComponent("Folder1").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: testFolderURL.appendingPathComponent("Folder2").path))
    }
}
