import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// The closed state of this app start for everything that sends. `SystemAgeCheck` decides it and the app sets it; the
/// default is open. Memory only.
///
/// Two layers, so that a new page cannot forget it:
/// - `enter` stands where a flow starts, before it writes a pending request down. A refused flow then keeps no request
///   that looks sent.
/// - `refuse` stands in `ChinaReviewedRouteCapability.refuseUnwiredChinaProduction`, which every request of the app passes.
public final class AgeSessionGate: @unchecked Sendable {
    public static let shared = AgeSessionGate()

    private let lock = NSLock()
    private var isClosed = false
    private var refused: (@Sendable () -> Void)?

    public init() {}

    public var closed: Bool { lock.withLock { isClosed } }

    public func set(closed: Bool) { lock.withLock { isClosed = closed } }

    /// Called when something the person started is refused; the app shows its closed page.
    public func onRefused(_ action: (@Sendable () -> Void)?) { lock.withLock { refused = action } }

    /// For the start of a flow the person asked for. False: nothing may be written down or sent.
    public func enter(_ feature: AgeGatedFeature) -> Bool {
        let (closed, action) = lock.withLock { (isClosed, refused) }
        if closed { action?() }
        return !closed
    }

    /// The last check before a request leaves. Throws the error every refused route already has.
    public func refuse(_ request: URLRequest) throws {
        guard closed, let match = AgeClosedRoutes.match(request) else { return }
        if match.announces { _ = enter(match.feature) }
        throw APIError.notConfigured
    }
}

/// The writes a closed session does not send. Everything that is not listed stays open: reads, refunds, cancellations,
/// check-in, tickets and orders already bought, an Apple payment that still has to be delivered, support, reports,
/// blocking, data download, account deletion, sign-out, and turning a sharing or a publication off.
public enum AgeClosedRoutes {
    public struct Match: Equatable, Sendable {
        public let feature: AgeGatedFeature
        /// False for requests the app repeats by itself (positions): they stop without opening a page.
        public let announces: Bool
    }

    /// Writes that are always the closed action. Numbers in a path are `{}`.
    static let writes: [AgeGatedFeature: Set<String>] = [
        .paidOrders: [
            "/api/registration/pay", "/api/registration/pay/app", "/api/pay/create", "/api/pay/alipay/order",
            "/api/pay/stripe/checkout", "/api/pay/stripe/intent", "/api/pay/stripe/applepay",
            "/api/platform-pass/orders", "/api/platform-pass/orders/{}/pay",
            "/api/marketing/product/activate", "/api/marketing/product/order", "/api/marketing/product/orders", "/api/marketing/product/orders/{}/pay",
            "/api/marketing/group-checkout/create", "/api/free-explore/bundle/order", "/api/cart/order/settlement",
            "/api/mod-commerce/orders", "/api/external-game/orders", "/api/host-tip/prepare"
        ],
        .eventRegistration: [
            "/api/registration/create", "/api/official/events/{}/signup",
            "/api/club/activity/join", "/api/club/events/proxy-enroll", "/api/club/event-ops/waitlist/join",
            "/api/play/seat-invitations/claim", "/api/play/seat-invitations/claim-phone", "/api/circle-theme/session/join"
        ],
        .clubJoin: [
            "/api/club/join", "/api/club/join-requests/apply", "/api/join-request/submit",
            "/api/team/create", "/api/team/join", "/api/team/apply", "/api/team/pickup/create", "/api/team/pickup/join",
            "/api/play/crew/create", "/api/play/crew/join", "/api/club/create"
        ],
        .directMessagesWithNonConnections: [
            "/api/im/start", "/api/im/send", "/api/im/chain/create", "/api/im/chain/join", "/api/im/poll/create",
            "/api/play/crew/phrases/send", "/api/play/invites"
        ],
        .publicLocationVisibility: ["/api/location-share/personal/grants", "/" + RoamShareSnapshotPublisher.path],
        .studioPublishing: [
            "/api/template/publish", "/api/template/{}/market-submit", "/api/topic/publish-draft",
            "/api/activity/publish", "/api/activity/create-requests/submit", "/api/official/publish",
            "/api/content-draft/publish", "/api/approved-topic-release/v1/publish",
            "/api/approved-topic-release/v1/review/submit", "/api/external-game/submissions",
            "/api/club/event-ops/series/create",
            "/api/creativesquare/action", "/api/club/post/create", "/api/club/post/repost",
            "/api/club/post/comment/create",
            "/api/v1/community/posts", "/api/v1/community/posts/{}/publish", "/api/v1/community/posts/{}/comments"
        ]
    ]

