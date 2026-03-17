import Foundation

/// Watches a directory for content changes (file additions, deletions, renames).
/// Uses DispatchSourceFileSystemObject (kqueue) for kernel-level, zero-polling notifications.
///
/// All methods must be called from the main thread. DispatchSource events and callbacks
/// are already dispatched to the main queue, so thread safety is enforced by design.
class FolderWatcherService {
    static let shared = FolderWatcherService()

    private static let debounceInterval: TimeInterval = 0.35

    private var activeSource: DispatchSourceFileSystemObject?
    private var activeFileDescriptor: Int32 = -1
    private var activeURL: URL?
    private var debounceWorkItem: DispatchWorkItem?

    /// Called on main queue when the watched directory's contents change.
    var onDirectoryChanged: (() -> Void)?

    /// Called on main queue when the watched folder itself disappears (deleted/renamed/unmounted).
    var onDirectoryGone: (() -> Void)?

    private init() {}

    func startWatching(url: URL) {
        stopWatching()
        activeURL = url

        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else { return }

        activeFileDescriptor = fd
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .delete, .rename, .revoke],
            queue: .main
        )

        source.setEventHandler { [weak self] in
            self?.handleEvent()
        }

        source.setCancelHandler {
            close(fd)
        }

        activeSource = source
        source.resume()
    }

    func stopWatching() {
        debounceWorkItem?.cancel()
        debounceWorkItem = nil
        activeSource?.cancel()
        activeSource = nil
        activeURL = nil
        activeFileDescriptor = -1
        // Clear callbacks so stale owners can't receive events
        onDirectoryChanged = nil
        onDirectoryGone = nil
    }

    private func handleEvent() {
        guard let flags = activeSource?.data else { return }

        if flags.contains(.delete) || flags.contains(.rename) || flags.contains(.revoke) {
            // The watched folder itself was moved, deleted, or revoked — stop and notify
            stopWatching()
            onDirectoryGone?()
            return
        }

        // Directory contents changed — debounce the refresh
        scheduleChange()
    }

    private func scheduleChange() {
        debounceWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.onDirectoryChanged?()
        }
        debounceWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.debounceInterval, execute: work)
    }
}
