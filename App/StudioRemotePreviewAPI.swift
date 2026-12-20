#if DEBUG
import Foundation

enum StudioRemoteRoute {
    struct Answer: Codable {
        let teamId: Int
        let roomId: UUID
        let revision: Int
        let requestId: UUID
        let answer: String

        func encoded() throws -> Data {
            guard teamId > 0, revision >= 0, !answer.isEmpty, answer.utf16.count <= 8192 else {
                throw APIError.invalidRequest
            }
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
            return try encoder.encode(self)
        }
    }

    struct Signal: Codable {
        let teamId: Int
        let roomId: UUID
        let revision: Int
        let requestId: UUID
        let toSlot: Int
        let kind: String
        static let kinds = ["thanks", "help", "ready", "hint"]
    }
    case signal(Signal)
    case topics(before: Int?)
    case metrics(Int)
    case preview(StudioStory)
    case start(Int, UUID, StudioStory)
    case state(Int)
    case answer(Answer)
    case vault(StudioVaultRoute)

    private static let media = "application/vnd.chein.studio+json"

    func request(baseURL: URL, token: String) throws -> URLRequest {
        let path: String, body: Data?, type: String?
        switch self {
        case .topics(let before):
            if let before, before <= 0 { throw APIError.invalidRequest }
            path = "publisher/topics" + (before.map { "?beforeTopicId=\($0)" } ?? "")
            body = nil
            type = nil
        case .metrics(let topic):
            guard topic > 0 else { throw APIError.invalidRequest }
            path = "publisher/metrics?topicId=\(topic)"
            body = nil
            type = nil
        case .signal(let event):
            guard event.teamId > 0, event.revision >= 0, event.toSlot > 0,
                  Signal.kinds.contains(event.kind) else { throw APIError.invalidRequest }
            path = "channel/signal"
            type = "application/json"
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
            body = try encoder.encode(event)
        case .preview(let story):
            path = "preview"
            type = Self.media
            body = try story.encodedFile()
        case .start(let team, let id, let story):
            guard team > 0 else { throw APIError.invalidRequest }
            path = "channel/start?teamId=\(team)&requestId=\(id.uuidString)"
            type = Self.media
            body = try story.encodedFile()
        case .state(let team):
            guard team > 0 else { throw APIError.invalidRequest }
            path = "channel/state?teamId=\(team)"
            type = nil
            body = nil
        case .answer(let answer):
            path = "channel/answer"
            type = "application/json"
            body = try answer.encoded()
        case .vault(let vault):
            path = try vault.path()
            body = vault.body
            type = body == nil ? nil : Self.media
        }
        guard AuthRequestBuilder.isValidToken(token), baseURL.scheme == "https",
              let url = URL(string: baseURL.appendingPathComponent("api/studio/").absoluteString + path)
        else { throw APIError.invalidRequest }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        switch self {
        case .topics, .metrics, .state, .vault(.read): request.httpMethod = "GET"
        default: request.httpMethod = "POST"
        }
        request.httpShouldHandleCookies = false
        request.setValue(token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(type, forHTTPHeaderField: "Content-Type")
        request.httpBody = body
        return request
    }

    /// Reconstruct the one canonical request. Reject aliases, extra fields, alternate
    /// methods, cookies, streamed bodies and scripts containing local archive metadata.
    static func accepts(_ request: URLRequest, baseURL: URL) -> Bool {
        guard let url = request.url, url.absoluteString.hasPrefix(baseURL.appendingPathComponent("api/studio/").absoluteString),
              !request.httpShouldHandleCookies, request.httpBodyStream == nil,
              let token = request.value(forHTTPHeaderField: "Authorization"),
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return false }
        let route: Self
        let query = parts.queryItems ?? []
        switch url.lastPathComponent {
        case "open", "save", "read", "restore", "delete":
            guard let vault = StudioVaultRoute.parse(url.lastPathComponent, query, request.httpBody) else { return false }
            route = .vault(vault)
        case "topics":
            if query.isEmpty { route = .topics(before: nil) }
            else if query.count == 1, let cursor = Int(query[0].value ?? "") { route = .topics(before: cursor) }
            else { return false }
        case "metrics":
            guard query.count == 1, let topic = Int(query[0].value ?? "") else { return false }
            route = .metrics(topic)
        case "signal":
            guard let data = request.httpBody, data.count < 1024,
                  let event = try? JSONDecoder().decode(Signal.self, from: data) else { return false }
            route = .signal(event)
        case "state":
            guard query.count == 1, let team = Int(query[0].value ?? "") else { return false }
            route = .state(team)
        case "answer":
            guard let body = request.httpBody, body.count <= 65536,
                  let answer = try? JSONDecoder().decode(Answer.self, from: body) else { return false }
            route = .answer(answer)
        case "preview", "start":
            guard let body = request.httpBody, let story = try? StudioStory.decodeDocument(body) else { return false }
            if url.lastPathComponent == "start" {
                guard query.count == 2, let team = Int(query[0].value ?? ""),
                      let id = UUID(uuidString: query[1].value ?? "") else { return false }
                route = .start(team, id, story)
            } else {
                route = .preview(story)
            }
        default: return false
        }
        guard let expected = try? route.request(baseURL: baseURL, token: token) else { return false }
        return expected.url?.absoluteString == url.absoluteString && expected.httpMethod == request.httpMethod
            && expected.httpBody == request.httpBody && expected.allHTTPHeaderFields == request.allHTTPHeaderFields
    }
}

