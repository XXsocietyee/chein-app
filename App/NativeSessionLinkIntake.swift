import CheinRoute
import L04Passport
import SwiftUI
import UIKit

/// P07: chein:// and Universal Links in the native UI. Intake still records `pendingDeepLink` / `nativeEntry`; this
/// root reads them. A content link opens its native page (topic → topic-detail); every other entry opens the entry
/// landing sheet, which keeps its own sign-in and confirmation gating. A link grants nothing here.
@MainActor struct NativeSessionLinkIntake: ViewModifier {
    @ObservedObject var session: AppSession
    @Binding var open: CheinOpenRequest?
    @State private var landing: NativeEntryPresentation?
    /// links-1226: the entry that waits for the account (`NativeSessionLinkWait`); it stays in `session.nativeEntry`.
    @State private var waiting: UUID?
    /// links-1226: the order link whose trade number is being looked up.
    @State private var lookingUp: UUID?
    /// taps-1226: the tap whose trade number is being looked up; it stays in `QuestAppIntentInbox` meanwhile.
    @State private var lookingUpTap: UUID?

    func body(content: Content) -> some View {
        content
            .onOpenURL { url in
                // "Open in 城瘾" for a .usdz / .glb / .reality: held for the 显形 station's 3D model row.
                if TemplateScanIncomingModel.shared.receive(url) { return }
                #if DEBUG
                // QA-290: DEBUG `chein://page/<pageId>` (and fixture `chein://ticket/k1`) open a native page directly.
                if let request = DebugPageEntry.request(url) { open = request; return }
                #endif
                // G8: chein://mp/games/<name> opens the game page alone (TestFlight and Debug builds; App Store builds refuse it).
                if let request = CheinGameLink.request(for: CheinDeepLink.canonicalURL(url)) {
                    if session.nativeEntry != nil { session.dismissNativeEntry() }
                    landing = nil; open = request; return
                }
                if takeSharedPage(CheinDeepLink.canonicalURL(url)) { return }
                session.receiveNativeURL(url)
                takeEntry()
            }
            .onContinueUserActivity(TopicSpotlightIndexer.activityType) { activity in
                // sys-spotlight: a theme from iPhone search opens topic-detail over the theme list (Back → list).
                guard let id = TopicSpotlightIndexer.themeID(activity) else { return }
                if session.nativeEntry != nil { session.dismissNativeEntry() }
                landing = nil
                open = CheinOpenRequest(page: "topic-detail", params: ["id": String(id), "openOver": "topic-list"])
            }
            .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                if let url = activity.webpageURL, takeSharedPage(url) { return }
                session.receiveUniversalLink(activity)
                takeEntry()
            }
            .onChange(of: session.pendingDeepLink, initial: true) { _, link in
                if link != nil { takeDeepLink() }
            }
            // Every way in from outside sets `open` (links, notification taps, controls): the page never comes up behind a sheet.
            .onChange(of: open?.id) { _, request in
                guard request != nil else { return }
                dropWaiting() // links-1226: the newer page wins over a link that still waits.
                QuestAppIntentInbox.shared.take() // taps-1226: and over a tap that still waits.
                NativeSessionLinkSheets.clear()
            }
            // batch 28: a sign-out or another account drops whatever an invitation link left for journey-landing.
            .onChange(of: session.account?.id) { old, new in L05JourneyInviteLive.accountChanged(from: old, to: new) }
            // QA-553: a guest's door code is sent again after the sign-in (`AppSession.resendGuestDoor`). The sheet that
            // asked to sign in is closed by then, so the shell shows the new entry once the closing sheets are gone.
            .onChange(of: session.account?.id) { old, new in
                guard old == nil, new != nil, let entry = session.nativeEntry, case .door = entry.intent,
                      landing?.id != entry.id else { return }
                PlayerJourneySignInPresenter.closeSheets { _ in takeEntry() }
            }
            // batch 28: journey-seats closes its hand-over form and reads again for the new account.
            .onChange(of: session.account?.id) { _, _ in L05JourneySeatsLive.accountChanged(session) }
            // batch 28: an open journey-settle keeps its rating draft through an expired sign-in (and reads again when
            // the same person is back); a real sign-out or another account clears it.
            .onChange(of: session.account?.id) { old, new in
                L05JourneySettleLive.accountChanged(from: old, to: new, held: session.expiredPages.isHeld)
            }
            .modifier(NativeSessionLinkResume(session: session, take: takeWaiting, drop: dropWaiting))
            .modifier(NativeSessionTapResume(session: session, take: takeTap))
            .onChange(of: session.restorationFinished) { _, finished in
                if finished { takeDeepLink() }
            }
            .modifier(DebugOpenURLLaunchArgument(session: session, then: takeEntry, openPage: { open = $0 }))
            .modifier(DebugOpenPageLaunchArgument(session: session, openPage: { open = $0 }))
            .cySheet(item: Binding<NativeEntryPresentation?>(
                get: { landing },
                set: { next in
                    if next == nil, let owned = landing, session.nativeEntry?.id == owned.id { session.dismissNativeEntry() }
                    landing = next
                }
            )) { entry in
                NativeEntryLandingView(entry: entry, session: session, goHome: {
                    landing = nil
                    open = CheinOpenRequest(page: "home")
                })
                .onChange(of: session.nativeEntry?.id) { _, id in
                    if id != entry.id { landing = nil }
                }
                .cySheet(detents: [.large])
            }
    }

    /// links-1226c: a share of the mini-program that Core's page rules refuse. It opens through the inbox, by the rules of
    /// a tap (`takeTap`: it waits for the saved sign-in, and the newest page wins).
    private func takeSharedPage(_ url: URL) -> Bool {
        guard let page = NativeSessionLinkPage.sharedPage(url, origins: session.appLinkRouter.origins) else { return false }
        if session.nativeEntry != nil { session.dismissNativeEntry() }
        landing = nil
        QuestAppIntentInbox.shared.post(page)
        return true
    }

    private func takeDeepLink() {
        // taps-1226: the newer link wins over a tap that waits too.
        if session.pendingDeepLink != nil { QuestAppIntentInbox.shared.take() }
        // links-1226: the entry code page reads once, as a member: its link stays pending until the saved sign-in is read.
        if case .ticket? = session.pendingDeepLink, session.account == nil, !session.restorationFinished { return }
        guard let link = session.consumeDeepLink() else { return }
        if let request = NativeSessionLinkPage.request(link) {
            open = request
        } else if let intake = link.journeyIntake {
            session.openJourneyLanding(intake)
            takeEntry()
        }
    }

    /// The link that waited, once; a newer link has taken its place already.
    private func takeWaiting() {
        guard let id = waiting else { return }
        waiting = nil
        if session.nativeEntry?.id == id { takeEntry() }
    }

    /// links-1226: the order of a trade number, or 我的订单. A newer link, or another account, wins over a late answer.
    private func openOrder(_ number: String, entry id: UUID) {
        guard lookingUp != id else { return }
        lookingUp = id
        landing = nil
        let session = self.session
        Task { @MainActor in
            let request = await OrderTradeNumberLink.resolve(number, session: session)
            if lookingUp == id { lookingUp = nil }
            guard session.nativeEntry?.id == id else { return }
            session.dismissNativeEntry()
            open = request
        }
    }

    /// Drops a link that waits for the account or for its order.
    private func dropWaiting() {
        guard let id = waiting ?? lookingUp else { return }
        waiting = nil
        lookingUp = nil
        if session.nativeEntry?.id == id { session.dismissNativeEntry() }
    }

    /// taps-1226: a notification tap, an island, Siri or a control opens its page by the rules of a link: it waits for the
    /// saved sign-in, a guest signs in first where the page needs it, and a trade number is looked up. The page stays in the
    /// inbox until it opens (a sign-out empties it, `NativeSessionRoot`), and `take()` gives it once.
    private func takeTap() {
        guard let page = QuestAppIntentInbox.shared.pending else { return }
        // The tap is newer than a link that waits: a newer link has emptied the inbox.
        if case .ticket? = session.pendingDeepLink { _ = session.consumeDeepLink() }
        dropWaiting()
        switch NativeSessionLinkWait.step(page, restored: session.restorationFinished, signedIn: session.account != nil) {
        case .open: break
        case .restore: return
        case .signIn:
            guard !PlayerJourneySignInBridge.shared.presented else { return }
            NativeSessionLinkSheets.clear {
                if QuestAppIntentInbox.shared.pending == page { PlayerJourneySignInBridge.shared.request() }
            }
            return
        }
        if let number = page.tradeNumber {
            openOrder(number, tap: page)
            return
        }
        QuestAppIntentInbox.shared.take()
        // The switches are asked now, with the account known.
        open = NotificationTapPage.gated(page.request, gates: .current)
    }

    /// taps-1226: the order of a tap's trade number, or 我的订单. A newer page, or another account, wins over a late answer.
    private func openOrder(_ number: String, tap page: QuestOutsidePage) {
        let id: UUID = page.request.id
        guard lookingUpTap != id else { return }
        lookingUpTap = id
        let session = self.session
        let owner: Int? = session.account?.id
        Task { @MainActor in
            let request = await OrderTradeNumberLink.resolve(number, session: session)
            if lookingUpTap == id { lookingUpTap = nil }
            guard QuestAppIntentInbox.shared.pending == page else { return }
            QuestAppIntentInbox.shared.take()
            guard session.account?.id == owner else { return }
            open = request
        }
    }

    private func takeEntry() {
        guard let entry = session.nativeEntry else { return }
        QuestAppIntentInbox.shared.take() // taps-1226: the newer link wins over a tap that still waits.
        waiting = nil
        switch NativeSessionLinkWait.step(entry.intent, restored: session.restorationFinished, signedIn: session.account != nil) {
        case .open: break
        case .restore:
            landing = nil
            waiting = entry.id
            return
        case .signIn:
            landing = nil
            waiting = entry.id
            // The sign-in is up already (another link asked for it): closing it here would drop this link.
            guard !PlayerJourneySignInBridge.shared.presented else { return }
            NativeSessionLinkSheets.clear {
                if waiting == entry.id { PlayerJourneySignInBridge.shared.request() }
            }
            return
        }
        if let number = OrderTradeNumberLink.number(entry.intent) {
            openOrder(number, entry: entry.id)
            return
        }
        if case .publicMerchant = entry.intent, let request = NativeSessionLinkPage.request(entry.intent) {
            session.dismissNativeEntry()
            landing = nil
            open = request
        } else if case .teamInvitation = entry.intent, let request = NativeSessionLinkPage.request(entry.intent) {
            // links-next-1224: a team code opens 我的队伍 with its invitation sheet, not the old team screen.
            session.dismissNativeEntry()
            landing = nil
            open = request
        } else if case .door = entry.intent, let request = NativeSessionLinkPage.request(entry.intent) {
            // links-1226c: without a door code there is nothing to send: 首页, not the door sheet, which stayed empty.
            session.dismissNativeEntry()
            landing = nil
            open = request
        } else if case .content(let target) = entry.intent, let request = NativeSessionLinkPage.request(target) {
            session.dismissNativeEntry()
            landing = nil
            open = request
        } else if case .miniProgramPage(let link) = entry.intent, let request = NativeSessionLinkPage.request(link) {
            // QA-310: `chein://mp/pages/club/detail/index?id=` (also a push tap or universal link to that page) opens the
            // same native club page as `chein://club/<id>`, not the older reviewed sheet.
            session.dismissNativeEntry()
            landing = nil
            open = request
        } else if case .miniProgramPage(let link) = entry.intent, link.page == PlayerLaunch.playerHomePage {
            // QA-232 / QA-231: a home link (and a hidden merchant/coop link that Lane G rewrote to home) selects the
            // native 首页 tab instead of opening the legacy home shell in the landing sheet.
            session.dismissNativeEntry()
            landing = nil
            open = CheinOpenRequest(page: "home")
        } else if case .miniProgramPage(let link) = entry.intent, let page = Self.withdrawalPage(link.page) {
            // QA-163: MP deleted pages/coop/withdraw*; its 提现 lives on the native withdrawal page (amounts + the
            // counterpart's WeChat, OD #5/#41), and 提现记录 on the withdrawal history. Neither lands on 首页.
            session.dismissNativeEntry()
            landing = nil
            open = CheinOpenRequest(page: page)
        } else if case .miniProgramPage(let link) = entry.intent, let request = NativeSessionLinkPage.request(link) {
            session.dismissNativeEntry()
            landing = nil
            open = request
        } else if case .miniProgramPage(let link) = entry.intent, let request = L05JourneyInviteLive.request(for: link) {
            // batch 28: an invitation, gift or seat link (`chein://landing?k=&t=`, `chein://referral|gift|seat/…`, or the
            // landing page link) opens the native journey-landing. Its values go to the page through the invite
            // adapter's one-time slot, never through the page's params; the old sheet stays only where the native page
            // cannot serve the link (see `L05JourneyInviteLive.request`).
            session.dismissNativeEntry()
            landing = nil
            open = request
        } else if case .miniProgramPage(let link) = entry.intent, let request = L05JourneySettleLive.request(for: link) {
            // batch 28: a settle link (`subpackageJourney/pages/settle/index`, not `pub=1`) opens the native
            // journey-settle with the run's ids only; `pub=1` opened the public activity or topic page above.
            session.dismissNativeEntry()
            landing = nil
            open = request
        } else if case .miniProgramPage(let link) = entry.intent, let request = L05JourneySeatsLive.request(for: link) {
            // batch 28: `subpackageJourney/pages/seats/index?registrationId=` opens the native lobby with the
            // registration as digits; the old screen stays only where the native page cannot serve the link.
            session.dismissNativeEntry()
            landing = nil
            open = request
        } else if landing == nil {
            // The shell can show the entry only once no sheet of a page is up.
            NativeSessionLinkSheets.clear {
                if session.nativeEntry?.id == entry.id { landing = entry }
            }
        } else {
            landing = entry
        }
    }

    /// The native withdrawal page id for a legacy coop withdrawal link, nil for any other page.
    static func withdrawalPage(_ page: String) -> String? {
        switch page {
        case "pages/coop/withdraw/index": return "withdraw-apply"
        case "pages/coop/withdraw/records/index": return "withdraw-history"
        default: return nil
        }
    }
}

