import Foundation
import SwiftUI

private struct ExternalChangeFileFingerprint: Equatable {
    let modificationDate: Date?
    let size: Int?
}

enum ExternalChangeResolutionUndoKind: String, Equatable {
    case restoreLocalAfterAccept
    case restoreExternalAfterKeepLocal
}

struct ExternalChangeResolutionUndo: Identifiable, Equatable {
    let id: UUID
    let kind: ExternalChangeResolutionUndoKind
    let path: String
    let restoreText: String
    let restoreDocumentType: DocumentType
    let restoreURL: URL?
    let shouldWriteImmediately: Bool
    let restoredTextIsCurrentDiskBaseline: Bool
}

@Observable
final class ExternalChangeReviewService {
    static let shared = ExternalChangeReviewService()

    var pendingChangesByPath: [String: ExternalChangePendingChange] = [:]
    var unseenChangedPaths: Set<String> = []
    var visibleReviewPaths: Set<String> = []
    var resolutionUndoByPath: [String: ExternalChangeResolutionUndo] = [:]

    private let store: ExternalChangeHistoryStore
    private let fileManager = FileManager.default
    private var openFilePaths: Set<String> = []
    private var knownFingerprints: [String: ExternalChangeFileFingerprint] = [:]
    private var knownTextByPath: [String: String] = [:]
    private var pollTimer: Timer?
    private var isPolling = false

    private let maxReadBytes = 1_200_000
    private let historyRetentionDays = 7

    init(store: ExternalChangeHistoryStore = .shared) {
        self.store = store
    }

    func startIfNeeded() {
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
        let paths = Set(documents.compactMap { $0.url?.standardizedFileURL.path })
        openFilePaths = paths
        pendingChangesByPath = pendingChangesByPath.filter { paths.contains($0.key) }
        unseenChangedPaths = unseenChangedPaths.intersection(paths)
        visibleReviewPaths = visibleReviewPaths.intersection(paths)
        resolutionUndoByPath = resolutionUndoByPath.filter { paths.contains($0.key) }

        for document in documents {
            prime(document: document)
        }
    }

    func prime(document: OpenDocument, force: Bool = false) {
        guard !document.isLoading,
              let url = document.url,
              isSupported(url: url) else { return }
        let path = url.standardizedFileURL.path
        guard pendingChangesByPath[path] == nil else { return }
        if force || knownTextByPath[path] == nil {
            knownTextByPath[path] = document.text
            knownFingerprints[path] = fingerprint(for: url)
        }
    }

    func isTracked(url: URL?) -> Bool {
        guard let url, isSupported(url: url) else { return false }
        return openFilePaths.contains(url.standardizedFileURL.path)
    }

    func hasPendingChange(url: URL?) -> Bool {
        guard let url else { return false }
        return pendingChangesByPath[url.standardizedFileURL.path] != nil
    }

    func hasUnseenChange(url: URL?) -> Bool {
        guard let url else { return false }
        return unseenChangedPaths.contains(url.standardizedFileURL.path)
    }

    func pendingChange(for document: OpenDocument) -> ExternalChangePendingChange? {
        guard let path = document.url?.standardizedFileURL.path else { return nil }
        return pendingChangesByPath[path]
    }

    func resolutionUndo(for document: OpenDocument) -> ExternalChangeResolutionUndo? {
        guard let path = document.url?.standardizedFileURL.path else { return nil }
        return resolutionUndoByPath[path]
    }

    func visibleReview(for document: OpenDocument) -> ExternalChangeInlineReview? {
        guard let path = document.url?.standardizedFileURL.path,
              visibleReviewPaths.contains(path) else { return nil }
        return pendingChangesByPath[path]?.inlineReview
    }

    func markSeen(for document: OpenDocument) {
        guard let path = document.url?.standardizedFileURL.path else { return }
        unseenChangedPaths.remove(path)
    }

    func showReview(for document: OpenDocument) {
        guard let path = document.url?.standardizedFileURL.path,
              pendingChangesByPath[path] != nil else { return }
        visibleReviewPaths.insert(path)
        unseenChangedPaths.remove(path)
    }

    func hideReview(for document: OpenDocument) {
        guard let path = document.url?.standardizedFileURL.path else { return }
        visibleReviewPaths.remove(path)
    }

    func noteHumanSaved(document: OpenDocument) {
        guard let url = document.url, isTracked(url: url) else { return }
        let path = url.standardizedFileURL.path
        knownTextByPath[path] = document.text
        knownFingerprints[path] = fingerprint(for: url)
        unseenChangedPaths.remove(path)
        visibleReviewPaths.remove(path)
        pendingChangesByPath.removeValue(forKey: path)
    }

