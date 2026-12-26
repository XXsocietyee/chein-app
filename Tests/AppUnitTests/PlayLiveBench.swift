import CheinRoute
import L19Games
import XCTest
@testable import Questify

/// The server of the live play tests. Every reply is made up; nothing leaves the process.
@MainActor final class PlayLiveServer: HTTPTransport {
    enum Reply { case json(String), offline }

    static let base = "https://play-live.example/native"
    var member = 7
    var role = "player"
    /// By the path after `api/`. A path without one gets the server's own "not found" answer.
    var replies: [String: Reply] = [:]
    private(set) var requests: [URLRequest] = []

    /// The next read of the run waits until `releaseRun()`.
    var holdsRun = false
    var onHeld: (() -> Void)?
    private var held: CheckedContinuation<Void, Never>?

    func releaseRun() {
        holdsRun = false
        let waiting = held
        held = nil
        waiting?.resume()
    }

    func sent(_ path: String) -> [URLRequest] { requests.filter { Self.key($0) == path } }
    /// The commands of a play that reached the server.
    var commands: [URLRequest] { requests.filter { $0.httpMethod == "POST" && Self.key($0).hasPrefix("play/") } }

    private static func key(_ request: URLRequest) -> String {
        (request.url?.path ?? "").components(separatedBy: "/api/").last ?? ""
    }

    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        let path = Self.key(request)
        if path == "login/phone" { return Self.data("{\"code\":200,\"token\":\"synthetic-\(member)\",\"data\":{\"id\":\(member)}}") }
        if path == "userInfo" { return Self.data("{\"code\":200,\"appUser\":{\"id\":\(member),\"role\":\"\(role)\"}}") }
        if path == "logout" { return Self.data(#"{"code":200}"#) }
        if path == "play/nodes", holdsRun {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                held = continuation
                onHeld?()
            }
        }
        switch replies[path] {
        case .json(let text)?: return Self.data(text)
        case .offline?: throw URLError(.notConnectedToInternet)
        case nil: return Self.data(#"{"code":404,"msg":"missing"}"#)
        }
    }

    private static func data(_ text: String) -> (Data, Int) { (Data(text.utf8), 200) }
}

/// One phone: the real session, its live play data and a made-up server. The composition issues the same play grant as
/// Release (`ReviewedProductionGateLeases`); only the storage is in memory. A play command is sent only from the system's
/// own storage (`PlayPreparedDispatch.consume`), so with this bench none can reach the server: what a sent command came to
/// is tested through its kept record, as after a restart.
@MainActor final class PlayLiveBench {
    let server = PlayLiveServer()
    let session: AppSession
    let live: L19GamesLive
    let suite: String
    private let anchors = PlayLiveAnchors()
    private let ciphertexts = PlayLiveCiphertexts()

    init() throws {
        let name = "play-live-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        let deployment = try ReviewedAppDeployment(
            market: .china, baseURL: PlayLiveServer.base, approvedBaseURLs: [.china: [PlayLiveServer.base]],
            verifiedCapabilities: [.domesticChinaPhone], bundleIdentifier: "test.questify.play-live", realm: name,
            reads: [.playNodesAndRouteState], productionGatesEnabled: true, playerWritesEnabled: true)
        let vault = PlayLiveVault(), wire = server
        let root = AppCompositionRoot(
            deployment: .reviewed(deployment),
            storage: .init(defaults: defaults, tokenStore: { _ in vault }, playRecovery: .synthetic(anchors: anchors, ciphertexts: ciphertexts)),
            makeTransport: { wire })
        suite = name
        session = root.makeSession()
        live = L19GamesLive(session: session)
    }

    /// Signs in whoever `server.member` is.
    func signIn() async throws {
        session.authChannels.cancel()
        await session.authChannels.loginWithPhone(phone: "10000000000", code: "123456")
        guard session.account?.id == server.member else { throw APIError.malformedResponse }
    }

    func runtime(_ scope: PlaySessionScope) throws -> PlayExperienceCoordinator {
        try XCTUnwrap(session.playExperience(for: scope))
    }

