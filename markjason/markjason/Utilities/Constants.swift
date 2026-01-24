import Foundation

enum Constants {
    // MARK: - Timing
    static let autoSaveDebounceInterval: TimeInterval = 0.5
    static let validationDebounceInterval: TimeInterval = 0.3

    // MARK: - User Defaults Keys
    enum UserDefaultsKey {
        static let autoSaveEnabled = "autoSaveEnabled"
        static let markdownPreviewMode = "markdownPreviewMode"
        static let folderBookmarks = "folderBookmarks"
    }
}
