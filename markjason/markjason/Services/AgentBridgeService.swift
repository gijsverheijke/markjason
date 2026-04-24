import AppKit
import Foundation
import SwiftUI

enum AgentBridgeExternalChangeMode: String, CaseIterable, Identifiable {
    case showDiff
    case autoAccept

    var id: String { rawValue }

    var label: String {
        switch self {
        case .showDiff: return "Show diff"
        case .autoAccept: return "Auto-accept"
        }
    }
}

struct AgentBridgeNotification: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let body: String
    let path: String?
}

private struct AgentBridgeWatchedFile: Codable, Identifiable, Equatable {
    var id: String { path }
    let path: String
    let bookmarkData: Data?
}

private struct AgentBridgeFileFingerprint: Equatable {
    let modificationDate: Date?
    let size: Int?
}

private struct AgentBridgeCommand: Decodable {
    let type: String
    let title: String?
    let body: String?
    let path: String?
}

@Observable
final class AgentBridgeService {
    static let shared = AgentBridgeService()

    var activeNotification: AgentBridgeNotification?
    var changedPaths: Set<String> = []
    var pendingChangesByPath: [String: AgentBridgePendingChange] = [:]

    var onExternalFileChanged: ((URL) -> Void)?

    private let store: BridgeHistoryStore
    private let fileManager = FileManager.default
    private var watchedFiles: [AgentBridgeWatchedFile] = []
    private var openFilePaths: Set<String> = []
    private var knownFingerprints: [String: AgentBridgeFileFingerprint] = [:]
    private var knownTextByPath: [String: String] = [:]
    private var pollTimer: Timer?
    private var inboxOffset: UInt64 = 0
    private var isPolling = false

    private let watchedDefaultsKey = "agentBridgeWatchedFiles"
    private let maxReadBytes = 1_200_000

    var bridgeFolderURL: URL {
        store.bridgeFolderURL
    }

    init(store: BridgeHistoryStore = .shared) {
        self.store = store
        watchedFiles = Self.loadWatchedFiles(key: watchedDefaultsKey)
    }

