import Foundation
import SwiftUI

@Observable
class AppSettings {
    static let shared = AppSettings()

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

    private init() {
        self.autoSaveEnabled = UserDefaults.standard.object(forKey: "autoSaveEnabled") as? Bool ?? true
        self.hasLaunchedBefore = UserDefaults.standard.bool(forKey: "hasLaunchedBefore")
        self.markdownPreviewMode = UserDefaults.standard.bool(forKey: "markdownPreviewMode")
        self.jsonReadMode = UserDefaults.standard.bool(forKey: "jsonReadMode")
        self.envReadMode = UserDefaults.standard.bool(forKey: "envReadMode")

        if let path = UserDefaults.standard.string(forKey: "lastOpenedFolderPath") {
            self.lastOpenedFolderURL = URL(fileURLWithPath: path)
        } else {
            self.lastOpenedFolderURL = nil
        }
    }
}
