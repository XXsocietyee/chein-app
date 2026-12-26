import Foundation
import Observation
import CheinDesign
import CheinRoute
import L05Journey

/// batch 28: live data for the native journey-landing (`L05JourneyInviteData`), the page an invitation, gift or seat
/// link opens. A thin adapter around the older `PlayerJourneyLandingModel` (`App/PlayerJourneyReadBindings.swift`):
/// the same reads (`referral` / `gift`, then `choices`; a seat code is checked locally first), the same claims
/// (`seatClaim`, `giftClaimLive` with the kept request id), in the same order and behind the same guards
/// (`MPCommerceGate`, `AuthRequestBuilder.isValidToken`, `JourneySeatTokenFormat`). No new call, no Core change.
///
/// The link's values (`k`, `t`, `aid`, `tid`) stay in memory here: `NativeSessionLinkIntake` hands them over
/// (`handOver`), the page takes them once when it opens (`l05TakeLanding`). They never go into a page's path or
/// params and nothing here logs them. The slot is bound to the account the link arrived in and is emptied on
/// sign-out or account switch (`clearHandOver`).
@MainActor @Observable final class L05JourneyInviteLive: L05JourneyInviteData {
    @ObservationIgnored private weak var session: AppSession?
    @ObservationIgnored private var landing = L05HandOver<JourneyLandingLink>()
    /// One source per session, as `mpParityPlayerReads()` keeps one for the old screens: its request store remembers
    /// a claim whose answer is still unknown, so the next open offers 查询领取结果 first.
    @ObservationIgnored private var source: JourneyLoopSource?
    /// The account whose claims `source` remembers; another account gets a source of its own.
    @ObservationIgnored private var sourceAccount: Int?
    /// The landing the page took last. A link can open the app before the saved sign-in is back: the page then read it
    /// as a guest and reads it again once the account is there (`accountChanged`).
    @ObservationIgnored private weak var opened: L05InviteLandingLive?
    /// Observed by the open page: a link handed over while it is on screen is taken there.
    private(set) var l05HandOvers = 0

    init(session: AppSession) {
        self.session = session
        sourceAccount = session.account?.id
    }

    /// The account the slot is bound to; a guest has its own fixed key.
    static func owner(_ session: AppSession?) -> String {
        guard let id = session?.account?.id else { return "guest" }
        return "account." + String(id)
    }

    private func journeySource() -> JourneyLoopSource? {
        if let source { return source }
        let made = session?.composition.playerJourneySource()
        source = made
        return made
    }

    /// Keeps a landing link for the page. False when the native page cannot serve it (no session or no journey
    /// source in this build): the caller keeps the old sheet.
    func handOver(_ link: JourneyLandingLink) -> Bool {
        guard let session, journeySource() != nil else { return false }
        landing.put(link, owner: Self.owner(session))
        l05HandOvers += 1
        return true
    }

    /// The same person back after an expired sign-in keeps the claims whose answer is unknown; another account never
    /// sees them (it would be offered 查询领取结果 for a claim it did not make).
    private func keepClaims(for account: Int) {
        if let last = sourceAccount, last != account { source = nil }
        sourceAccount = account
    }

    /// Sign-out or another account: whatever a link left behind is dropped.
    func clearHandOver() {
        landing.clear()
    }

    func l05TakeLanding() -> (any L05InviteLanding)? {
        guard let session, let link = landing.take(owner: Self.owner(session)), let source = journeySource() else { return nil }
        // Exactly what `fillingPlayerJourneyReads` builds for the old screen.
        let model = PlayerJourneyLandingModel(link: link, source: source, token: { [weak session] in session?.token },
                                              onSignInExpired: { [weak session] credential in
            // The app's own expiry: the open page stays and shows its signed-out state with 登录.
            guard let session else { return }
            session.expireIfMatching(error: APIError.unauthorized, stamp: session.sessionRevision, credential: credential)
        })
        let live = L05InviteLandingLive(model: model, link: link, signedIn: { [weak session] in
            guard let token = session?.token else { return false }
            return AuthRequestBuilder.isValidToken(token)
        })
        opened = live
        return live
    }

