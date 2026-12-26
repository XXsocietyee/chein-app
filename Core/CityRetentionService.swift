import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// r17-L16 routes. Festival reads need no sign-in; the token goes along when there is one.
public enum CityRetentionRoute {
    public static let calendar = "api/festival/calendar"
    public static let overlay = "api/festival/overlay"
    public static let streak = "api/retention/streak"
    public static let dailyQuestion = "api/retention/daily-question"
    public static let dailyAnswer = "api/retention/daily-question/answer"
    public static let dailyGrid = "api/retention/daily-question/grid"
    /// JourneyRpg.clocks for the header ring gauges (existing read).
    public static let rpgStatus = "api/play/rpg/status"
    public static let playFeedback = "api/play/feedback/submit"
    public static let supportTicket = "api/support/ticket"

    public static func funnel(topicID: Int) -> String { "api/author/topic/\(topicID)/funnel" }

    static let reads: [String] = [calendar, overlay, streak, dailyQuestion, dailyGrid, rpgStatus]
    static let writes: [String] = [dailyAnswer, playFeedback, supportTicket]

    /// Trailing path segments must equal the relative route; the funnel takes one positive decimal topic id.
    public static func isAllowed(method: String, path: String) -> Bool {
        let parts = path.split(separator: "/").map(String.init)
        func ends(with relative: String) -> Bool {
            let want = relative.split(separator: "/").map(String.init)
            return parts.count >= want.count && Array(parts.suffix(want.count)) == want
        }
        switch method.uppercased() {
        case "GET":
            if reads.contains(where: ends(with:)) { return true }
            guard parts.count >= 5 else { return false }
            let tail = Array(parts.suffix(5))
            guard tail[0] == "api", tail[1] == "author", tail[2] == "topic", tail[4] == "funnel",
                  let id = Int(tail[3]), id > 0, String(id) == tail[3] else { return false }
            return true
        case "POST":
            return writes.contains(where: ends(with:))
        default:
            return false
        }
    }

    public static func isAllowed(_ request: URLRequest) -> Bool {
        guard let url = request.url, url.fragment == nil, request.httpBodyStream == nil else { return false }
        return isAllowed(method: request.httpMethod ?? "GET", path: url.path)
    }
}

/// Forwards only the r17-L16 routes. The China production host additionally needs each route in the reviewed grant.
public struct CityRetentionTransport: HTTPTransport {
    public let underlying: any HTTPTransport
    public init(underlying: any HTTPTransport) { self.underlying = underlying }

    public func send(_ request: URLRequest) async throws -> (Data, Int) {
        try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request)
        guard CityRetentionRoute.isAllowed(request) else { throw APIError.notConfigured }
        return try await underlying.send(request)
    }
}

public enum CityRetentionFailure: Error, Equatable {
    case invalidRequest, unauthorized, malformed, unavailable
    /// The server answered and refused. `code` is `data.code` when present (for example `SEASON_ENDED`).
    case refused(code: String?, message: String?)

    /// Server text to show, or nil for the generic sentence.
    public var serverMessage: String? {
        if case .refused(_, let message) = self { return message }
        return nil
    }
}

/// The request id of the last play feedback whose answer is still open (the rule of `JourneyLoopSource.runFeedback`):
/// the same draft of the same sign-in is sent again under the same id, so the server returns the first receipt instead
/// of storing a second report. Another draft or a finished answer gets a new id. In memory only.
public final class PlayFeedbackRequestID: @unchecked Sendable {
    public static let shared = PlayFeedbackRequestID()
    private struct Pending { let signIn: Int; let draft: PostGameFeedbackDraft; let id: String }
    private let lock = NSLock()
    private var pending: Pending?

    public init() {}

    /// The credential itself is not kept, only its hash of this launch.
    func id(for draft: PostGameFeedbackDraft, token: String) -> String? {
        lock.lock(); defer { lock.unlock() }
        let signIn = token.hashValue
        if let pending, pending.signIn == signIn, pending.draft == draft { return pending.id }
        guard let id = JourneyLoopSource.makeRequestID(prefix: "runfb", nowMillis: Int64(Date().timeIntervalSince1970 * 1000),
                                                       entropy: JourneyLoopSource.randomEntropy()) else { return nil }
        pending = Pending(signIn: signIn, draft: draft, id: id)
        return id
    }