    func recordExternalChange(for document: OpenDocument, completion: @escaping (ExternalChangePendingChange?) -> Void) {
        guard let url = document.url, isTracked(url: url) else {
            completion(nil)
            return
        }

        let path = url.standardizedFileURL.path
        let oldText = pendingChangesByPath[path]?.oldText ?? knownTextByPath[path] ?? document.text
        readText(url: url) { [weak self] newText in
            guard let self, let newText else {
                DispatchQueue.main.async { completion(nil) }
                return
            }

            if let existing = self.pendingChangesByPath[path],
               existing.newText == newText {
                DispatchQueue.main.async {
                    self.knownFingerprints[path] = self.fingerprint(for: url)
                    completion(existing)
                }
                return
            }

            if oldText == newText {
                DispatchQueue.main.async {
                    self.resolutionUndoByPath.removeValue(forKey: path)
                    self.knownTextByPath[path] = newText
                    self.knownFingerprints[path] = self.fingerprint(for: url)
                    completion(nil)
                }
                return
            }

            DispatchQueue.global(qos: .utility).async {
                let event = self.store.recordChange(
                    path: path,
                    oldText: oldText,
                    newText: newText,
                    source: "external",
                    retentionDays: self.historyRetentionDays
                )

                DispatchQueue.main.async {
                    self.resolutionUndoByPath.removeValue(forKey: path)
                    let pending = ExternalChangePendingChange(
                        event: event,
                        oldText: oldText,
                        newText: newText,
                        inlineReview: ExternalChangeInlineDiffBuilder.make(
                            path: path,
                            oldText: oldText,
                            newText: newText,
                            eventId: event.id
                        )
                    )
                    self.knownTextByPath[path] = newText
                    self.knownFingerprints[path] = self.fingerprint(for: url)
                    self.pendingChangesByPath[path] = pending
                    self.unseenChangedPaths.insert(path)
                    self.visibleReviewPaths.remove(path)
                    completion(pending)
                }
            }
        }
    }

    func acceptChange(
        for document: OpenDocument,
        createUndo: Bool = false,
        undoShouldWriteImmediately: Bool = false
    ) {
        guard let url = document.url else { return }
        let path = url.standardizedFileURL.path
        if createUndo, let pending = pendingChangesByPath[path] {
            resolutionUndoByPath[path] = ExternalChangeResolutionUndo(
                id: UUID(),
                kind: .restoreLocalAfterAccept,
                path: path,
                restoreText: pending.oldText,
                restoreDocumentType: document.documentType,
                restoreURL: document.url,
                shouldWriteImmediately: undoShouldWriteImmediately,
                restoredTextIsCurrentDiskBaseline: false
            )
        } else if !createUndo {
            resolutionUndoByPath.removeValue(forKey: path)
        }
        clearPending(path: path)
        knownTextByPath[path] = document.text
        knownFingerprints[path] = fingerprint(for: url)
    }

    func keepLocalChange(
        for document: OpenDocument,
        createUndo: Bool = false,
        undoShouldWriteImmediately: Bool = false,
        undoRestoresCurrentDiskBaseline: Bool = false
    ) {
        guard let url = document.url else { return }
        let path = url.standardizedFileURL.path
        if createUndo, let pending = pendingChangesByPath[path] {
            resolutionUndoByPath[path] = ExternalChangeResolutionUndo(
                id: UUID(),
                kind: .restoreExternalAfterKeepLocal,
                path: path,
                restoreText: pending.newText,
                restoreDocumentType: document.documentType,
                restoreURL: document.url,
                shouldWriteImmediately: undoShouldWriteImmediately,
                restoredTextIsCurrentDiskBaseline: undoRestoresCurrentDiskBaseline
            )
        } else if !createUndo {
            resolutionUndoByPath.removeValue(forKey: path)
        }
        knownTextByPath[path] = document.text
        knownFingerprints[path] = fingerprint(for: url)
        clearPending(path: path)
    }

    func clearResolutionUndo(for document: OpenDocument) {
        guard let path = document.url?.standardizedFileURL.path else { return }
        resolutionUndoByPath.removeValue(forKey: path)
    }

    private func clearPending(path: String) {
        unseenChangedPaths.remove(path)
        visibleReviewPaths.remove(path)
        pendingChangesByPath.removeValue(forKey: path)
    }

    private func poll() {
        guard !isPolling else { return }
        isPolling = true
        defer { isPolling = false }

        for path in openFilePaths {
            let url = URL(fileURLWithPath: path)
            guard isSupported(url: url), let current = fingerprint(for: url) else { continue }

            if knownFingerprints[path] == nil {
                if let document = DocumentManager.shared.openDocuments.first(where: { $0.url?.standardizedFileURL.path == path }) {
                    prime(document: document)
                }
                continue
            }

            guard knownFingerprints[path] != current,
                  let document = DocumentManager.shared.openDocuments.first(where: { $0.url?.standardizedFileURL.path == path }) else { continue }

            recordExternalChange(for: document) { _ in }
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

    private func fingerprint(for url: URL) -> ExternalChangeFileFingerprint? {
        guard let attrs = try? fileManager.attributesOfItem(atPath: url.path) else { return nil }
        return ExternalChangeFileFingerprint(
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
}
