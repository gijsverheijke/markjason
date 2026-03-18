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

    func stopWatching(clearCallbacks: Bool = false) {
        logger.info("stopWatching clearCallbacks=\(clearCallbacks)")
        debounceWorkItem?.cancel()
        debounceWorkItem = nil
        activeSource?.cancel()
        activeSource = nil
        activeURL = nil
        activeFileDescriptor = -1
        // Only clear callbacks on intentional shutdown so transient stop/restart
        // cycles (e.g. startWatching replacing an existing source) don't
        // permanently orphan the watcher.
        if clearCallbacks {
            onDirectoryChanged = nil
            onDirectoryGone = nil
        }
    }

    private func handleEvent() {
        guard let flags = activeSource?.data else { return }

        logger.info("handleEvent: flags=\(flags.rawValue, privacy: .public) write=\(flags.contains(.write)) delete=\(flags.contains(.delete)) rename=\(flags.contains(.rename)) revoke=\(flags.contains(.revoke)) attrib=\(flags.contains(.attrib)) extend=\(flags.contains(.extend))")

        // .revoke is always fatal (unmount)
        if flags.contains(.revoke) {
            logger.info("handleEvent: revoke detected, folder gone")
            let callback = onDirectoryGone
            stopWatching(clearCallbacks: true)
            callback?()
            return
        }

        // .delete/.rename can fire when files INSIDE the directory are trashed/moved
        // (Finder uses renameat to move files to .Trash). Only treat as "gone" if the
        // watched directory itself no longer exists at its URL.
        if flags.contains(.delete) || flags.contains(.rename) {
            if let url = activeURL {
                var isDir: ObjCBool = false
                let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir)
                if !exists || !isDir.boolValue {
                    // First check failed — do a second check immediately to guard against
                    // transient false negatives (APFS/kqueue can briefly lag on in-directory renames).
                    var isDir2: ObjCBool = false
                    let exists2 = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir2)
                    if !exists2 || !isDir2.boolValue {
                        logger.info("handleEvent: directory confirmed gone at \(url.path, privacy: .public)")
                        let callback = onDirectoryGone
                        stopWatching(clearCallbacks: true)
                        callback?()
                        return
                    }
                    logger.info("handleEvent: transient fileExists=false, directory still there on retry — treating as content change")
                }
            }
            // Directory still exists — a file inside was deleted/renamed, treat as content change
            logger.info("handleEvent: delete/rename flag but directory still exists, treating as content change")
        }

        // Directory contents changed — debounce the refresh
        scheduleChange()
    }

    private func scheduleChange() {
        debounceWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            let hasCallback = self?.onDirectoryChanged != nil
            logger.info("scheduleChange: firing debounced refresh, onDirectoryChanged=\(hasCallback ? "SET" : "NIL", privacy: .public)")
            self?.onDirectoryChanged?()
        }
        debounceWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.debounceInterval, execute: work)
    }
}
