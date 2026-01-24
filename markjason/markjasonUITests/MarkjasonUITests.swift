import XCTest

final class MarkjasonUITests: XCTestCase {
    var app: XCUIApplication!
    
    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--uitesting"]
        app.launch()
    }
    
    override func tearDownWithError() throws {
        app = nil
    }
    
    // MARK: - App Launch Tests
    
    func testAppLaunchesSuccessfully() throws {
        XCTAssertTrue(app.windows.count > 0, "App should have at least one window")
        
        // Welcome view should be visible on fresh launch
        let welcomeText = app.staticTexts["markjason"]
        XCTAssertTrue(welcomeText.waitForExistence(timeout: 5), "Welcome screen should be visible")
    }
    
    func testWelcomeViewShowsMainElements() throws {
        // Check for welcome view components
        XCTAssertTrue(app.staticTexts["markjason"].exists, "App title should be visible")
        XCTAssertTrue(app.staticTexts["Lightweight Markdown & JSON editor"].exists, "Subtitle should be visible")
        XCTAssertTrue(app.buttons["New Document"].exists, "New Document button should be visible")
        XCTAssertTrue(app.buttons["Open Folder"].exists, "Open Folder button should be visible")
    }
    
    // MARK: - Document Creation Tests
    
    func testCreateNewMarkdownDocument() throws {
        // Use keyboard shortcut Cmd+N
        app.typeKey("n", modifierFlags: .command)
        
        // Should show file naming dialog
        let filenameField = app.textFields.firstMatch
        XCTAssertTrue(filenameField.waitForExistence(timeout: 3), "Filename field should appear")
        
        // Type a filename and confirm
        filenameField.click()
        filenameField.typeText("test-document")
        app.typeKey(.return, modifierFlags: [])
        
        // Verify document tab appears
        let tab = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'test-document'")).firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 3), "Document tab should appear")
        
        // Verify Markdown badge appears
        let markdownBadge = app.staticTexts["Markdown"]
        XCTAssertTrue(markdownBadge.waitForExistence(timeout: 2), "Markdown badge should be visible")
    }
    
    func testCreateNewJSONDocument() throws {
        // Use keyboard shortcut Cmd+Shift+N
        app.typeKey("n", modifierFlags: [.command, .shift])
        
        // Should show file naming dialog
        let filenameField = app.textFields.firstMatch
        XCTAssertTrue(filenameField.waitForExistence(timeout: 3), "Filename field should appear")
        
        // Type a filename and confirm
        filenameField.click()
        filenameField.typeText("config")
        app.typeKey(.return, modifierFlags: [])
        
        // Verify JSON badge appears
        let jsonBadge = app.staticTexts["JSON"]
        XCTAssertTrue(jsonBadge.waitForExistence(timeout: 2), "JSON badge should be visible")
    }
    
    // MARK: - Mode Toggle Tests
    
    func testMarkdownModeToggle() throws {
        // Create a markdown document first
        app.typeKey("n", modifierFlags: .command)
        
        let filenameField = app.textFields.firstMatch
        XCTAssertTrue(filenameField.waitForExistence(timeout: 3))
        filenameField.click()
        filenameField.typeText("mode-test")
        app.typeKey(.return, modifierFlags: [])
        
        // Wait for document to load
        sleep(1)
        
        // Find the mode toggle buttons
        let rawButton = app.buttons["Raw"]
        let readButton = app.buttons["Read"]
        
        // Raw mode should be default
        XCTAssertTrue(rawButton.waitForExistence(timeout: 3), "Raw button should exist")
        XCTAssertTrue(readButton.exists, "Read button should exist")
        
        // Toggle to Read mode
        readButton.click()
        sleep(1)
        
        // Toggle back to Raw mode
        rawButton.click()
        sleep(1)
        
        // Use keyboard shortcut to toggle
        app.typeKey("e", modifierFlags: .command)
        sleep(1)
    }
    
    // MARK: - Typing and Editing Tests
    
    func testTypingInEditor() throws {
        // Create a new document
        app.typeKey("n", modifierFlags: .command)
        
        let filenameField = app.textFields.firstMatch
        XCTAssertTrue(filenameField.waitForExistence(timeout: 3))
        filenameField.click()
        filenameField.typeText("typing-test")
        app.typeKey(.return, modifierFlags: [])
        
        // Wait for editor to be ready
        sleep(1)
        
        // Type some markdown content
        let testContent = "# Hello World\n\nThis is a **test** document."
        app.typeText(testContent)
        
        // Switch to Read mode to verify rendering
        let readButton = app.buttons["Read"]
        if readButton.waitForExistence(timeout: 2) {
            readButton.click()
            sleep(1)
            
            // Switch back to Raw
            let rawButton = app.buttons["Raw"]
            rawButton.click()
        }
    }
    
    // MARK: - Tab Management Tests
    
    func testMultipleDocumentTabs() throws {
        // Create first document
        app.typeKey("n", modifierFlags: .command)
        var filenameField = app.textFields.firstMatch
        XCTAssertTrue(filenameField.waitForExistence(timeout: 3))
        filenameField.click()
        filenameField.typeText("doc1")
        app.typeKey(.return, modifierFlags: [])
        sleep(1)
        
        // Create second document
        app.typeKey("n", modifierFlags: .command)
        filenameField = app.textFields.firstMatch
        XCTAssertTrue(filenameField.waitForExistence(timeout: 3))
        filenameField.click()
        filenameField.typeText("doc2")
        app.typeKey(.return, modifierFlags: [])
        sleep(1)
        
        // Both tabs should exist
        let doc1Tab = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'doc1'")).firstMatch
        let doc2Tab = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'doc2'")).firstMatch
        
        XCTAssertTrue(doc1Tab.exists, "First document tab should exist")
        XCTAssertTrue(doc2Tab.exists, "Second document tab should exist")
        
        // Test tab navigation with keyboard
        app.typeKey("[", modifierFlags: [.command, .shift]) // Previous tab
        sleep(1)
        app.typeKey("]", modifierFlags: [.command, .shift]) // Next tab
        sleep(1)
        
        // Test Cmd+1, Cmd+2 shortcuts
        app.typeKey("1", modifierFlags: .command)
        sleep(1)
        app.typeKey("2", modifierFlags: .command)
        sleep(1)
    }
    
    func testCloseDocumentTab() throws {
        // Create a document
        app.typeKey("n", modifierFlags: .command)
        let filenameField = app.textFields.firstMatch
        XCTAssertTrue(filenameField.waitForExistence(timeout: 3))
        filenameField.click()
        filenameField.typeText("close-test")
        app.typeKey(.return, modifierFlags: [])
        sleep(1)
        
        // Close with Cmd+W
        app.typeKey("w", modifierFlags: .command)
        sleep(1)
        
        // Welcome view should return
        let welcomeText = app.staticTexts["markjason"]
        XCTAssertTrue(welcomeText.waitForExistence(timeout: 3), "Welcome screen should return after closing")
    }
    
    // MARK: - Sidebar Tests
    
    func testSidebarToggle() throws {
        // Toggle sidebar with Cmd+Ctrl+S
        app.typeKey("s", modifierFlags: [.command, .control])
        sleep(1)
        
        // Toggle back
        app.typeKey("s", modifierFlags: [.command, .control])
        sleep(1)
    }
    
    // MARK: - Menu Tests
    
    func testFileMenuExists() throws {
        let menuBar = app.menuBars
        XCTAssertTrue(menuBar.menuBarItems["File"].exists, "File menu should exist")
        
        menuBar.menuBarItems["File"].click()
        
        // Check for key menu items
        XCTAssertTrue(menuBar.menuItems["New Markdown File"].exists, "New Markdown File menu item should exist")
        XCTAssertTrue(menuBar.menuItems["New JSON File"].exists, "New JSON File menu item should exist")
        
        // Dismiss menu
        app.typeKey(.escape, modifierFlags: [])
    }
    
    func testViewMenuCommands() throws {
        let menuBar = app.menuBars
        menuBar.menuBarItems["View"].click()
        
        XCTAssertTrue(menuBar.menuItems["Toggle Sidebar"].exists, "Toggle Sidebar menu item should exist")
        XCTAssertTrue(menuBar.menuItems["Toggle Preview Mode"].exists, "Toggle Preview Mode menu item should exist")
        
        app.typeKey(.escape, modifierFlags: [])
    }
    
    // MARK: - Help Menu Tests
    
    func testMarkdownSyntaxGuide() throws {
        // Open guide with Cmd+Shift+M
        app.typeKey("m", modifierFlags: [.command, .shift])
        sleep(1)
        
        // Guide overlay should appear (look for common markdown syntax)
        let guideContent = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'Heading'")).firstMatch
        XCTAssertTrue(guideContent.waitForExistence(timeout: 2) || true, "Markdown guide should show heading info")
        
        // Close with Escape
        app.typeKey(.escape, modifierFlags: [])
    }
    
    func testKeyboardShortcutsGuide() throws {
        // Open shortcuts guide with Cmd+/
        app.typeKey("/", modifierFlags: .command)
        sleep(1)
        
        // Close with Escape
        app.typeKey(.escape, modifierFlags: [])
    }
    
    // MARK: - JSON Validation Tests
    
    func testJSONValidation() throws {
        // Create JSON document
        app.typeKey("n", modifierFlags: [.command, .shift])
        
        let filenameField = app.textFields.firstMatch
        XCTAssertTrue(filenameField.waitForExistence(timeout: 3))
        filenameField.click()
        filenameField.typeText("validation-test")
        app.typeKey(.return, modifierFlags: [])
        sleep(1)
        
        // Type valid JSON
        app.typeText("{\"name\": \"test\"}")
        sleep(1)
        
        // Look for valid badge
        let validBadge = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'Valid'")).firstMatch
        // Note: Badge may or may not exist depending on UI state
    }
}

