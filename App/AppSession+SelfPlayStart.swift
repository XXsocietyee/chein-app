import CheinDesign
import CheinRoute
import L12Passes
import L17Topics
import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// Starting a self-play route without name and phone (US), for one app session. The rules and the request are in
/// `Core/TopicSelfPlayStart.swift`; the sign-up with a form (`topicSelfPlayFlow`) stays as it is.
@MainActor final class SelfPlayStartRuntime {
    private static var current: SelfPlayStartRuntime?

    private weak var session: AppSession?
    private var retained: (context: RuntimeDependencyContext, starter: TopicSelfPlayStarter)?
    /// The server answered that its switch is off. For this signed-in member the page stays as it was until the app
    /// starts again.
    private var switchedOff: RuntimeDependencyContext?
    /// The registration the last start opened, by route.
    private var started: [Int: Int] = [:]
    private let gate = TopicSelfPlayOperationGate()

    static func shared(for session: AppSession) -> SelfPlayStartRuntime {
        if let current, current.session === session { return current }
        let runtime = SelfPlayStartRuntime(session: session)
        current = runtime
        return runtime
    }

    private init(session: AppSession) { self.session = session }

    static var market: RegionalMarket? { RegionalLaunchConfiguration.storefrontMarket }

    /// Read while a page draws: the pass state is observed through the page's own model of the pass.
    func offer(_ topic: TopicDetail) -> TopicSelfPlayOffer {
        guard TopicSelfPlayStartRule.starts(in: Self.market), let session, let context = session.currentRuntimeDependencyContext,
              switchedOff != context else { return .unchanged }
        return TopicSelfPlayStartRule.offer(
            topic: topic, market: Self.market, merchant: session.mpViewerIsMerchant, signedIn: session.passReadToken() != nil,
            passForSale: passForSale, closed: Self.closed(topic))
    }

    func showsPassIncluded(_ topic: TopicDetail) -> Bool {
        // 1.0 sells no pass: the line stays only for a member whose pass already covers this route.
        guard MPCommerceGate.applePassOnSale || topic.platformPassCovered else { return false }
        guard let session, !Self.closed(topic) else { return false }
        return TopicSelfPlayStartRule.showsPassIncluded(topic: topic, market: Self.market, merchant: session.mpViewerIsMerchant)
    }

    var passHeld: Bool {
        guard Self.market == .unitedStates, let session else { return false }
        return ApplePassRuntime.shared(for: session).shop.phase == .owned
    }

    private var passForSale: Bool {
        guard Self.market == .unitedStates, let session else { return false }
        let pass = ApplePassRuntime.shared(for: session)
        // `shop` is observed by the page, `desk` is not; both change together.
        guard pass.shop.phase != .owned, !pass.shop.plans.isEmpty else { return false }
        return pass.desk.snapshot.forSaleToNewMember
    }

    static func closed(_ topic: TopicDetail) -> Bool { PlaceTimeLive.routeEnded(topic) ?? L17TopicsLiveFormat.ended(topic.saleEndAt ?? topic.endDate) }

    /// A route read that says "signed up" ends a start whose answer was lost. Nothing is sent.
    func read(_ topic: TopicDetail) {
        guard TopicSelfPlayStartRule.starts(in: Self.market), topic.isSignUp else { return }
        starter()?.settle(topicID: topic.id, signedUp: true)
    }

    func start(topicID: Int) async -> TopicSelfPlayStartResult {
        guard TopicSelfPlayStartRule.starts(in: Self.market), let session, let context = session.currentRuntimeDependencyContext,
              let starter = starter() else { return .failed }
        let result = await starter.start(topicID: topicID)
        switch result {
        case .opened(let registrationID):
            started[topicID] = registrationID
            session.refreshTicketWallet()
            if let registrationID { session.recordUsage(.signUpConfirmed(topicID: topicID, registrationID: registrationID)) }
        case .disabled:
            switchedOff = context
        case .notFree, .signedOut, .failed, .ignored:
            break
        }
        return result
    }

    /// Where the sign-up ends today: the tickets, opened on this route.
    func startedPage(topicID: Int) -> AnyView? {
        guard let session else { return nil }
        return AnyView(SelfPlayStartedTickets(session: session, topicID: topicID, registrationID: started[topicID]))
    }

    private func starter() -> TopicSelfPlayStarter? {
        guard let session, let context = session.currentRuntimeDependencyContext else { return nil }
        if let retained, retained.context == context { return retained.starter }
        guard let configuration = session.regionalConfiguration?.apiConfiguration,
              configuration.baseURL == context.baseURL else { return nil }
        let client = TopicSelfPlayStartClient(
            configuration: configuration,
            transport: TopicSelfPlayRuntimeTransport(baseURL: configuration.baseURL, transport: session.runtimeHTTPTransport),
            credentials: { [weak session] in
                guard let session, session.currentRuntimeDependencyContext == context,
                      let publishing = session.publishingSession, let token = session.token else { return nil }
                return try? PublishingCredentials(session: publishing, token: token)
            })
        let starter = TopicSelfPlayStarter(client: client, journal: TopicSelfPlayStartDefaultsJournal(defaults: .standard), gate: gate)
        retained = (context, starter)
        return starter
    }
}

/// The ticket wallet as a sheet, on the route that was just started.
private struct SelfPlayStartedTickets: View {
    @ObservedObject var session: AppSession
    let topicID: Int
    let registrationID: Int?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SessionTicketWalletHost(onClose: { dismiss() }, focusTopicID: topicID, preferRegistrationID: registrationID)
            .environmentObject(session)
    }
}

// MARK: - The route page (CheinUI)

extension L17TopicsLive {
    static func startOffer(_ offer: TopicSelfPlayOffer) -> L17StartOffer {
        switch offer {
        case .unchanged: return .unchanged
        case .start: return .start
        case .getPass: return .getPass
        }
    }

    static func startOutcome(_ result: TopicSelfPlayStartResult) -> L17StartOutcome {
        switch result {
        case .opened: return .opened
        case .notFree, .disabled: return .refresh
        case .signedOut: return .signIn
        case .failed: return .failed
        case .ignored: return .ignored
        }
    }

    private var startRuntime: SelfPlayStartRuntime? { startSession.map { SelfPlayStartRuntime.shared(for: $0) } }

    func l17StartOffer(topicID: Int) -> L17StartOffer {
        guard let startRuntime, let topic = readTopic(topicID) else { return .unchanged }
        return Self.startOffer(startRuntime.offer(topic))
    }

    func l17PassIncluded(topicID: Int) -> Bool {
        guard let startRuntime, let topic = readTopic(topicID) else { return false }
        return startRuntime.showsPassIncluded(topic)
    }

    var l17PassHeld: Bool { startRuntime?.passHeld ?? false }

    func l17Start(topicID: Int) async -> L17StartOutcome {
        guard let startRuntime else { return .failed }
        return Self.startOutcome(await startRuntime.start(topicID: topicID))
    }

    func l17StartedPage(topicID: Int) -> AnyView? { startRuntime?.startedPage(topicID: topicID) }
}
