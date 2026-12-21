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
        }
    }
}

enum StudioMemoryRoute {
    case manage
    case read(team: Int, room: StudioChannelState)
    case remember(team: Int, room: StudioChannelState, expectedVersion: UUID, consent: Bool)
    case clear(expectedVersion: UUID)

    // Only the exact request produced after checking this room may enter the TEST transport.
    @TaskLocal private static var approved: URLRequest?

    private struct Body: Encodable {
        var teamId: Int?
        var roomId: UUID?
        var revision: Int?
        var expectedVersion: UUID?
        var consent: Bool?
    }

    private var station: StudioChannelState? {
        switch self {
        case .read(_, let room), .remember(_, let room, _, _): return room
        case .manage, .clear: return nil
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
        case .read(let team, let room), .remember(let team, let room, _, _):
            guard team > 0, room.valid, room.publication != nil, room.stationPack != nil,
                  room.revision <= Int(Int32.max) else { throw APIError.invalidRequest }
            body.teamId = team
            body.roomId = room.roomId
            body.revision = room.revision
            if case .remember(_, _, let version, let consent) = self {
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
        try Task.checkCancellation()
        let request = try request(baseURL: baseURL, token: token)
        if let station {
            try await station.checkStation(pin: StudioDirectoryRoute.signingPin,
                version: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
        }
        try Task.checkCancellation()
        let memory = try await Self.$approved.withValue(request) { try await send(request) }
        try Task.checkCancellation()
        guard memory.matches(self) else { throw APIError.malformedResponse }
        return memory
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
