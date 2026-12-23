import Foundation
import CryptoKit

@MainActor public protocol ClubGovernanceIntentStoring: AnyObject {
    var isDurable: Bool { get }
    func contains(_ key: String) throws -> Bool
    func reserve(_ key: String) async throws
    /// Removes a reservation after a definite answer. A store that can't release throws, and the lock stays.
    func release(_ key: String) throws
}
public extension ClubGovernanceIntentStoring {
    func release(_ key: String) throws { throw ClubGovernanceFailure.outcomeLocked }
}
/// Metadata-only journal. Neither cancellation, HTTP failure nor relaunch proves rollback. Only the coordinator
/// releases a key, and only for `ClubGovernanceCoordinator.releasableOperations` after a definite answer.
@MainActor public final class ClubGovernanceFileIntentStore: ClubGovernanceIntentStoring {
    private let directory: URL
    public let isDurable = true
    public init(directory: URL) { self.directory = directory }
    private func url(_ key: String) -> URL {
        let digest = SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
        return directory.appendingPathComponent(digest + ".pending")
    }
    public func contains(_ key: String) throws -> Bool { FileManager.default.fileExists(atPath: url(key).path) }
    public func reserve(_ key: String) async throws {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            #if os(iOS)
            try Data("pending".utf8).write(to: url(key), options: [.withoutOverwriting, .completeFileProtection])
            #else
            try Data("pending".utf8).write(to: url(key), options: [.withoutOverwriting])
            #endif
        } catch { throw ClubGovernanceFailure.outcomeLocked }
    }
    public func release(_ key: String) throws {
        let file = url(key)
        if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
        guard !FileManager.default.fileExists(atPath: file.path) else { throw ClubGovernanceFailure.outcomeLocked }
    }
}
