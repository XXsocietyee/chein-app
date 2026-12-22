import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Target scope for resolving or summarizing an in-game IM channel.
public enum InGameChannelScope: Equatable, Hashable {
    case activity(id: Int)
    case topic(id: Int)
    case team(id: Int)
    case roam(district: String)
    case cityTeam(teamID: String?, boardID: String?)

    public var scopeName: String {
        switch self {
        case .activity: return "activity"
        case .topic: return "topic"
        case .team: return "team"
        case .roam: return "roam"
        case .cityTeam: return "city_team"
        }
    }

    public var fields: [String: String] {
        var result: [String: String] = ["scope": scopeName]
        switch self {
        case .activity(let id):
            result["activity_id"] = String(id)
        case .topic(let id):
            result["topic_id"] = String(id)
        case .team(let id):
            result["team_id"] = String(id)
        case .roam(let district):
            let trimmed = district.trimmingCharacters(in: .whitespacesAndNewlines)
            result["district"] = trimmed.isEmpty ? "nearby" : trimmed
        case .cityTeam(let teamID, let boardID):
            if let teamID = teamID?.trimmingCharacters(in: .whitespacesAndNewlines), !teamID.isEmpty {
                result["city_team_id"] = teamID
            }
            if let boardID = boardID?.trimmingCharacters(in: .whitespacesAndNewlines), !boardID.isEmpty {
                result["board_id"] = boardID
            }
        }
        return result
    }

    public var isValid: Bool {
        switch self {
        case .activity(let id), .topic(let id), .team(let id):
            return id > 0
        case .roam:
            return true
        case .cityTeam(let teamID, let boardID):
            let hasTeam = teamID?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
            let hasBoard = boardID?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
            return hasTeam || hasBoard
        }
    }

    public var identifierSuffix: String {
        switch self {
        case .activity(let id): return "activity.\(id)"
        case .topic(let id): return "topic.\(id)"
        case .team(let id): return "team.\(id)"
        case .roam(let district):
            let trimmed = district.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "roam.nearby" : "roam"
        case .cityTeam:
            return "cityTeam"
        }
    }
}

/// Resolved in-game IM channel descriptor backed by ImConversation (TYPE_GROUP = 4).
public struct InGameChannelRef: Decodable, Equatable, Identifiable {
    public let conversationId: Int
    public let type: Int?
    public let scope: String
    public let bizKey: String
    public let title: String
    public let unread: Int
    public let muted: Int
    public let memberCount: Int
    public let lastMsgText: String?
    public let teamId: Int?
    public let cityTeamId: String?

    public var id: Int { conversationId }
    public var isMuted: Bool { muted == 1 }

    public var asConversation: MessagingConversation {
        let counterparty = MessagingCounterparty(id: 0, nickname: title, avatar: "", bizKey: bizKey,
            teamID: scope == "team" && type == 4 ? teamId : nil)
        return MessagingConversation(
            id: conversationId,
            type: type ?? 4,
            counterparty: counterparty,
            lastMessageAt: nil,
            unread: unread,
            muted: isMuted
        )
    }

    private enum CodingKeys: String, CodingKey {
        case conversationId, type, scope, bizKey, title, unread, muted, memberCount, lastMsgText, teamId, cityTeamId
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        conversationId = try c.decode(Int.self, forKey: .conversationId)
        guard conversationId > 0 else { throw APIError.malformedResponse }
        type = try c.decodeIfPresent(Int.self, forKey: .type)
        scope = try c.decodeIfPresent(String.self, forKey: .scope) ?? "roam"
        bizKey = try c.decodeIfPresent(String.self, forKey: .bizKey) ?? ""
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        unread = max(0, try c.decodeIfPresent(Int.self, forKey: .unread) ?? 0)
        muted = try c.decodeIfPresent(Int.self, forKey: .muted) ?? 0
        memberCount = max(0, try c.decodeIfPresent(Int.self, forKey: .memberCount) ?? 0)
        lastMsgText = try c.decodeIfPresent(String.self, forKey: .lastMsgText)
        teamId = try c.decodeIfPresent(Int.self, forKey: .teamId)
        cityTeamId = try c.decodeIfPresent(String.self, forKey: .cityTeamId)
    }

    public init(conversationId: Int, type: Int? = 4, scope: String, bizKey: String,
                title: String, unread: Int = 0, muted: Int = 0, memberCount: Int = 0,
                lastMsgText: String? = nil, teamId: Int? = nil, cityTeamId: String? = nil) {
        self.conversationId = conversationId
        self.type = type
        self.scope = scope
        self.bizKey = bizKey
        self.title = title
        self.unread = unread
        self.muted = muted
        self.memberCount = memberCount
        self.lastMsgText = lastMsgText
        self.teamId = teamId
        self.cityTeamId = cityTeamId
    }
}

/// A candidate for navigation only. Chat membership is never play authority.
public struct TeamChannelReference: Equatable {
    public let conversationID: Int
    public let teamID: Int

