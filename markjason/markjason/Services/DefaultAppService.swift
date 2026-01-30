import Foundation
import AppKit
import UniformTypeIdentifiers

class DefaultAppService {
    static let shared = DefaultAppService()

    private init() {}

    func setAsDefaultApp() {
        guard let bundleIdentifier = Bundle.main.bundleIdentifier else { return }

        // Set as default for Markdown files
        if let markdownUTI = UTType(filenameExtension: "md") {
            LSSetDefaultRoleHandlerForContentType(
                markdownUTI.identifier as CFString,
                .all,
                bundleIdentifier as CFString
            )
        }

        // Set as default for JSON files
        LSSetDefaultRoleHandlerForContentType(
            UTType.json.identifier as CFString,
            .all,
            bundleIdentifier as CFString
        )

        // Set as default for Env files
        if let envUTI = UTType(filenameExtension: "env") {
            LSSetDefaultRoleHandlerForContentType(
                envUTI.identifier as CFString,
                .all,
                bundleIdentifier as CFString
            )
        }
    }

    func isDefaultAppForMarkdown() -> Bool {
        guard let bundleIdentifier = Bundle.main.bundleIdentifier,
              let markdownUTI = UTType(filenameExtension: "md")
        else { return false }

        let handler = LSCopyDefaultRoleHandlerForContentType(
            markdownUTI.identifier as CFString,
            .all
        )?.takeRetainedValue() as String?

        return handler == bundleIdentifier
    }

    func isDefaultAppForJSON() -> Bool {
        guard let bundleIdentifier = Bundle.main.bundleIdentifier else { return false }

        let handler = LSCopyDefaultRoleHandlerForContentType(
            UTType.json.identifier as CFString,
            .all
        )?.takeRetainedValue() as String?

        return handler == bundleIdentifier
    }
}