    /// `NativeSessionLinkIntake`: the native page for a landing link, with its values handed over in memory; nil
    /// keeps the old sheet (no provider, a link the landing rules refuse, or no journey source).
    static func request(for link: MiniProgramPageLink) -> CheinOpenRequest? {
        guard link.page == "subpackageJourney/pages/landing/index",
              let invite = CheinData.resolve(L05JourneyInviteData.self) as? L05JourneyInviteLive,
              let landing = JourneyLandingLink(query: link.query),
              invite.handOver(landing) else { return nil }
        return CheinOpenRequest(page: "journey-landing")
    }

    /// `NativeSessionLinkIntake`, when the account id changes. Sign-out or a switch to another account empties the
    /// slot; a guest who signs in (or a session restored after the link arrived) keeps what the link left.
    static func accountChanged(from old: Int?, to new: Int?) {
        // 本局战报 and 邀请与收益 have the same cold start: a link read before the account is back.
        L05JourneyReportLive.accountChanged()
        L05JourneyLive.accountChanged()
        guard let invite = CheinData.resolve(L05JourneyInviteData.self) as? L05JourneyInviteLive else { return }
        if let new { invite.keepClaims(for: new) }
        if old == nil, let new {
            invite.landing.pass(from: "guest", to: "account." + String(new))
            invite.opened?.accountArrived()
        } else {
            invite.clearHandOver()
        }
    }
}

@MainActor enum L05JourneyInviteLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L05JourneyInviteData.self, L05JourneyInviteLive(session: session))
        CheinData.register(L05XmasHuntData.self, L05XmasHuntLive(session: session))
    }
}

/// One opened landing: the older model, read as the native page's values. `l05Live` reads `model.phase` (an
/// `@Observable` property), so the page redraws whenever the model changes.
@MainActor final class L05InviteLandingLive: L05InviteLanding {
    private let model: PlayerJourneyLandingModel
    private let link: JourneyLandingLink
    private let signedIn: () -> Bool

    init(model: PlayerJourneyLandingModel, link: JourneyLandingLink, signedIn: @escaping () -> Bool) {
        self.model = model
        self.link = link
        self.signedIn = signedIn
    }

    var l05Live: L05LandingLive {
        L05InviteLandingMapping.live(model.phase, link: link, target: model.target, signedIn: signedIn())
    }

    var l05SignInShown: Bool { PlayerJourneySignInBridge.shared.presented }

    func l05Load() { model.load() }

    /// The guest who opened the link has an account now: read again, unless a claim is on its way or done.
    func accountArrived() {
        guard L05InviteLandingMapping.readsAgain(model.phase) else { return }
        model.load()
    }

    func l05SelectMode(_ key: String) { model.selectMode(key) }

    /// Only a claim (or the re-read of an unclear one), only signed in, never while one is on its way.
    func l05Claim() {
        guard signedIn(), case .ready(let content) = model.phase, !content.busy, !content.claimDone,
              let primary = content.primary, primary.isClaim, L05InviteLandingMapping.claimOpen(primary, kind: link.kind) else { return }
        model.primary()
    }

    /// The old screen's sign-in sheet with its reason. Unlike a claim tapped while signed out, it queues no claim:
    /// after sign-in the page reads the landing again and the player taps the claim.
    func l05SignIn() {
        PlayerJourneySignInBridge.shared.request(reason: G1TJ.string(link.kind == .seat ? "g1tj.landing.signInSeat" : "g1tj.landing.signInGift",
                                                                         locale: L05AppSentence.locale))
    }
}

/// The old model's phase → the native page's values. Pure, so it is read the same way every time.
enum L05InviteLandingMapping {
    static func kind(_ kind: JourneyLandingLink.Kind) -> L05LandingKind {
        switch kind {
        case .referral: .referral
        case .gift: .gift
        case .seat: .seat
        }
    }

    /// The old model's `claimAllowed`: a claim button is shown only where the claim can be sent.
    static func claimOpen(_ primary: JourneyLandingPrimary, kind: JourneyLandingLink.Kind) -> Bool {
        switch primary {
        case .claimSeat: MPCommerceGate.seatClaimsEnabled
        case .checkClaimResult: kind == .seat ? MPCommerceGate.seatClaimsEnabled : MPCommerceGate.journeyGiftClaimsEnabled
        case .claimGift: MPCommerceGate.journeyGiftClaimsEnabled
        case .view, .buyOwn, .enterRun: true
        }
    }