    func settle(_ id: String) {
        lock.lock(); defer { lock.unlock() }
        if pending?.id == id { pending = nil }
    }
}

public struct CityRetentionService {
    private let configuration: APIConfiguration
    private let transport: any HTTPTransport
    private let feedbackRequest: PlayFeedbackRequestID

    public init(configuration: APIConfiguration, transport: any HTTPTransport, feedbackRequest: PlayFeedbackRequestID = .shared) {
        self.configuration = configuration; self.transport = transport; self.feedbackRequest = feedbackRequest
    }

    // MARK: §1

    public func calendar(city: String?, token: String?) async throws -> FestivalCalendar {
        let data = try await send(get(CityRetentionRoute.calendar, query: [("city", city)], token: token))
        guard let value = FestivalCalendar.read(data) else { throw CityRetentionFailure.malformed }
        return value
    }

    public func overlay(topicID: Int, city: String?, token: String?) async throws -> FestivalOverlay {
        guard topicID > 0 else { throw CityRetentionFailure.invalidRequest }
        let data = try await send(get(CityRetentionRoute.overlay, query: [("topicId", String(topicID)), ("city", city)], token: token))
        guard let value = FestivalOverlay.read(data) else { throw CityRetentionFailure.malformed }
        return value
    }

    // MARK: §3 / §4

    public func streak(token: String) async throws -> RetentionStreak {
        let data = try await send(get(CityRetentionRoute.streak, query: [], token: try required(token)))
        guard let value = RetentionStreak.read(data) else { throw CityRetentionFailure.malformed }
        return value
    }

    public func dailyQuestion(city: String?, token: String?) async throws -> DailyQuestion {
        let data = try await send(get(CityRetentionRoute.dailyQuestion, query: [("city", city)], token: token))
        guard let value = DailyQuestion.read(data) else { throw CityRetentionFailure.malformed }
        return value
    }

    /// `date` must be the server's today; a second answer on the same day returns the first result.
    public func answer(date: String, optionID: String, token: String) async throws -> DailyAnswerResult {
        let date = date.trimmingCharacters(in: .whitespacesAndNewlines), option = optionID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !date.isEmpty, !option.isEmpty else { throw CityRetentionFailure.invalidRequest }
        let data = try await send(postJSON(CityRetentionRoute.dailyAnswer, body: ["date": date, "optionId": option], token: try required(token)))
        guard let value = DailyAnswerResult.read(data) else { throw CityRetentionFailure.malformed }
        return value
    }

    public func grid(token: String) async throws -> DailyGrid {
        let data = try await send(get(CityRetentionRoute.dailyGrid, query: [], token: try required(token)))
        guard let value = DailyGrid.read(data) else { throw CityRetentionFailure.malformed }
        return value
    }

    // MARK: §5

    /// Only the route's author may read it; anyone else gets `refused(…, "无权查看")`.
    public func funnel(topicID: Int, token: String) async throws -> AuthorFunnel {
        guard topicID > 0 else { throw CityRetentionFailure.invalidRequest }
        let data = try await send(get(CityRetentionRoute.funnel(topicID: topicID), query: [], token: try required(token)))
        guard let value = AuthorFunnel.read(data), value.topicID == topicID else { throw CityRetentionFailure.malformed }
        return value
    }

    // MARK: §8 header clocks

    /// Visible JourneyRpg clocks of the caller's current run. Empty when the route has none or no run is running.
    public func progressClocks(topicID: Int, activityID: Int?, token: String) async throws -> [CharacterRpgClock] {
        guard topicID > 0 else { throw CityRetentionFailure.invalidRequest }
        let activity = activityID.flatMap { $0 > 0 ? String($0) : nil }
        let data = try await send(get(CityRetentionRoute.rpgStatus, query: [("topicId", String(topicID)), ("activityId", activity)],
                                      token: try required(token)))
        guard data["running"].bool == true else { return [] }
        return CharacterRpgSheet.read(data["rpg"])?.clocks ?? []
    }

    // MARK: §7 「遇到问题」