/// links-1226: a waiting link goes on once: when the saved sign-in is back (or there is none), or when a guest signed in.
/// Closing the sign-in sheet without an account drops it.
@MainActor private struct NativeSessionLinkResume: ViewModifier {
    @ObservedObject var session: AppSession
    let take: @MainActor () -> Void
    let drop: @MainActor () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: session.restorationFinished) { _, finished in
                if finished { take() }
            }
            .onChange(of: session.account?.id) { old, new in
                // The sign-in sheet closes itself first (`presented` below); any other sign-in goes on here.
                if old == nil, new != nil, !PlayerJourneySignInBridge.shared.presented { take() }
            }
            .onChange(of: PlayerJourneySignInBridge.shared.presented) { was, now in
                guard was, !now else { return }
                if session.account != nil { take() } else { drop() }
            }
    }
}

/// taps-1226: a page in the inbox opens when it arrives (also when it launched the app), or goes on when the account is
/// known, as `NativeSessionLinkResume` does for a link. Closing the sign-in sheet without an account drops it.
@MainActor private struct NativeSessionTapResume: ViewModifier {
    @ObservedObject var session: AppSession
    let take: @MainActor () -> Void
    @ObservedObject private var inbox = QuestAppIntentInbox.shared

    init(session: AppSession, take: @escaping @MainActor () -> Void) {
        self.session = session
        self.take = take
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: inbox.pending?.request.id, initial: true) { _, id in
                if id != nil { take() }
            }
            .onChange(of: session.restorationFinished) { _, finished in
                if finished { take() }
            }
            .onChange(of: session.account?.id) { old, new in
                // The sign-in sheet closes itself first (`presented` below); any other sign-in goes on here.
                if old == nil, new != nil, !PlayerJourneySignInBridge.shared.presented { take() }
            }
            .onChange(of: PlayerJourneySignInBridge.shared.presented) { was, now in
                guard was, !now else { return }
                if session.account != nil { take() } else { inbox.take() }
            }
    }
}

