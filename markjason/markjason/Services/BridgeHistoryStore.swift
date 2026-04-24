import Foundation

struct AgentBridgeHistoryEvent: Codable, Identifiable, Equatable {
    let id: UUID
    let type: String
    let path: String
    let timestamp: Date
    let source: String
    let diff: String
    let snapshotFileName: String?
}

struct AgentBridgeUnifiedDiff {
    static func make(old oldText: String, new newText: String, path: String) -> String {
        if oldText == newText {
            return "--- \(path)\n+++ \(path)\n"
        }

        let oldLines = splitLines(oldText)
        let newLines = splitLines(newText)
        var prefix = 0

        while prefix < oldLines.count,
              prefix < newLines.count,
              oldLines[prefix] == newLines[prefix] {
            prefix += 1
        }

        var oldSuffix = oldLines.count - 1
        var newSuffix = newLines.count - 1
        while oldSuffix >= prefix,
              newSuffix >= prefix,
              oldLines[oldSuffix] == newLines[newSuffix] {
            oldSuffix -= 1
            newSuffix -= 1
        }

        let oldChanged = prefix <= oldSuffix ? Array(oldLines[prefix...oldSuffix]) : []
        let newChanged = prefix <= newSuffix ? Array(newLines[prefix...newSuffix]) : []
        let oldStart = prefix + 1
        let newStart = prefix + 1
        let oldCount = max(oldChanged.count, 0)
        let newCount = max(newChanged.count, 0)

        var output = [
            "--- \(path)",
            "+++ \(path)",
            "@@ -\(oldStart),\(oldCount) +\(newStart),\(newCount) @@"
        ]
        output.append(contentsOf: oldChanged.map { "-\($0)" })
        output.append(contentsOf: newChanged.map { "+\($0)" })
        return output.joined(separator: "\n") + "\n"
    }

    private static func splitLines(_ text: String) -> [String] {
        if text.isEmpty { return [] }
        return text.components(separatedBy: .newlines)
    }
}

enum AgentBridgeDiffLineRole: String, Equatable {
    case unchanged
    case deleted
    case inserted
}

struct AgentBridgeInlineReview: Equatable, Identifiable {
    let id: UUID
    let path: String
    let displayText: String
    let lineRoles: [AgentBridgeDiffLineRole]
}

struct AgentBridgePendingChange: Identifiable, Equatable {
    let event: AgentBridgeHistoryEvent
    let oldText: String
    let newText: String
    let inlineReview: AgentBridgeInlineReview

    var id: UUID {
        event.id
    }
}

struct AgentBridgeInlineDiffBuilder {
    static func make(path: String, oldText: String, newText: String, eventId: UUID) -> AgentBridgeInlineReview {
        let oldLines = splitLines(oldText)
        let newLines = splitLines(newText)
        var prefix = 0

        while prefix < oldLines.count,
              prefix < newLines.count,
              oldLines[prefix] == newLines[prefix] {
            prefix += 1
        }

        var oldSuffix = oldLines.count - 1
        var newSuffix = newLines.count - 1
        while oldSuffix >= prefix,
              newSuffix >= prefix,
              oldLines[oldSuffix] == newLines[newSuffix] {
            oldSuffix -= 1
            newSuffix -= 1
        }

        var displayLines: [String] = []
        var roles: [AgentBridgeDiffLineRole] = []

        append(lines: Array(oldLines.prefix(prefix)), role: .unchanged, prefix: "", to: &displayLines, roles: &roles)

        if prefix <= oldSuffix {
            append(lines: Array(oldLines[prefix...oldSuffix]), role: .deleted, prefix: "- ", to: &displayLines, roles: &roles)
        }

        if prefix <= newSuffix {
            append(lines: Array(newLines[prefix...newSuffix]), role: .inserted, prefix: "+ ", to: &displayLines, roles: &roles)
        }

        if oldSuffix + 1 < oldLines.count {
            append(lines: Array(oldLines[(oldSuffix + 1)...]), role: .unchanged, prefix: "", to: &displayLines, roles: &roles)
        }

        return AgentBridgeInlineReview(
            id: eventId,
            path: path,
            displayText: displayLines.joined(separator: "\n"),
            lineRoles: roles
        )
    }

    private static func append(
        lines: [String],
        role: AgentBridgeDiffLineRole,
        prefix: String,
        to displayLines: inout [String],
        roles: inout [AgentBridgeDiffLineRole]
    ) {
        for line in lines {
            displayLines.append(prefix + line)
            roles.append(role)
        }
    }

    private static func splitLines(_ text: String) -> [String] {
        if text.isEmpty { return [] }
        var lines = text.components(separatedBy: .newlines)
        if text.hasSuffix("\n") {
            lines.removeLast()
        }
        return lines
    }
}

final class BridgeHistoryStore {
    static let shared = BridgeHistoryStore()

    private let fileManager = FileManager.default
    private let maxSnapshotBytes = 1_000_000
    private let maxEvents = 250
    private let encoder: JSONEncoder

    let bridgeFolderURL: URL
    let historyFolderURL: URL
    let outboxURL: URL
    let inboxURL: URL
    let eventsURL: URL

