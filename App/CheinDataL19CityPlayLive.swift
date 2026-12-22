import Foundation
import CheinRoute
import L19Games
#if canImport(QuestifyCore)
import QuestifyCore
#endif

// Live data for City Orienteering's in-game channel (BRIEF-5, lane city-channel): the switch `playTogether`, the team
// routes `/api/play/crew/*`, presence `/api/play/presence`, invites `/api/play/invites` and block / report for people in
// the list `/api/play/people/{personRef}/*`. Only `L19CityPlay` calls these. Nothing is stored or logged: no `personRef`,
// no code, no list. The rules of the older engine (`StudioCrewRoute` on feature/questify-city-play-1220) are taken over:
// https only, a raw token header, no cookies, small JSON bodies, a code sent only when it normalises.

@MainActor
enum L19CityPlayLiveRegistration {
    static func register(_ session: AppSession) {
        let live = L19CityPlayLive(session: session)
        CheinData.register((any L19CityPlayData).self, live)
        L19CityPlay.shared.connect(live)
    }

    /// Sign-out: everything about teams, people and invites is forgotten.
    static func clear() {
        L19CityPlay.shared.connect(nil)
    }
}

@MainActor
final class L19CityPlayLive: L19CityPlayData {
    static let flag = "playTogether"
    /// Every call; a slower answer counts as a timeout (state is read first, then the same request id is sent again).
    static let timeout: TimeInterval = 10

    private weak var session: AppSession?

    init(session: AppSession) {
        self.session = session
    }

    // MARK: - Switch and city

    func l19PlayTogetherOn() async -> Bool {
        guard let session, let reader = session.g6FeatureFlagsReader() else { return false }
        if case .loaded(let flags) = await reader.load(token: session.token) { return flags.isOn(Self.flag) }
        return false
    }

    /// The app keeps no single "current city code" on the session yet, so the scope goes without `city` (allowed by the
    /// contract: "left out when there is none").
    func l19CityCode() -> String? { nil }

    // MARK: - Teams

    func l19CrewCreate(requestID: UUID) async -> L19CityResult<L19CityTeam> {
        await team(.post("api/play/crew/create", ["requestId": requestID.uuidString.lowercased()]))
    }

    func l19CrewJoin(code: String) async -> L19CityResult<L19CityTeam> {
        guard let code = L19CityPlayDecode.normalizedCode(code) else { return .failure(.badRequest) }
        return await team(.post("api/play/crew/join", ["code": code]))
    }

    func l19CrewStatus(teamID: Int) async -> L19CityResult<L19CityTeam?> {
        guard teamID >= 0 else { return .failure(.badRequest) }
        switch await call(.get("api/play/crew/status", [URLQueryItem(name: "teamId", value: String(teamID))])) {
        case .success(let data):
            guard let team = L19CityPlayDecode.team(data) else { return .failure(.failed) }
            return .success(team)
        case .failure(.gone):
            return .success(nil)
        case .failure(let failure):
            return .failure(failure)
        }
    }

    func l19CrewLeave(teamID: Int) async -> L19CityResult<Bool> {
        guard teamID > 0 else { return .failure(.badRequest) }
        return await call(.post("api/play/crew/leave", ["teamId": teamID])).flatMap { data in
            L19CityPlayDecode.left(data).map { L19CityResult<Bool>.success($0) } ?? .failure(.failed)
        }
    }

    // MARK: - Presence

    func l19Presence(scope: L19CityScope, visible: Bool?) async -> L19CityResult<L19CityPresence> {
        var body: [String: Any] = ["scope": scope.json]
        if let visible { body["visible"] = visible }
        return await call(.post("api/play/presence", body)).flatMap { data in
            L19CityPlayDecode.presence(data).map { L19CityResult<L19CityPresence>.success($0) } ?? .failure(.failed)
        }
    }

    func l19PresenceLeave(scope: L19CityScope) async {
        _ = await call(.post("api/play/presence/leave", ["scope": scope.json]))
    }

    // MARK: - Invites

    func l19InviteSend(requestID: UUID, scope: L19CityScope, personRef: String) async -> L19CityResult<L19CitySentInvite> {
        guard Self.safeRef(personRef) else { return .failure(.personUnavailable) }
        let body: [String: Any] = ["requestId": requestID.uuidString.lowercased(), "scope": scope.json, "personRef": personRef]
        return await call(.post("api/play/invites", body)).flatMap { data in
            L19CityPlayDecode.sentInvite(data).map { L19CityResult<L19CitySentInvite>.success($0) } ?? .failure(.failed)
        }
    }

    func l19Invites() async -> L19CityResult<L19CityInviteLists> {
        await call(.get("api/play/invites", [])).flatMap { data in
            L19CityPlayDecode.inviteLists(data).map { L19CityResult<L19CityInviteLists>.success($0) } ?? .failure(.failed)
        }
    }

    func l19InviteAccept(inviteID: String) async -> L19CityResult<L19CityTeam> {
        guard Self.safeRef(inviteID) else { return .failure(.gone) }
        return await team(.post("api/play/invites/\(inviteID)/accept", [:]))
    }