extension QuestOutsidePage {
    /// The trade number of an order tap that names no order id, by the rule of the links.
    @MainActor var tradeNumber: String? {
        guard let path, let link = MiniProgramPageLink(path: path, query: query) else { return nil }
        return OrderTradeNumberLink.number(.miniProgramPage(link))
    }
}

/// links-1226: a link of a member page needs to know the account. While the saved sign-in is still being read, the page
/// would show its sign-in box to a signed-in player (most pages read once, when they appear), and a page behind a switch
/// would open its parent, because the switch answers "closed" without an account. Pure, so each case is tested.
@MainActor enum NativeSessionLinkWait {
    enum Step: Equatable {
        case open
        /// The saved sign-in is not read yet: the link goes on when it is.
        case restore
        /// A guest: sign in first, then the link goes on.
        case signIn
    }

    /// Pages everybody reads, and the journey pages, which read again by themselves when the account arrives: they open
    /// at once. Every other page waits for the saved sign-in; a guest then opens it too: it shows its own sign-in and
    /// reads after it.
    static let publicPages: Set<String> = Set(HomeLanding.tabRoots.keys).union([
        "pages/activity/list/index", "pages/activity/detail/index", "pages/activity/official-detail/index",
        "pages/activity/baoming/baoming", "pages/topic/index/index", "pages/topic/catalog/index",
        "pages/square/list/index", "pages/square/detail/index", ClubShareLink.page,
        "pages/templatedetail/templatedetail", "pages/templatedetail/topic-detail/index",
        "pages/templatedetail/topic-preview/index", "pages/templatedetail2/templatedetail2",
        "pages/search2/index", "pages/search2/result/index", "pages/talent/search/index", "pages/searchmap/index",
        "pages/agreement/index", "pages/privacy/index", "pages/shezhi/about/index",
        "subpackageA/pages/infomation/infomation", "subpackageA/pages/infomationdetail/infomationdetail",
        "subpackageJourney/pages/landing/index", "subpackageJourney/pages/report/index",
        "subpackageJourney/pages/seats/index", "subpackageJourney/pages/settle/index",
        "subpackageJourney/pages/promo/index", "subpackageJourney/pages/xmas/index", "subpackageJourney/pages/xmas/city/index",
        "pages/playkit/index/index", "pages/publishkit/index/index"
    ])
    /// Pages a guest could not open: their switch only answers for a member (`CheinCityStampGate`,
    /// `L04CityCodeData.isOpen`), or they would say 没有权限 (one report).
    static let signInFirst: Set<String> = [
        "subpackageP3/pages/stamp-camera/index/index", "subpackageRoam/citystamp/index", "subpackageRoam/citynode-code/index",
        "subpackageMember/report-detail/index",
        // links-1226c: one team is read once, and only for its members.
        "pages/team/detail/index"
    ]