    init(baseURL: URL? = nil) {
        let applicationSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        bridgeFolderURL = baseURL ?? applicationSupport.appendingPathComponent("markjason/AgentBridge", isDirectory: true)
        historyFolderURL = bridgeFolderURL.appendingPathComponent("history", isDirectory: true)
        outboxURL = bridgeFolderURL.appendingPathComponent("outbox.jsonl")
        inboxURL = bridgeFolderURL.appendingPathComponent("inbox.jsonl")
        eventsURL = historyFolderURL.appendingPathComponent("events.jsonl")

        encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
    }

    func ensureFolders() {
        try? fileManager.createDirectory(at: historyFolderURL, withIntermediateDirectories: true)
        if !fileManager.fileExists(atPath: outboxURL.path) {
            fileManager.createFile(atPath: outboxURL.path, contents: nil)
        }
        if !fileManager.fileExists(atPath: inboxURL.path) {
            fileManager.createFile(atPath: inboxURL.path, contents: nil)
        }
        if !fileManager.fileExists(atPath: eventsURL.path) {
            fileManager.createFile(atPath: eventsURL.path, contents: nil)
        }
    }

    func recordChange(path: String, oldText: String, newText: String, source: String, retentionDays: Int) -> AgentBridgeHistoryEvent {
        ensureFolders()

        let diff = AgentBridgeUnifiedDiff.make(old: oldText, new: newText, path: path)
        let snapshotFileName = writeSnapshotIfSmall(newText)
        let event = AgentBridgeHistoryEvent(
            id: UUID(),
            type: "file_changed",
            path: path,
            timestamp: Date(),
            source: source,
            diff: diff,
            snapshotFileName: snapshotFileName
        )

        appendJSONLine(event, to: eventsURL)
        pruneHistory(retentionDays: retentionDays)
        return event
    }

    func appendOutbound(_ payload: [String: Any]) {
        ensureFolders()
        guard JSONSerialization.isValidJSONObject(payload),
              let data = try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]),
              let line = String(data: data, encoding: .utf8) else { return }
        appendLine(line, to: outboxURL)
        trimJSONLFile(outboxURL, maxBytes: 2_000_000)
    }

    private func writeSnapshotIfSmall(_ text: String) -> String? {
        guard let data = text.data(using: .utf8), data.count <= maxSnapshotBytes else { return nil }
        let name = "\(UUID().uuidString).txt"
        try? data.write(to: historyFolderURL.appendingPathComponent(name), options: .atomic)
        return name
    }

    private func appendJSONLine<T: Encodable>(_ value: T, to url: URL) {
        guard let data = try? encoder.encode(value),
              let line = String(data: data, encoding: .utf8) else { return }
        appendLine(line, to: url)
    }

    private func appendLine(_ line: String, to url: URL) {
        guard let data = (line + "\n").data(using: .utf8) else { return }
        if let handle = try? FileHandle(forWritingTo: url) {
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
            try? handle.close()
        } else {
            try? data.write(to: url, options: .atomic)
        }
    }

    private func pruneHistory(retentionDays: Int) {
        pruneOldEvents(retentionDays: retentionDays)
        pruneSnapshots(retentionDays: retentionDays)
    }

    private func pruneOldEvents(retentionDays: Int) {
        guard let data = try? Data(contentsOf: eventsURL),
              let raw = String(data: data, encoding: .utf8) else { return }

        let cutoff = Date().addingTimeInterval(TimeInterval(-retentionDays * 24 * 60 * 60))
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let retained = raw
            .split(separator: "\n", omittingEmptySubsequences: true)
            .compactMap { line -> (String, AgentBridgeHistoryEvent)? in
                let string = String(line)
                guard let data = string.data(using: .utf8),
                      let event = try? decoder.decode(AgentBridgeHistoryEvent.self, from: data),
                      event.timestamp >= cutoff else { return nil }
                return (string, event)
            }
            .suffix(maxEvents)
            .map(\.0)

        try? (retained.joined(separator: "\n") + (retained.isEmpty ? "" : "\n"))
            .write(to: eventsURL, atomically: true, encoding: .utf8)
    }

    private func pruneSnapshots(retentionDays: Int) {
        guard let urls = try? fileManager.contentsOfDirectory(
            at: historyFolderURL,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else { return }

        let cutoff = Date().addingTimeInterval(TimeInterval(-retentionDays * 24 * 60 * 60))
        for url in urls where url.lastPathComponent != "events.jsonl" {
            guard let values = try? url.resourceValues(forKeys: [.contentModificationDateKey]),
                  let modified = values.contentModificationDate,
                  modified < cutoff else { continue }
            try? fileManager.removeItem(at: url)
        }
    }

    private func trimJSONLFile(_ url: URL, maxBytes: Int) {
        guard let data = try? Data(contentsOf: url), data.count > maxBytes else { return }
        let suffix = data.suffix(maxBytes)
        guard let raw = String(data: suffix, encoding: .utf8) else { return }
        let lines = raw.split(separator: "\n", omittingEmptySubsequences: true).dropFirst()
        try? (lines.joined(separator: "\n") + "\n").write(to: url, atomically: true, encoding: .utf8)
    }
}
