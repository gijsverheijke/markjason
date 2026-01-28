import XCTest
@testable import markjason

final class SearchOverlayViewModelTests: XCTestCase {
    
    var viewModel: SearchOverlayViewModel!
    
    override func setUp() {
        super.setUp()
        viewModel = SearchOverlayViewModel()
    }
    
    override func tearDown() {
        viewModel = nil
        super.tearDown()
    }
    
    // MARK: - Visibility Tests
    
    func testInitialState() {
        XCTAssertFalse(viewModel.isVisible)
        XCTAssertEqual(viewModel.searchText, "")
        XCTAssertTrue(viewModel.results.isEmpty)
        XCTAssertEqual(viewModel.selectedIndex, 0)
    }
    
    func testShowSetsVisibleTrue() {
        viewModel.show()
        XCTAssertTrue(viewModel.isVisible)
    }
    
    func testHideResetsState() {
        viewModel.show()
        viewModel.searchText = "test"
        viewModel.selectedIndex = 5
        
        viewModel.hide()
        
        XCTAssertFalse(viewModel.isVisible)
        XCTAssertEqual(viewModel.searchText, "")
        XCTAssertTrue(viewModel.results.isEmpty)
        XCTAssertEqual(viewModel.selectedIndex, 0)
    }
    
    // MARK: - Navigation Tests
    
    func testSelectNextWrapsAround() {
        // Manually add some results for testing
        viewModel.results = [
            SearchResult(url: URL(fileURLWithPath: "/test1.md"), isDirectory: false, isPinned: false, category: .recentFiles),
            SearchResult(url: URL(fileURLWithPath: "/test2.md"), isDirectory: false, isPinned: false, category: .recentFiles),
            SearchResult(url: URL(fileURLWithPath: "/test3.md"), isDirectory: false, isPinned: false, category: .recentFiles)
        ]
        viewModel.selectedIndex = 2
        
        viewModel.selectNext()
        
        XCTAssertEqual(viewModel.selectedIndex, 0) // Wraps to start
    }
    
    func testSelectPreviousWrapsAround() {
        viewModel.results = [
            SearchResult(url: URL(fileURLWithPath: "/test1.md"), isDirectory: false, isPinned: false, category: .recentFiles),
            SearchResult(url: URL(fileURLWithPath: "/test2.md"), isDirectory: false, isPinned: false, category: .recentFiles),
            SearchResult(url: URL(fileURLWithPath: "/test3.md"), isDirectory: false, isPinned: false, category: .recentFiles)
        ]
        viewModel.selectedIndex = 0
        
        viewModel.selectPrevious()
        
        XCTAssertEqual(viewModel.selectedIndex, 2) // Wraps to end
    }
    
    func testSelectNextWithEmptyResults() {
        viewModel.results = []
        viewModel.selectedIndex = 0
        
        viewModel.selectNext() // Should not crash
        
        XCTAssertEqual(viewModel.selectedIndex, 0)
    }
    
    func testSelectPreviousWithEmptyResults() {
        viewModel.results = []
        viewModel.selectedIndex = 0
        
        viewModel.selectPrevious() // Should not crash
        
        XCTAssertEqual(viewModel.selectedIndex, 0)
    }
    
    // MARK: - Selected Result Tests
    
    func testSelectedResultReturnsCorrectItem() {
        let result1 = SearchResult(url: URL(fileURLWithPath: "/test1.md"), isDirectory: false, isPinned: false, category: .recentFiles)
        let result2 = SearchResult(url: URL(fileURLWithPath: "/test2.md"), isDirectory: false, isPinned: true, category: .pinned)
        viewModel.results = [result1, result2]
        
        viewModel.selectedIndex = 1
        
        XCTAssertEqual(viewModel.selectedResult?.url.path, "/test2.md")
        XCTAssertTrue(viewModel.selectedResult?.isPinned ?? false)
    }
    
    func testSelectedResultReturnsNilWhenEmpty() {
        viewModel.results = []
        
        XCTAssertNil(viewModel.selectedResult)
    }
    
    func testSelectedResultReturnsNilWhenIndexOutOfBounds() {
        viewModel.results = [
            SearchResult(url: URL(fileURLWithPath: "/test.md"), isDirectory: false, isPinned: false, category: .recentFiles)
        ]
        viewModel.selectedIndex = 10
        
        XCTAssertNil(viewModel.selectedResult)
    }
    
    // MARK: - SearchResult Tests
    
    func testSearchResultDisplayPath() {
        let homeDir = FileManager.default.homeDirectoryForCurrentUser.path
        let result = SearchResult(
            url: URL(fileURLWithPath: "\(homeDir)/Documents/test.md"),
            isDirectory: false,
            isPinned: false,
            category: .recentFiles
        )
        
        XCTAssertEqual(result.displayPath, "~/Documents")
    }
    
    func testSearchResultName() {
        let result = SearchResult(
            url: URL(fileURLWithPath: "/path/to/myfile.md"),
            isDirectory: false,
            isPinned: false,
            category: .recentFiles
        )
        
        XCTAssertEqual(result.name, "myfile.md")
    }
    
    func testSearchResultEquality() {
        let result1 = SearchResult(
            url: URL(fileURLWithPath: "/test.md"),
            isDirectory: false,
            isPinned: false,
            category: .recentFiles
        )
        let result2 = SearchResult(
            url: URL(fileURLWithPath: "/test.md"),
            isDirectory: false,
            isPinned: false,
            category: .recentFiles
        )
        
        XCTAssertEqual(result1, result2)
    }
    
    func testSearchResultInequalityDifferentPinned() {
        let result1 = SearchResult(
            url: URL(fileURLWithPath: "/test.md"),
            isDirectory: false,
            isPinned: false,
            category: .recentFiles
        )
        let result2 = SearchResult(
            url: URL(fileURLWithPath: "/test.md"),
            isDirectory: false,
            isPinned: true,
            category: .pinned
        )
        
        XCTAssertNotEqual(result1, result2)
    }
    
    // MARK: - Category Tests
    
    func testSearchResultCategoryRawValues() {
        XCTAssertEqual(SearchResultCategory.pinned.rawValue, "PINNED")
        XCTAssertEqual(SearchResultCategory.recentFiles.rawValue, "RECENT FILES")
        XCTAssertEqual(SearchResultCategory.recentFolders.rawValue, "RECENT FOLDERS")
        XCTAssertEqual(SearchResultCategory.currentFolder.rawValue, "CURRENT FOLDER")
    }
}
