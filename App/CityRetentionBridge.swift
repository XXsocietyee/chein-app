import SwiftUI

/// r17-L16 client for the festival calendar/overlay, weekly streak, daily city question, author funnel, header clocks
/// and the in-play 「遇到问题」 report. Built like `PassMarketPointsBridge`: `AppSession` and `AppCompositionRoot`
/// are not extended. Every request goes through `CityRetentionTransport`, which forwards only these routes and
/// leaves the China production host to its reviewed grant (a route outside it fails closed as `notConfigured`).
@MainActor final class CityRetentionClient {
    private weak var session: AppSession?
    private let transport: CityRetentionTransport

    init(session: AppSession) {
        self.session = session
        self.transport = CityRetentionTransport(underlying: session.composition.makeTransport())
    }

    private var service: CityRetentionService? {
        session?.regionalConfiguration?.apiConfiguration.map { CityRetentionService(configuration: $0, transport: transport) }
    }

    private var token: String? {
        guard let token = session?.token, AuthRequestBuilder.isValidToken(token) else { return nil }
        return token
    }

    var isConfigured: Bool { service != nil }

    /// True when this build may send `path` to the configured host. The China production list decides there; while a route
    /// is not on it, its surface is not drawn at all.
    func opens(_ path: String) -> Bool {
        guard let api = session?.regionalConfiguration?.apiConfiguration else { return false }
        return (try? ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(URLRequest(url: api.baseURL.appendingPathComponent(path)))) != nil
    }
    var isSignedIn: Bool { token != nil && (session?.account?.id ?? 0) > 0 }

    func topicDestination(_ id: Int) -> AnyView {
        guard let session else { return AnyView(EmptyView()) }
        return AnyView(SessionTopicDetailView(id: id, session: session))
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

    /// Sends the one sentence to play feedback (when there is a run) and to a consult ticket. True when either was received.
    func reportIssue(category: PostGameFeedbackCategory, text: String, runID: Int?, topicID: Int?, chapterID: Int?, nodeID: Int?) async throws -> Bool {
        var received = false
        var lastError: Error?
        if let runID, runID > 0 {
            let draft = PostGameFeedbackDraft(runID: String(runID), nodeID: nodeID.flatMap { $0 > 0 ? String($0) : nil },
                                              category: category, content: text)
            do {
                _ = try await run(signedIn: true) { service, token in try await service.submitPlayFeedback(draft, token: token ?? "") }
                received = true
            } catch is CancellationError { throw CancellationError() } catch { lastError = error }
        }
        let content = PlayIssueReport.ticketContent(category: category, text: text, topicID: topicID, chapterID: chapterID, nodeID: nodeID)
        do {
            _ = try await run(signedIn: false) { service, token in try await service.submitSupportTicket(content: content, token: token) }
            received = true
        } catch is CancellationError { throw CancellationError() } catch { lastError = error }
        if !received, let lastError { throw lastError }
        return received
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

private struct CityRetentionClientKey: EnvironmentKey {
    static let defaultValue: CityRetentionClient? = nil
}

extension EnvironmentValues {
    /// Nil outside the signed-in app root (fixtures, previews): every r17-L16 surface hides.
    var cityRetention: CityRetentionClient? {
        get { self[CityRetentionClientKey.self] }
        set { self[CityRetentionClientKey.self] = newValue }
    }
}

struct CityRetentionRootModifier: ViewModifier {
    let session: AppSession
    func body(content: Content) -> some View {
        content.environment(\.cityRetention, CityRetentionBridge.client(for: session))
    }
}
