#if DEBUG
import Foundation

enum StudioMemoryFact: String, Codable, CaseIterable, Sendable {
    case coop = "COOP", fork = "FORK", archive = "ARCHIVE"
}

struct StudioPersonalMemory: Decodable, Equatable, Sendable {
    let version: UUID
    let expiresAt: Int64?
    let facts: [StudioMemoryFact]
    let available: [StudioMemoryFact]
    let effects: [StudioMemoryFact]

    func matches(_ route: StudioMemoryRoute, now: Date = .now) -> Bool {
        guard [facts, available, effects].allSatisfy({ Set($0).count == $0.count }),
              facts.isEmpty == (expiresAt == nil),
              effects.allSatisfy(facts.contains) else { return false }
        if let expiresAt, Double(expiresAt) <= now.timeIntervalSince1970 * 1000 { return false }
        switch route {
        case .manage:
            return available.isEmpty && effects.isEmpty
        case .clear(let expected):
            return expected != version && facts.isEmpty && available.isEmpty && effects.isEmpty
        case .remember(_, let room, let expected, let consent):
            return consent && room.finished && expected != version && !facts.isEmpty && effects.isEmpty
                && (available.isEmpty || Set(available) == Set(facts))
        case .read(_, let room):
            if room.finished { return effects.isEmpty }
            guard available.isEmpty else { return false }
            if effects.isEmpty { return true } // The server knows whether this is a different work.
            switch room.kind {
            case .partners: return effects == [.coop]
            case .fork: return effects == [.fork]
            case .field where room.field == "site": return effects == [.archive]
            default: return false
            }
        default: return false
        }
    }
}

enum StudioMemoryRoute {
    case manage
    case read(team: Int, room: StudioChannelState)
    case remember(team: Int, room: StudioChannelState, expectedVersion: UUID, consent: Bool)
    case clear(expectedVersion: UUID)
    case saveCard(team: Int, room: StudioChannelState, consent: Bool)
    case cards(beforeCardId: UUID? = nil, cardId: UUID? = nil)
    case removeCard(UUID)
    case shareCard(UUID, expectedVersion: UUID)
    case revokeCard(UUID, expectedVersion: UUID)

    // Only the exact request produced after checking this room may enter the TEST transport.
    @TaskLocal private static var approved: URLRequest?

    private struct Body: Encodable {
        var teamId: Int?
        var roomId: UUID?
        var revision: Int?
        var expectedVersion: UUID?
        var consent: Bool?
        var cardId: UUID?
        var beforeCardId: UUID?
    }

    private var station: StudioChannelState? {
        switch self {
        case .read(_, let room), .remember(_, let room, _, _), .saveCard(_, let room, _): return room
        default: return nil
        }
    }

    private var cardOperation: Bool {
        switch self {
        case .saveCard, .cards, .removeCard, .shareCard, .revokeCard: return true
        case .manage, .remember, .clear, .read: return false
        }
    }

    /// Explicit allowlist. No passage, choice, fact, member ID or last action leaves the device.
    func request(baseURL: URL, token: String) throws -> URLRequest {
        guard baseURL.scheme == "https", AuthRequestBuilder.isValidToken(token) else { throw APIError.invalidRequest }
        var body = Body()
        let path: String
        switch self {
        case .manage:
            path = "read"
        case .clear(let version):
            path = "clear"
            body.expectedVersion = version
        case .cards(let cursor, let id):
            guard cursor == nil || id == nil else { throw APIError.invalidRequest }
            path = "cards"
            body.beforeCardId = cursor
            body.cardId = id
        case .removeCard(let id):
            path = "remove-card"
            body.cardId = id
        case .shareCard(let id, let version), .revokeCard(let id, let version):
            if case .shareCard = self { path = "share-card" } else { path = "revoke-card" }
            body.cardId = id
            body.expectedVersion = version
        case .read(let team, let room), .remember(let team, let room, _, _), .saveCard(let team, let room, _):
            guard team > 0, room.valid, room.publication != nil, room.stationPack != nil,
                  room.revision <= Int(Int32.max) else { throw APIError.invalidRequest }
            body.teamId = team
            body.roomId = room.roomId
            body.revision = room.revision
            if case .saveCard(_, _, let consent) = self {
                guard consent, room.finished, room.recap?.valid == true else { throw APIError.invalidRequest }
                path = "save-card"
                body.consent = true
            } else if case .remember(_, _, let version, let consent) = self {
                // Participation is checked by the server, not inferred from the last displayed action.
                guard consent, room.finished else { throw APIError.invalidRequest }
                path = "remember"
                body.expectedVersion = version
                body.consent = true
            } else {
                path = "read"
            }
        }
        let url = baseURL.appendingPathComponent("api/studio/memory/" + path)
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        request.httpMethod = "POST"
        request.httpShouldHandleCookies = false
        request.setValue(token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        request.httpBody = try encoder.encode(body)
        return request
    }

    @MainActor func perform(baseURL: URL, token: String,
                            send: @MainActor (URLRequest) async throws -> StudioPersonalMemory) async throws -> StudioPersonalMemory {
        guard !cardOperation else { throw APIError.invalidRequest }
        let memory = try await verified(baseURL: baseURL, token: token, send: send)
        guard memory.matches(self) else { throw APIError.malformedResponse }
        return memory
    }

    @MainActor func performCards(baseURL: URL, token: String,
                                 send: @MainActor (URLRequest) async throws -> StudioCompletionPage) async throws -> StudioCompletionPage {
        guard cardOperation else { throw APIError.invalidRequest }
        let page = try await verified(baseURL: baseURL, token: token, send: send)
        guard page.matches(self) else { throw APIError.malformedResponse }
        return page
    }

    @MainActor private func verified<T>(baseURL: URL, token: String,
                                        send: @MainActor (URLRequest) async throws -> T) async throws -> T {
        try Task.checkCancellation()
        let request = try request(baseURL: baseURL, token: token)
        if let station {
            try await station.checkStation(pin: StudioDirectoryRoute.signingPin,
                version: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
        }
        try Task.checkCancellation()
        let result = try await Self.$approved.withValue(request) { try await send(request) }
        try Task.checkCancellation()
        return result
    }

    static func accepts(_ request: URLRequest, baseURL: URL) -> Bool {
        guard let approved, let url = request.url,
              url.absoluteString == baseURL.appendingPathComponent("api/studio/memory/" + url.lastPathComponent).absoluteString,
              url.absoluteString == approved.url?.absoluteString,
              request.httpMethod == "POST", !request.httpShouldHandleCookies, request.httpBodyStream == nil
        else { return false }
        return request.httpBody == approved.httpBody && request.allHTTPHeaderFields == approved.allHTTPHeaderFields
    }
}
#endif