    func startIfNeeded() {
        guard AppSettings.shared.agentBridgeEnabled else {
            stopPolling()
            return
        }

        store.ensureFolders()
        guard pollTimer == nil else { return }
        pollTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            self?.poll()
        }
        poll()
    }

    func stopPolling() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    func syncOpenDocuments(_ documents: [OpenDocument]) {
        openFilePaths = Set(documents.compactMap { $0.url?.standardizedFileURL.path })
        for document in documents {
            prime(document: document)
        }
    }

    func prime(document: OpenDocument) {
        guard let url = document.url, isSupported(url: url) else { return }
        let path = url.standardizedFileURL.path
        guard pendingChangesByPath[path] == nil,
              knownTextByPath[path] == nil else { return }
        knownTextByPath[path] = document.text
        knownFingerprints[path] = fingerprint(for: url)
    }

    func isTracked(url: URL?) -> Bool {
        guard AppSettings.shared.agentBridgeEnabled,
              let url,
              isSupported(url: url) else { return false }
        let path = url.standardizedFileURL.path
        return openFilePaths.contains(path) || watchedFiles.contains(where: { $0.path == path })
    }

    func isExplicitlyWatched(url: URL?) -> Bool {
        guard let url else { return false }
        let path = url.standardizedFileURL.path
        return watchedFiles.contains { $0.path == path }
    }

    func hasPendingChange(url: URL?) -> Bool {
        guard let url else { return false }
        return pendingChangesByPath[url.standardizedFileURL.path] != nil
    }

    func pendingChange(for document: OpenDocument) -> AgentBridgePendingChange? {
        guard let path = document.url?.standardizedFileURL.path else { return nil }
        return pendingChangesByPath[path]
    }

    func toggleWatch(url: URL?) {
        guard let url, isSupported(url: url) else { return }
        if isExplicitlyWatched(url: url) {
            removeWatch(url: url)
        } else {
            addWatch(url: url)
        }
    }

    func addWatch(url: URL) {
        guard isSupported(url: url) else { return }
        let standardized = url.standardizedFileURL
        let path = standardized.path
        guard !watchedFiles.contains(where: { $0.path == path }) else { return }

        let didStartAccess = standardized.startAccessingSecurityScopedResource()
        let bookmark = try? standardized.bookmarkData(
            options: .withSecurityScope,
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        )
        if didStartAccess {
            standardized.stopAccessingSecurityScopedResource()
        }

        watchedFiles.append(AgentBridgeWatchedFile(path: path, bookmarkData: bookmark))
        saveWatchedFiles()
        prime(url: standardized)
        startIfNeeded()
    }

    func noteHumanSaved(document: OpenDocument) {
        guard let url = document.url, isTracked(url: url) else { return }
        let path = url.standardizedFileURL.path
        knownTextByPath[path] = document.text
        knownFingerprints[path] = fingerprint(for: url)
        changedPaths.remove(path)
        pendingChangesByPath.removeValue(forKey: path)
        store.appendOutbound([
            "type": "human_saved",
            "path": path,
            "timestamp": isoTimestamp()
        ])
    }

    func recordExternalChange(for document: OpenDocument, completion: @escaping (AgentBridgePendingChange?) -> Void) {
        guard let url = document.url, isTracked(url: url) else {
            completion(nil)
            return
        }

        let path = url.standardizedFileURL.path
        let oldText = knownTextByPath[path] ?? document.text
        readText(url: url) { [weak self] newText in
            guard let self, let newText else {
                DispatchQueue.main.async { completion(nil) }
                return
            }

            if self.knownTextByPath[path] == newText,
               let existing = self.pendingChangesByPath[path] {
                DispatchQueue.main.async { completion(existing) }
                return
            }

            DispatchQueue.global(qos: .utility).async {
                let event = self.store.recordChange(
                    path: path,
                    oldText: oldText,
                    newText: newText,
                    source: "external",
                    retentionDays: AppSettings.shared.agentBridgeHistoryRetentionDays
                )
                self.store.appendOutbound([
                    "type": "file_changed",
                    "path": path,
                    "timestamp": self.isoTimestamp(event.timestamp),
                    "source": "external",
                    "diff": event.diff
                ])

                DispatchQueue.main.async {
                    let pending = AgentBridgePendingChange(
                        event: event,
                        oldText: oldText,
                        newText: newText,
                        inlineReview: AgentBridgeInlineDiffBuilder.make(
                            path: path,
                            oldText: oldText,
                            newText: newText,
                            eventId: event.id
                        )
                    )
                    self.knownTextByPath[path] = newText
                    self.knownFingerprints[path] = self.fingerprint(for: url)
                    self.pendingChangesByPath[path] = pending
                    self.changedPaths.insert(path)
                    completion(pending)
                }
            }
        }
    }

    func acceptChange(for document: OpenDocument) {
        guard let url = document.url else { return }
        let path = url.standardizedFileURL.path
        changedPaths.remove(path)
        pendingChangesByPath.removeValue(forKey: path)
        store.appendOutbound([
            "type": "change_accepted",
            "path": path,
            "timestamp": isoTimestamp()
        ])
    }

    func keepLocalChange(for document: OpenDocument) {
        guard let url = document.url else { return }
        let path = url.standardizedFileURL.path
        changedPaths.remove(path)
        pendingChangesByPath.removeValue(forKey: path)
        knownTextByPath[path] = document.text
        knownFingerprints[path] = fingerprint(for: url)
        store.appendOutbound([
            "type": "change_kept_local",
            "path": path,
            "timestamp": isoTimestamp()
        ])
    }

    func dismissPendingChange(for document: OpenDocument) {
        guard let path = document.url?.standardizedFileURL.path else { return }
        pendingChangesByPath.removeValue(forKey: path)
        changedPaths.remove(path)
    }

    private func removeWatch(url: URL) {
        let path = url.standardizedFileURL.path
        watchedFiles.removeAll { $0.path == path }
        saveWatchedFiles()
    }

    private func poll() {
        guard AppSettings.shared.agentBridgeEnabled, !isPolling else { return }
        isPolling = true
        pollInbox()
        pollFiles()
        isPolling = false
    }

    private func pollFiles() {
        let urls = candidateURLs()
        for url in urls {
            let path = url.standardizedFileURL.path
            guard isSupported(url: url), let current = fingerprint(for: url) else { continue }

            if knownFingerprints[path] == nil {
                prime(url: url)
                continue
            }

            guard knownFingerprints[path] != current else { continue }

            if let document = DocumentManager.shared.openDocuments.first(where: { $0.url?.standardizedFileURL.path == path }) {
                recordExternalChange(for: document) { [weak self] _ in
                    self?.onExternalFileChanged?(url)
                }
            } else {
                recordWatchedFileChange(url: url)
            }
        }
    }

    private func recordWatchedFileChange(url: URL) {
        let path = url.standardizedFileURL.path
        let oldText = knownTextByPath[path] ?? ""
        readText(url: url) { [weak self] newText in
            guard let self, let newText else { return }
            DispatchQueue.global(qos: .utility).async {
                let event = self.store.recordChange(
                    path: path,
                    oldText: oldText,
                    newText: newText,
                    source: "external",
                    retentionDays: AppSettings.shared.agentBridgeHistoryRetentionDays
                )
                self.store.appendOutbound([
                    "type": "file_changed",
                    "path": path,
                    "timestamp": self.isoTimestamp(event.timestamp),
                    "source": "external",
                    "diff": event.diff
                ])
                DispatchQueue.main.async {
                    let pending = AgentBridgePendingChange(
                        event: event,
                        oldText: oldText,
                        newText: newText,
                        inlineReview: AgentBridgeInlineDiffBuilder.make(
                            path: path,
                            oldText: oldText,
                            newText: newText,
                            eventId: event.id
                        )
                    )
                    self.knownTextByPath[path] = newText
                    self.knownFingerprints[path] = self.fingerprint(for: url)
                    self.pendingChangesByPath[path] = pending
                    self.changedPaths.insert(path)
                }
            }
        }
    }

    private func pollInbox() {
        store.ensureFolders()
        guard let fileHandle = try? FileHandle(forReadingFrom: store.inboxURL) else { return }
        defer { try? fileHandle.close() }

        let fileSize = (try? fileHandle.seekToEnd()) ?? 0
        if inboxOffset > fileSize {
            inboxOffset = 0
        }
        try? fileHandle.seek(toOffset: inboxOffset)
        let data = (try? fileHandle.readToEnd()) ?? Data()
        inboxOffset = fileSize

        guard !data.isEmpty,
              let raw = String(data: data, encoding: .utf8) else { return }

        let decoder = JSONDecoder()
        for line in raw.split(separator: "\n", omittingEmptySubsequences: true) {
            guard let lineData = String(line).data(using: .utf8),
                  let command = try? decoder.decode(AgentBridgeCommand.self, from: lineData) else { continue }
            handle(command: command)
        }
    }

    private func handle(command: AgentBridgeCommand) {
        DispatchQueue.main.async {
            switch command.type {
            case "notify":
                self.activeNotification = AgentBridgeNotification(
                    title: command.title ?? "Agent Bridge",
                    body: command.body ?? "",
                    path: command.path
                )
                DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
                    guard self?.activeNotification?.path == command.path else { return }
                    self?.activeNotification = nil
                }
            case "open":
                guard let url = self.supportedCommandURL(command.path) else { return }
                NotificationCenter.default.post(name: .openDocument, object: url)
            case "watch":
                guard let url = self.supportedCommandURL(command.path) else { return }
                self.addWatch(url: url)
            default:
                return
            }
        }
    }

    private func supportedCommandURL(_ path: String?) -> URL? {
        guard let path else { return nil }
        let url = URL(fileURLWithPath: NSString(string: path).expandingTildeInPath).standardizedFileURL
        guard isSupported(url: url),
              fileManager.fileExists(atPath: url.path),
              fileManager.isReadableFile(atPath: url.path) else { return nil }
        return url
    }

    private func candidateURLs() -> [URL] {
        var seen = Set<String>()
        var urls: [URL] = []

        for path in openFilePaths {
            appendCandidate(URL(fileURLWithPath: path), seen: &seen, urls: &urls)
        }

        for file in watchedFiles {
            let url = resolveWatchedFile(file) ?? URL(fileURLWithPath: file.path)
            appendCandidate(url, seen: &seen, urls: &urls)
        }

        return urls
    }

    private func appendCandidate(_ url: URL, seen: inout Set<String>, urls: inout [URL]) {
        let path = url.standardizedFileURL.path
        guard !seen.contains(path) else { return }
        seen.insert(path)
        urls.append(url.standardizedFileURL)
    }

    private func resolveWatchedFile(_ file: AgentBridgeWatchedFile) -> URL? {
        guard let data = file.bookmarkData else { return nil }
        var isStale = false
        return try? URL(
            resolvingBookmarkData: data,
            options: .withSecurityScope,
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        )
    }

    private func prime(url: URL) {
        let path = url.standardizedFileURL.path
        guard pendingChangesByPath[path] == nil,
              knownTextByPath[path] == nil else { return }
        readText(url: url) { [weak self] text in
            guard let self, let text else { return }
            DispatchQueue.main.async {
                guard self.pendingChangesByPath[path] == nil,
                      self.knownTextByPath[path] == nil else { return }
                self.knownTextByPath[path] = text
                self.knownFingerprints[path] = self.fingerprint(for: url)
            }
        }
    }

    private func readText(url: URL, completion: @escaping (String?) -> Void) {
        DispatchQueue.global(qos: .utility).async {
            let didStartAccess = url.startAccessingSecurityScopedResource()
            defer {
                if didStartAccess {
                    url.stopAccessingSecurityScopedResource()
                }
            }

            guard let attrs = try? self.fileManager.attributesOfItem(atPath: url.path),
                  let size = attrs[.size] as? Int,
                  size <= self.maxReadBytes,
                  let data = try? Data(contentsOf: url),
                  let text = String(data: data, encoding: .utf8) else {
                completion(nil)
                return
            }
            completion(text)
        }
    }

    private func fingerprint(for url: URL) -> AgentBridgeFileFingerprint? {
        guard let attrs = try? fileManager.attributesOfItem(atPath: url.path) else { return nil }
        return AgentBridgeFileFingerprint(
            modificationDate: attrs[.modificationDate] as? Date,
            size: attrs[.size] as? Int
        )
    }

    private func isSupported(url: URL) -> Bool {
        let name = url.lastPathComponent.lowercased()
        if name.hasPrefix(".env") { return true }
        switch url.pathExtension.lowercased() {
        case "md", "markdown", "mdx", "mdoc", "mdown", "mkd", "mkdn", "json", "jsonc", "env":
            return true
        default:
            return false
        }
    }

    private func saveWatchedFiles() {
        if let data = try? JSONEncoder().encode(watchedFiles) {
            UserDefaults.standard.set(data, forKey: watchedDefaultsKey)
        }
    }

    private static func loadWatchedFiles(key: String) -> [AgentBridgeWatchedFile] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let files = try? JSONDecoder().decode([AgentBridgeWatchedFile].self, from: data) else {
            return []
        }
        return files
    }

    private func isoTimestamp(_ date: Date = Date()) -> String {
        ISO8601DateFormatter().string(from: date)
    }
}
