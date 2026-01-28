import XCTest
@testable import markjason

final class SidebarStoreTests: XCTestCase {
    
    var store: SidebarStore!
    let testURL1 = URL(fileURLWithPath: "/tmp/test-sidebar-1.md")
    let testURL2 = URL(fileURLWithPath: "/tmp/test-sidebar-2.md")
    let testFolderURL = URL(fileURLWithPath: "/tmp/test-sidebar-folder")
    
    override func setUp() {
        super.setUp()
        store = SidebarStore.shared
        // Clear pins and recents for clean test state
        clearTestState()
    }
    
    override func tearDown() {
        clearTestState()
        super.tearDown()
    }
    
    private func clearTestState() {
        // Remove test entries from pins
        store.pins.filter { $0.path.hasPrefix("/tmp/test-sidebar") }.forEach { entry in
            if store.isPinned(url: entry.url) {
                store.togglePin(url: entry.url, isDirectory: entry.isDirectory)
            }
        }
        // Remove test entries from recents
        var recents = store.recents
        recents.removeAll { $0.path.hasPrefix("/tmp/test-sidebar") }
        store.recents = recents
    }
    
    // MARK: - Pin Tests
    
    func testTogglePinAddsItem() {
        let initialCount = store.pins.count
        
        store.togglePin(url: testURL1, isDirectory: false)
        
        XCTAssertEqual(store.pins.count, initialCount + 1)
        XCTAssertTrue(store.isPinned(url: testURL1))
    }
    
    func testTogglePinRemovesExistingItem() {
        store.togglePin(url: testURL1, isDirectory: false)
        XCTAssertTrue(store.isPinned(url: testURL1))
        
        store.togglePin(url: testURL1, isDirectory: false)
        
        XCTAssertFalse(store.isPinned(url: testURL1))
    }
    
    func testIsPinnedReturnsFalseForUnpinnedItem() {
        XCTAssertFalse(store.isPinned(url: testURL1))
    }
    
    func testPinMultipleItems() {
        store.togglePin(url: testURL1, isDirectory: false)
        store.togglePin(url: testURL2, isDirectory: false)
        store.togglePin(url: testFolderURL, isDirectory: true)
        
        XCTAssertTrue(store.isPinned(url: testURL1))
        XCTAssertTrue(store.isPinned(url: testURL2))
        XCTAssertTrue(store.isPinned(url: testFolderURL))
    }
    
    func testPinPreservesDirectoryFlag() {
        store.togglePin(url: testFolderURL, isDirectory: true)
        
        let pinnedEntry = store.pins.first { $0.path == testFolderURL.path }
        XCTAssertNotNil(pinnedEntry)
        XCTAssertTrue(pinnedEntry?.isDirectory ?? false)
    }
    
    // MARK: - Recent Tests
    
    func testAddRecentAddsItem() {
        let initialCount = store.recents.count
        
        store.addRecent(url: testURL1, isDirectory: false)
        
        XCTAssertEqual(store.recents.count, initialCount + 1)
        XCTAssertTrue(store.recents.contains { $0.path == testURL1.path })
    }
    
    func testAddRecentMovesExistingToTop() {
        store.addRecent(url: testURL1, isDirectory: false)
        store.addRecent(url: testURL2, isDirectory: false)
        
        // testURL2 should be at top
        XCTAssertEqual(store.recents.first { $0.path.hasPrefix("/tmp/test-sidebar") }?.path, testURL2.path)
        
        store.addRecent(url: testURL1, isDirectory: false)
        
        // Now testURL1 should be at top
        XCTAssertEqual(store.recents.first { $0.path.hasPrefix("/tmp/test-sidebar") }?.path, testURL1.path)
    }
    
    func testAddRecentUpdatesLastAccess() {
        store.addRecent(url: testURL1, isDirectory: false)
        let firstAccess = store.recents.first { $0.path == testURL1.path }?.lastAccess
        
        // Wait a tiny bit
        Thread.sleep(forTimeInterval: 0.01)
        
        store.addRecent(url: testURL1, isDirectory: false)
        let secondAccess = store.recents.first { $0.path == testURL1.path }?.lastAccess
        
        XCTAssertNotNil(firstAccess)
        XCTAssertNotNil(secondAccess)
        XCTAssertGreaterThan(secondAccess!, firstAccess!)
    }
    
    func testAddRecentPreservesDirectoryFlag() {
        store.addRecent(url: testFolderURL, isDirectory: true)
        
        let recentEntry = store.recents.first { $0.path == testFolderURL.path }
        XCTAssertNotNil(recentEntry)
        XCTAssertTrue(recentEntry?.isDirectory ?? false)
    }
    
    // MARK: - SidebarEntry Tests
    
    func testSidebarEntryURLProperty() {
        let entry = SidebarEntry(url: testURL1, isDirectory: false)
        
        XCTAssertEqual(entry.url.path, testURL1.path)
    }
    
    func testSidebarEntryHasUniqueID() {
        let entry1 = SidebarEntry(url: testURL1, isDirectory: false)
        let entry2 = SidebarEntry(url: testURL1, isDirectory: false)
        
        XCTAssertNotEqual(entry1.id, entry2.id)
    }
    
    func testSidebarEntryHashable() {
        let entry1 = SidebarEntry(url: testURL1, isDirectory: false)
        let entry2 = SidebarEntry(url: testURL2, isDirectory: false)
        
        var set = Set<SidebarEntry>()
        set.insert(entry1)
        set.insert(entry2)
        
        XCTAssertEqual(set.count, 2)
    }
}