    static func step(_ intent: NativeEntryIntent, restored: Bool, signedIn: Bool) -> Step {
        guard !signedIn else { return .open }
        // The number of an order is looked up for its owner.
        if OrderTradeNumberLink.number(intent) != nil { return restored ? .signIn : .restore }
        let page: String
        switch intent {
        case .content(let target): page = target.inboundPage
        // links-1226c: a shop code opens the page of its member, and waits as the link to that page does.
        case .publicMerchant(.ownerMemberID): page = "pages/userinfo/userinfo"
        // A friend's shared footprint is read without an account.
        case .miniProgramPage(let link) where link.query["shareToken"] == nil: page = link.page
        default: return .open
        }
        return step(page: page, restored: restored)
    }

    /// taps-1226: the same rule for a page that no link brought. A page without a path opens at once.
    static func step(_ asked: QuestOutsidePage, restored: Bool, signedIn: Bool) -> Step {
        guard !signedIn, let page = asked.path else { return .open }
        if asked.tradeNumber != nil { return restored ? .signIn : .restore }
        return step(page: page, restored: restored)
    }

    private static func step(page: String, restored: Bool) -> Step {
        if signInFirst.contains(page) { return restored ? .signIn : .restore }
        return publicPages.contains(page) || restored ? .open : .restore
    }
}

