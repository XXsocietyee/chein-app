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
public final class PlayNodesFileCache: PlayNodesOfflineCaching, @unchecked Sendable {
    public static let shared = PlayNodesFileCache()
    public static let maximumBytes = 1_048_576
    /// Same bound as the mini program (`cy_orient_idx`): the three routes read last.
    public static let maximumRuns = 3
    private let directory: URL?

    public init(directory: URL? = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
        .appendingPathComponent("play-nodes-offline", isDirectory: true)) {
        self.directory = directory
    }

    private struct Entry: Codable {
        let schema: Int
        let key: String
        let value: PlayWireValue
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
        let url = directory.appendingPathComponent(Self.fileName(for: key))
        guard let data = try? Data(contentsOf: url), data.count <= Self.maximumBytes,
              let entry = try? JSONDecoder().decode(Entry.self, from: data),
              entry.schema == 1, entry.key == key, entry.value.object != nil else { return nil }
        return entry.value
    }

    public func write(_ value: PlayWireValue, key: String) {
        guard let directory, !key.isEmpty, value.object != nil,
              let data = try? JSONEncoder().encode(Entry(schema: 1, key: key, value: value)),
              data.count <= Self.maximumBytes else { return }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        #if os(iOS)
        let options: Data.WritingOptions = [.atomic, .completeFileProtection]
        #else
        let options: Data.WritingOptions = [.atomic]
        #endif
        let url = directory.appendingPathComponent(Self.fileName(for: key))
        try? data.write(to: url, options: options)
        prune(keeping: url.lastPathComponent)
    }

    /// Drops the oldest copies beyond `maximumRuns`; the one just written always stays.
    private func prune(keeping name: String) {
        guard let directory, let files = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.contentModificationDateKey]) else { return }
        let others = files.filter { $0.pathExtension == "json" && $0.lastPathComponent != name }.map { url in
            (url: url, date: (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast)
        }.sorted { $0.date > $1.date }
        for old in others.dropFirst(Self.maximumRuns - 1) { try? FileManager.default.removeItem(at: old.url) }
    }
}
