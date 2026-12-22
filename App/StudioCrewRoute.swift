#if DEBUG
import Foundation

/// Only the transient leader response can carry the short code. Never put it in the channel identity.
struct StudioCrewState: Decodable {
    let teamId, conversationId: Int
    let leader: Bool
    let count: Int
    let code: String?
    let expiresAt: Int64

    struct Binding: Equatable {
        let teamId, conversationId: Int
        let leader: Bool
        let expiresAt: Int64

        var expiry: Date { Date(timeIntervalSince1970: TimeInterval(expiresAt) / 1000) }

        func matches(_ reference: TeamChannelReference) -> Bool {
            teamId == reference.teamID && conversationId == reference.conversationID
        }

        /// A conflicting group or a malformed row for this conversation is not evidence of absence.
        func absent(from rows: [MessagingConversation]) -> Bool {
            !rows.contains { row in
                row.id == conversationId || row.counterparty?.teamID == teamId ||
                    row.counterparty?.bizKey == "team_\(teamId)"
            }
        }
    }

    var binding: Binding { .init(teamId: teamId, conversationId: conversationId, leader: leader, expiresAt: expiresAt) }

    func valid(for team: Int, now: Date = Date()) -> Bool {
        guard teamId > 0, conversationId > 0, team == 0 || teamId == team, (1...4).contains(count),
              binding.expiry > now, binding.expiry.timeIntervalSince(now) <= 7_260 else { return false }
        if leader {
            guard let code else { return false }
            return StudioCrewRoute.normalized(code) == code
        }
        return code == nil
    }

    /// Only a status 404 delegates membership verification to the ordinary channel.
    @MainActor static func channelBinding(
        for source: TeamChannelReference,
        status: @MainActor (Int) async throws -> StudioCrewState,
        conversations: @MainActor () async throws -> [MessagingConversation],
        isCurrent: @MainActor () -> Bool,
        now: @MainActor () -> Date = { Date() }
    ) async throws -> Binding? {
        guard !Task.isCancelled, isCurrent() else { throw CancellationError() }
        guard source.teamID > 0, source.conversationID > 0 else { throw APIError.malformedResponse }
        let result: StudioCrewState
        do {
            result = try await status(source.teamID)
        } catch APIError.businessCode(404) {
            guard !Task.isCancelled, isCurrent() else { throw CancellationError() }
            return nil
        }
        guard !Task.isCancelled, isCurrent() else { throw CancellationError() }
        guard result.valid(for: source.teamID, now: now()), result.binding.matches(source) else {
            throw APIError.malformedResponse
        }
        let rows = try await conversations()
        guard !Task.isCancelled, isCurrent() else { throw CancellationError() }
        guard result.confirmed(in: rows, now: now()) == source else {
            throw APIError.malformedResponse
        }
        return result.binding
    }

    func confirmed(in rows: [MessagingConversation], expected: Binding? = nil, now: Date = Date()) -> TeamChannelReference? {
        guard valid(for: teamId, now: now), expected == nil || expected == binding,
              let source = TeamChannelReference.lookup(conversationId, in: rows),
              binding.matches(source) else { return nil }
        return source
    }

    /// Requires two consistent status responses and a successful IM read. Grants no channel reference.
    func permitsExitOnly(after first: Self, in rows: [MessagingConversation], now: Date = Date()) -> Bool {
        first.valid(for: teamId, now: now) && valid(for: first.teamId, now: now) &&
            first.binding == binding && first.count == count && first.code == code && binding.absent(from: rows)
    }
}

enum StudioCrewRoute {
    case create(UUID), join(String), status(Int), leave(Int)

    private struct Creation: Codable { let requestId: UUID }
    private struct Invitation: Codable { let code: String }
    private struct Departure: Codable { let teamId: Int }
    struct Left: Decodable { let left: Bool }

    static func normalized(_ input: String) -> String? {
        let code = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard code.utf8.count == 10, code.utf8.allSatisfy({ $0 < 128 }) else { return nil }
        let upper = code.uppercased()
        let allowed = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ".utf8
        return upper.utf8.allSatisfy { allowed.contains($0) } ? upper : nil
    }

    func request(baseURL: URL, token: String) throws -> URLRequest {
        guard baseURL.scheme == "https", AuthRequestBuilder.isValidToken(token) else { throw APIError.invalidRequest }
        let root = baseURL.appendingPathComponent("api/studio/crew")
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let url: URL, body: Data?
        switch self {
        case .create(let requestId):
            url = root.appendingPathComponent("create")
            body = try encoder.encode(Creation(requestId: requestId))
        case .join(let code):
            guard let code = Self.normalized(code) else { throw APIError.invalidRequest }
            url = root.appendingPathComponent("join")
            body = try encoder.encode(Invitation(code: code))
        case .status(let team):
            guard team >= 0 else { throw APIError.invalidRequest }
            url = root.appendingPathComponent("status").appending(queryItems: [.init(name: "teamId", value: String(team))])
            body = nil
        case .leave(let team):
            guard team > 0 else { throw APIError.invalidRequest }
            url = root.appendingPathComponent("leave")
            body = try encoder.encode(Departure(teamId: team))
        }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        request.httpShouldHandleCookies = false
        request.httpMethod = body == nil ? "GET" : "POST"
        request.setValue(token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if body != nil { request.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        request.httpBody = body
        return request
    }

    static func accepts(_ request: URLRequest, baseURL: URL) -> Bool {
        guard let url = request.url, !request.httpShouldHandleCookies, request.httpBodyStream == nil,
              let token = request.value(forHTTPHeaderField: "Authorization"),
              (request.httpBody?.count ?? 0) <= 256 else { return false }
        let route: Self
        switch url.lastPathComponent {
        case "status":
            guard let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
                  query.count == 1, let team = Int(query[0].value ?? "") else { return false }
            route = .status(team)
        case "create":
            guard let body = request.httpBody, let item = try? JSONDecoder().decode(Creation.self, from: body)
            else { return false }
            route = .create(item.requestId)
        case "join":
            guard let body = request.httpBody, let item = try? JSONDecoder().decode(Invitation.self, from: body)
            else { return false }
            route = .join(item.code)
        case "leave":
            guard let body = request.httpBody, let item = try? JSONDecoder().decode(Departure.self, from: body)
            else { return false }
            route = .leave(item.teamId)
        default: return false
        }
        guard let expected = try? route.request(baseURL: baseURL, token: token) else { return false }
        return url.absoluteString == expected.url?.absoluteString && request.httpMethod == expected.httpMethod &&
            request.httpBody == expected.httpBody && request.allHTTPHeaderFields == expected.allHTTPHeaderFields
    }
}
#endif