    func l19InviteDecline(inviteID: String) async -> L19CityResult<L19CityInviteEnd> {
        guard Self.safeRef(inviteID) else { return .failure(.gone) }
        return await call(.post("api/play/invites/\(inviteID)/decline", [:])).map { L19CityPlayDecode.inviteEnd($0) }
    }

    func l19InviteCancel(inviteID: String) async -> L19CityResult<L19CityInviteEnd> {
        guard Self.safeRef(inviteID) else { return .failure(.gone) }
        return await call(.post("api/play/invites/\(inviteID)/cancel", [:])).map { L19CityPlayDecode.inviteEnd($0) }
    }

    // MARK: - Block and report

    func l19PersonBlock(personRef: String, scope: L19CityScope) async -> L19CityResult<Bool> {
        guard Self.safeRef(personRef) else { return .failure(.personUnavailable) }
        return await call(.post("api/play/people/\(personRef)/block", L19CityPlayRequest.block(scope: scope))).map { _ in true }
    }

    func l19PersonReport(personRef: String, scope: L19CityScope, reason: String, note: String?) async -> L19CityResult<Bool> {
        guard Self.safeRef(personRef) else { return .failure(.personUnavailable) }
        let body = L19CityPlayRequest.report(scope: scope, reason: reason, note: note)
        return await call(.post("api/play/people/\(personRef)/report", body)).map { _ in true }
    }

    // MARK: - Requests

    enum Route {
        case get(String, [URLQueryItem])
        case post(String, [String: Any])
    }

    /// A path segment the server gave us (`personRef`, `inviteId`): kept only when it cannot change the path.
    static func safeRef(_ value: String) -> Bool {
        !value.isEmpty && value.utf8.count <= 256
            && value.unicodeScalars.allSatisfy { CharacterSet.alphanumerics.contains($0) || "-_.~".unicodeScalars.contains($0) }
            && value != "." && value != ".."
    }

    private func team(_ route: Route) async -> L19CityResult<L19CityTeam> {
        await call(route).flatMap { data in
            L19CityPlayDecode.team(data).map { L19CityResult<L19CityTeam>.success($0) } ?? .failure(.failed)
        }
    }

    static func request(_ route: Route, baseURL: URL, token: String) -> URLRequest? {
        guard baseURL.scheme == "https", !token.isEmpty, token.utf8.allSatisfy({ $0 >= 0x20 && $0 < 0x7f }) else { return nil }
        var request: URLRequest
        switch route {
        case .get(let path, let query):
            var url = baseURL.appendingPathComponent(path)
            if !query.isEmpty { url = url.appending(queryItems: query) }
            request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
            request.httpMethod = "GET"
        case .post(let path, let body):
            request = URLRequest(url: baseURL.appendingPathComponent(path), cachePolicy: .reloadIgnoringLocalCacheData,
                                 timeoutInterval: timeout)
            request.httpMethod = "POST"
            guard let data = try? JSONSerialization.data(withJSONObject: body, options: [.sortedKeys, .withoutEscapingSlashes]),
                  data.count <= 1024 else { return nil }
            request.httpBody = data
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        request.httpShouldHandleCookies = false
        request.setValue(token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    /// The answer's data, or why there is none. A 200 whose `{code}` envelope carries another code counts as that code.
    private func call(_ route: Route) async -> L19CityResult<Data> {
        guard let session else { return .failure(.signedOut) }
        guard let token = session.token else { return .failure(.signedOut) }
        guard let base = session.currentRuntimeDependencyContext?.baseURL,
              let request = Self.request(route, baseURL: base, token: token), let url = request.url else { return .failure(.failed) }
        // A route the reviewed production list does not admit yet is treated as not there (the switch stays off).
        if ChinaReviewedRouteCapability.targetsChinaProduction(url), !ChinaReviewedRouteCapability.admitsChinaProductionCall(url) {
            return .failure(.off)
        }
        let answer: (Data, Int)
        do {
            answer = try await session.composition.makeTransport().send(request)
        } catch let error as URLError {
            return .failure(Self.failure(error))
        } catch is CancellationError {
            return .failure(.timeout)
        } catch {
            return .failure(.failed)
        }
        return Self.result(data: answer.0, status: answer.1)
    }

    static func failure(_ error: URLError) -> L19CityPlayFailure {
        switch error.code {
        case .timedOut: return .timeout
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff, .cannotConnectToHost,
             .cannotFindHost, .dnsLookupFailed:
            return .offline
        default: return .failed
        }
    }

    static func result(data: Data, status: Int) -> L19CityResult<Data> {
        // Both 0 and 200 mean success in the app's envelopes.
        let code = envelopeCode(data).map { $0 == 0 ? 200 : $0 }
        let effective = (200..<300).contains(status) ? (code ?? 200) : status
        guard (200..<300).contains(effective) else {
            return .failure(L19CityPlayFailure.from(status: effective, errorCode: L19CityPlayDecode.errorCode(data)))
        }
        return .success(data)
    }

    /// The app's `{code, data}` envelope code, when the answer has one.
    static func envelopeCode(_ data: Data) -> Int? {
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let number = root["code"] as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
        return number.intValue
    }
}
