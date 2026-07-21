import Foundation
import SwiftUI

@Observable
class AppSettings {
    static let shared = AppSettings()

    static let defaultEditorFontSize: CGFloat = 14
    static let minimumEditorFontSize: CGFloat = 10
    static let maximumEditorFontSize: CGFloat = 24
    static let editorFontSizeStep: CGFloat = 1

    private static let editorFontSizeKey = "editorFontSize"
    private let userDefaults: UserDefaults

    var autoSaveEnabled: Bool {
        didSet {
            UserDefaults.standard.set(autoSaveEnabled, forKey: "autoSaveEnabled")
        }
    }

    var lastOpenedFolderURL: URL? {
        didSet {
            if let url = lastOpenedFolderURL {
                UserDefaults.standard.set(url.path, forKey: "lastOpenedFolderPath")
            } else {
                UserDefaults.standard.removeObject(forKey: "lastOpenedFolderPath")
            }
        }
    }

    var hasLaunchedBefore: Bool {
        didSet {
            UserDefaults.standard.set(hasLaunchedBefore, forKey: "hasLaunchedBefore")
        }
    }

    var markdownPreviewMode: Bool {
        didSet {
            UserDefaults.standard.set(markdownPreviewMode, forKey: "markdownPreviewMode")
        }
    }

    var jsonReadMode: Bool {
        didSet {
            UserDefaults.standard.set(jsonReadMode, forKey: "jsonReadMode")
        }
    }

    var envReadMode: Bool {
        didSet {
            UserDefaults.standard.set(envReadMode, forKey: "envReadMode")
        }
    }

    var hasSeenOnboarding: Bool {
        didSet {
            UserDefaults.standard.set(hasSeenOnboarding, forKey: "hasSeenOnboarding")
        }
    }

    var outlineAutoOpen: Bool {
        didSet {
            UserDefaults.standard.set(outlineAutoOpen, forKey: "outlineAutoOpen")
        }
    }

    private(set) var editorFontSize: CGFloat {
        didSet {
            userDefaults.set(Double(editorFontSize), forKey: Self.editorFontSizeKey)
        }
    }

    var canIncreaseEditorFontSize: Bool {
        editorFontSize < Self.maximumEditorFontSize
    }

    var canDecreaseEditorFontSize: Bool {
        editorFontSize > Self.minimumEditorFontSize
    }

    func increaseEditorFontSize() {
        editorFontSize = Self.normalizedEditorFontSize(editorFontSize + Self.editorFontSizeStep)
    }

    func decreaseEditorFontSize() {
        editorFontSize = Self.normalizedEditorFontSize(editorFontSize - Self.editorFontSizeStep)
    }

    func resetEditorFontSize() {
        editorFontSize = Self.defaultEditorFontSize
    }

    /// Security-scoped bookmark for last folder used to create a file
    var lastCreatedFolderBookmark: Data? {
        didSet {
            if let data = lastCreatedFolderBookmark {
                UserDefaults.standard.set(data, forKey: "lastCreatedFolderBookmark")
            } else {
                UserDefaults.standard.removeObject(forKey: "lastCreatedFolderBookmark")
            }
        }
    }

    /// Resolved URL from the last created folder bookmark (returns nil if bookmark is stale)
    var lastCreatedFolderURL: URL? {
        guard let bookmarkData = lastCreatedFolderBookmark else { return nil }
        var isStale = false
        guard let url = try? URL(
            resolvingBookmarkData: bookmarkData,
            options: .withSecurityScope,
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        ) else { return nil }
        
        if isStale {
            // Bookmark is stale, clear it
            lastCreatedFolderBookmark = nil
            return nil
        }
        return url
    }

    /// Save a folder URL as a security-scoped bookmark for file creation
    func saveLastCreatedFolder(_ url: URL) {
        do {
            let bookmarkData = try url.bookmarkData(
                options: .withSecurityScope,
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
            lastCreatedFolderBookmark = bookmarkData
        } catch {
            print("Failed to create bookmark for last created folder: \(error)")
        }
    }

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        self.autoSaveEnabled = UserDefaults.standard.object(forKey: "autoSaveEnabled") as? Bool ?? true
        self.hasLaunchedBefore = UserDefaults.standard.bool(forKey: "hasLaunchedBefore")
        self.markdownPreviewMode = UserDefaults.standard.bool(forKey: "markdownPreviewMode")
        self.jsonReadMode = UserDefaults.standard.bool(forKey: "jsonReadMode")
        self.envReadMode = UserDefaults.standard.bool(forKey: "envReadMode")
        self.hasSeenOnboarding = UserDefaults.standard.bool(forKey: "hasSeenOnboarding")
        self.outlineAutoOpen = UserDefaults.standard.object(forKey: "outlineAutoOpen") as? Bool ?? true
        self.lastCreatedFolderBookmark = UserDefaults.standard.data(forKey: "lastCreatedFolderBookmark")
        let persistedFontSize = userDefaults.object(forKey: Self.editorFontSizeKey) as? NSNumber
        self.editorFontSize = Self.normalizedEditorFontSize(
            persistedFontSize.map { CGFloat(truncating: $0) } ?? Self.defaultEditorFontSize
        )

        if let path = UserDefaults.standard.string(forKey: "lastOpenedFolderPath") {
            self.lastOpenedFolderURL = URL(fileURLWithPath: path)
        } else {
            self.lastOpenedFolderURL = nil
        }
    }

    private static func normalizedEditorFontSize(_ value: CGFloat) -> CGFloat {
        guard value.isFinite else { return defaultEditorFontSize }
        let stepped = (value / editorFontSizeStep).rounded() * editorFontSizeStep
        return min(max(stepped, minimumEditorFontSize), maximumEditorFontSize)
    }
}
