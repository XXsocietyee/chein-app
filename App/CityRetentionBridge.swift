import Foundation
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// r17-L16 client for the festival overlay, weekly streak, daily city question, author funnel and progress clocks. Every
/// request goes through `CityRetentionTransport`, which forwards only these routes and leaves the China production host
/// to its reviewed list: a route outside it fails closed as `notConfigured` and its surface stays hidden.
@MainActor final class CityRetentionClient {
    private weak var session: AppSession?

    init(session: AppSession) { self.session = session }

    private var service: CityRetentionService? {
        guard let session, let api = session.regionalConfiguration?.apiConfiguration else { return nil }
        return CityRetentionService(configuration: api, transport: CityRetentionTransport(underlying: session.runtimeHTTPTransport))
    }

    private var token: String? {
        guard let token = session?.token, AuthRequestBuilder.isValidToken(token) else { return nil }
        return token
    }

    var isSignedIn: Bool { token != nil && (session?.account?.id ?? 0) > 0 }

    /// True when this build may send `path` to the configured host. The China production list decides there; while a route
    /// is not on it, its surface is not drawn at all.
    func opens(_ path: String) -> Bool {
        guard let api = session?.regionalConfiguration?.apiConfiguration else { return false }
        return (try? ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(URLRequest(url: api.baseURL.appendingPathComponent(path)))) != nil
    }

    // MARK: Reads

    func calendar() async throws -> FestivalCalendar {
        try await run(signedIn: false) { service, token in try await service.calendar(city: nil, token: token) }
    }

    func overlay(topicID: Int) async throws -> FestivalOverlay {
        try await run(signedIn: false) { service, token in try await service.overlay(topicID: topicID, city: nil, token: token) }
    }

    func streak() async throws -> RetentionStreak {
        try await run(signedIn: true) { service, token in try await service.streak(token: token ?? "") }
    }

    func dailyQuestion() async throws -> DailyQuestion {
        try await run(signedIn: false) { service, token in try await service.dailyQuestion(city: nil, token: token) }
    }

    func grid() async throws -> DailyGrid {
        try await run(signedIn: true) { service, token in try await service.grid(token: token ?? "") }
    }

    func funnel(topicID: Int) async throws -> AuthorFunnel {
        try await run(signedIn: true) { service, token in try await service.funnel(topicID: topicID, token: token ?? "") }
    }

    func progressClocks(topicID: Int, activityID: Int?) async throws -> [CharacterRpgClock] {
        try await run(signedIn: true) { service, token in
            try await service.progressClocks(topicID: topicID, activityID: activityID, token: token ?? "")
        }
    }

    // MARK: Writes

    func answer(date: String, optionID: String) async throws -> DailyAnswerResult {
        try await run(signedIn: true) { service, token in try await service.answer(date: date, optionID: optionID, token: token ?? "") }
    }

    // MARK: Session fence

    /// Runs one call for the current account. A 401 expires that exact session; an answer for a replaced session is dropped.
    private func run<T>(signedIn: Bool, _ body: (CityRetentionService, String?) async throws -> T) async throws -> T {
        try Task.checkCancellation()
        guard let session, let service else { throw APIError.notConfigured }
        let token = self.token
        if signedIn, token == nil { throw CityRetentionFailure.unauthorized }
        let epoch = session.sessionRevision
        do {
            let value = try await body(service, token)
            try Task.checkCancellation()
            guard session.sessionRevision == epoch, session.token == token else { throw CancellationError() }
            return value
        } catch {
            guard !Task.isCancelled, session.sessionRevision == epoch, session.token == token else { throw CancellationError() }
            if (error as? CityRetentionFailure) == .unauthorized, let token {
                session.expireIfMatching(error: APIError.unauthorized, stamp: epoch, credential: token)
            }
            throw error
        }
    }
}

@MainActor enum CityRetentionBridge {
    @MainActor private final class Slot {
        weak var session: AppSession?
        let client: CityRetentionClient
        init(session: AppSession) { self.session = session; self.client = CityRetentionClient(session: session) }
    }

    private static var slots: [Slot] = []

    static func client(for session: AppSession) -> CityRetentionClient {
        slots.removeAll { $0.session == nil }
        if let existing = slots.first(where: { $0.session === session }) { return existing.client }
        let created = Slot(session: session)
        slots.append(created)
        return created.client
    }
}