/// A link, a notification tap or a control opens a page in the shell. The shell closes its own sheets, but a sheet that a
/// page presented (a filter, a team, a ticket) stayed up and hid the new page. The sheets close first; a sheet that must
/// not be swiped away (a running payment, unsaved text), an alert and a full-screen play stay.
@MainActor enum NativeSessionLinkSheets {
    struct Layer: Equatable {
        /// A full-screen cover.
        let cover: Bool
        /// It may not be closed from outside: `interactiveDismissDisabled`, or an alert that waits for an answer.
        let locked: Bool
    }

    /// `layers`: what is presented above the shell, from the bottom up. Only the sheets above the top cover count, as in
    /// `PlayerJourneySignInPresenter.closeSheets`.
    static func closes(_ layers: [Layer]) -> Bool {
        let sheets: [Layer] = Array(layers.reversed().prefix(while: { !$0.cover }))
        return !sheets.isEmpty && !sheets.contains { $0.locked }
    }

    /// Runs `open` at once when there is nothing to close, otherwise when the sheets are gone.
    static func clear(then open: @escaping @MainActor () -> Void = {}) {
        guard closes(presented()) else { open(); return }
        PlayerJourneySignInPresenter.closeSheets { _ in open() }
    }

    private static func presented() -> [Layer] {
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows).filter { $0.windowLevel == .normal }
        var layers: [Layer] = []
        var next = (windows.first(where: \.isKeyWindow) ?? windows.first)?.rootViewController?.presentedViewController
        while let current = next {
            layers.append(Layer(cover: PlayerJourneySignInPresenter.isCover(current.modalPresentationStyle),
                                locked: current.isModalInPresentation || current is UIAlertController))
            next = current.presentedViewController
        }
        return layers
    }
}

