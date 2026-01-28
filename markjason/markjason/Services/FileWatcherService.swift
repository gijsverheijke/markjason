import Foundation

/// Lightweight service managing a single file watcher for the active document.
/// Uses DispatchSource for efficient kernel-level file change notifications.
class FileWatcherService {
    static let shared = FileWatcherService()

    private var activeSource: DispatchSourceFileSystemObject?
    private var activeFileDescriptor: Int32 = -1
    private var activeDocumentId: UUID?
    private var activeURL: URL?
    private var debounceWorkItem: DispatchWorkItem?

    /// Timer for polling file changes (fallback for when DispatchSource misses events)
    private var pollTimer: Timer?
    private var lastKnownModDate: Date?
    private var lastKnownSize: Int?

    /// Callback when the watched file changes
    var onFileChanged: ((UUID) -> Void)?

    private init() {}

    /// Start watching the specified document's file for changes.
    /// Automatically stops any previous watcher.
    func startWatching(document: OpenDocument) {
        guard let url = document.url else { return }
        stopWatching()

        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else { return }

        activeFileDescriptor = fd
        activeDocumentId = document.id
        activeURL = url

        // Store initial file stats for polling
        if let attrs = try? FileManager.default.attributesOfItem(atPath: url.path) {
            lastKnownModDate = attrs[.modificationDate] as? Date
            lastKnownSize = attrs[.size] as? Int
        }

        // Start polling timer as fallback (DispatchSource misses atomic writes when backgrounded)
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.checkForChanges()
        }

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .delete, .rename, .extend],
            queue: .main
        )

        source.setEventHandler { [weak self] in
            self?.handleEvent(documentId: document.id, url: url)
        }

        source.setCancelHandler { [weak self] in
            if let fd = self?.activeFileDescriptor, fd >= 0 {
                close(fd)
            }
            self?.activeFileDescriptor = -1
        }

        activeSource = source
        source.resume()
    }

    /// Stop watching the current file.
    func stopWatching() {
        pollTimer?.invalidate()
        pollTimer = nil
        debounceWorkItem?.cancel()
        debounceWorkItem = nil
        activeSource?.cancel()
        activeSource = nil
        activeDocumentId = nil
        activeURL = nil
        lastKnownModDate = nil
        lastKnownSize = nil
    }

    /// Poll-based check for file changes (fallback for DispatchSource)
    private func checkForChanges() {
        guard let url = activeURL,
              let documentId = activeDocumentId,
              let attrs = try? FileManager.default.attributesOfItem(atPath: url.path) else {
            return
        }

        let currentModDate = attrs[.modificationDate] as? Date
        let currentSize = attrs[.size] as? Int

        var changed = false
        if let lastMod = lastKnownModDate, let currentMod = currentModDate, currentMod > lastMod {
            changed = true
        }
        if let lastSz = lastKnownSize, let currentSz = currentSize, currentSz != lastSz {
            changed = true
        }

        if changed {
            lastKnownModDate = currentModDate
            lastKnownSize = currentSize

            // Debounce to avoid double-firing with DispatchSource
            debounceWorkItem?.cancel()
            let workItem = DispatchWorkItem { [weak self] in
                self?.onFileChanged?(documentId)
            }
            debounceWorkItem = workItem
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: workItem)
        }
    }

    /// Handle file system events with debouncing for rapid writes (e.g., AI streaming).
    private func handleEvent(documentId: UUID, url: URL) {
        // Check for atomic save (file replaced via rename)
        // If file was replaced, recreate the watcher
        let flags = activeSource?.data ?? []

        if flags.contains(.rename) || flags.contains(.delete) {
            // File was replaced - recreate watcher after short delay
            // This handles editors that use atomic saves (write to temp, then rename)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                guard let self = self, self.activeDocumentId == documentId else { return }
                if let doc = DocumentManager.shared.openDocuments.first(where: { $0.id == documentId }) {
                    self.startWatching(document: doc)
                }
            }
        }

        // Update known stats to prevent poll from double-firing
        if let attrs = try? FileManager.default.attributesOfItem(atPath: url.path) {
            lastKnownModDate = attrs[.modificationDate] as? Date
            lastKnownSize = attrs[.size] as? Int
        }

        // Debounce rapid changes (AI streaming, multiple quick saves)
        debounceWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            self?.onFileChanged?(documentId)
        }
        debounceWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: workItem)
    }
}