    /// `PlayerJourneyProjection.landingStateText`: every sentence of a closed link, for the page's language.
    static let closedKeys: [String.LocalizationValue] = [
        "mp.landing.state.giftExpired", "mp.landing.state.giftRevoked", "mp.landing.state.giftProductUnavailable",
        "mp.landing.state.giftInvalid", "mp.landing.state.inviteRevoked", "mp.landing.state.targetUnavailable",
        "mp.landing.state.inviterUnavailable", "mp.landing.state.inviteInvalid"
    ]
    /// `PlayerJourneyProjection.unavailableText`: why a mode cannot be chosen.
    static let modeKeys: [String.LocalizationValue] = [
        "mp.journey.unavailable.teamOff", "mp.journey.unavailable.noSnapshot", "mp.journey.unavailable.generic"
    ]

    /// A landing read as a guest is read again for the account; a claim on its way, or a confirmed one, stays.
    static func readsAgain(_ phase: JourneyLandingPhase) -> Bool {
        guard case .ready(let content) = phase else { return true }
        return !content.busy && !content.claimDone
    }

    static func live(_ phase: JourneyLandingPhase, link: JourneyLandingLink, target: PlayerJourneyProjection.LandingTarget?,
                     signedIn: Bool) -> L05LandingLive {
        switch phase {
        case .loading: return .loading
        case .missing: return .missing
        case .failed: return .failed
        case .invalid(let reason, let success):
            // `success` is a gift the server reports CLAIMED.
            if success { return .giftClaimed }
            if reason == PlayerJourneyProjection.landingStateText(kind: link.kind, state: "TOKEN_EXPIRED")
                || (link.kind == .gift && reason == PlayerJourneyProjection.landingStateText(kind: .gift, state: "GIFT_EXPIRED")) {
                return .expired
            }
            return .closed(L05AppSentence.shown(reason, keys: closedKeys))
        case .ready(let content):
            return .ready(ready(content, link: link, target: target, signedIn: signedIn))
        }
    }

    static func ready(_ content: JourneyLandingContent, link: JourneyLandingLink, target: PlayerJourneyProjection.LandingTarget?,
                      signedIn: Bool) -> L05LandingContent {
        var facts: [L05LandingFact] = []
        for fact in content.facts {
            switch fact.kind {
            case .inviteValid:
                if !fact.value.isEmpty { facts.append(.inviteValid(fact.value)) }
            case .signupClosed:
                facts.append(.signupClosed)
            case .claimBy:
                if !fact.value.isEmpty { facts.append(.claimBy(fact.value)) }
            case .seat:
                // The seat row is drawn from the seat number itself (below), not from the old screen's formatted text.
                break
            }
        }
        if let seat = content.seatNo, !seat.isEmpty { facts.append(.seat(seat)) }
        let primary: L05LandingPrimary? = content.primary.flatMap { old in
            guard claimOpen(old, kind: link.kind) else { return nil }
            return Self.primary(old)
        }
        let avatar = content.inviter?.avatarURL.flatMap { $0.scheme?.lowercased() == "https" ? $0.absoluteString : nil }
        return L05LandingContent(
            kind: kind(link.kind),
            inviterName: content.inviter.map { L05AppSentence.shown($0.name, [{ G8JJ.string("g8jj.landing.friend", locale: $0) }]) },
            inviterAvatar: avatar,
            title: content.title,
            facts: facts,
            modes: content.tiles.map(mode),
            activeMode: content.activeMode,
            primary: primary,
            busy: content.busy,
            claimed: content.claimDone,
            seatNo: content.seatNo,
            actionError: content.actionError.map { L05AppSentence.shown($0, [{ G1TJ.string("g1tj.landing.claimFailed", locale: $0) }]) },
            unconfirmed: content.primary == .checkClaimResult,
            target: target.map { L05LandingTarget(isActivity: $0.isActivity, id: $0.id) },
            activityID: link.activityID,
            topicID: link.topicID,
            signedIn: signedIn
        )
    }

    static func primary(_ primary: JourneyLandingPrimary) -> L05LandingPrimary {
        switch primary {
        case .view: .view
        case .claimGift: .claimGift
        case .claimSeat: .claimSeat
        case .checkClaimResult: .checkResult
        case .buyOwn: .buyOwn
        case .enterRun: .enterRun
        }
    }