enum NativeSessionLinkPage {
    /// links-1226c: pages the mini-program shares with a key that Core (`MiniProgramPageLink`) refuses: page → that key.
    static let sharedKeys: [String: String] = [
        NotificationTapPage.placePage: "merchantId",
        NotificationTapPage.xmasCityPage: "city"
    ]

    /// The page of such a share, as `chein://mp/<page>?…` or on the verified origin (also under `/app` and `/app/mp`), with
    /// exactly its one key. Nil for every other link, which goes on to the session as before.
    static func sharedPage(_ raw: URL, origins: Set<String>) -> QuestOutsidePage? {
        let url = AppUniversalLinkRouter.withoutShareTracking(raw)
        guard url.absoluteString.utf8.count <= 512, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.user == nil, parts.password == nil, parts.port == nil, parts.fragment == nil,
              let host = parts.host?.lowercased(),
              let items = parts.queryItems, items.count == 1, let value = items[0].value else { return nil }
        let scheme: String = parts.scheme?.lowercased() ?? ""
        var path: String = parts.percentEncodedPath
        if scheme == "https", origins.contains("https://" + host) {
            if let prefix = ["/app/mp/", "/app/"].first(where: { path.hasPrefix($0) }) { path = "/" + String(path.dropFirst(prefix.count)) }
        } else if scheme != CheinDeepLink.scheme || host != "mp" {
            return nil
        }
        guard path.hasPrefix("/") else { return nil }
        let page = String(path.dropFirst())
        guard sharedKeys[page] == items[0].name else { return nil }
        let query: [String: String] = [items[0].name: value]
        guard let request = sharedRequest(page, value) ?? NotificationTapPage.page(path: page, query: query, content: false) else { return nil }
        return QuestOutsidePage(request: request, path: page, query: query)
    }

