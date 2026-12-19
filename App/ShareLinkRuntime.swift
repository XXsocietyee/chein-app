import CheinDesign
import CheinRoute
import Foundation

/// Short share links (/e /t /r /s /j): the server flags and region CheinUI builds links with, the intake that turns
/// an opened link into a page, and the share funnel analytics. Everything stays off until `/api/config/features`
/// says `shareLinks` (and the kind's own flag) is true and a region host is configured.
@MainActor final class ShareLinkRuntime {
    static let shared = ShareLinkRuntime()

    private(set) var loaded = false
    private var attributionOn = false
    private var attribution = ShareFunnelAttribution()
    private weak var session: AppSession?

    /// Reads the flags for the current account and publishes them to `CheinShareLinkBuilder.runtime`.
    func refresh(_ session: AppSession) async {
        install(session)
        let region: CheinShareRegion = session.regionalConfiguration?.market == .unitedStates ? .us : .cn
        guard let api = session.regionalConfiguration?.apiConfiguration else {
            publish(region: region, flags: [])
            return
        }
        let url = api.baseURL.appendingPathComponent(LaunchFeatureFlagsReader.path)
        let approved = !ChinaReviewedRouteCapability.targetsChinaProduction(url) || ChinaReviewedRouteCapability.admitsChinaProductionCall(url)
        let token = session.token.flatMap { AuthRequestBuilder.isValidToken($0) ? $0 : nil }
        let reader = LaunchFeatureFlagsReader(configuration: api, transport: session.runtimeHTTPTransport, approved: approved,
                                              currentIdentity: { token })
        guard case .loaded(let flags) = await reader.load(token: token) else {
            publish(region: region, flags: [])
            return
        }
        publish(region: region, flags: CheinShareFlag.all.filter(flags.isOn))
        attributionOn = flags.isOn("platformMetrics")
    }

    private func publish(region: CheinShareRegion, flags: Set<String>) {
        CheinShareLinkBuilder.runtime = (region, flags)
        attributionOn = false
        loaded = true
    }

    private func install(_ session: AppSession) {
        self.session = session
        CheinShareFunnel.sink = { [weak self] event in
            Task { @MainActor in self?.record(event) }
        }
    }

    // MARK: intake

    enum Intake: Equatable {
        case open(CheinOpenRequest)
        case entry(NativeEntryIntent)
    }

    /// True when `url` is a share-link shape on a configured host, whatever the flags say.
    func isShareLinkShape(_ url: URL) -> Bool {
        let current = CheinShareLinkBuilder.current
        return CheinShareLinkBuilder(hosts: current.hosts, region: current.region, flags: CheinShareFlag.all).target(of: url) != nil
    }

    /// The page for an opened share link; nil when it is not one or its flags are off (the old intake then routes it).
    func intake(_ url: URL, source: String) async -> Intake? {
        guard let target = CheinShareLinkBuilder.current.target(of: url) else { return nil }
        let opened = Date()
        switch target {
        case .topic(let id):
            attribution.noteOpened(topicID: id, activityID: nil, at: opened)
            track(.linkOpened(kind: target.kind, publicID: id, source: source))
            return .open(CheinOpenRequest(page: "topic-detail", params: ["id": String(id)], entryChannel: ShareFunnelAnalytics.shareLinkChannel))
        case .event(let token):
            track(.linkOpened(kind: target.kind, publicID: nil, source: source))
            guard case .activity(let id) = await resolveEvent(token) else { return .open(CheinOpenRequest(page: "home")) }
            attribution.noteOpened(topicID: nil, activityID: id, at: opened)
            return .open(CheinOpenRequest(page: "activity-detail", params: ["id": String(id)], entryChannel: ShareFunnelAnalytics.shareLinkChannel))
        case .team(let code):
            track(.linkOpened(kind: target.kind, publicID: nil, source: source))
            guard let route = try? TeamInvitationRoute(code: code) else { return .open(CheinOpenRequest(page: "home")) }
            return .entry(.teamInvitation(route))
        case .recap(let id), .stamp(let id):
            // No native page shows someone else's recap or stamp yet (HTML review pending): the link lands home.
            track(.linkOpened(kind: target.kind, publicID: id, source: source))
            return .open(CheinOpenRequest(page: "home"))
        }
    }

    private func resolveEvent(_ token: String) async -> ClubEventInviteResolver.Outcome {
        guard let session, let api = session.regionalConfiguration?.apiConfiguration,
              let request = ClubEventInviteResolver.request(baseURL: api.baseURL, token: token), let url = request.url else { return .unavailable }
        guard !ChinaReviewedRouteCapability.targetsChinaProduction(url) || ChinaReviewedRouteCapability.admitsChinaProductionCall(url) else {
            return .unavailable
        }
        return await ClubEventInviteResolver(configuration: api, transport: session.runtimeHTTPTransport).resolve(token: token)
    }

    // MARK: funnel

    private func record(_ event: CheinShareFunnelEvent) {
        switch event {
        case .shareCreated(let target, let channel):
            track(.shareCreated(kind: target.kind, publicID: Self.publicID(target), channel: channel))
        case .detailVisible(let page, let id, let entry):
            track(.detailVisible(page: page, id: id, entryChannel: entry))
        case .runStarted(let topic, let activity):
            guard let entry = attribution.runStarted(topicID: topic, activityID: activity, at: Date()) else { return }
            track(.runStarted(topicID: topic, activityID: activity, entryChannel: entry))
        }
    }

    private func track(_ step: ShareFunnelStep) {
        guard CheinShareLinkBuilder.runtime.flags.contains(CheinShareFlag.shareLinks), let client = session?.analyticsEventClient else { return }
        let payload = ShareFunnelAnalytics.payload(step, attribution: attributionOn)
        client.track(payload.eventName, bizType: payload.bizType, bizID: payload.bizID, pagePath: payload.pagePath,
                     properties: payload.properties, entryChannel: payload.entryChannel)
    }

    private static func publicID(_ target: CheinShareTarget) -> Int? {
        switch target {
        case .topic(let id), .recap(let id), .stamp(let id): id
        case .event, .team: nil
        }
    }
}
