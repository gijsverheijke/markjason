import Foundation

/// Lightweight service managing a single file watcher for the active document.
/// Uses DispatchSource for efficient kernel-level file change notifications.
class FileWatcherService {
    static let shared = FileWatcherService()

    private let pollQueue = DispatchQueue(label: "com.markjason.filewatcher.poll")
    private var activeSource: DispatchSourceFileSystemObject?
    private var activeFileDescriptor: Int32 = -1
    private var activeDocumentId: UUID?
    private var debounceWorkItem: DispatchWorkItem?
    private var pollSource: DispatchSourceTimer?
    
    /// Documents currently being saved internally - skip change detection for these
    private var savingDocuments: Set<UUID> = []

    /// Callback when the watched file changes
    var onFileChanged: ((UUID) -> Void)?

    private init() {}
    
    /// Mark a document as being saved internally (suppresses external change detection)
    func beginInternalSave(documentId: UUID) {
        savingDocuments.insert(documentId)
    }
    
    /// Mark internal save as complete
    func endInternalSave(documentId: UUID) {
        savingDocuments.remove(documentId)
    }

    /// Start watching the specified document's file for changes.
    /// Automatically stops any previous watcher.
    func startWatching(document: OpenDocument) {
        guard let url = document.url else { return }
        stopWatching()

        activeDocumentId = document.id
        startPolling()

        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else { return }

        activeFileDescriptor = fd
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .delete, .rename, .extend],
            queue: .main
        )

        source.setEventHandler { [weak self] in
            self?.handleEvent(documentId: document.id, url: url)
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
        debounceWorkItem?.cancel()
        debounceWorkItem = nil
        activeSource?.cancel()
        activeSource = nil
        activeDocumentId = nil
        pollSource?.cancel()
        pollSource = nil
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
        guard !savingDocuments.contains(documentId) else {
            return
        }
        
        // Check if the file actually changed compared to what we know
        guard let document = DocumentManager.shared.openDocuments.first(where: { $0.id == documentId }),
              DocumentManager.shared.checkFileChanged(document: document) else {
            return
        }
        scheduleChange(documentId: documentId)
    }

    private func startPolling() {
        pollSource?.cancel()
        let timer = DispatchSource.makeTimerSource(queue: pollQueue)
        timer.schedule(deadline: .now() + 0.5, repeating: 0.5, leeway: .milliseconds(200))
        timer.setEventHandler { [weak self] in
            self?.pollForChanges()
        }
        pollSource = timer
        timer.resume()
    }

    private func pollForChanges() {
        guard let documentId = activeDocumentId,
              let document = DocumentManager.shared.openDocuments.first(where: { $0.id == documentId }),
              DocumentManager.shared.checkFileChanged(document: document) else { return }

        DispatchQueue.main.async { [weak self] in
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

        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else {
            if attempts > 0 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
                    self?.restartWatcher(documentId: documentId, url: url, attempts: attempts - 1)
                }
            }
            return
        }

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

        if pollSource == nil {
            startPolling()
        }
    }
}
