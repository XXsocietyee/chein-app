import Foundation
import Observation

/// Read-only and memory-only. Account/scope/node identity and request generations
/// fence delayed replies; leaving a node clears content before the next read.
@MainActor @Observable public final class JourneyRoleViewCoordinator {
    public enum Status: Equatable { case idle, loading, absent, ready, unavailable, closed }
    public let scope: PlaySessionScope; public let topicID: Int; public let nodeID: Int
    public private(set) var status: Status = .idle
    public private(set) var projection: JourneyRoleProjection?
    /// r17 L15 meeting point from the same encounter read; nil when the node has none.
    public private(set) var rendezvous: JourneyRendezvous?
    private let service: JourneyContentService
    private let currentSession: () -> PlayExperienceSession?
    private let unauthorized: (PlayExperienceSession) -> Void
    private var identity: PlayExperienceSession?
    private var generation: UInt64 = 0
    private var loaded = false
    private var expectedRunID: Int?
    private var minimumStateVersion: Int?
    public init(scope: PlaySessionScope, topicID: Int, nodeID: Int, service: JourneyContentService,
                currentSession: @escaping () -> PlayExperienceSession?, onUnauthorized: @escaping (PlayExperienceSession) -> Void = { _ in }) {
        self.scope = scope; self.topicID = topicID; self.nodeID = nodeID; self.service = service
        self.currentSession = currentSession; unauthorized = onUnauthorized; identity = currentSession()
    }
    public func synchronize() {
        guard identity != currentSession() else { return }
        close(); identity = currentSession()
    }
    public func close() { generation &+= 1; projection = nil; rendezvous = nil; status = .idle; loaded = false }
    public func dismiss() { close(); status = .closed }
    public func load(expectedRunID: Int? = nil, minimumStateVersion: Int? = nil) async {
        synchronize()
        if self.expectedRunID != expectedRunID || self.minimumStateVersion != minimumStateVersion {
            close(); self.expectedRunID = expectedRunID; self.minimumStateVersion = minimumStateVersion
        }
        guard expectedRunID.map({ $0 > 0 }) ?? true, minimumStateVersion.map({ $0 >= 0 }) ?? true else { projection = nil; status = .unavailable; return }
        guard !loaded, status != .loading, service.readsEnabled, scope.isValid, topicID > 0, nodeID > 0,
              let session = identity else { return }
        if case .topic(let id) = scope, id != topicID { return }
        projection = nil; rendezvous = nil; status = .loading; loaded = true
        let stamp = generation
        do {
            let beat = try await service.teamBeat(scope: scope, topicID: topicID, nodeID: nodeID, token: session.token)
            let result = beat.role
            guard generation == stamp, currentSession() == session else { synchronize(); return }
            if let result {
                guard expectedRunID.map({ $0 == result.runID }) ?? true,
                      minimumStateVersion.map({ result.stateVersion >= $0 }) ?? true else { projection = nil; status = .unavailable; return }
            }
            projection = result
            rendezvous = beat.rendezvous.flatMap { $0.showsCard ? $0 : nil }
            status = result == nil && rendezvous == nil ? .absent : .ready
        } catch {
            guard generation == stamp, currentSession() == session else { synchronize(); return }
            projection = nil; rendezvous = nil
            if (error as? PlayExperienceError) == .unauthorized { unauthorized(session); synchronize(); status = .unavailable }
            else if (error as? PlayExperienceError) == .disabled { status = .absent }
            else { status = .unavailable }
        }
    }
    /// r17 L15: re-read while the team is still gathering. The current card stays until the reply, so the
    /// station does not flash back to loading every few seconds.
    public func recheckRendezvous() async {
        guard status == .ready, rendezvous?.open == false, service.readsEnabled, let session = identity,
              currentSession() == session else { return }
        let stamp = generation
        guard let beat = try? await service.teamBeat(scope: scope, topicID: topicID, nodeID: nodeID, token: session.token),
              generation == stamp, currentSession() == session else { return }
        if let role = beat.role {
            guard expectedRunID.map({ $0 == role.runID }) ?? true,
                  minimumStateVersion.map({ role.stateVersion >= $0 }) ?? true else { return }
        }
        projection = beat.role
        rendezvous = beat.rendezvous.flatMap { $0.showsCard ? $0 : nil }
        status = projection == nil && rendezvous == nil ? .absent : .ready
    }
    public func refresh() async {
        guard status != .loading else { return }
        let run = expectedRunID, version = minimumStateVersion
        close(); await load(expectedRunID: run, minimumStateVersion: version)
    }
}
