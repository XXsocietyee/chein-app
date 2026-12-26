import Foundation

/// Stable account/deployment key deliberately survives navigation and reauthentication.
/// Only attempt metadata is durable: no token, selected bytes, raw profile or URL.
public struct ProfileAvatarJournalKey: Codable, Equatable {
    public let accountID: Int
    public let namespace: String
    public let realm: String
    public init(scope: ProfileAvatarScope) { accountID = scope.identity.accountID; namespace = scope.namespace; realm = scope.realm }
    var storageKey: String { "profile-avatar.v1." + ProfileAvatarExact.hash(ProfileAvatarExact.strings([String(accountID), namespace, realm])) }
    var isValid: Bool {
        guard accountID > 0, !namespace.isEmpty, namespace.utf8.count <= 4096, let url = URL(string: realm) else { return false }
        return url.scheme == "https" && url.host != nil && url.user == nil && url.password == nil && url.query == nil && url.fragment == nil
    }
}
public struct ProfileAvatarJournalEntry: Codable, Equatable {
    public enum Phase: String, Codable {
        case pending, acknowledged, stageReserved, locallyStaged, rejected
        public var permitsNewSelection: Bool { self == .locallyStaged || self == .rejected }
    }
    public let key: ProfileAvatarJournalKey
    public let attemptID: UUID
    public let targetID: UUID
    public let selectedDigest: String
    public let phase: Phase
    /// The app start and the time of the attempt; nil in entries of older versions.
    var launch: UUID?
    var startedAt: Date?
}
@MainActor public protocol ProfileAvatarJournaling: AnyObject {
    /// The newest attempt of the account.
    func entry(for key: ProfileAvatarJournalKey) throws -> ProfileAvatarJournalEntry?
    /// One attempt of the account: the newest, or an earlier photo that waits in the draft.
    func entry(for key: ProfileAvatarJournalKey, attemptID: UUID) throws -> ProfileAvatarJournalEntry?
    /// `waiting`: the photos that wait in the draft now. Their entries stay beside the new one.
    func begin(key: ProfileAvatarJournalKey, attemptID: UUID, targetID: UUID, selectedDigest: String, waiting: Set<UUID>) throws
    func record(key: ProfileAvatarJournalKey, attemptID: UUID, phase: ProfileAvatarJournalEntry.Phase) throws
}
@MainActor public final class StoredProfileAvatarJournal: ProfileAvatarJournaling {
    /// `staged`: the photos before `entry` that went into the draft, oldest first. Older versions wrote only `entry`.
    private struct Envelope: Codable { let version: Int; let entry: ProfileAvatarJournalEntry; var staged: [Staged]? }
    /// A photo in the draft. Its account key is the one of the envelope, its phase always `locallyStaged`.
    private struct Staged: Codable {
        let attemptID: UUID
        let targetID: UUID
        let selectedDigest: String
        var launch: UUID?
        var startedAt: Date?
    }
    /// A draft holds at most 11 photos: the avatar, nine showcase photos and the contact QR code.
    static let stagedLimit = 16
    private let read: (String) throws -> Data?
    private let write: (Data, String) throws -> Void
    /// One value for each app start, shared by every wrapper of the same storage.
    static let currentLaunch = UUID()
    /// The upload itself times out after 30 seconds.
    static let answerLimit: TimeInterval = 120
    var launch = StoredProfileAvatarJournal.currentLaunch
    var now: () -> Date = { Date() }
    public init(read: @escaping (String) throws -> Data? = { _ in throw ProfileAvatarFailure.disabled },
                write: @escaping (Data, String) throws -> Void = { _, _ in throw ProfileAvatarFailure.disabled }) {
        self.read = read; self.write = write
    }
    /// An upload only stores a picture; the profile, read again before every pick, is not changed by it. So an attempt
    /// that can no longer end in this app start is over, and another photo may be chosen: one from an earlier start, or
    /// one without an answer after `answerLimit`. The stored entry stays as it was, and its late answer is not used.
    public func entry(for key: ProfileAvatarJournalKey) throws -> ProfileAvatarJournalEntry? {
        guard let value = try stored(for: key)?.entry else { return nil }
        guard !value.phase.permitsNewSelection else { return value }
        let lost = value.phase == .pending && (value.startedAt.map { now().timeIntervalSince($0) >= Self.answerLimit } ?? true)
        guard value.launch != launch || lost else { return value }
        return .init(key: value.key, attemptID: value.attemptID, targetID: value.targetID, selectedDigest: value.selectedDigest,
                     phase: .rejected, launch: value.launch, startedAt: value.startedAt)
    }
    public func entry(for key: ProfileAvatarJournalKey, attemptID: UUID) throws -> ProfileAvatarJournalEntry? {
        guard let envelope = try stored(for: key) else { return nil }
        if envelope.entry.attemptID == attemptID { return try entry(for: key) }
        guard let photo = (envelope.staged ?? []).first(where: { $0.attemptID == attemptID }) else { return nil }
        return ProfileAvatarJournalEntry(key: key, attemptID: photo.attemptID, targetID: photo.targetID,
                                         selectedDigest: photo.selectedDigest, phase: .locallyStaged,
                                         launch: photo.launch, startedAt: photo.startedAt)
    }
    private static func isDigest(_ value: String) -> Bool {
        value.count == 64 && value.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
    }
    private func stored(for key: ProfileAvatarJournalKey) throws -> Envelope? {
        guard key.isValid else { throw ProfileAvatarFailure.storage }
        guard let bytes = try read(key.storageKey) else { return nil }
        guard bytes.count <= 16384, let value = try? JSONDecoder().decode(Envelope.self, from: bytes),
              value.version == 1, value.entry.key == key, Self.isDigest(value.entry.selectedDigest),
              (value.staged ?? []).allSatisfy({ Self.isDigest($0.selectedDigest) }) else { throw ProfileAvatarFailure.storage }
        return value
    }
    public func begin(key: ProfileAvatarJournalKey, attemptID: UUID, targetID: UUID, selectedDigest: String, waiting: Set<UUID>) throws {
        guard try entry(for: key)?.phase.permitsNewSelection ?? true, Self.isDigest(selectedDigest) else { throw ProfileAvatarFailure.storage }
        let before = try stored(for: key)
        var staged = before?.staged ?? []
        if let last = before?.entry, last.phase == .locallyStaged {
            staged.append(.init(attemptID: last.attemptID, targetID: last.targetID, selectedDigest: last.selectedDigest,
                                launch: last.launch, startedAt: last.startedAt))
        }
        // Over the limit the oldest photo that no longer waits goes first.
        while staged.count > Self.stagedLimit, let gone = staged.firstIndex(where: { !waiting.contains($0.attemptID) }) { staged.remove(at: gone) }
        try persist(.init(key: key, attemptID: attemptID, targetID: targetID, selectedDigest: selectedDigest, phase: .pending,
                          launch: launch, startedAt: now()), staged: staged)
    }
    public func record(key: ProfileAvatarJournalKey, attemptID: UUID, phase: ProfileAvatarJournalEntry.Phase) throws {
        guard let envelope = try stored(for: key), envelope.entry.attemptID == attemptID else { throw ProfileAvatarFailure.storage }
        let old = envelope.entry
        let permitted: Bool
        switch (old.phase, phase) {
        case (.pending, .acknowledged), (.pending, .rejected), (.acknowledged, .stageReserved), (.stageReserved, .locallyStaged): permitted = true
        // Uploaded, but its editor closed before the photo went into the draft.
        case (.acknowledged, .rejected), (.stageReserved, .rejected): permitted = true
        default: permitted = false
        }
        guard permitted else { throw ProfileAvatarFailure.storage }
        try persist(.init(key: key, attemptID: old.attemptID, targetID: old.targetID, selectedDigest: old.selectedDigest, phase: phase,
                          launch: old.launch, startedAt: old.startedAt), staged: envelope.staged ?? [])
    }
    private func persist(_ entry: ProfileAvatarJournalEntry, staged: [Staged]) throws {
        let bytes = try JSONEncoder().encode(Envelope(version: 1, entry: entry, staged: staged.isEmpty ? nil : staged))
        guard bytes.count <= 16384 else { throw ProfileAvatarFailure.storage }
        try write(bytes, entry.key.storageKey)
        guard try read(entry.key.storageKey) == bytes else { throw ProfileAvatarFailure.storage }
    }
}