    /// A command that left the phone in an earlier launch and whose reply was lost. Returns its action id.
    func leaveUnsettled(stop: Int, evidence: PlayCompletionEvidence, scope: PlaySessionScope) async throws -> String {
        let owner = try XCTUnwrap(session.currentRuntimeDependencyContext?.session)
        let key = PlayRunStorageKey.make(session: owner, scope: scope)
        let journal = try PlayDurableRecovery(owner: .init(session: owner), key: key, anchors: anchors, ciphertexts: ciphertexts)
        let action = UUID().uuidString
        let advance = try PlayRouteAdvance(actionID: action, expectedVersion: 4, routeSessionID: 501, runtimeInstance: nil, authorityEpoch: nil)
        let review = PlayCompletionReview(nodeID: stop, evidence: evidence, advance: advance, session: owner, generation: 1,
                                          routeSessionID: nil, gameplayMode: .cityOrientation)
        let prepared = try await journal.prepare(PlayCompletionIntent(review: review), key: key)
        let sent = try await journal.transition(prepared, to: .dispatching, key: key)
        _ = try await journal.transition(sent, to: .unknown, key: key)
        return action
    }
}

/// The made-up run: 1 an arrival, 2 a choice, 3 an arrival, 4 an answer that needs the arrival first.
enum PlayLiveRun {
    static let topic = 71

    static func nodes(done: Set<Int> = [1], mode: Int = 1, more: [Int: String] = [:], rest: String = "") -> String {
        let facts: [Int: String] = [
            1: #""name":"Clock tower","validationMethod":0"#,
            2: #""name":"North gate","arrived":true,"validationMethod":3,"question":"Which year?","options":{"B":"1893","A":"1901"},"latitude":31.24,"longitude":121.49"#,
            3: #""name":"Old bridge","validationMethod":0"#,
            4: #""name":"Post office","validationMethod":1,"question":"Which street?","needGps":true"#,
        ]
        let rows = (1...4).map { (id: Int) -> String in
            "{\"nodeId\":\(id),\"done\":\(done.contains(id)),\(facts[id] ?? "")\(more[id] ?? "")}"
        }
        return "{\"code\":200,\"data\":{\"topicId\":\(topic),\"topicName\":\"Synthetic route\",\"mode\":\(mode),\"registered\":true,\"playable\":true,"
            + "\"total\":4,\"doneCount\":\(done.count),\"nodes\":[\(rows.joined(separator: ","))]\(rest)}}"
    }

    static let everyStop: Set<Int> = [1, 2, 3, 4]
    static let actionContext = #"{"code":200,"data":{"routeSessionId":"501","expectedRouteVersion":4}}"#
}

extension XCTestCase {
    @MainActor func playLiveBench(nodes: String = PlayLiveRun.nodes()) async throws -> PlayLiveBench {
        let bench = try PlayLiveBench()
        let suite = bench.suite
        addTeardownBlock {
            UserDefaults.standard.removePersistentDomain(forName: suite)
            // The kept copy of a city run is a real file of the app; these runs leave none behind.
            PlayNodesFileCache.shared.removeAll()
        }
        bench.server.replies["play/nodes"] = .json(nodes)
        try await bench.signIn()
        return bench
    }

    func loadedPlay(_ load: CheinLoad<L19PlayRead>, file: StaticString = #filePath, line: UInt = #line) throws -> L19PlayRead {
        if case .loaded(let read) = load { return read }
        XCTFail("the play did not load", file: file, line: line)
        throw APIError.malformedResponse
    }
}

@MainActor private final class PlayLiveVault: AppTokenStorage {
    private var value: String?
    func read() throws -> String? { value }
    func write(_ token: String) throws { value = token }
    func clear() throws { value = nil }
}

private actor PlayLiveAnchors: ContentDraftAnchorStore {
    private var values: [String: ContentDraftAnchorItem] = [:]
    func read(slot: String) throws -> ContentDraftAnchorItem? { values[slot] }
    func insert(slot: String, item: ContentDraftAnchorItem) throws -> Bool {
        guard values[slot] == nil else { return false }
        values[slot] = item
        return true
    }
    func exchange(slot: String, matchingTag: Data, item: ContentDraftAnchorItem) throws -> Bool {
        guard values[slot]?.tag == matchingTag else { return false }
        values[slot] = item
        return true
    }
}

private actor PlayLiveCiphertexts: ContentDraftCiphertextStore {
    private var values: [String: Data] = [:]
    private var presence: Set<String> = []
    func createPresence(slot: String) -> Bool { presence.insert(slot).inserted }
    func hasPresence(slot: String) -> Bool { presence.contains(slot) }
    func insert(name: String, bytes: Data) throws {
        guard values[name] == nil else { throw ContentDraftIssue.storageUnavailable }
        values[name] = bytes
    }
    func readDurably(name: String, limit: Int) throws -> Data {
        guard let value = values[name], value.count <= limit else { throw ContentDraftIssue.storageUnavailable }
        return value
    }
    func removeDurably(name: String) { values[name] = nil }
}
