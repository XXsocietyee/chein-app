import Foundation
import CryptoKit

/// Future-only original wire input. This is neither authority nor a server fingerprint/receipt.
/// Kept for a series create and, in the same store, for a notification (`operation`).
public struct ClubSeriesOriginalRequest: Codable, Equatable {
    public let version: Int
    public let realm: String
    public let accountID: Int
    public let lockKey: String
    public let fields: [String: ClubGovernanceValue]
    /// When this request was reserved, just before it was sent (epoch ms). nil for originals kept before it was stored.
    public let sentAtEpochMs: Int?
    /// nil for a series create (every original kept before notifications were); else the operation's raw value.
    public let operation: String?
    /// The operations whose original is kept.
    public static let operations: Set<ClubGovernanceMutation> = [.createSeries, .sendNotification]
    public init(realm: String, accountID: Int, lockKey: String, command: ClubGovernanceCommand, sentAt: Date? = nil) throws {
        guard Self.operations.contains(command.operation), !realm.isEmpty, accountID > 0, !lockKey.isEmpty else {
            throw ClubGovernanceFailure.invalidRequest
        }
        version = 1; self.realm = realm; self.accountID = accountID
        self.lockKey = lockKey; fields = command.fields
        sentAtEpochMs = sentAt.map { Int(($0.timeIntervalSince1970 * 1000).rounded()) }
        operation = command.operation == .createSeries ? nil : command.operation.rawValue
    }
    /// The kept request's operation; nil when the stored value is not one of `operations`.
    public var mutation: ClubGovernanceMutation? {
        guard let operation else { return .createSeries }
        guard let value = ClubGovernanceMutation(rawValue: operation), Self.operations.contains(value) else { return nil }
        return value
    }
    /// The kept request as a command again, exactly as first sent. Throws when its shape doesn't check.
    public func command() throws -> ClubGovernanceCommand {
        guard let club = fields["clubId"]?.int else { throw ClubGovernanceFailure.outcomeLocked }
        var values = fields
        let checked: ClubGovernanceCommand
        switch mutation {
        case .createSeries?:
            guard let topic = fields["topicId"]?.int else { throw ClubGovernanceFailure.outcomeLocked }
            values.removeValue(forKey: "clubId"); values.removeValue(forKey: "topicId")
            checked = try ClubGovernanceCommand(operation: .createSeries, scope: .init(clubID: club, topicID: topic), values: values)
        case .sendNotification?:
            for key in ["clubId", "activityId", "channel"] { values.removeValue(forKey: key) }
            checked = try ClubGovernanceCommand(operation: .sendNotification,
                scope: .init(clubID: club, activityID: fields["activityId"]?.int), values: values)
        default:
            throw ClubGovernanceFailure.outcomeLocked
        }
        guard checked.fields == fields else { throw ClubGovernanceFailure.outcomeLocked }
        return checked
    }
    fileprivate func validate(key: String, realm: String, accountID: Int) throws {
        guard version == 1, self.realm == realm, self.accountID == accountID, lockKey == key else {
            throw ClubGovernanceFailure.outcomeLocked
        }
        // Revalidate only the original wire shape. Do not resolve a default lead, materialize
        // dates, issue authority or turn this historical input into a dispatch command.
        _ = try command()
    }
}

@MainActor public protocol ClubSeriesOriginalRequestStoring: AnyObject {
    func contains(lockKey: String) throws -> Bool
    func reserve(_ request: ClubSeriesOriginalRequest) throws
    func read(lockKey: String, realm: String, accountID: Int) throws -> ClubSeriesOriginalRequest?
    /// Removes the original after a definite answer. A store that can't release throws, and the lock stays.
    func release(lockKey: String) throws
}
public extension ClubSeriesOriginalRequestStoring {
    func release(lockKey: String) throws { throw ClubGovernanceFailure.outcomeLocked }
}

/// Opt-in, immutable, no overwrite. Only the coordinator removes an original, after a definite answer.
/// Legacy generic pending files are untouched.
@MainActor public final class ClubSeriesOriginalRequestFileStore: ClubSeriesOriginalRequestStoring {
    private let directory: URL
    public init(directory: URL) { self.directory = directory }
    private func url(_ key: String) -> URL {
        let name = SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
        return directory.appendingPathComponent(name + ".series-v1.json")
    }
    public func contains(lockKey: String) throws -> Bool {
        FileManager.default.fileExists(atPath: url(lockKey).path)
    }
    public func reserve(_ request: ClubSeriesOriginalRequest) throws {
        try request.validate(key: request.lockKey, realm: request.realm, accountID: request.accountID)
        let data = try JSONEncoder().encode(request)
        guard data.count <= 65_536 else { throw ClubGovernanceFailure.outcomeLocked }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        #if os(iOS)
        try data.write(to: url(request.lockKey), options: [.withoutOverwriting, .completeFileProtection])
        #else
        try data.write(to: url(request.lockKey), options: [.withoutOverwriting])
        #endif
        guard try read(lockKey: request.lockKey, realm: request.realm, accountID: request.accountID) == request else {
            throw ClubGovernanceFailure.outcomeLocked
        }
    }
    public func release(lockKey: String) throws {
        let file = url(lockKey)
        if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
        guard !FileManager.default.fileExists(atPath: file.path) else { throw ClubGovernanceFailure.outcomeLocked }
    }
    public func read(lockKey: String, realm: String, accountID: Int) throws -> ClubSeriesOriginalRequest? {
        let file = url(lockKey)
        guard FileManager.default.fileExists(atPath: file.path) else { return nil }
        let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
        guard let size = attributes[.size] as? NSNumber, size.intValue <= 65_536 else {
            throw ClubGovernanceFailure.outcomeLocked
        }
        let data = try Data(contentsOf: file)
        guard data.count <= 65_536 else { throw ClubGovernanceFailure.outcomeLocked }
        let request = try JSONDecoder().decode(ClubSeriesOriginalRequest.self, from: data)
        try request.validate(key: lockKey, realm: realm, accountID: accountID)
        return request
    }
}