struct StudioRemoteReport: Decodable {
    struct Issue: Decodable { let scene: Int, code: String, message: String }
    struct Path: Decodable { let route: StudioStory.Route, scenes: [Int] }
    let playable: Bool
    let issues: [Issue]
    let paths: [Path]
    let suggestions: [Issue]

    init(playable: Bool, issues: [Issue], paths: [Path], suggestions: [Issue] = []) {
        self.playable = playable
        self.issues = issues
        self.paths = paths
        self.suggestions = suggestions
    }

    private enum CodingKeys: CodingKey { case playable, issues, paths, suggestions }

    init(from decoder: Decoder) throws {
        let data = try decoder.container(keyedBy: CodingKeys.self)
        // Older TEST hosts omit advisory content. Advice must never change the verdict.
        self.init(playable: try data.decode(Bool.self, forKey: .playable),
                  issues: try data.decode([Issue].self, forKey: .issues),
                  paths: try data.decode([Path].self, forKey: .paths),
                  suggestions: (try? data.decodeIfPresent([Issue].self, forKey: .suggestions)) ?? [])
    }

    func advice(for story: StudioStory) -> [Issue] {
        guard playable, matches(story) else { return [] }
        return suggestions.filter {
            (0...story.scenes.count).contains($0.scene) && !$0.code.isEmpty &&
                !$0.message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    func matches(_ story: StudioStory) -> Bool {
        if !playable {
            return paths.isEmpty && !issues.isEmpty && issues.allSatisfy {
                (0...story.scenes.count).contains($0.scene) && !$0.code.isEmpty && !$0.message.isEmpty
            }
        }
        let routes: [StudioStory.Route] = story.scenes.contains { $0.game == .fork } ? [.first, .second] : [.both]
        return issues.isEmpty && paths.count == routes.count && routes.allSatisfy { route in
            let expected = story.scenes.indices.filter {
                story.scenes[$0].route == .both || story.scenes[$0].route == route
            }.map { $0 + 1 }
            return paths.contains { $0.route == route && $0.scenes == expected }
        }
    }
}

struct StudioChannelState: Decodable {
    let roomId: UUID
    let revision: Int
    let scene: Int
    let game: String?
    let prompt: String?
    let options: [String]?
    let clue: String?
    let waiting: Bool
    let finished: Bool
    let feedback: String?
    let field: String?
    var directorA: String? = nil
    var directorB: String? = nil

    struct Peer: Decodable { let slot: Int, role: String }
    struct Interaction: Decodable { let id: UUID, fromSlot: Int, toSlot: Int, kind: String, scene: Int }
    var mySlot: Int? = nil
    var peers: [Peer]? = nil
    var signals: [Interaction]? = nil

    private var validSignals: Bool {
        if mySlot == nil && peers == nil && signals == nil { return true }
        guard let mySlot, mySlot > 0, let peers, let signals, signals.count <= 24 else { return false }
        let slots = Set(peers.map(\.slot))
        guard slots.count == peers.count, !slots.contains(mySlot),
              peers.allSatisfy({ $0.slot > 0 && ["A", "B"].contains($0.role) }),
              Set(signals.map(\.id)).count == signals.count else { return false }
        return signals.allSatisfy { event in
            let mine = event.fromSlot == mySlot && slots.contains(event.toSlot)
            let theirs = event.toSlot == mySlot && slots.contains(event.fromSlot)
            return (mine || theirs) && StudioRemoteRoute.Signal.kinds.contains(event.kind) &&
                ((1...128).contains(event.scene) || (event.scene == 0 && event.kind == "thanks" && finished))
        }
    }

    /// Site evidence is projected without the final answer line. Never synthesize a local key.
    var site: (landmark: String, evidence: String)? {
        guard kind == .field, field == "site", let clue else { return nil }
        let lines = clue.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard lines.count > 1, !lines.dropFirst().contains(where: { $0.hasPrefix("答案") }) else { return nil }
        return (lines[0], lines.dropFirst().joined(separator: "\n"))
    }

    /// Only local actions receive an adapter scene, never a partner's clue or a site key.
    var interaction: StudioStory.Scene? {
        guard kind == .field, let field, field != "site", StudioField.keys.contains(field) else { return nil }
        let scene = StudioStory.Scene(id: roomId, game: .field, prompt: prompt ?? "", items: field,
                                      payoff: "", clueA: directorA ?? "", clueB: directorB ?? "")
        if field == "director" && (scene.clueA.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
            scene.clueB.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) { return nil }
        return scene
    }

    var kind: StudioStory.Game? { game.flatMap(StudioStory.Game.init(rawValue:)) }
    var valid: Bool {
        guard revision >= 0, validSignals else { return false }
        if kind != .field && !(field ?? "").isEmpty { return false }
        if field != "director" && (!(directorA ?? "").isEmpty || !(directorB ?? "").isEmpty) { return false }
        if finished {
            return scene == 0 && !waiting && (game ?? "").isEmpty && (clue ?? "").isEmpty &&
                (options ?? []).isEmpty && (prompt ?? "").isEmpty
        }
        guard (1...128).contains(scene), let kind, !(prompt ?? "").isEmpty,
              !waiting || kind == .partners else { return false }
        let choices = options ?? []
        switch kind {
        case .field:
            guard choices.isEmpty else { return false }
            return field == "site" ? site != nil : interaction != nil && (clue ?? "").isEmpty
        case .scratch: return choices.isEmpty && !(clue ?? "").isEmpty
        case .shake: return choices.isEmpty
        case .find:
            let groups = Dictionary(grouping: choices, by: { $0 })
            return (2...8).contains(groups.count) && choices.count == max(9, 2 * groups.count - 1) &&
                groups[""] == nil && groups.values.filter { $0.count == 1 }.count == 1 &&
                groups.values.allSatisfy { $0.count == 1 || $0.count.isMultiple(of: 2) }
        default:
            return (2...8).contains(choices.count) && Set(choices).count == choices.count &&
                choices.allSatisfy { !$0.isEmpty } && (kind != .fork || choices.count == 2)
                && (kind != .partners || !(clue ?? "").isEmpty)
        }
    }

    func follows(_ previous: Self?, for route: StudioRemoteRoute) -> Bool {
        guard valid else { return false }
        if let previous, roomId == previous.roomId, revision < previous.revision { return false }
        switch route {
        case .answer(let input): return roomId == input.roomId && revision > input.revision
        case .state, .start: return true
        case .signal(let input):
            return roomId == input.roomId && revision >= input.revision && mySlot != nil
        case .topics, .metrics, .preview, .vault: return false
        }
    }
}

@MainActor struct StudioRemoteAPI {
    let session: AppSession
    let revision: UInt64
    private let context: RuntimeDependencyContext

    static func isTestScope(_ region: RegionalConfiguration, _ scope: RegionalSessionStorageScope) -> Bool {
        guard E2ETestHostOverride.active, TestHostOnlyRouteAdmission.testHostActive, region.market == .china,
              region.apiConfiguration?.baseURL.absoluteString == ReviewedMarketLaunch.chinaProductionBaseURL,
              let test = try? RegionalSessionStorageScope(configuration: region,
                  bundleIdentifier: Bundle.main.bundleIdentifier, realm: E2ETestHostOverride.realm)
        else { return false }
        return scope == test
    }

    init?(_ session: AppSession) {
        guard let region = session.regionalConfiguration, let scope = session.storageScope,
              Self.isTestScope(region, scope), let context = session.currentRuntimeDependencyContext,
              context.session.namespace == scope.service else { return nil }
        self.session = session
        self.revision = session.compositionViewerRevision
        self.context = context
    }

    var current: Bool {
        session.compositionViewerRevision == revision && session.currentRuntimeDependencyContext == context &&
            E2ETestHostOverride.active && TestHostOnlyRouteAdmission.testHostActive
    }

    private struct Envelope<T: Decodable>: Decodable { let code: Int, data: T? }

    static func decode<T: Decodable>(_ reply: (Data, Int)) throws -> T {
        if PlayExperienceService.isAuthenticationFailure(reply) { throw APIError.unauthorized }
        guard reply.1 == 200 else { throw APIError.httpStatus(reply.1) }
        // A read response wraps a 512 KiB UTF-8 document in a JSON string, escaping its contents.
        guard reply.0.count <= 2 * 1024 * 1024 else { throw APIError.malformedResponse }
        let envelope = try JSONDecoder().decode(Envelope<T>.self, from: reply.0)
        if envelope.code == 401 { throw APIError.unauthorized }
        guard envelope.code == 200 else { throw APIError.businessCode(envelope.code) }
        guard let data = envelope.data else { throw APIError.malformedResponse }
        return data
    }

    func send<T: Decodable>(_ route: StudioRemoteRoute) async throws -> T {
        guard current else { throw CancellationError() }
        try Task.checkCancellation()
        let request = try route.request(baseURL: context.baseURL, token: context.session.token)
        do {
            let response = try await session.runtimeHTTPTransport.send(request)
            try Task.checkCancellation()
            guard current else { throw CancellationError() }
            return try Self.decode(response)
        } catch APIError.unauthorized {
            guard current, !Task.isCancelled else { throw CancellationError() }
            session.expireIfMatching(error: APIError.unauthorized, stamp: context.session.epoch,
                                     credential: context.session.token)
            throw APIError.unauthorized
        }
    }
}
#endif
