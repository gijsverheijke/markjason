import Foundation

/// Thread-safe LRU cache with O(1) get/set operations.
/// Uses doubly-linked list + hash map for efficient eviction.
final class LRUCache<Key: Hashable, Value> {
    private let capacity: Int
    private let queue = DispatchQueue(label: "com.markjason.lru-cache", attributes: .concurrent)

    // Doubly-linked list node
    private final class Node {
        let key: Key
        var value: Value
        var prev: Node?
        var next: Node?

        init(key: Key, value: Value) {
            self.key = key
            self.value = value
        }
    }

    // Hash map for O(1) lookup
    private var cache: [Key: Node] = [:]

    // Doubly-linked list endpoints (most recent at head, least recent at tail)
    private var head: Node?
    private var tail: Node?

    // MARK: - Initialization

    init(capacity: Int) {
        precondition(capacity > 0, "Cache capacity must be positive")
        self.capacity = capacity
    }

    // MARK: - Public API

    /// Returns the cached value for the key, or nil if not found.
    /// Accessing a value moves it to the front (most recently used).
    func get(_ key: Key) -> Value? {
        queue.sync(flags: .barrier) {
            guard let node = cache[key] else { return nil }
            moveToFront(node)
            return node.value
        }
    }

    /// Stores a value in the cache.
    /// If the cache is full, evicts the least recently used item.
    func set(_ key: Key, value: Value) {
        queue.async(flags: .barrier) { [weak self] in
            guard let self = self else { return }

            if let existing = self.cache[key] {
                // Update existing node and move to front
                existing.value = value
                self.moveToFront(existing)
            } else {
                // Create new node
                let node = Node(key: key, value: value)
                self.cache[key] = node
                self.addToFront(node)

                // Evict if over capacity
                if self.cache.count > self.capacity {
                    self.removeLRU()
                }
            }
        }
    }

    /// Returns true if the key exists in the cache.
    /// Does NOT affect LRU ordering.
    func contains(_ key: Key) -> Bool {
        queue.sync {
            cache[key] != nil
        }
    }

    /// Removes a specific key from the cache.
    func remove(_ key: Key) {
        queue.async(flags: .barrier) { [weak self] in
            guard let self = self, let node = self.cache[key] else { return }
            self.removeNode(node)
            self.cache[key] = nil
        }
    }

    /// Clears all entries from the cache.
    func clear() {
        queue.async(flags: .barrier) { [weak self] in
            self?.cache.removeAll()
            self?.head = nil
            self?.tail = nil
        }
    }

    /// Returns the current number of items in the cache.
    var count: Int {
        queue.sync { cache.count }
    }

    // MARK: - List Operations

    private func addToFront(_ node: Node) {
        node.prev = nil
        node.next = head

        if let head = head {
            head.prev = node
        }
        head = node

        if tail == nil {
            tail = node
        }
    }

    private func moveToFront(_ node: Node) {
        guard node !== head else { return }

        // Remove from current position
        node.prev?.next = node.next
        node.next?.prev = node.prev

        if node === tail {
            tail = node.prev
        }

        // Add to front
        node.prev = nil
        node.next = head
        head?.prev = node
        head = node
    }

    private func removeNode(_ node: Node) {
        node.prev?.next = node.next
        node.next?.prev = node.prev

        if node === head {
            head = node.next
        }
        if node === tail {
            tail = node.prev
        }

        node.prev = nil
        node.next = nil
    }

    private func removeLRU() {
        guard let lru = tail else { return }
        cache[lru.key] = nil
        removeNode(lru)
    }
}

// MARK: - Convenience Extensions

extension LRUCache {
    /// Gets value if exists, otherwise computes and caches it.
    func getOrCompute(_ key: Key, compute: () -> Value) -> Value {
        if let cached = get(key) {
            return cached
        }
        let value = compute()
        set(key, value: value)
        return value
    }
}