    public init?(_ row: MessagingConversation) {
        guard row.id > 0, row.kind == .group, row.directoryContext == nil,
              let peer = row.counterparty, let team = peer.teamID, team > 0,
              peer.bizKey == "team_\(team)" else { return nil }
        conversationID = row.id
        teamID = team
    }

    public static func lookup(_ id: Int, in rows: [MessagingConversation]) -> Self? {
        let matches = rows.filter { $0.id == id }
        guard matches.count == 1, let row = matches.first else { return nil }
        return Self(row)
    }

    public func activity(detail: TeamDetail, actorID: Int) -> Int? {
        guard actorID > 0, detail.team.id == teamID, detail.joined == true,
              detail.members.filter({ $0.identified && $0.id == actorID }).count == 1,
              detail.team.walletEligible, let owner = detail.team.ownerKey, owner.type == 2 else { return nil }
        return owner.id
    }
}

/// A real PLAYER view binds one existing session to the current activity and team.
/// No channel ID or team ID is sent as a substitute for the activity.
public struct ChannelPlayerSession: Equatable {
    public let sessionID: Int
    public let activityID: Int
    public let teamID: Int
    public let isRoute: Bool

    public init?(_ raw: PlayWireValue, activity: Int, team: Int) {
        guard activity > 0, team > 0, raw["perspective"].text == "PLAYER",
              raw["activityId"].integer == activity, raw["player"]["teamId"].integer == team,
              let id = raw["sessionId"].integer, id > 0,
              let revision = raw["revision"].integer, revision >= 0,
              let status = raw["status"].text, ["READY", "RUNNING", "FINISHED"].contains(status) else { return nil }
        if raw["player"]["playMode"].text == "ROUTE" {
            let run = raw["player"]["run"]
            guard status == "RUNNING", run["operationStatus"].text == "RUNNING",
                  run["authorityMode"].text == "ONLINE" else { return nil }
            if let exits = run.object?["exitedTeams"] {
                guard let map = exits.object, map[String(team)] == nil else { return nil }
            }
            isRoute = true
        } else {
            guard (try? PlayPlayerGameProjection(raw)) != nil else { return nil }
            isRoute = false
        }
        sessionID = id
        activityID = activity
        teamID = team
    }
}

extension PlayPlayerGameCoordinator {
    /// Read through the same approved player service without creating a session, issuing
    /// a command, or disturbing the retained coordinator's pending receipt journal.
    @MainActor public func channelSession(teamID: Int) async throws -> ChannelPlayerSession? {
        guard teamID > 0, let captured = currentSession() else { return nil }
        let raw = try await service.request("api/game/session/view",
            query: ["activityId": String(activityID), "perspective": "PLAYER"],
            capability: .reads, token: captured.token)
        guard !Task.isCancelled, captured == currentSession() else { return nil }
        return ChannelPlayerSession(raw, activity: activityID, team: teamID)
    }
}

/// Lightweight badge summary for an in-game channel entry point.
public struct InGameChannelSummary: Decodable, Equatable {
    public let exists: Bool
    public let conversationId: Int?
    public let scope: String?
    public let bizKey: String?
    public let title: String?
    public let unread: Int
    public let muted: Int
    public let lastMsgText: String?

    private enum CodingKeys: String, CodingKey {
        case exists, conversationId, scope, bizKey, title, unread, muted, lastMsgText
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        exists = try c.decodeIfPresent(Bool.self, forKey: .exists) ?? false
        conversationId = try c.decodeIfPresent(Int.self, forKey: .conversationId)
        scope = try c.decodeIfPresent(String.self, forKey: .scope)
        bizKey = try c.decodeIfPresent(String.self, forKey: .bizKey)
        title = try c.decodeIfPresent(String.self, forKey: .title)
        unread = max(0, try c.decodeIfPresent(Int.self, forKey: .unread) ?? 0)
        muted = try c.decodeIfPresent(Int.self, forKey: .muted) ?? 0
        lastMsgText = try c.decodeIfPresent(String.self, forKey: .lastMsgText)
    }

    public init(exists: Bool, conversationId: Int? = nil, scope: String? = nil, bizKey: String? = nil,
                title: String? = nil, unread: Int = 0, muted: Int = 0, lastMsgText: String? = nil) {
        self.exists = exists
        self.conversationId = conversationId
        self.scope = scope
        self.bizKey = bizKey
        self.title = title
        self.unread = unread
        self.muted = muted
        self.lastMsgText = lastMsgText
    }
}

/// Network service for `/api/im/ingame/resolve` and `/api/im/ingame/summary`.
public struct InGameChannelService {
    public static let resolvePath = "api/im/ingame/resolve"
    public static let summaryPath = "api/im/ingame/summary"

    private let configuration: APIConfiguration
    private let transport: any HTTPTransport
    private let resolveEnabled: Bool
    private let summaryEnabled: Bool

    public init(configuration: APIConfiguration, transport: any HTTPTransport, enabledPaths: Set<String>) {
        self.configuration = configuration
        self.transport = transport
        self.resolveEnabled = enabledPaths.contains(Self.resolvePath)
        self.summaryEnabled = enabledPaths.contains(Self.summaryPath)
    }

    public var isConfigured: Bool { resolveEnabled }
    public var isSummaryConfigured: Bool { summaryEnabled }

