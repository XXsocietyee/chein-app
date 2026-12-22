import Foundation

/// r17-L16 §8: city orientation (mode 1) keeps the last accepted `/api/play/nodes` payload per account + play session
/// (`PlayRunStorageKey`). Offline, the play screen opens it read-only behind an offline banner; every write still needs
/// the network. Nothing here is a receipt or progress authority.
public protocol PlayNodesOfflineCaching: AnyObject {
    func read(key: String) -> PlayWireValue?
    func write(_ value: PlayWireValue, key: String)
}

public final class PlayNodesMemoryCache: PlayNodesOfflineCaching {
    public private(set) var values: [String: PlayWireValue] = [:]
    public init() {}
    public func read(key: String) -> PlayWireValue? { values[key] }
    public func write(_ value: PlayWireValue, key: String) { values[key] = value }
}

/// One file per key under Caches. The stored key is checked on read, so a hash collision never opens another session's copy.
/// JSON encoding and the file write run on a private serial queue, off the main actor. Until a queued write lands, `read`
/// answers from memory. `removeAll()` deletes this cache's folder only; a write queued before it never brings a file back.
public final class PlayNodesFileCache: PlayNodesOfflineCaching, @unchecked Sendable {
    public static let shared = PlayNodesFileCache()
    public static let maximumBytes = 1_048_576
    private let directory: URL?
    private let queue: DispatchQueue
    private let lock = NSLock()
    /// Bumped by `removeAll()`; a queued write from an older generation is dropped.
    private var generation: UInt64 = 0
    private var ticket: UInt64 = 0
    private var pending: [String: (ticket: UInt64, value: PlayWireValue)] = [:]

    public init(directory: URL? = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
        .appendingPathComponent("play-nodes-offline", isDirectory: true),
                queue: DispatchQueue = DispatchQueue(label: "play-nodes-offline.cache", qos: .utility)) {
        self.directory = directory
        self.queue = queue
    }

    private struct Entry: Codable {
        let schema: Int
        let key: String
        let value: PlayWireValue
    }

    private func locked<T>(_ body: () -> T) -> T {
        lock.lock(); defer { lock.unlock() }
        return body()
    }

    /// FNV-1a 64 of the key, as 16 hex digits.
    public static func fileName(for key: String) -> String {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in key.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        let hex = String(hash, radix: 16)
        return String(repeating: "0", count: max(0, 16 - hex.count)) + hex + ".json"
    }

    public func read(key: String) -> PlayWireValue? {
        guard let directory, !key.isEmpty else { return nil }
        if let queued = locked({ pending[key]?.value }) { return queued }
        let url = directory.appendingPathComponent(Self.fileName(for: key))
        guard let data = try? Data(contentsOf: url), data.count <= Self.maximumBytes,
              let entry = try? JSONDecoder().decode(Entry.self, from: data),
              entry.schema == 1, entry.key == key, entry.value.object != nil else { return nil }
        return entry.value
    }

    public func write(_ value: PlayWireValue, key: String) {
        guard let directory, !key.isEmpty, value.object != nil else { return }
        let (gen, mine): (UInt64, UInt64) = locked {
            ticket &+= 1
            pending[key] = (ticket, value)
            return (generation, ticket)
        }
        queue.async { [self] in
            defer { locked { if pending[key]?.ticket == mine { pending[key] = nil } } }
            guard locked({ generation == gen }),
                  let data = try? JSONEncoder().encode(Entry(schema: 1, key: key, value: value)),
                  data.count <= Self.maximumBytes else { return }
            // Checked again right before the write; `removeAll()` deletes on this same queue afterwards anyway.
            guard locked({ generation == gen }) else { return }
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            #if os(iOS)
            let options: Data.WritingOptions = [.atomic, .completeFileProtection]
            #else
            let options: Data.WritingOptions = [.atomic]
            #endif
            try? data.write(to: directory.appendingPathComponent(Self.fileName(for: key)), options: options)
        }
    }

    /// Sign-out, account change and account deletion: delete this cache's folder (Caches/play-nodes-offline) and
    /// nothing else. Writes queued before this call are dropped. Never called at launch: the copy exists so a run
    /// opens offline after a relaunch.
    public func removeAll() {
        guard let directory else { return }
        locked {
            generation &+= 1
            pending.removeAll()
        }
        queue.sync { try? FileManager.default.removeItem(at: directory) }
    }

    /// Waits until every queued write has landed or been dropped (tests).
    public func waitForQueuedWrites() { queue.sync {} }
}
