import Foundation
import os

private let logger = Logger(subsystem: "com.markjason", category: "FolderWatcher")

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
        guard fd >= 0 else {
            logger.warning("startWatching: failed to open fd for \(url.path, privacy: .public)")
            return
        }

        logger.info("startWatching: \(url.path, privacy: .public)")

        activeFileDescriptor = fd
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .delete, .rename, .revoke, .attrib, .extend],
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
        logger.info("stopWatching")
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

        logger.info("handleEvent: flags=\(flags.rawValue, privacy: .public) write=\(flags.contains(.write)) delete=\(flags.contains(.delete)) rename=\(flags.contains(.rename)) revoke=\(flags.contains(.revoke)) attrib=\(flags.contains(.attrib)) extend=\(flags.contains(.extend))")

        if flags.contains(.delete) || flags.contains(.rename) || flags.contains(.revoke) {
            // The watched folder itself was moved, deleted, or revoked — stop and notify.
            // Save callback before stopWatching() clears it.
            let callback = onDirectoryGone
            stopWatching()
            callback?()
            return
        }

        // Directory contents changed — debounce the refresh
        scheduleChange()
    }

    private func scheduleChange() {
        debounceWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            logger.info("scheduleChange: firing debounced refresh")
            self?.onDirectoryChanged?()
        }
        debounceWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.debounceInterval, execute: work)
    }
}