    public func resolve(token: String, target: InGameChannelScope) async throws -> InGameChannelRef {
        guard resolveEnabled else { throw APIError.notConfigured }
        guard target.isValid, AuthRequestBuilder.isValidToken(token) else { throw APIError.invalidRequest }
        var request = try AuthRequestBuilder.makeFormRequest(
            url: configuration.baseURL.appendingPathComponent(Self.resolvePath),
            fields: target.fields,
            token: token
        )
        request.httpShouldHandleCookies = false
        try Task.checkCancellation()
        let (data, status) = try await transport.send(request)
        try Task.checkCancellation()
        guard (200..<300).contains(status) else { throw MessagingReadFailure(httpStatus: status) }
        let channel = try Self.decodeEnvelope(InGameChannelRef.self, from: data)
        if case .team(let teamID) = target {
            guard channel.scope == "team", channel.teamId == teamID, channel.bizKey == "team_\(teamID)",
                  channel.type == 4 else {
                throw APIError.malformedResponse
            }
        }
        return channel
    }

    public func summary(token: String, target: InGameChannelScope) async throws -> InGameChannelSummary {
        guard summaryEnabled else { throw APIError.notConfigured }
        guard target.isValid, AuthRequestBuilder.isValidToken(token) else { throw APIError.invalidRequest }
        var components = URLComponents(
            url: configuration.baseURL.appendingPathComponent(Self.summaryPath),
            resolvingAgainstBaseURL: false
        )
        components?.queryItems = target.fields.keys.sorted().map {
            URLQueryItem(name: $0, value: target.fields[$0])
        }
        guard let url = components?.url else { throw APIError.invalidRequest }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 20
        request.httpShouldHandleCookies = false
        request.setValue(token, forHTTPHeaderField: "Authorization")
        try Task.checkCancellation()
        let (data, status) = try await transport.send(request)
        try Task.checkCancellation()
        guard (200..<300).contains(status) else { throw MessagingReadFailure(httpStatus: status) }
        let summary = try Self.decodeEnvelope(InGameChannelSummary.self, from: data)
        if case .team(let teamID) = target {
            guard summary.exists else { return InGameChannelSummary(exists: false) }
            guard summary.scope == "team", summary.bizKey == "team_\(teamID)", (summary.conversationId ?? 0) > 0 else {
                throw APIError.malformedResponse
            }
        }
        return summary
    }

    private struct APIEnvelope<Payload: Decodable>: Decodable {
        let code: Int
        let msg: String?
        let data: Payload?
    }

    public static func decodeEnvelope<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        guard let envelope = try? JSONDecoder().decode(APIEnvelope<T>.self, from: data) else {
            throw APIError.malformedResponse
        }
        guard envelope.code == 200, let payload = envelope.data else {
            if let message = envelope.msg, !message.isEmpty {
                throw MessagingReadFailure(code: envelope.code, message: message)
            }
            throw MessagingReadFailure(code: envelope.code)
        }
        return payload
    }
}

@MainActor public protocol InGameChannelReading: AnyObject {
    var identity: MessagingReadIdentity? { get }
    var isConfigured: Bool { get }
    var isSummaryConfigured: Bool { get }
    func resolveChannel(_ target: InGameChannelScope) async throws -> InGameChannelRef
    func channelSummary(_ target: InGameChannelScope) async throws -> InGameChannelSummary
}

@MainActor public final class InGameChannelReader: InGameChannelReading {
    private let service: InGameChannelService?
    private let session: () -> IMSafetySession?
    private let onUnauthorized: ((IMSafetySession) -> Void)?

    public init(service: InGameChannelService?, session: @escaping () -> IMSafetySession?,
                onUnauthorized: ((IMSafetySession) -> Void)? = nil) {
        self.service = service
        self.session = session
        self.onUnauthorized = onUnauthorized
    }

    public var identity: MessagingReadIdentity? { session()?.identity }
    public var isConfigured: Bool { service?.isConfigured == true }
    public var isSummaryConfigured: Bool { service?.isSummaryConfigured == true }

    public func resolveChannel(_ target: InGameChannelScope) async throws -> InGameChannelRef {
        guard let service, service.isConfigured else { throw APIError.notConfigured }
        guard let snapshot = session() else { throw APIError.unauthorized }
        do {
            let channel = try await snapshot.withToken { try await service.resolve(token: $0, target: target) }
            guard !Task.isCancelled, session() == snapshot else { throw CancellationError() }
            return channel
        } catch let failure as MessagingReadFailure where failure.httpStatus == 401 || failure.code == 401 {
            onUnauthorized?(snapshot)
            throw failure
        }
    }

    public func channelSummary(_ target: InGameChannelScope) async throws -> InGameChannelSummary {
        guard let service, service.isSummaryConfigured else { throw APIError.notConfigured }
        guard let snapshot = session() else { throw APIError.unauthorized }
        let summary = try await snapshot.withToken { try await service.summary(token: $0, target: target) }
        guard !Task.isCancelled, session() == snapshot else { throw CancellationError() }
        return summary
    }
}