    /// Positions the app repeats while something is shared.
    static let positions: Set<String> = [
        "/api/roam/presence", "/api/location-share/personal/grants/{}/observations", "/api/team/area/sync"
    ]

    public static func match(_ request: URLRequest) -> Match? {
        guard let method = request.httpMethod?.uppercased(), method == "POST", let path = apiPath(request.url) else { return nil }
        if positions.contains(path) { return Match(feature: .publicLocationVisibility, announces: false) }
        if path == "/api/play/presence" {
            let off = has(request.httpBody.map { String(decoding: $0, as: UTF8.self) } ?? "", "visible", "false")
            return off ? nil : Match(feature: .publicLocationVisibility, announces: false)
        }
        // The invite and submission ids are the server's own text, so `normalized` keeps them.
        if path.hasPrefix("/api/play/invites/"), path.hasSuffix("/accept") { return Match(feature: .clubJoin, announces: true) }
        if path.hasPrefix("/api/external-game/submissions/"), path.hasSuffix("/resubmit") { return Match(feature: .studioPublishing, announces: true) }
        if let feature = writes.first(where: { $0.value.contains(path) })?.key { return Match(feature: feature, announces: true) }
        guard let feature = byBody(path, request.httpBody) else { return nil }
        return Match(feature: feature, announces: true)
    }

    /// Paths where the body says whether something is turned on or off.
    private static func byBody(_ path: String, _ body: Data?) -> AgeGatedFeature? {
        let text = body.map { String(decoding: $0, as: UTF8.self) } ?? ""
        switch path {
        case "/api/roam/presence-visibility": return has(text, "visible", "false") ? nil : .publicLocationVisibility
        case "/api/team/area/consent": return has(text, "share", "false") ? nil : .publicLocationVisibility
        // Owner type 3 is a post. Anything else rates something already played.
        case "/api/comment/add": return has(text, "owner_type", "3") ? .studioPublishing : nil
        // The check-in code of a sign-up that exists already stays open; every other action takes a place.
        case "/api/official/signup-command":
            let own = [OfficialAttendanceAction.attendanceClaim, .attendanceRotate].contains { has(text, "action", $0.rawValue) }
            return own ? nil : .eventRegistration
        case "/api/team/command": return has(text, "action", "join") ? .clubJoin : nil
        case "/api/topic/create", "/api/topic/v2/create": return has(text, "saveDraft", "1") ? nil : .studioPublishing
        // The status the page saw: 0 is offline, so the request puts it online.
        case "/api/topic/update_user_status": return has(text, "expectedUserStatus", "0") ? .studioPublishing : nil
        case "/api/template/updateLibraryStatus": return has(text, "publish_status", "1") ? .studioPublishing : nil
        default: return nil
        }
    }

    /// One field in the three encodings the app sends: JSON, form-urlencoded, multipart.
    private static func has(_ body: String, _ name: String, _ value: String) -> Bool {
        if body.contains("\"\(name)\":\"\(value)\"") { return true }
        if body.contains("name=\"\(name)\"\r\n\r\n\(value)\r\n") { return true }
        if ["\"\(name)\":\(value),", "\"\(name)\":\(value)}"].contains(where: body.contains) { return true }
        return body.split(separator: "&").contains { $0 == "\(name)=\(value)" }
    }

    private static func apiPath(_ url: URL?) -> String? {
        guard let path = url?.path, let start = path.range(of: "/api/") else { return nil }
        return ChinaReviewedRouteCapability.normalized(String(path[start.lowerBound...]))
    }
}