    /// The place of a shop without a node of its own (MP poi-detail/index.js onLoad): L03 poi-detail reads the shop.
    private static func sharedRequest(_ page: String, _ value: String) -> CheinOpenRequest? {
        guard page == NotificationTapPage.placePage, let shop = NotificationTapPage.digits(value) else { return nil }
        return CheinOpenRequest(page: "poi-detail", params: ["merchantId": shop])
    }

    static func request(_ link: CheinDeepLink) -> CheinOpenRequest? {
        switch link {
        case .roamGo: return CheinOpenRequest(page: "roam")
        case .ticket(let id): return CheinOpenRequest(page: "ticket-detail", params: ["id": String(id)])
        case .clubJoin(let id): return CheinOpenRequest(page: "club-detail", params: ["id": String(id)])
        case .referral, .gift, .seat: return nil
        }
    }

    /// 城瘾玩法, a guide article and 我的举报 have live CheinUI pages; the link opens those instead of the older screens.
    /// The special rules below (guide, reports, place, club keys) come first; every other page asks the
    /// one table.
    @MainActor static func request(_ link: MiniProgramPageLink) -> CheinOpenRequest? {
        switch link.page {
        case "subpackageA/pages/infomation/infomation": return CheinOpenRequest(page: "info-guide")
        case "subpackageA/pages/infomationdetail/infomationdetail":
            guard let id = link.query["id"], !id.isEmpty else { return nil }
            return CheinOpenRequest(page: "info-detail", params: ["id": id])
        case "subpackageMember/report-mine/index": return CheinOpenRequest(page: "report-list")
        case L05JourneyReportLive.linkPage:
            // journey-ways-in-1224: the native 本局战报 is live; a report link no longer opens the old report sheet.
            return L05JourneyReportLive.request(for: link)
        case "subpackageRoam/poi-detail/index":
            // std-poi-detail-1223: the native place page reads the node from `id` (the MP link names it `poiId`).
            guard let id = canonicalID(link.query["poiId"] ?? link.query["id"]),
                  let target = NativeContentTarget(kind: .poi, id: id) else { return nil }
            return request(target)
        case "subpackageJourney/pages/settle/index":
            // Without `pub=1` it is the player's own run: `L05JourneySettleLive` answers it (`takeEntry`).
            return NotificationTapPage.sharedSettle(link.query)
        case ClubShareLink.page:
            // QA-310: opens the same page and id as chein://club/<id>. club-links-1224: an owner link (`owner=1`,
            // `tab=manage`) opens the same club page, whose role decides what it shows; without an id, 我的俱乐部.
            return NotificationTapPage.clubDetail(link.query)
        default:
            // links-native-1224: every other reviewed page asks the one table (`NotificationTapPage.page`), which
            // notification taps, the scan page and island links use too. Nil keeps the reviewed sheet.
            // links-next-1224: a page closed in 1.0 opens its parent (the city-node code is a row now).
            return NotificationTapPage.page(path: link.page, query: link.query, content: false)
                .map { NotificationTapPage.gated($0, gates: .current) }
        }
    }

