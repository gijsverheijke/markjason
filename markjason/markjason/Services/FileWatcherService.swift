import Foundation

/// Lightweight service managing a single file watcher for the active document.
/// Uses DispatchSource for efficient kernel-level file change notifications.
class FileWatcherService {
    static let shared = FileWatcherService()

    private var activeSource: DispatchSourceFileSystemObject?
    private var activeFileDescriptor: Int32 = -1
    private var activeDocumentId: UUID?
    private var debounceWorkItem: DispatchWorkItem?
    private var watchRequestID = UUID()

    /// Reference counts keep suppression active across overlapping async baseline captures.
    private var savingDocumentCounts: [UUID: Int] = [:]

    /// Callback when the watched file changes
    var onFileChanged: ((UUID) -> Void)?

    private init() {}

    /// Mark a document as being saved internally (suppresses external change detection)
    func beginInternalSave(documentId: UUID) {
        savingDocumentCounts[documentId, default: 0] += 1
    }

    /// Mark internal save as complete
    func endInternalSave(documentId: UUID) {
        let remaining = (savingDocumentCounts[documentId] ?? 1) - 1
        savingDocumentCounts[documentId] = remaining > 0 ? remaining : nil
    }

    func isInternalSaveInProgress(documentId: UUID) -> Bool {
        (savingDocumentCounts[documentId] ?? 0) > 0
    }

    /// Start watching the specified document's file for changes.
    /// Automatically stops any previous watcher.
    func startWatching(document: OpenDocument, preparedFileDescriptor: Int32? = nil) {
        guard let url = document.url else { return }
        stopWatching()

        activeDocumentId = document.id
        let requestID = watchRequestID

        if let preparedFileDescriptor {
            installWatcher(fileDescriptor: preparedFileDescriptor, documentId: document.id, url: url, requestID: requestID)
        } else {
            openWatcherDescriptor(documentId: document.id, url: url, requestID: requestID)
        }
    }

    private func openWatcherDescriptor(documentId: UUID, url: URL, requestID: UUID, attempts: Int = 4) {
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let fd = open(url.path, O_EVTONLY)
            DispatchQueue.main.async {
                guard let self,
                      self.watchRequestID == requestID,
                      self.activeDocumentId == documentId else {
                    if fd >= 0 { close(fd) }
                    return
                }
                if fd >= 0 {
                    self.installWatcher(fileDescriptor: fd, documentId: documentId, url: url, requestID: requestID)
                } else if attempts > 0 {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                        guard self.watchRequestID == requestID else { return }
                        self.openWatcherDescriptor(documentId: documentId, url: url, requestID: requestID, attempts: attempts - 1)
                    }
                }
            }
        }
    }

    private func installWatcher(fileDescriptor fd: Int32, documentId: UUID, url: URL, requestID: UUID) {
        guard watchRequestID == requestID, activeDocumentId == documentId else {
            if fd >= 0 { close(fd) }
            return
        }
        guard fd >= 0 else { return }

        activeFileDescriptor = fd
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .delete, .rename, .extend],
            queue: .main
        )

        source.setEventHandler { [weak self] in
            self?.handleEvent(documentId: documentId, url: url)
        }

        source.setCancelHandler { [weak self] in
            if fd >= 0 {
                close(fd)
            }
            if self?.activeFileDescriptor == fd {
                self?.activeFileDescriptor = -1
            }
        }

        activeSource = source
        source.resume()
    }

    /// Stop watching the current file.
    func stopWatching() {
        watchRequestID = UUID()
        debounceWorkItem?.cancel()
        debounceWorkItem = nil
        activeSource?.cancel()
        activeSource = nil
        activeDocumentId = nil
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
                self.restartWatcher(documentId: documentId, url: url)
            }
        }

        // Only schedule change callback if the file actually changed from our perspective
        // This prevents internal saves from triggering external change detection
        scheduleChangeIfNeeded(documentId: documentId)
    }
    
    private func scheduleChangeIfNeeded(documentId: UUID) {
        // Skip if this document is currently being saved internally
        guard !isInternalSaveInProgress(documentId: documentId) else {
            return
        }

        // Check if the file actually changed compared to what we know
        guard let document = DocumentManager.shared.document(byId: documentId) else { return }
        DocumentManager.shared.checkFileChanged(document: document) { [weak self] changed in
            guard changed, self?.activeDocumentId == documentId else { return }
            self?.scheduleChange(documentId: documentId)
        }
    }

    private func scheduleChange(documentId: UUID) {
        debounceWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            self?.onFileChanged?(documentId)
        }
        debounceWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: workItem)
    }

    private func restartWatcher(documentId: UUID, url: URL, attempts: Int = 4) {
        guard activeDocumentId == documentId else { return }

        activeSource?.cancel()
        activeSource = nil

        let requestID = watchRequestID
        openWatcherDescriptor(documentId: documentId, url: url, requestID: requestID, attempts: attempts)
    }
}