    /// `POST api/play/feedback/submit` for the current run. Returns the feedback id the server issued.
    /// No answer, a 5xx or an unreadable receipt keeps the request id for the next try of this draft.
    public func submitPlayFeedback(_ draft: PostGameFeedbackDraft, token: String) async throws -> String {
        guard draft.problem == nil else { throw CityRetentionFailure.invalidRequest }
        let token = try required(token)
        guard let requestID = feedbackRequest.id(for: draft, token: token) else { throw CityRetentionFailure.invalidRequest }
        let request = try postJSON(CityRetentionRoute.playFeedback, body: draft.body(requestID: requestID), token: token)
        let data = try await send(request, onRefusal: { code in
            if code < 500 { feedbackRequest.settle(requestID) }
        })
        guard let id = data["feedbackId"].tolerantInteger, id > 0 else { throw CityRetentionFailure.malformed }
        feedbackRequest.settle(requestID)
        return String(id)
    }

    /// `POST api/support/ticket` with `type=consult`. Returns the ticket number when the server sends one.
    public func submitSupportTicket(content: String, token: String?) async throws -> String? {
        let content = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.isEmpty else { throw CityRetentionFailure.invalidRequest }
        let token = token.flatMap { AuthRequestBuilder.isValidToken($0) ? $0 : nil }
        let request: URLRequest
        do {
            request = try AuthRequestBuilder.makeFormRequest(url: configuration.baseURL.appendingPathComponent(CityRetentionRoute.supportTicket),
                                                             fields: ["type": PlayIssueReport.ticketType, "content": content], token: token)
        } catch { throw CityRetentionFailure.invalidRequest }
        let data = try await send(request)
        return data["ticketNo"].text
    }

    // MARK: Requests

    private func required(_ token: String) throws -> String {
        guard AuthRequestBuilder.isValidToken(token) else { throw CityRetentionFailure.unauthorized }
        return token
    }

    private func get(_ path: String, query: [(String, String?)], token: String?) throws -> URLRequest {
        guard var components = URLComponents(url: configuration.baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false) else {
            throw CityRetentionFailure.invalidRequest
        }
        let items = query.compactMap { pair -> URLQueryItem? in
            guard let value = pair.1?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
            return URLQueryItem(name: pair.0, value: value)
        }
        components.queryItems = items.isEmpty ? nil : items
        guard let url = components.url else { throw CityRetentionFailure.invalidRequest }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 20
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token, AuthRequestBuilder.isValidToken(token) { request.setValue(token, forHTTPHeaderField: "Authorization") }
        return request
    }

    private func postJSON(_ path: String, body: [String: String], token: String) throws -> URLRequest {
        var request = URLRequest(url: configuration.baseURL.appendingPathComponent(path))
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(token, forHTTPHeaderField: "Authorization")
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        request.httpBody = try encoder.encode(body)
        return request
    }

    /// One send, no retry. Returns the envelope `data` of a `code == 200` answer.
    /// `onRefusal` gets the code of a readable answer that is not a success: the HTTP status, else the business code.
    private func send(_ request: URLRequest, onRefusal: (Int) -> Void = { _ in }) async throws -> PlayWireValue {
        try Task.checkCancellation()
        let data: Data, status: Int
        do { (data, status) = try await transport.send(request) }
        catch let error as APIError where error == .notConfigured { throw error }
        catch is CancellationError { throw CancellationError() }
        catch { throw CityRetentionFailure.unavailable }
        try Task.checkCancellation()
        if status == 401 { throw CityRetentionFailure.unauthorized }
        guard data.count <= 1_048_576, let envelope = try? JSONDecoder().decode(PlayWireValue.self, from: data), envelope.object != nil else {
            throw (200..<300).contains(status) ? CityRetentionFailure.malformed : CityRetentionFailure.unavailable
        }
        let code = envelope["code"].tolerantInteger
        if let refusal = (200..<300).contains(status) ? code : status, refusal != 200 { onRefusal(refusal) }
        if code == 401 { throw CityRetentionFailure.unauthorized }
        guard (200..<300).contains(status) else { throw CityRetentionFailure.unavailable }
        guard code == 200 else {
            let message = envelope["msg"].text?.trimmingCharacters(in: .whitespacesAndNewlines)
            throw CityRetentionFailure.refused(code: envelope["data"]["code"].text, message: message?.isEmpty == false ? message : nil)
        }
        return envelope["data"]
    }
}