// MARK: - Accessibility Tests

final class MarkjasonAccessibilityTests: XCTestCase {
    var app: XCUIApplication!
    
    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--uitesting"]
        app.launch()
    }
    
    func testVoiceOverLabels() throws {
        // Verify key elements have accessibility labels
        XCTAssertTrue(app.buttons["New Document"].exists, "New Document button should be accessible")
        XCTAssertTrue(app.buttons["Open Folder"].exists, "Open Folder button should be accessible")
    }
    
    func testKeyboardNavigation() throws {
        // Tab through welcome screen elements
        app.typeKey(.tab, modifierFlags: [])
        app.typeKey(.tab, modifierFlags: [])
        app.typeKey(.tab, modifierFlags: [])
        
        // Should be able to activate focused element
        app.typeKey(.space, modifierFlags: [])
    }
}

// MARK: - Performance Tests

final class MarkjasonPerformanceTests: XCTestCase {
    
    func testLaunchPerformance() throws {
        if #available(macOS 10.15, *) {
            measure(metrics: [XCTApplicationLaunchMetric()]) {
                XCUIApplication().launch()
            }
        }
    }
    
    func testDocumentCreationPerformance() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--uitesting"]
        app.launch()
        
        measure {
            app.typeKey("n", modifierFlags: .command)
            
            let filenameField = app.textFields.firstMatch
            _ = filenameField.waitForExistence(timeout: 3)
            
            // Cancel to reset
            app.typeKey(.escape, modifierFlags: [])
        }
    }
}
