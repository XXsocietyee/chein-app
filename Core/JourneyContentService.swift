import Foundation

/// Concrete adapter delegates to the established multipart/envelope transport; no new
/// receipt endpoint and no URLSession fallback. Capabilities are individually off.
public struct JourneyContentService {
    private let api: PlayExperienceService
    public let readsEnabled: Bool; public let checksEnabled: Bool; public let collectEnabled: Bool
    public init(configuration: APIConfiguration, transport: any HTTPTransport,
                readsEnabled: Bool = false, checksEnabled: Bool = false, collectEnabled: Bool = false) {
        self.readsEnabled = readsEnabled; self.checksEnabled = checksEnabled; self.collectEnabled = collectEnabled
        api = PlayExperienceService(configuration: configuration, transport: transport,
                                    enabled: [.reads, .journeyChecks, .journeyEggCollection])
    }
    public func encounter(topicID: Int, nodeID: Int, token: String) async throws -> JourneyCheckProblem? {
        guard readsEnabled else { throw PlayExperienceError.disabled }
        guard topicID > 0, nodeID > 0 else { throw APIError.invalidRequest }
        return JourneyCheckProblem(encounter: try await api.request("api/play/encounter",
            query: ["topicId": String(topicID), "nodeId": String(nodeID)], capability: .reads, token: token))
    }
    /// Scope is required: activity-specific role assignment must never fall back to a topic-only run.
    public func roleView(scope: PlaySessionScope, topicID: Int, nodeID: Int, token: String) async throws -> JourneyRoleProjection? {
        try await teamBeat(scope: scope, topicID: topicID, nodeID: nodeID, token: token).role
    }
    /// r17 L15: `social=1` declares that this build draws several clue pieces and the meeting-point card
    /// (older builds get the legacy single-piece / SOLO shape and no rendezvous gate).
    public func teamBeat(scope: PlaySessionScope, topicID: Int, nodeID: Int, token: String) async throws -> JourneyTeamBeat {
        guard readsEnabled else { throw PlayExperienceError.disabled }
        guard scope.isValid, topicID > 0, nodeID > 0 else { throw APIError.invalidRequest }
        var query = ["topicId": String(topicID), "nodeId": String(nodeID), "social": "1"]
        switch scope {
        case .topic(let id): guard id == topicID else { throw APIError.invalidRequest }
        case .activity(let id): query["activityId"] = String(id)
        }
        let raw = try await api.request("api/play/encounter", query: query, capability: .reads, token: token)
        let role = try JourneyRoleProjection(encounter: raw, expectedNodeID: nodeID)
        let sameNode = raw["nodeId"].integer == nodeID
        return JourneyTeamBeat(role: role, rendezvous: sameNode ? JourneyRendezvous(encounter: raw) : nil)
    }
    public func act(_ review: JourneyCheckReview) async throws -> JourneyCheckReceipt {
        guard checksEnabled else { throw PlayExperienceError.disabled }
        guard review.topicID > 0, review.nodeID > 0, !review.checkID.isEmpty else { throw APIError.invalidRequest }
        return try JourneyCheckReceipt(await api.request("api/play/check/" + review.action.rawValue,
            form: ["topicId": String(review.topicID), "nodeId": String(review.nodeID), "checkId": review.checkID],
            capability: .journeyChecks, token: review.session.token))
    }
    public func companion(scope: PlaySessionScope, token: String) async throws -> String? {
        try await companionReactiveLine(scope: scope, token: token)?.bubbleText
    }
    /// L13: same read as `companion`, keeping the reactive speaker / line identity for the renderer.
    /// Named apart from r17-L10's cast reader (`castMomentLine`) so the two lanes never produce an ambiguous overload.
    public func companionReactiveLine(scope: PlaySessionScope, token: String) async throws -> ReactiveLine? {
        guard readsEnabled else { throw PlayExperienceError.disabled }
        guard scope.isValid else { throw APIError.invalidRequest }
        let raw = try await api.request("api/play/companionLine", query: scope.fields, capability: .reads, token: token)
        return ReactiveLine.companion(raw)
    }
    /// L13 `POST /api/play/reactive/line`: non-judgement concepts only. `nil` = keep the caller's own copy.
    public func reactiveLine(scope: PlaySessionScope, concept: String, channel: String, nodeID: Int? = nil,
                             token: String) async throws -> ReactiveLine? {
        ReactiveLine(wire: try await reactiveLineWire(scope: scope, concept: concept, channel: channel, nodeID: nodeID, token: token))
    }
    /// r17-L10 #15: cast reaction via L13 `POST /api/play/reactive/line` (channel `npc`, facts read server-side).
    /// `nil` = no rule matched or the endpoint is absent (older server): stay silent. Same single fetch as
    /// `reactiveLine(scope:concept:channel:nodeID:token:)`; only the parse keeps the cast extras (castId / audioUrl / as / ai).
    public func castMomentLine(scope: PlaySessionScope, event: CastMomentEvent, nodeID: Int? = nil, token: String) async throws -> CastMomentLine? {
        CastMomentLine(try await reactiveLineWire(scope: scope, concept: event.concept, channel: "npc", nodeID: nodeID, token: token))
    }
    /// The one `api/play/reactive/line` read behind `reactiveLine` and `castMomentLine`: returns the `reactiveLine` object.
    private func reactiveLineWire(scope: PlaySessionScope, concept: String, channel: String, nodeID: Int?,
                                  token: String) async throws -> PlayWireValue {
        guard readsEnabled else { throw PlayExperienceError.disabled }
        guard scope.isValid, ReactiveVocabulary.clientConcepts.contains(concept),
              ReactiveVocabulary.channels.contains(channel), nodeID.map({ $0 > 0 }) ?? true else { throw APIError.invalidRequest }
        var form = scope.fields
        form["concept"] = concept; form["channel"] = channel
        if let nodeID { form["nodeId"] = String(nodeID) }
        let raw = try await api.request("api/play/reactive/line", form: form, capability: .reads, token: token)
        return raw["reactiveLine"]
    }
    public func collect(topicID: Int?, egg: JourneyEgg, token: String) async throws {
        guard collectEnabled else { throw PlayExperienceError.disabled }
        var fields = ["eggId": String(egg.id), "content": egg.text]
        if let topicID, topicID > 0 { fields["topicId"] = String(topicID) }
        // Envelope success only: there is no reward/points payload to project.
        _ = try await api.request("api/play/egg/collect", form: fields, capability: .journeyEggCollection, token: token)
    }
}
