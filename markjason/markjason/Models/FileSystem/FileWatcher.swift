import Foundation

class FileWatcher {
    private var stream: FSEventStreamRef?
    private let callback: () -> Void
    private var lastEventTime: Date = .distantPast
    private let debounceInterval: TimeInterval = 0.5

    init(url: URL, callback: @escaping () -> Void) {
        self.callback = callback
        startWatching(url: url)
    }

    deinit {
        stopWatching()
    }

    private func startWatching(url: URL) {
        let pathsToWatch = [url.path] as CFArray

        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        )

        let flags = UInt32(
            kFSEventStreamCreateFlagUseCFTypes |
            kFSEventStreamCreateFlagFileEvents |
            kFSEventStreamCreateFlagNoDefer
        )

        guard let stream = FSEventStreamCreate(
            nil,
            { _, info, numEvents, eventPaths, _, _ in
                guard let info = info else { return }
                let watcher = Unmanaged<FileWatcher>.fromOpaque(info).takeUnretainedValue()
                watcher.handleEvents(numEvents: numEvents)
            },
            &context,
            pathsToWatch,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            0.5,
            flags
        ) else {
            return
        }

        self.stream = stream
        FSEventStreamSetDispatchQueue(stream, DispatchQueue.main)
        FSEventStreamStart(stream)
    }

    private func stopWatching() {
        guard let stream = stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        self.stream = nil
    }

    private func handleEvents(numEvents: Int) {
        guard numEvents > 0 else { return }

        let now = Date()
        if now.timeIntervalSince(lastEventTime) > debounceInterval {
            lastEventTime = now
            callback()
        }
    }
}