    static func mode(_ tile: JourneyModeTile) -> L05LandingMode {
        let name: L05LandingMode.Name
        switch tile.name {
        case .together: name = .together
        case .compete: name = .compete
        case .solo: name = .solo
        }
        let note: L05LandingMode.Note?
        switch tile.sub {
        case .teamScore: note = .teamScore
        case .rankAfter: note = .rankAfter
        case nil: note = nil
        }
        let rules: [L05LandingRule] = tile.rules.map { rule in
            let kind: L05LandingRule.Kind
            switch rule.kind {
            case .hint: kind = .hint
            case .progress: kind = .progress
            case .score: kind = .score
            case .team: kind = .team
            }
            let scope: L05LandingRule.Scope?
            switch rule.scope {
            case .perMember?: scope = .member
            case .perTeam?: scope = .team
            case .sharedWorld?: scope = .world
            case nil: scope = nil
            }
            return L05LandingRule(kind: kind, on: rule.on, count: rule.kind == .team ? rule.teamText : nil, scope: scope)
        }
        return L05LandingMode(key: tile.key, name: name, note: note, reason: tile.reason.map { L05AppSentence.shown($0, keys: modeKeys) },
                             available: tile.available, rules: rules)
    }
}

/// journey-xmas-city on live data: the catalogue `XmasHuntHomeView` reads, with the topic ids the official route list
/// publishes. The season (whether the pages show) stays with `L05JourneyLive.l05Xmas()`.
@MainActor final class L05XmasHuntLive: L05XmasHuntData {
    private weak var session: AppSession?

    init(session: AppSession) {
        self.session = session
    }

    func l05XmasCity(id: String) async -> CheinLoad<L05City> {
        guard let reader = session?.officialRouteReader else { return .failed(message: "unavailable") }
        let rows: [OfficialRoute]
        do { rows = try await reader.list() } catch { return .failed(message: "error") }
        guard let catalog = await XmasHuntCatalogSource.load() else { return .failed(message: "unavailable") }
        guard let city = catalog.cities.first(where: { $0.id == id }) else { return .empty }
        return .loaded(L05XmasHuntMapping.city(city, published: L05XmasHuntMapping.published(rows)))
    }

    func l05XmasUnfinished(topicIDs: [String]) async -> String? {
        guard let topic = await session?.journeyLastPausedTopic(topicIDs.compactMap { Int($0) }) else { return nil }
        return String(topic)
    }
}

/// The catalogue's city → the native page's values. Pure, so it is read the same way every time.
enum L05XmasHuntMapping {
    /// The topics of the official route list, as `XmasHuntSeason` counts them.
    static func published(_ rows: [OfficialRoute]) -> Set<Int> {
        Set(rows.compactMap { $0.kind == .topic ? Int($0.id) : nil })
    }

    static func city(_ city: XmasCity, published: Set<Int>) -> L05City {
        L05City(
            id: city.id, name: copy(city.name, city.en?.name), blurb: copy(city.blurb, city.en?.blurb),
            best: copy(city.bestTime, city.en?.bestTime),
            trees: city.trees.map { tree in
                L05Tree(name: copy(tree.name, tree.en?.name), address: copy(tree.address, tree.en?.address), paid: tree.free == false)
            },
            routes: city.routes.map { route(of: city, $0, published: published) }
        )
    }

    private static func route(of city: XmasCity, _ route: XmasRoute, published: Set<Int>) -> L05Route {
        L05Route(
            name: copy(route.name, route.en?.name), kilometers: kilometers(route.km), minutes: route.mins,
            story: route.storyMins ?? 0, rests: XmasRouteFacts.restPlaces(city: city, route: route),
            from: copy(route.start.name, route.start.en?.name), fit: copy(route.fit, route.en?.fit),
            paid: XmasRouteFacts.paidTrees(city: city, route: route).map(fee),
            stops: route.stops.compactMap { id in city.trees.firstIndex { $0.id == id } },
            topicID: route.topicId.flatMap { published.contains($0) ? String($0) : nil }
        )
    }

    /// 外滩源 预售30—38元: the tree and its fee, or the tree alone when the catalogue names no fee.
    private static func fee(_ tree: XmasTree) -> CheinCopy {
        let name = copy(tree.name, tree.en?.name)
        guard let fee = tree.fee, !fee.isEmpty else { return name }
        return CheinCopy(zh: name.zh + " " + fee, en: name.en + " " + (tree.en?.fee ?? fee))
    }

    private static func copy(_ zh: String?, _ en: String?) -> CheinCopy {
        CheinCopy(zh: zh ?? "", en: en ?? zh ?? "")
    }

    static func kilometers(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
    }
}
