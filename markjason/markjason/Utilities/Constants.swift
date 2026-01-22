import Foundation

enum Constants {
    // MARK: - App Info
    static let appName = "markjason"
    static let appVersion = "1.0.0"

    // MARK: - File Extensions
    static let supportedExtensions = ["md", "markdown", "json"]
    static let markdownExtensions = ["md", "markdown"]
    static let jsonExtensions = ["json"]

    // MARK: - Timing
    static let autoSaveDebounceInterval: TimeInterval = 0.5
    static let validationDebounceInterval: TimeInterval = 0.3
    static let fileWatcherDebounceInterval: TimeInterval = 0.5

    // MARK: - UI
    static let sidebarMinWidth: CGFloat = 200
    static let sidebarIdealWidth: CGFloat = 250
    static let sidebarMaxWidth: CGFloat = 400
    static let toolbarHeight: CGFloat = 44

    // MARK: - UTIs
    static let markdownUTI = "net.daringfireball.markdown"
    static let jsonUTI = "public.json"

    // MARK: - User Defaults Keys
    enum UserDefaultsKey {
        static let autoSaveEnabled = "autoSaveEnabled"
        static let hasLaunchedBefore = "hasLaunchedBefore"
        static let lastOpenedFolderPath = "lastOpenedFolderPath"
        static let markdownPreviewMode = "markdownPreviewMode"
        static let folderBookmarks = "folderBookmarks"
    }
}