    /// links-native-1224: the scan page and every other caller of the entry sheet ask this first. A content code opens
    /// its native page, a reviewed page its table page, a team code (signed in) 我的队伍 with its invitation; nil keeps
    /// the caller's landing (badge, merchant home, a team code for a guest, a page with no native page).
    @MainActor static func request(_ intent: NativeEntryIntent) -> CheinOpenRequest? {
        switch intent {
        case .content(let target): return request(target)
        case .miniProgramPage(let link): return request(link)
        // MP home onLoad: an invitation, or a code that names no door. The inviter was queued on receive.
        case .door(let door) where DoorParsing.scene(door.scene) == nil: return CheinOpenRequest(page: NotificationTapPage.home)
        case .teamInvitation(let route): return NotificationTapPage.teamJoin(code: route.code, gates: .current)
        // QA-554: a shop is a member in 1.0, so its code opens the native member page. A code with only the shop's own
        // number names no member; the entry sheet says it can't be opened. The shop opens on 关于, as in the
        // mini-program (utils/merchant-home-link.js, `tab=about`).
        case .publicMerchant(.ownerMemberID(let owner)):
            return CheinOpenRequest(page: "member-profile", params: ["id": String(owner.rawValue), "tab": "about"])
        default: return nil
        }
    }

    /// QA-553: where a venue door code leads. A play opens play-session with the one id it reads, a theme topic-detail:
    /// the same pages as their links. Nil: the door sheet stays and says what happened.
    static func request(_ door: DoorDestination) -> CheinOpenRequest? {
        switch door {
        case .activityPlay(let activityID, _):
            return CheinOpenRequest(page: "play-session", params: ["activityId": String(activityID)])
        case .topicSelfPlay(let topicID):
            return CheinOpenRequest(page: "play-session", params: ["topicId": String(topicID)])
        case .topicDetail(let topicID):
            return CheinOpenRequest(page: "topic-detail", params: ["id": String(topicID)])
        case .home:
            return nil
        }
    }

    /// Only pages whose root route hands the `id` param to the lane (`CheinLane.screen`); the rest keep the landing.
    static func request(_ target: NativeContentTarget) -> CheinOpenRequest? {
        let page: String
        switch target.kind {
        case .activity: page = "activity-detail"
        case .club: page = "club-detail"
        case .topic: page = "topic-detail"
        // L2 (wave-1224): a post or template link opens its CheinUI page — L06 post-detail and L17 template-detail
        // read a numeric `id` live — instead of the old entry landing sheet.
        case .post: page = "post-detail"
        case .template: page = "template-detail"
        // std-poi-detail-1223: a place link opens the native poi-detail (L03RootParams hands it the `id`).
        case .poi: page = "poi-detail"
        // links-1226: a walk by its number is a server record: the row's rule (`server:<id>` as `ts`).
        case .roamSession: return NotificationTapPage.page(path: target.inboundPage, query: target.inboundQuery, content: false)
        }
        return CheinOpenRequest(page: page, params: ["id": String(target.id)])
    }

    /// A positive decimal id written as the server writes it (`7`, not `07` or `7.0`).
    static func canonicalID(_ raw: String?) -> Int? {
        guard let raw, let id = Int(raw), id > 0, String(id) == raw else { return nil }
        return id
    }

    /// Link keys of `pages/club/detail/index` that the native club page (L08 `club-detail`) has no entry for. It reads
    /// only `id`: the others are dropped (the page opens on its own default tab). QA-524: `scan` / `scope` (owner
    /// 扫码核销) opened the old club page, whose scanner never starts; 1.0 marks arrivals in 本场管理 instead.
    static let clubDetailUnsupportedKeys: Set<String> = ["tab", "postId", "topicId", "owner", "scan", "scope"]
}
