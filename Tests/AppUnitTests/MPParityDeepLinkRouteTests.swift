import CheinRoute
import XCTest
@testable import Questify

/// Every page the Core link parser accepts maps to a parity route, so a deep link never lands on a page the
/// native router cannot open.
@MainActor final class MPParityDeepLinkRouteTests: XCTestCase {
    func testEveryReviewedPageMapsToARoute() {
        var samples: [String: [String: String]] = [
            "subpackageMember/market/pass/index": ["id": "p-1"],
            "subpackageMember/market/gift/index": ["token": "gift-token"],
            "subpackageJourney/pages/landing/index": ["k": "g", "t": "tok"],
            "subpackageJourney/pages/seats/index": ["registrationId": "9"],
            "pages/team/join/index": ["entry": "code"],
            // Pages whose MP query needs one of several keys (no single `required` key):
            // 537bfd65a group-code takes activityId or topicId; c9cbcd24b the public merchant home takes id or poiId.
            "pages/club/group-code/index": ["activityId": "7"],
            "pages/merchant/profile/index": ["id": "7"],
            // poi-detail accepts exactly one of poiId or id. An empty query is not a route.
            "subpackageRoam/poi-detail/index": ["poiId": "7"],
        ]
        // Every other required key gets a value too (parity r1: clubId, memberId, orderNo, topicId, reportId…).
        for (page, rule) in MiniProgramPageLink.reviewedPages where samples[page] == nil && !rule.required.isEmpty {
            var query = [String: String]()
            for key in rule.required { query[key] = rule.ids.contains(key) ? "7" : "x" }
            samples[page] = query
        }
        for page in MiniProgramPageLink.reviewedPages.keys {
            guard let link = MiniProgramPageLink(path: page, query: samples[page] ?? [:]) else { XCTFail(page); continue }
            XCTAssertNotNil(MPParityRoute(link: link), page)
        }
    }

    /// Guide and report-list links open the live CheinUI page. Since 54ce074f6 (one table; the paths without an id open
    /// their native page) the pass shop opens the native 通行证 page too (row table below, `market`); a key that must stay
    /// on the reviewed sheet is covered by the `reviewedOnly` test.
    func testGuideAndReportLinksOpenTheNativePage() {
        func request(_ path: String, _ query: [String: String] = [:]) -> CheinOpenRequest? {
            MiniProgramPageLink(path: path, query: query).flatMap { NativeSessionLinkPage.request($0) }
        }
        XCTAssertEqual(request("subpackageA/pages/infomation/infomation")?.page, "info-guide")
        XCTAssertEqual(request("subpackageMember/report-mine/index")?.page, "report-list")
        let article = request("subpackageA/pages/infomationdetail/infomationdetail", ["id": "12"])
        XCTAssertEqual(article?.page, "info-detail")
        XCTAssertEqual(article?.params, ["id": "12"])
        let passes = request("subpackageMember/market/passes/index")
        XCTAssertEqual(passes?.page, "market")
        XCTAssertEqual(passes?.params, [:])
    }

    /// std-poi-detail-1223: a place link (share link or MP page) opens the native poi-detail with the node id, a challenge
    /// link the native poi-challenge; a photo prefill keeps the reviewed page.
    func testPlaceAndChallengeLinksOpenTheNativePages() throws {
        func request(_ path: String, _ query: [String: String] = [:]) -> CheinOpenRequest? {
            MiniProgramPageLink(path: path, query: query).flatMap { NativeSessionLinkPage.request($0) }
        }
        let place = try XCTUnwrap(NativeContentTarget(kind: .poi, id: 42))
        XCTAssertEqual(NativeSessionLinkPage.request(place)?.page, "poi-detail")
        XCTAssertEqual(NativeSessionLinkPage.request(place)?.params, ["id": "42"])
        XCTAssertEqual(request("subpackageRoam/poi-detail/index", ["poiId": "42"])?.params, ["id": "42"])
        XCTAssertEqual(request("subpackageRoam/poi-detail/index", ["poiId": "42"])?.page, "poi-detail")
        XCTAssertEqual(request("pages/play/poi-challenge/index", ["poiId": "42"])?.page, "poi-challenge")
        XCTAssertEqual(request("pages/play/poi-challenge/index", ["poiId": "42"])?.params, ["poiId": "42"])
        // links-1226: with a photo the place opens; without a place the nearby map.
        XCTAssertEqual(request("pages/play/poi-challenge/index", ["poiId": "42", "photo": "https://img.example/a.jpg"])?.page, "poi-detail")
        XCTAssertEqual(request("pages/play/poi-challenge/index", ["poiId": "42", "photo": "https://img.example/a.jpg"])?.params, ["id": "42"])
        XCTAssertEqual(request("pages/play/poi-challenge/index")?.page, "roam-nearby")
        XCTAssertNil(NativeSessionLinkPage.canonicalID("07"))
        XCTAssertEqual(NativeSessionLinkPage.canonicalID("7"), 7)
    }

    /// journey-ways-in-1224: a report link opens the native 本局战报 with exactly the ids the page reads, as digits;
    /// letters in any id refuse the link (the old route refuses it too), free text never comes along.
    func testReportLinkOpensTheNativeReport() throws {
        let full = try XCTUnwrap(L05JourneyReportLive.request(
            query: ["activityId": "3", "topicId": "4", "runId": "9", "registrationId": "77", "topicName": "城"], open: true))
        XCTAssertEqual(full.page, "journey-report")
        XCTAssertEqual(full.params, ["activityId": "3", "topicId": "4", "runId": "9", "registrationId": "77"])
        XCTAssertEqual(L05JourneyReportLive.request(query: ["topicId": "4"], open: true)?.params, ["topicId": "4"])
        // Without an activity or topic the page draws its own 链接已失效.
        XCTAssertEqual(L05JourneyReportLive.request(query: [:], open: true)?.params, [:])
        for bad in ["4a", "a4", "07", "-7", "0", "4 OR 1"] {
            XCTAssertNil(L05JourneyReportLive.request(query: ["topicId": bad], open: true), bad)
            XCTAssertNil(L05JourneyReportLive.request(query: ["topicId": "4", "registrationId": bad], open: true), bad)
            XCTAssertNil(L05JourneyReportLive.request(query: ["activityId": "3", "runId": bad], open: true), bad)
        }
        // No provider: the old way stays.
        XCTAssertNil(L05JourneyReportLive.request(query: ["topicId": "4"], open: false))
        // Only the report page; settle (also its public `pub=1` card) keeps its own way.
        let settle = try XCTUnwrap(MiniProgramPageLink(path: "subpackageJourney/pages/settle/index", query: ["pub": "1", "topicId": "9"]))
        XCTAssertNil(L05JourneyReportLive.request(for: settle))
        XCTAssertEqual(L05JourneyReportLive.linkPage, "subpackageJourney/pages/report/index")
    }

    func testGiftAndJourneyLandingAreReachable() {
        let gift = MiniProgramPageLink(path: "/subpackageMember/market/gift/index", query: ["token": "gift-token"])!
        XCTAssertEqual(MPParityRoute(link: gift), .gift(token: "gift-token"))
        let landing = MiniProgramPageLink(journey: JourneyLinkIntake(kind: .referral, token: "ref", activityID: 4, topicID: nil))
        guard case .journeyLanding(let value) = MPParityRoute(link: landing) else { return XCTFail() }
        XCTAssertEqual(value.kind, .referral)
        XCTAssertEqual(value.token, "ref")
        XCTAssertEqual(value.activityID, "4")
        XCTAssertNil(value.topicID)
    }

    func testPageMapScreensUseTheScreenRoute() {
        let home = MiniProgramPageLink(path: "/pages/index/index", query: [:])!
        XCTAssertEqual(MPParityRoute(link: home), .screen(page: "pages/index/index", query: [:]))
        let order = MiniProgramPageLink(path: "subpackageMember/orderinfo/orderinfo", query: ["id": "7"])!
        XCTAssertEqual(MPParityRoute(link: order), .screen(page: "subpackageMember/orderinfo/orderinfo", query: ["id": "7"]))
        // CLB-r8-governance-01 (MP governance js:204-207): a bare link opens the screen, which shows 链接已失效 + 返回.
        XCTAssertEqual(MPParityRoute(miniProgramPath: "pages/club/governance/index", query: [:]),
                       .screen(page: "pages/club/governance/index", query: [:]))
        // CLB-topic-detail-01 / CLB-workbench-01: club pages reach their screens with their MP keys.
        let topic = MiniProgramPageLink(path: "pages/club/topic-detail/index", query: ["topicId": "3", "clubId": "7"])!
        XCTAssertEqual(MPParityRoute(link: topic), .screen(page: "pages/club/topic-detail/index", query: ["topicId": "3", "clubId": "7"]))
        XCTAssertEqual(MPParityRoute(miniProgramPath: "pages/club/workbench/index", query: ["clubId": "7"]),
                       .screen(page: "pages/club/workbench/index", query: ["clubId": "7"]))
        XCTAssertNil(MPParityRoute(miniProgramPath: "pages/merchant/customer/detail/index", query: [:]))
    }

    func testRevealFromALinkCarriesNoPaidFacts() {
        let reveal = MiniProgramPageLink(path: "subpackagePass/reveal/index", query: [:])!
        XCTAssertEqual(MPParityRoute(link: reveal), .reveal(paid: nil))
        XCTAssertEqual(
            MPParityRoute(miniProgramPath: "subpackagePass/reveal/index", query: ["mode": "paid", "count": "9", "until": "2099"]),
            .reveal(paid: nil)
        )
    }

    func testRejectsTraversalAndNonCanonicalParameters() {
        XCTAssertNil(MPParityRoute(miniProgramPath: "subpackageMember/market/pass/index", query: ["id": "../etc/passwd"]))
        // MKT-3-2: a gift link without a token opens the shared 链接已失效 state instead of nothing.
        XCTAssertEqual(MPParityRoute(miniProgramPath: "subpackageMember/market/gift/index", query: [:]), .gift(token: ""))
        XCTAssertEqual(MPParityRoute(miniProgramPath: "subpackageMember/market/gift/index", query: ["token": ""]), .gift(token: ""))
        XCTAssertNil(MPParityRoute(miniProgramPath: "subpackageMember/market/gift/index", query: ["token": "../x"]))
        XCTAssertEqual(MPParityRoute(miniProgramPath: "subpackageMember/market/pass-order/index", query: ["orderNo": "PP20261101A"]),
                       .passOrder(orderNo: "PP20261101A"))
        XCTAssertNil(MPParityRoute(miniProgramPath: "subpackageMember/market/pass-order/index", query: ["orderNo": "../x"]))
        XCTAssertNil(MPParityRoute(miniProgramPath: "subpackageJourney/pages/seats/index", query: ["registrationId": "007"]))
        XCTAssertNil(MPParityRoute(miniProgramPath: "pages/club/payout-receiver/index", query: ["clubId": "+7001"]))
        XCTAssertNil(MPParityRoute(miniProgramPath: "pages/club/settlement/index", query: ["clubId": "007"]))
        XCTAssertNil(MPParityRoute(miniProgramPath: "subpackageA/pages/video-bounty/index", query: ["topicId": "abc"]))
    }

    func testSubscribeLandingPagesOpenTheExistingScreens() {
        let orders = MiniProgramPageLink(path: "subpackageMember/order/order", query: [:])!
        XCTAssertEqual(MPParityRoute(link: orders), .playerOrderList)
        let received = MiniProgramPageLink(path: "pages/coop/list/index", query: [:])!
        XCTAssertEqual(MPParityRoute(link: received), .coopList(.received))
        let sent = MiniProgramPageLink(path: "pages/coop/list/index", query: ["tab": "sent"])!
        XCTAssertEqual(MPParityRoute(link: sent), .coopList(.sent))
        let projects = MiniProgramPageLink(path: "subpackageA/pages/myproject/index", query: [:])!
        XCTAssertEqual(MPParityRoute(link: projects), .myProjects)
        let ledger = MiniProgramPageLink(path: "pages/merchant/ledger/index", query: [:])!
        XCTAssertEqual(MPParityRoute(link: ledger), .merchantLedger)
        let push = PushTapRouter(routeKeys: ["page"])
        guard case .miniProgramPage(let tapped) = push.intent(userInfo: ["page": "pages/coop/list/index?tab=sent"]) else {
            return XCTFail("sent coop page")
        }
        XCTAssertEqual(MPParityRoute(link: tapped), .coopList(.sent))
        // 71ca5fbef wired the page map's existing native pages into mini-program links, so the roam tab now opens.
        guard case .miniProgramPage(let roam) = push.intent(userInfo: ["page": "pages/roam/index"]) else { return XCTFail("roam page") }
        XCTAssertEqual(roam.page, "pages/roam/index"); XCTAssertTrue(roam.query.isEmpty)
        XCTAssertNil(push.intent(userInfo: ["type": "ROAM_RECALL", "page": ""]))
    }

    func testContentKindsLandOnTheirPages() throws {
        let topic = try XCTUnwrap(NativeContentTarget(kind: .topic, id: 7))
        XCTAssertEqual(HomeLanding(intent: .content(topic))?.target, .topic(7))
        let pages: [(NativeContentTarget.Kind, String)] = [
            (.activity, "pages/activity/detail/index"),
            (.club, "pages/club/detail/index"),
            (.template, "pages/templatedetail/templatedetail"),
            (.post, "pages/square/detail/index"),
            (.poi, "subpackageRoam/poi-detail/index"),
            (.roamSession, "subpackageRoam/session/index"),
        ]
        for (kind, page) in pages {
            let target = try XCTUnwrap(NativeContentTarget(kind: kind, id: 12))
            XCTAssertEqual(
                HomeLanding(intent: .content(target))?.target,
                .page(.screen(page: page, query: ["id": "12"])),
                page
            )
        }
    }

    func testHiddenMerchantLinkLandsOnTheHomeTab() throws {
        let coop = try XCTUnwrap(MiniProgramPageLink(path: "pages/coop/list/index", query: [:]))
        let gated = PlayerLaunch.gate(.miniProgramPage(coop), enabled: false)
        XCTAssertEqual(HomeLanding(intent: gated)?.target, .tab(.home))
        let profile = try XCTUnwrap(MiniProgramPageLink(path: "pages/merchant/profile/index", query: ["id": "7"]))
        XCTAssertEqual(PlayerLaunch.gate(.miniProgramPage(profile), enabled: false), .miniProgramPage(profile))
    }

    func testNativePassEntriesNeverSupplyFixtureReceipts() {
        XCTAssertEqual(MPParityRoute.nativeEntry("subpackageMember/market/passes/index"), .passes(tab: .shop))
        XCTAssertEqual(MPParityRoute.nativeEntry("subpackageMember/market/pass-order/index"), .passes(tab: .orders))
        XCTAssertEqual(MPParityRoute.nativeEntry("subpackageMember/market/gift/index"), .gift(token: ""))
        XCTAssertEqual(MPParityRoute.nativeEntry("subpackageA/pages/video-bounty/index"), .videoBounty(campaignKey: nil, topicID: nil))
        XCTAssertEqual(MPParityRoute.nativeEntry("subpackagePass/reveal/index"), .reveal(paid: nil))
        XCTAssertEqual(MPParityRoute.nativeEntry("pages/club/settlement/index"), .clubSettlement(clubID: nil, mine: true, personal: false))
        XCTAssertEqual(MPParityRoute.nativeEntry("pages/search2/index"), .screen(page: "pages/search2/index", query: [:]))
    }

    func testMoneySwitchesStayOff() {
        XCTAssertFalse(MPCommerceGate.purchasesEnabled)
        XCTAssertFalse(MPCommerceGate.claimsEnabled)
        XCTAssertFalse(MPCommerceGate.payoutEnabled)
        XCTAssertTrue(MPCommerceGate.seatClaimsEnabled)
        XCTAssertTrue(MPCommerceGate.journeyGiftClaimsEnabled)
    }
}

/// UI-3 (12-22): a notification tap opens a page of the new screens (`NotificationTapPage`, a pure table), handed to the
/// shell through the shortcuts inbox. Payloads are the server's (`docs/api/push-notifications.md`, #720).
@MainActor final class NotificationTapPageTests: XCTestCase {
    private func page(_ userInfo: [AnyHashable: Any], action: String? = nil) -> (String, [String: String]) {
        let request = NotificationTapPage.request(userInfo: userInfo, action: action)
        return (request.page, request.params)
    }

    private func path(_ text: String) -> (String, [String: String]) {
        let request = NotificationTapPage.request(pagePath: text)
        return (request.page, request.params)
    }

    private let tap = "com.apple.UNNotificationDefaultActionIdentifier"
    private let navigate = "event.start.navigate"
    private let ticket = "event.start.ticket"

    func testChatOpensTheConversation() {
        let direct: [AnyHashable: Any] = ["aps": ["category": "im.message.reply", "alert": "小林发来一条消息"],
                                          "page": "subpackageB/pages/im/chat/index?conversationId=55", "conversationId": "55"]
        XCTAssertTrue(page(direct, action: tap) == ("im-chat", ["conversation": "55"]))
        let group: [AnyHashable: Any] = ["aps": ["category": "im.message.reply"], "conversationId": 55,
                                         "page": "subpackageB/pages/im/chat/index?conversationId=55&type=4"]
        XCTAssertTrue(page(group) == ("im-chat", ["conversation": "55"]))
        // Only the page path (an island tap, an in-app row).
        XCTAssertTrue(path("subpackageB/pages/im/chat/index?conversationId=55&type=4") == ("im-chat", ["conversation": "55"]))
        // A broken id never opens a sample chat: the message list.
        XCTAssertTrue(path("subpackageB/pages/im/chat/index?conversationId=abc") == ("im-list", [:]))
        XCTAssertTrue(path("subpackageB/pages/im/chat/index") == ("im-list", [:]))
    }

    func testEventReminderTapAndButtons() {
        let reminder: [AnyHashable: Any] = ["aps": ["category": "event.start"], "activityId": "12", "ticketId": "34",
                                            "page": "subpackageMember/order/order"]
        XCTAssertTrue(page(reminder, action: tap) == ("activity-detail", ["id": "12"]))
        XCTAssertTrue(page(reminder) == ("activity-detail", ["id": "12"]))
        // 导航过去: the event page shows the meeting point (it has no directions view of its own).
        XCTAssertTrue(page(reminder, action: navigate) == ("activity-detail", ["id": "12"]))
        XCTAssertTrue(page(reminder, action: ticket) == ("ticket-detail", ["id": "34"]))
    }

    func testThemeTicketReminderOpensTheTicket() {
        let theme: [AnyHashable: Any] = ["aps": ["category": "ticket.start"], "ticketId": 34]
        XCTAssertTrue(page(theme, action: tap) == ("ticket-detail", ["id": "34"]))
        XCTAssertTrue(page(theme, action: ticket) == ("ticket-detail", ["id": "34"]))
        // Until the server sends ticket.start, a theme ticket arrives as event.start without activityId.
        let old: [AnyHashable: Any] = ["aps": ["category": "event.start"], "ticketId": "34"]
        XCTAssertTrue(page(old, action: navigate) == ("ticket-detail", ["id": "34"]))
    }

    func testWaitingListSignUpAndRefund() {
        let waiting: [AnyHashable: Any] = ["page": "pages/activity/baoming/baoming?activityId=12&ticketId=34"]
        XCTAssertTrue(page(waiting) == ("activity-detail", ["id": "12"]))
        XCTAssertTrue(page(["page": "subpackageMember/order/order"]) == ("order-list", [:]))
        XCTAssertTrue(page(["page": "/subpackageMember/order/order"]) == ("order-list", [:]))
    }

    func testTableRows() {
        XCTAssertTrue(path("subpackageB/pages/im/list/index") == ("im-list", [:]))
        XCTAssertTrue(path("pages/shezhi/shezhi") == ("settings", [:]))
        XCTAssertTrue(path("subpackageMember/signup/index") == ("ticket-wallet", [:]))
        XCTAssertTrue(path("pages/club/detail/index?id=8") == ("club-detail", ["id": "8"]))
        XCTAssertTrue(path("pages/activity/detail/index?id=12") == ("activity-detail", ["id": "12"]))
        XCTAssertTrue(path("pages/topic/index/index?id=5") == ("topic-detail", ["id": "5"]))
        XCTAssertTrue(path("pages/square/detail/index?id=6") == ("post-detail", ["id": "6"]))
        XCTAssertTrue(path("pages/templatedetail/templatedetail?id=7") == ("template-detail", ["id": "7"]))
        XCTAssertEqual(MPNotificationTapRouter.notificationSettingsPage, "notify-settings")
    }

    /// waysin-1226: the 带票分享 theme card opens the native topic-detail and keeps its club source for the sign-up.
    func testClubTicketTopicOpensNativeTopicAndKeepsTheSource() {
        XCTAssertTrue(path("pages/topic/index/index?id=905&sourceClubId=42&clubCode=EAST") == ("topic-detail", ["id": "905"]))
        let kept = TopicTicketSourceHandoff.shared.source(topicID: 905, accountID: 7)
        XCTAssertEqual(kept, TopicClubShareLink(topicID: 905, sourceClubId: 42, clubCode: "EAST"))
        // Bound to the first account that signs up with it.
        XCTAssertNil(TopicTicketSourceHandoff.shared.source(topicID: 905, accountID: 8))
        XCTAssertNil(TopicTicketSourceHandoff.shared.source(topicID: 906, accountID: 7))
    }

    func testClubTicketTopicRefusesBrokenSources() {
        // A code over 64 characters drops the whole source (MP ticket-source.js rule 2): no native page from it.
        let long = String(repeating: "A", count: 65)
        XCTAssertNil(NotificationTapPage.clubTicketTopic(["id": "907", "sourceClubId": "42", "clubCode": long]))
        XCTAssertNil(NotificationTapPage.clubTicketTopic(["id": "907", "sourceClubId": "042"]))
        XCTAssertNil(NotificationTapPage.clubTicketTopic(["id": "907", "sourceClubId": "42", "via": "session"]))
        XCTAssertNil(TopicTicketSourceHandoff.shared.source(topicID: 907, accountID: 7))
    }

    func testTwoClubsForOneTopicKeepNoSource() {
        let handoff = TopicTicketSourceHandoff()
        handoff.keep(TopicClubShareLink(topicID: 11, sourceClubId: 1, clubCode: nil))
        handoff.keep(TopicClubShareLink(topicID: 11, sourceClubId: 2, clubCode: nil))
        XCTAssertNil(handoff.source(topicID: 11, accountID: 7))
        handoff.keep(TopicClubShareLink(topicID: 11, sourceClubId: 1, clubCode: nil))
        XCTAssertNil(handoff.source(topicID: 11, accountID: 7))
        // A guest is never given a source; the account that signs up later claims it.
        handoff.keep(TopicClubShareLink(topicID: 12, sourceClubId: 3, clubCode: nil))
        XCTAssertNil(handoff.source(topicID: 12, accountID: nil))
        XCTAssertNotNil(handoff.source(topicID: 12, accountID: 9))
    }

    func testTabRootsSwitchTabs() {
        let expected = ["pages/index/index": "home", "pages/roam/index": "roam", "pages/template/index": "template",
                        "pages/talent/list/index": "clubs", "pages/member/index/index": "me"]
        XCTAssertEqual(Set(HomeLanding.tabRoots.keys), Set(expected.keys))
        for (mp, id) in expected { XCTAssertTrue(path(mp) == (id, [:]), mp) }
    }

    func testCityNoticeOpensTheRoamTab() {
        let notice: [AnyHashable: Any] = ["territoryId": "t-1", "page": "pages/roam/index"]
        XCTAssertTrue(page(notice) == ("roam", [:]))
        XCTAssertTrue(page(notice, action: "city.shield.open") == ("roam", [:]))
        XCTAssertTrue(MPNotificationTapRouter.nonOpeningActions.contains("city.shield.later"))
        XCTAssertTrue(MPNotificationTapRouter.nonOpeningActions.contains("com.apple.UNNotificationDismissActionIdentifier"))
    }

    func testWebAddressesAndUnknownPathsOpenHome() {
        for text in ["https://example.com/pages/index/index", "http://x/y", "//example.com/a", "javascript:alert(1)",
                     "chein://mp/pages/index/index", "weixin://dl/business", "pages/x/../../etc", "", "   ",
                     "pages/not/a/page/index"] {
            XCTAssertTrue(path(text) == ("home", [:]), text)
            XCTAssertTrue(page(["page": text]) == ("home", [:]), text)
        }
        XCTAssertTrue(page([:]) == ("home", [:]))
        XCTAssertTrue(page(["aps": ["category": "im.message.reply"], "page": "https://example.com"]) == ("home", [:]))
    }

    /// The paths the server really sends (review of #791) and the ones the app itself uses.
    func testServerAndAppPaths() {
        XCTAssertTrue(path("pages/index/index") == ("home", [:]))
        XCTAssertTrue(path("pages/roam/index") == ("roam", [:]))
        XCTAssertTrue(path("subpackageMember/order/order") == ("order-list", [:]))
        XCTAssertTrue(path("subpackageA/pages/myproject/index") == ("my-projects", [:]))
        XCTAssertTrue(path("pages/club/workbench/index") == ("club-workbench", [:]))
        XCTAssertTrue(path("pages/activity/official-detail/index?id=9") == ("official-detail", ["id": "9"]))
        XCTAssertTrue(path("pages/activity/official-detail/index?id=x") == ("home", [:]))
        XCTAssertTrue(path("pages/play/index?topicId=7") == ("play-session", ["topicId": "7"]))
        XCTAssertTrue(path("pages/play/index?activityId=8&topicId=7") == ("play-session", ["activityId": "8"]))
        XCTAssertTrue(path("pages/play/index") == ("home", [:]))
        // Merchant and coop pages are hidden for players (Lane G): 首页.
        for hidden in ["pages/coop/list/index", "pages/coop/list/index?tab=sent", "pages/merchant/ledger/index",
                       "pages/merchant/index/index"] {
            XCTAssertTrue(path(hidden) == ("home", [:]), hidden)
        }
        // The app's own paths.
        XCTAssertTrue(path(IslandRoutes.messageCenter) == ("im-list", [:]))
        XCTAssertTrue(path(IslandRoutes.coopInvite(id: 3)) == ("im-list", [:]))
        XCTAssertTrue(path("pages/coop/invite-detail/index?inviteId=3&box=received") == ("im-list", [:]))
        XCTAssertTrue(path("pages/shezhi/shezhi") == ("settings", [:]))
    }

    /// A tap that waits for the shell (cold start) is dropped at sign-out (`take()` in the root's sign-out change, see
    /// the PR's shared entries), so the next person never gets the old account's page.
    func testAWaitingTapIsDroppedAtSignOut() {
        let inbox = QuestAppIntentInbox()
        inbox.post(NotificationTapPage.request(pagePath: "subpackageB/pages/im/chat/index?conversationId=55"))
        _ = inbox.take() // sign-out
        XCTAssertNil(inbox.pending)
        XCTAssertNil(inbox.take()) // the next shell gets nothing
    }

    func testTheInboxKeepsATapUntilTheShellTakesItAndGivesItOnce() {
        let inbox = QuestAppIntentInbox()
        let page = NotificationTapPage.asked(pagePath: "subpackageMember/order/order")
        inbox.post(page)
        XCTAssertEqual(inbox.pending, page)
        XCTAssertEqual(inbox.take(), page)
        XCTAssertNil(inbox.take())
        XCTAssertNil(inbox.pending)
    }

    /// taps-1226: a tap waits for the saved sign-in exactly as a link to the same page does. Made-up numbers.
    func testATapWaitsForTheAccountLikeALink() {
        typealias Step = NativeSessionLinkWait.Step
        func step(_ path: String, restored: Bool, signedIn: Bool = false) -> Step {
            NativeSessionLinkWait.step(NotificationTapPage.asked(pagePath: path), restored: restored, signedIn: signedIn)
        }
        for path in ["subpackageMember/order/order", "/subpackageB/pages/im/chat/index?conversationId=55",
                     "subpackageMember/signup/index?focusId=41", "pages/play/index?topicId=7", "pages/shezhi/shezhi"] {
            XCTAssertEqual(step(path, restored: false), .restore, path)
            XCTAssertEqual(step(path, restored: true), .open, path)
            XCTAssertEqual(step(path, restored: false, signedIn: true), .open, path)
        }
        // A page behind a switch that only answers for a member: a guest signs in first.
        for path in NativeSessionLinkWait.signInFirst where path != "subpackageMember/report-detail/index" {
            let asked = path + "?poiId=41"
            XCTAssertEqual(step(asked, restored: false), .restore, path)
            XCTAssertEqual(step(asked, restored: true), .signIn, path)
            XCTAssertEqual(step(asked, restored: true, signedIn: true), .open, path)
        }
        // Everybody reads these, and 首页 takes what nothing else does.
        for path in ["pages/roam/index", "pages/activity/detail/index?id=5", "pages/not/a/page/index", "https://example.com", ""] {
            XCTAssertEqual(step(path, restored: false), .open, path)
        }
    }

    /// taps-1226: a tap with a trade number and no order id is looked up for its owner, as a link is. Made-up numbers.
    func testATapWithATradeNumberIsLookedUp() {
        let path = "subpackageMember/orderinfo/orderinfo"
        let tap = NotificationTapPage.asked(pagePath: path + "?outTradeNo=QA900001")
        XCTAssertEqual(tap.tradeNumber, "QA900001")
        XCTAssertEqual(tap.request.page, "order-list")
        XCTAssertEqual(NativeSessionLinkWait.step(tap, restored: false, signedIn: false), .restore)
        XCTAssertEqual(NativeSessionLinkWait.step(tap, restored: true, signedIn: false), .signIn)
        XCTAssertEqual(NativeSessionLinkWait.step(tap, restored: true, signedIn: true), .open)
        for other in [path, path + "?id=41", path + "?id=41&outTradeNo=QA900001", path + "?outTradeNo=x",
                      "subpackageMember/order/order?outTradeNo=QA900001"] {
            XCTAssertNil(NotificationTapPage.asked(pagePath: other).tradeNumber, other)
        }
    }

    func testPushKindsWaitByThePageTheyOpen() {
        func asked(_ info: [AnyHashable: Any], action: String? = nil) -> (String, NativeSessionLinkWait.Step) {
            let page = NotificationTapPage.asked(userInfo: info, action: action)
            let request = NotificationTapPage.request(userInfo: info, action: action)
            XCTAssertEqual(page.request.page, request.page)
            XCTAssertEqual(page.request.params, request.params)
            return (page.request.page, NativeSessionLinkWait.step(page, restored: false, signedIn: false))
        }
        let start: [AnyHashable: Any] = ["aps": ["category": "event.start"], "activityId": "5", "ticketId": "9"]
        XCTAssertTrue(asked(["aps": ["category": "im.message.reply"], "conversationId": "55"]) == ("im-chat", .restore))
        XCTAssertTrue(asked(start) == ("activity-detail", .open))
        XCTAssertTrue(asked(start, action: "event.start.ticket") == ("ticket-detail", .restore))
        XCTAssertTrue(asked(["page": "subpackageMember/order/order"]) == ("order-list", .restore))
        XCTAssertTrue(asked(["territoryId": "t-1", "page": "pages/roam/index"]) == ("roam", .open))
        XCTAssertTrue(asked([:]) == ("home", .open))
    }

    func testSiriAndControlPagesWaitToo() {
        let inbox = QuestAppIntentInbox()
        let pages: [(QuestAppIntentPage, NativeSessionLinkWait.Step)] = [
            (.roam, .open), (.stories, .restore), (.passport, .restore), (.tickets, .restore), (.teams, .restore)
        ]
        for (page, step) in pages {
            inbox.post(page)
            let asked = inbox.take()
            XCTAssertEqual(asked?.request.page, page.pageID)
            XCTAssertEqual(asked.map { NativeSessionLinkWait.step($0, restored: false, signedIn: false) }, step, page.pageID)
        }
        // A code the running app scanned opens at once.
        inbox.post(CheinOpenRequest(page: "activity-detail", params: ["id": "5"]))
        XCTAssertEqual(inbox.take().map { NativeSessionLinkWait.step($0, restored: false, signedIn: false) }, NativeSessionLinkWait.Step.open)
    }
}

/// links-native-1224: links, share links, scanned codes and taps ask one table (`NotificationTapPage.page`). A reviewed
/// link opens the native page with only digits ids; a path with no native page keeps the reviewed sheet (nil).
@MainActor final class LinkPageTableTests: XCTestCase {
    /// QA-554: a shop code opens its member's native page; one with only the shop's number stays in the sheet, which says so.
    func testAShopCodeOpensTheMemberPage() throws {
        let owner = try XCTUnwrap(PublicMerchantOwnerID(41))
        let request = NativeSessionLinkPage.request(NativeEntryIntent.publicMerchant(.ownerMemberID(owner)))
        XCTAssertEqual(request?.page, "member-profile")
        XCTAssertEqual(request?.params, ["id": "41", "tab": "about"])
        let row = try XCTUnwrap(PublicMerchantRowID(7))
        XCTAssertNil(NativeSessionLinkPage.request(NativeEntryIntent.publicMerchant(.legacyMerchantRowID(row))))
    }

    /// QA-553: a venue door code opens the native pages; the door sheet stays only without a destination.
    func testAVenueDoorOpensTheNativePages() {
        let event = NativeSessionLinkPage.request(DoorDestination.activityPlay(activityID: 3, topicID: 2))
        XCTAssertEqual(event?.page, "play-session")
        XCTAssertEqual(event?.params, ["activityId": "3"])
        let play = NativeSessionLinkPage.request(DoorDestination.topicSelfPlay(topicID: 2))
        XCTAssertEqual(play?.page, "play-session")
        XCTAssertEqual(play?.params, ["topicId": "2"])
        let theme = NativeSessionLinkPage.request(DoorDestination.topicDetail(topicID: 2))
        XCTAssertEqual(theme?.page, "topic-detail")
        XCTAssertEqual(theme?.params, ["id": "2"])
        XCTAssertNil(NativeSessionLinkPage.request(DoorDestination.home))
    }

    /// What a `chein://mp/<path>` link opens through `NativeSessionLinkPage`; nil keeps the reviewed sheet.
    private func link(_ path: String) -> (String, [String: String])? {
        guard let url = URL(string: "chein://mp/" + path), let parsed = MiniProgramPageLink(cheinURL: url),
              let request = NativeSessionLinkPage.request(parsed) else { return nil }
        return (request.page, request.params)
    }

    /// What a tap opens once delivered (`MPNotificationTapRouter.deliver` asks `gated`), with these switches.
    private func tap(_ path: String, _ gates: NotificationTapPage.Gates = .all(true)) -> (String, [String: String]) {
        let request = NotificationTapPage.gated(NotificationTapPage.request(pagePath: path), gates: gates)
        return (request.page, request.params)
    }

    private static let badIDs = ["07", "7.0", "abc", "-7", "0", String(repeating: "9", count: 40)]

    /// The review's pages that read no id: the link and the tap open the same native page, with no params.
    static let plain: [String: String] = [
        "pages/activity/list/index": "activity-list", "pages/address/address": "address-list", "pages/agreement/index": "legal",
        "pages/club/apply/index": "club-apply", "pages/club/create/index": "club-create", "pages/club/enroll/index": "club-enroll",
        "pages/deregister/index": "deregister", "pages/gerenziliao/gerenziliao": "profile-edit", "pages/mylike/mylike": "my-likes",
        "pages/privacy/index": "privacy", "pages/publish/activity/index": "publish-activity",
        "pages/publish/template-intro/index": "publish-template", "pages/publish/topicadd/topicadd": "publish-topic",
        "pages/publish/simple/index": "publish-topic",
        "pages/search2/index": "search", "pages/searchmap/index": "search-map", "pages/shezhi/about/index": "about",
        "pages/shezhi/marketing/index": "marketing", "pages/shezhi/shezhi": "settings", "pages/square/list/index": "post-feed",
        "subpackageA/pages/assetcenter/analysis/index": "earnings-analysis", "subpackageA/pages/assetcenter/earnings/index": "earnings",
        "subpackageA/pages/assetcenter/income-detail/income-detail": "income-detail", "subpackageA/pages/myproject/index": "my-projects",
        "subpackageB/pages/im/list/index": "im-list", "subpackageJourney/pages/promo/index": "journey-promo",
        "subpackageMember/appeal-mine/index": "appeal", "subpackageMember/complaint/index": "complaint",
        "subpackageMember/coupon-wallet/index": "coupon-wallet", "subpackageMember/invoice-titles/index": "invoice-titles",
        "subpackageMember/invoice/index": "invoice-list", "subpackageMember/market/gift/index": "market-gift",
        "subpackageMember/market/library/index": "market-library",
        "subpackageMember/market/pass-order/index": "market", "subpackageMember/market/passes/index": "market",
        "subpackageMember/mycanyu/mycanyu": "participation-list", "subpackageMember/myinvite/myinvite": "invite",
        "subpackageMember/order/order": "order-list", "subpackageMember/points-history/index": "points-history",
        "subpackageMember/signup/index": "ticket-wallet", "subpackageMember/tixianjilu/tixianjilu": "withdraw-history",
        "subpackageP3/pages/badge-wall/index/index": "p3-badge-wall", "subpackageP3/pages/growthcenter/index/index": "growth",
        "subpackageP3/pages/growthcenter/leaderboard/index": "leaderboard", "subpackageP3/pages/object-cards/index/index": "p3-object-cards",
        "subpackageP3/pages/stamp-album/index/index": "p3-stamp-album",
        "subpackageRoam/history/index": "roam-history", "subpackageRoam/my-teams/index": "my-teams",
        "subpackageRoam/nearby/index": "roam-nearby", "subpackageRoam/official-routes/index": "official-routes",
        "subpackageTools/anniversary/index": "tools-anniversary", "subpackageTools/exploration-export/index": "tools-export",
        "subpackageTools/exploration-goals/index": "tools-goals", "subpackageTools/monthly-recap/index": "tools-monthly-recap",
        // links-next-1224: the old sign-up records are 票夹.
        "subpackageMember/signupInfo/signupInfo": "ticket-wallet", "subpackageMember/signupInfo2/signupInfo2": "ticket-wallet",
    ]

    func testEveryPlainPageOpensItsNativePage() {
        for (path, page) in Self.plain {
            XCTAssertTrue(link(path).map { $0 == (page, [:]) } ?? false, path)
            XCTAssertTrue(tap(path) == (page, [:]), path)
        }
    }

    func testTabPagesSwitchTheTab() {
        for (path, page) in ["pages/roam/index": "roam", "pages/template/index": "template", "pages/talent/list/index": "clubs",
                             "pages/talent/list/index?tab=club": "clubs", "pages/member/index/index": "me"] {
            XCTAssertTrue(link(path).map { $0 == (page, [:]) } ?? false, path)
        }
    }

    func testTeamJoinCodeFormOpensTheNativeJoin() {
        XCTAssertTrue(link("pages/team/join/index?entry=code").map { $0 == ("team-join", [:]) } ?? false)
    }

    /// links-next-1224: a team code opens the join sheet over 我的队伍 with the code, only in the form of Core's
    /// join-code rule; any other form opens the page without it; a guest keeps the reviewed invitation sheet. The
    /// link never joins: the page only looks the invitation up. Made-up codes.
    func testTeamCodeOpensTheJoinSheetWithACodeOfCoresForm() throws {
        let signedIn = NotificationTapPage.Gates.all(true)
        let good: [(String, String)] = [("ab23cd", "AB23CD"), ("AB23CD", "AB23CD"), (" AB 23CD ", "AB23CD"),
                                        (String(repeating: "a", count: 22), String(repeating: "a", count: 22)),
                                        (String(repeating: "F", count: 32), String(repeating: "f", count: 32))]
        for (raw, code) in good {
            let request = try XCTUnwrap(NotificationTapPage.teamJoin(code: raw, gates: signedIn), raw)
            XCTAssertEqual(request.page, "team-join", raw)
            XCTAssertEqual(request.params, ["code": code], raw)
        }
        // Wrong form (a 1 or 0 in a six-letter code, too short, too long, a link): the join sheet, empty.
        for bad in ["AB1CD0", "ABC", "abc def ghi", String(repeating: "9", count: 40), "x://y", "AB23CD7"] {
            let request = try XCTUnwrap(NotificationTapPage.teamJoin(code: bad, gates: signedIn), bad)
            XCTAssertEqual(request.page, "team-join", bad)
            XCTAssertEqual(request.params, [:], bad)
        }
        // A guest: nil keeps the reviewed invitation sheet, which asks to sign in and keeps the code.
        var guest = signedIn
        guest.teams = false
        XCTAssertNil(NotificationTapPage.teamJoin(code: "AB23CD", gates: guest))
        // The manual 加入码 form of the mini-program link (no code in the link) opens the empty join sheet.
        XCTAssertTrue(link("pages/team/join/index?entry=code").map { $0 == ("team-join", [:]) } ?? false)
    }

    /// links-next-1224 (review's rule): a page closed in 1.0 opens its parent while its gate is shut, and itself (with
    /// what it reads) while the gate is open. No parent that is open: 首页.
    func testClosedPagesOpenTheirParent() {
        let shut = NotificationTapPage.Gates.all(false)
        let open = NotificationTapPage.Gates.all(true)
        // path, gate shut, gate open (made-up ids)
        let cases: [(String, (String, [String: String]), (String, [String: String]))] = [
            ("subpackageRoam/citystamp/index", ("roam", [:]), ("city-stamp", [:])),
            ("subpackageRoam/citystamp/index?kind=a&place=b", ("roam", [:]), ("city-stamp", [:])),
            ("subpackageP3/pages/stamp-camera/index/index", ("roam", [:]), ("p3-stamp-camera", [:])),
            ("subpackageRoam/citynode-code/index?poiId=41", ("roam", [:]), ("citynode-code", ["poiId": "41"])),
            ("subpackageRoam/citynode-code/index?poiId=41&name=x", ("roam", [:]), ("citynode-code", ["poiId": "41"])),
            ("subpackageRoam/citynode-code/index", ("roam", [:]), ("roam", [:])),
            ("subpackageMember/market/pass/index?id=41", ("market", [:]), ("market-pass", ["id": "41"])),
            ("subpackageMember/market/pass/index", ("market", [:]), ("market-pass", [:])),
            // An owner of a pass finds it on 通行证.
            ("subpackageMember/market/membership/index", ("market", [:]), ("market-membership", [:])),
            ("subpackagePass/reveal/index", ("market", [:]), ("pass-reveal", [:])),
            ("subpackageA/pages/video-bounty/index", ("home", [:]), ("home", [:])),
            ("subpackageA/pages/video-bounty/index?topicId=7&campaignKey=x", ("home", [:]), ("home", [:])),
            ("pages/play/circle/index", ("roam", [:]), ("roam", [:])),
            ("pages/play/circle/index?inviteCode=AB12cd", ("roam", [:]), ("roam", [:])),
            // Club money pages (closed in 1.0): that club by its id, else 我的俱乐部.
            ("pages/club/settlement/index?clubId=41", ("club-detail", ["id": "41"]), ("club-detail", ["id": "41"])),
            ("pages/club/settlement/index?id=41&personal=1", ("club-detail", ["id": "41"]), ("club-detail", ["id": "41"])),
            ("pages/club/settlement/index?mine=1", ("club-mine", [:]), ("club-mine", [:])),
            ("pages/club/payout-receiver/index?clubId=41", ("club-detail", ["id": "41"]), ("club-detail", ["id": "41"])),
            ("pages/club/payout-receiver/index?mine=1", ("club-mine", [:]), ("club-mine", [:])),
        ]
        for (path, closed, opened) in cases {
            XCTAssertTrue(tap(path, shut) == closed, "shut: " + path)
            XCTAssertTrue(tap(path, open) == opened, "open: " + path)
        }
        for bad in Self.badIDs {
            XCTAssertTrue(tap("subpackageRoam/citynode-code/index?poiId=\(bad)", open) == ("roam", [:]), bad)
            XCTAssertTrue(tap("pages/club/settlement/index?clubId=\(bad)", open) == ("club-mine", [:]), bad)
            XCTAssertTrue(tap("pages/club/payout-receiver/index?clubId=\(bad)", open) == ("club-mine", [:]), bad)
        }
        // One switch shut leaves the other pages alone.
        var stampOnly = open
        stampOnly.cityStamp = false
        XCTAssertTrue(tap("subpackageRoam/citystamp/index", stampOnly) == ("roam", [:]))
        XCTAssertTrue(tap("subpackageP3/pages/stamp-camera/index/index", stampOnly) == ("roam", [:]))
        XCTAssertTrue(tap("subpackageRoam/citynode-code/index?poiId=41", stampOnly) == ("citynode-code", ["poiId": "41"]))
        var codeOnly = open
        codeOnly.cityCode = false
        XCTAssertTrue(tap("subpackageRoam/citynode-code/index?poiId=41", codeOnly) == ("roam", [:]))
        XCTAssertTrue(tap("subpackageRoam/citystamp/index", codeOnly) == ("city-stamp", [:]))
        // Links to the pages closed in every 1.0 build, whatever the switches; iOS sells no passes (QA-218).
        for (path, page) in [("subpackageA/pages/video-bounty/index", "home"), ("pages/play/circle/index", "roam"),
                             ("subpackageMember/market/pass/index?id=p-1", "market"), ("subpackagePass/reveal/index", "market"),
                             ("subpackageMember/market/membership/index", "market")] {
            XCTAssertTrue(link(path).map { $0 == (page, [:]) } ?? false, path)
        }
        XCTAssertFalse(NotificationTapPage.Gates.current.passShop)
        // Every closed page has a parent, and that parent is not itself closed.
        XCTAssertEqual(Set(NotificationTapPage.closedInV1.keys), ["city-stamp", "p3-stamp-camera", "citynode-code", "market-pass", "market-membership", "pass-reveal", "video-bounty", "play-circle",
                                                                     "club-settlement", "club-payout"])
        for (page, closed) in NotificationTapPage.closedInV1 {
            XCTAssertFalse(closed.parent.isEmpty, page)
            XCTAssertNil(NotificationTapPage.closedInV1[closed.parent], page)
            if let fallback = closed.fallback { XCTAssertNil(NotificationTapPage.closedInV1[fallback], page) }
        }
        // An open page passes unchanged, params and all.
        let other = NotificationTapPage.gated(CheinOpenRequest(page: "roam-nearby", params: ["x": "1"]), gates: shut)
        XCTAssertEqual(other.page, "roam-nearby")
        XCTAssertEqual(other.params, ["x": "1"])
    }

    func testRowsWithAnIdOpenTheDetailAndOnlyDigits() {
        let rows: [(String, String, (String, [String: String]), (String, [String: String]))] = [
            ("subpackageMember/order/order", "detailId", ("order-detail", ["id": "41"]), ("order-list", [:])),
            ("subpackageMember/signup/index", "focusId", ("ticket-wallet", ["focusId": "41"]), ("ticket-wallet", [:])),
            ("pages/club/enroll/index", "clubId", ("club-enroll", ["clubId": "41"]), ("club-enroll", [:])),
            ("pages/club/enroll/index", "id", ("club-enroll", ["clubId": "41"]), ("club-enroll", [:])),
            ("pages/publish/activity/index", "id", ("my-projects", [:]), ("publish-activity", [:])),
            ("pages/play/poi-challenge/index", "poiId", ("poi-challenge", ["poiId": "41"]), ("roam-nearby", [:])),
            // links-next-1224: rows that opened an old screen (profile, order, participation) for a live player.
            ("pages/userinfo/userinfo", "userId", ("member-profile", ["id": "41"]), ("home", [:])),
            ("pages/userinfo/userinfo", "id", ("member-profile", ["id": "41"]), ("home", [:])),
            ("subpackageMember/orderinfo/orderinfo", "id", ("order-detail", ["id": "41"]), ("order-list", [:])),
            ("subpackageMember/mycanyuinfo/mycanyuinfo", "id", ("participation-detail", ["id": "41"]), ("participation-list", [:])),
        ]
        for (path, key, good, list) in rows {
            XCTAssertTrue(link("\(path)?\(key)=41").map { $0 == good } ?? false, "\(path) \(key)")
            XCTAssertTrue(tap("\(path)?\(key)=41") == good, "\(path) \(key)")
            XCTAssertTrue(tap(path) == list, path)
            for bad in Self.badIDs {
                // Core rejects a broken id key on a link; a tap opens the list, never a detail that says 找不到.
                XCTAssertTrue(tap("\(path)?\(key)=\(bad)") == list, "\(path) \(key)=\(bad)")
            }
        }
    }

    /// club-links-1224: the club office pages of the owner. Each path with its ids opens the native page with exactly
    /// these params; a missing id opens the fallback; letters (or any broken id) are refused. Made-up ids.
    func testClubOfficeLinksOpenTheNativePages() {
        // path, (with all ids), (without the second id), (without a club)
        let rows: [(String, String, (String, [String: String]), (String, [String: String]))] = [
            ("pages/club/edit/index", "", ("club-edit", ["clubId": "41"]), ("club-edit", ["clubId": "41"])),
            ("pages/club/badges/index", "", ("club-badges", ["clubId": "41"]), ("club-badges", ["clubId": "41"])),
            ("pages/club/customers/index", "", ("club-customers", ["clubId": "41"]), ("club-customers", ["clubId": "41"])),
            ("pages/club/customer-detail/index", "memberId",
             ("club-customer-detail", ["clubId": "41", "memberId": "52"]), ("club-customers", ["clubId": "41"])),
            ("pages/club/checkin-detail/index", "registrationId",
             ("club-checkin", ["clubId": "41", "registrationId": "52"]), ("club-detail", ["id": "41"])),
            ("pages/club/event-ops/index", "activityId",
             ("club-event-ops", ["clubId": "41", "activityId": "52"]), ("club-event-ops", ["clubId": "41"])),
        ]
        for (path, second, full, clubOnly) in rows {
            let more = second.isEmpty ? "" : "&\(second)=52"
            // `clubId`, and the older `id` the old screens read too (`clubQueryID`).
            for key in ["clubId", "id"] {
                XCTAssertTrue(tap("\(path)?\(key)=41\(more)") == full, "\(path) \(key)")
                if !second.isEmpty {
                    XCTAssertTrue(tap("\(path)?\(key)=41") == clubOnly, "\(path) \(key) without \(second)")
                    for bad in Self.badIDs {
                        XCTAssertTrue(tap("\(path)?\(key)=41&\(second)=\(bad)") == clubOnly, "\(path) \(second)=\(bad)")
                    }
                }
            }
            XCTAssertTrue(tap(path) == ("club-mine", [:]), path)
            if !second.isEmpty { XCTAssertTrue(tap("\(path)?\(second)=52") == ("club-mine", [:]), path) }
            for bad in Self.badIDs {
                XCTAssertTrue(tap("\(path)?clubId=\(bad)\(more)") == ("club-mine", [:]), "\(path) clubId=\(bad)")
            }
            // A link (Core's own rule first) opens the same page as the tap.
            XCTAssertTrue(link("\(path)?clubId=41\(more)").map { $0 == full } ?? false, "link " + path)
        }
        // Links Core accepts without the second id, or by the older `id`.
        XCTAssertTrue(link("pages/club/event-ops/index?clubId=41&topicId=3&recurrence=1").map { $0 == ("club-event-ops", ["clubId": "41"]) } ?? false)
        XCTAssertTrue(link("pages/club/event-ops/index?id=41&activityId=52").map { $0 == ("club-event-ops", ["clubId": "41", "activityId": "52"]) } ?? false)
        XCTAssertTrue(link("pages/club/badges/index?id=41").map { $0 == ("club-badges", ["clubId": "41"]) } ?? false)
        XCTAssertTrue(link("pages/club/edit/index").map { $0 == ("club-mine", [:]) } ?? false)
        // `topicId` of event-ops is not read: never a param.
        XCTAssertTrue(tap("pages/club/event-ops/index?clubId=41&topicId=3") == ("club-event-ops", ["clubId": "41"]))
    }

    /// group-code-link-1224: 团核销码 by its session, its theme, or both. Exactly these ids reach the page; a name is
    /// free text; a broken session keeps the theme; nothing usable opens 我的俱乐部. Made-up ids.
    func testGroupCodeLinksOpenTheNativePage() {
        let path = "pages/club/group-code/index"
        let cases: [(String, [String: String])] = [
            ("activityId=52", ["activityId": "52"]),
            ("topicId=41", ["topicId": "41"]),
            ("topicId=41&activityId=52", ["topicId": "41", "activityId": "52"]),
            ("activityId=52&activityName=x", ["activityId": "52"]),
            ("topicId=41&topicName=x", ["topicId": "41"]),
        ]
        for (query, params) in cases {
            XCTAssertTrue(link("\(path)?\(query)").map { $0 == ("club-group-code", params) } ?? false, query)
            XCTAssertTrue(tap("\(path)?\(query)") == ("club-group-code", params), query)
        }
        // Core refuses a link without an id; a tap opens the list.
        XCTAssertNil(link(path))
        XCTAssertTrue(tap(path) == ("club-mine", [:]))
        for bad in Self.badIDs {
            XCTAssertNil(link("\(path)?activityId=\(bad)"), bad)
            XCTAssertTrue(tap("\(path)?activityId=\(bad)") == ("club-mine", [:]), bad)
            XCTAssertTrue(tap("\(path)?topicId=\(bad)") == ("club-mine", [:]), bad)
            XCTAssertTrue(tap("\(path)?topicId=41&activityId=\(bad)") == ("club-group-code", ["topicId": "41"]), bad)
        }
    }

    /// club-links-1224: the club page by its id, for owner links too; without an id an owner link opens 我的俱乐部.
    func testClubDetailOwnerLinks() {
        for path in ["pages/club/detail/index?id=41&tab=manage", "pages/club/detail/index?id=41&owner=1"] {
            XCTAssertTrue(link(path).map { $0 == ("club-detail", ["id": "41"]) } ?? false, path)
            XCTAssertTrue(tap(path) == ("club-detail", ["id": "41"]), path)
        }
        for path in ["pages/club/detail/index?owner=1", "pages/club/detail/index?tab=manage", "pages/club/detail/index?owner=1&tab=manage"] {
            XCTAssertTrue(link(path).map { $0 == ("club-mine", [:]) } ?? false, path)
            XCTAssertTrue(tap(path) == ("club-mine", [:]), path)
        }
        // 扫码核销 opens the club too (QA-524); a bare detail link has nothing to open.
        XCTAssertTrue(link("pages/club/detail/index?id=41&scan=1").map { $0 == ("club-detail", ["id": "41"]) } ?? false)
        XCTAssertNil(link("pages/club/detail/index"))
        XCTAssertTrue(tap("pages/club/detail/index") == ("home", [:]))
        for bad in Self.badIDs {
            XCTAssertNil(NotificationTapPage.clubDetail(["id": bad, "owner": "1"]), bad)
            XCTAssertTrue(tap("pages/club/detail/index?id=\(bad)&owner=1") == ("home", [:]), bad)
        }
    }

    /// links-1226: before the saved sign-in is read a member page waits; a guest signs in first only for a page whose
    /// switch needs an account; public pages and a friend's shared footprint never wait.
    func testLinksWaitForTheAccount() throws {
        func step(_ path: String, _ query: [String: String] = [:], restored: Bool, signedIn: Bool = false) throws -> NativeSessionLinkWait.Step {
            let link = try XCTUnwrap(MiniProgramPageLink(path: path, query: query), path)
            return NativeSessionLinkWait.step(.miniProgramPage(link), restored: restored, signedIn: signedIn)
        }
        let member: [(String, [String: String])] = [
            ("subpackageRoam/session/index", ["id": "41"]), ("subpackageRoam/poi-detail/index", ["poiId": "41"]),
            ("pages/play/poi-challenge/index", ["poiId": "41"]), ("subpackageRoam/nearby/index", [:]),
            ("subpackageMember/order/order", [:]), ("subpackageMember/orderinfo/orderinfo", ["id": "41"])
        ]
        for (path, query) in member {
            XCTAssertEqual(try step(path, query, restored: false), .restore, path)
            XCTAssertEqual(try step(path, query, restored: true), .open, path)
            XCTAssertEqual(try step(path, query, restored: false, signedIn: true), .open, path)
        }
        for path in NativeSessionLinkWait.signInFirst {
            let query = path == "subpackageMember/report-detail/index" ? ["reportId": "41"] : [:]
            XCTAssertEqual(try step(path, query, restored: false), .restore, path)
            XCTAssertEqual(try step(path, query, restored: true), .signIn, path)
            XCTAssertEqual(try step(path, query, restored: true, signedIn: true), .open, path)
        }
        XCTAssertTrue(NativeSessionLinkWait.publicPages.isDisjoint(with: NativeSessionLinkWait.signInFirst))
        XCTAssertEqual(try step("subpackageRoam/session/index", ["shareToken": String(repeating: "a", count: 32)], restored: false), .open)
        XCTAssertEqual(try step("pages/activity/list/index", restored: false), .open)
        XCTAssertEqual(try step("pages/topic/index/index", ["id": "41", "ref": "abc"], restored: false), .open)
        let walk = try XCTUnwrap(NativeContentTarget(kind: .roamSession, id: 41))
        XCTAssertEqual(NativeSessionLinkWait.step(.content(walk), restored: false, signedIn: false), .restore)
        let topic = try XCTUnwrap(NativeContentTarget(kind: .topic, id: 41))
        XCTAssertEqual(NativeSessionLinkWait.step(.content(topic), restored: false, signedIn: false), .open)
    }

    /// links-1226: an order link by trade number opens the order the server names, else 我的订单. Made-up numbers.
    func testTradeNumberLinksOpenTheOrderOrTheList() throws {
        let path = "subpackageMember/orderinfo/orderinfo"
        func intent(_ query: [String: String]) throws -> NativeEntryIntent {
            .miniProgramPage(try XCTUnwrap(MiniProgramPageLink(path: path, query: query)))
        }
        XCTAssertEqual(OrderTradeNumberLink.number(try intent(["outTradeNo": "QA900001"])), "QA900001")
        XCTAssertNil(OrderTradeNumberLink.number(try intent(["id": "41", "outTradeNo": "QA900001"])))
        XCTAssertNil(OrderTradeNumberLink.number(try intent(["outTradeNo": "x"])))
        XCTAssertNil(OrderTradeNumberLink.number(try intent([:])))
        let order = OrderTradeNumberLink.request(kind: .registration, id: "41")
        XCTAssertEqual(order.page, "order-detail")
        XCTAssertEqual(order.params, ["id": "41"])
        let others: [(OrderCenterSummary.Kind, String)] = [(.clm, "41"), (.commerce, "41"), (.dep, "41"), (.registration, "07")]
        for (kind, id) in others {
            XCTAssertEqual(OrderTradeNumberLink.request(kind: kind, id: id).page, "order-list")
        }
        XCTAssertEqual(OrderTradeNumberLink.request(kind: nil, id: "").page, "order-list")
        let link = try intent(["outTradeNo": "QA900001"])
        XCTAssertEqual(NativeSessionLinkWait.step(link, restored: true, signedIn: false), .signIn)
        XCTAssertEqual(NativeSessionLinkWait.step(link, restored: false, signedIn: false), .restore)
        XCTAssertEqual(NativeSessionLinkWait.step(link, restored: true, signedIn: true), .open)
    }

    /// links-1226: a challenge link with a photo opens the place, one without a place the nearby map; the photo itself
    /// never becomes a param.
    func testChallengeLinksNeverOpenTheOldPlacePage() {
        let path = "pages/play/poi-challenge/index"
        for photo in ["p1", "https%3A%2F%2Fimg.example%2Fa.jpg"] {
            XCTAssertTrue(link("\(path)?poiId=41&photo=\(photo)").map { $0 == ("poi-detail", ["id": "41"]) } ?? false, photo)
            XCTAssertTrue(tap("\(path)?poiId=41&photo=\(photo)") == ("poi-detail", ["id": "41"]), photo)
            XCTAssertTrue(link("\(path)?photo=\(photo)").map { $0 == ("roam-nearby", [:]) } ?? false, photo)
        }
        XCTAssertTrue(link("\(path)?poiId=41&photo=").map { $0 == ("poi-challenge", ["poiId": "41"]) } ?? false)
    }

    /// links-1226: a finished walk opens the native record, named as its page reads it; a broken number opens 漫游记录.
    /// A friend's shared footprint has no native page and keeps the reviewed screen. Made-up numbers.
    func testWalkLinksOpenTheNativeRecord() throws {
        let path = "subpackageRoam/session/index"
        for (query, record) in [("id=41", "server:41"), ("sessionId=41", "server:41"), ("sessionId=41&id=7", "server:41"),
                                ("ts=1797732720000", "1797732720000")] {
            XCTAssertTrue(link("\(path)?\(query)").map { $0 == ("roam-record", ["ts": record]) } ?? false, query)
            XCTAssertTrue(tap("\(path)?\(query)") == ("roam-record", ["ts": record]), query)
        }
        XCTAssertTrue(link(path).map { $0 == ("roam-history", [:]) } ?? false)
        for bad in Self.badIDs {
            for key in ["id", "sessionId", "ts"] {
                XCTAssertTrue(tap("\(path)?\(key)=\(bad)") == ("roam-history", [:]), "\(key)=\(bad)")
            }
        }
        let target = try XCTUnwrap(NativeContentTarget(kind: .roamSession, id: 41))
        let request = try XCTUnwrap(NativeSessionLinkPage.request(target))
        XCTAssertEqual(request.page, "roam-record")
        XCTAssertEqual(request.params, ["ts": "server:41"])
        let shared = try XCTUnwrap(MiniProgramPageLink(path: path, query: ["shareToken": String(repeating: "a", count: 32)]))
        XCTAssertNil(NativeSessionLinkPage.request(shared))
    }

    /// QA-1226: these links still opened old club and publishing screens. The native page takes each of them now.
    func testOldClubAndPublishingLinksOpenTheNativePages() {
        let cases: [(String, String, [String: String])] = [
            ("pages/club/governance/index?clubId=41", "club-detail", ["id": "41"]),
            ("pages/club/governance/index", "club-mine", [:]),
            ("pages/publish/fabu/index", "publish-topic", [:]),
            ("pages/publish/fabu/index?mode=1", "publish-topic", [:]),
            ("pages/publish/fabu/index?id=41", "my-projects", [:]),
            // A member template's number is not a library template's.
            ("pages/templatedetail/templatedetail?id=41&scope=my", "my-projects", [:]),
            // QA-527: the old theme page's director board never loaded.
            ("pages/club/topic-detail/index?topicId=3&clubId=7", "club-topic-detail", ["topicId": "3"]),
            ("pages/club/topic-detail/index?id=3", "club-topic-detail", ["topicId": "3"]),
            ("pages/club/topic-detail/index?clubId=7", "club-detail", ["id": "7"]),
            ("pages/club/topic-detail/index", "club-mine", [:]),
            // QA-528: the old template page was blank.
            ("pages/publish/temp/index", "template-editor", [:]),
            ("pages/publish/temp/index?from=fabu", "template-editor", [:]),
            ("pages/publish/temp/index?scope=my", "template-editor", [:]),
            ("pages/publish/temp/index?id=41", "my-projects", [:]),
            ("pages/publish/temp/index?id=41&scope=my", "my-projects", [:]),
        ]
        for (path, page, params) in cases {
            XCTAssertTrue(link(path).map { $0 == (page, params) } ?? false, path)
            XCTAssertTrue(tap(path) == (page, params), path)
        }
        // About one member, or the merchant side: the reviewed screen stays.
        XCTAssertNil(link("pages/club/governance/index?clubId=41&targetId=7"))
        XCTAssertNil(link("pages/publish/fabu/index?scope=MERCHANT"))
        XCTAssertNil(link("pages/publish/temp/index?scope=MERCHANT"))
    }

    /// The server's pass order numbers start with letters (`PPO…`): Core's rule decides, not the digits rule.
    func testPassOrderLinkTakesTheServersOrderNumber() {
        let path = "subpackageMember/market/pass-order/index"
        for number in ["PPO20261224A1", "41"] {
            XCTAssertTrue(link("\(path)?orderNo=\(number)").map { $0 == ("market-pass-order", ["orderNo": number]) } ?? false, number)
            XCTAssertTrue(tap("\(path)?orderNo=\(number)") == ("market-pass-order", ["orderNo": number]), number)
        }
        XCTAssertTrue(tap(path) == ("market", [:]))
        for bad in ["..%2Fx", "a%20b", String(repeating: "9", count: 65)] {
            XCTAssertTrue(tap("\(path)?orderNo=\(bad)") == ("market", [:]), bad)
        }
    }

    func testReviewedOnlyKeysKeepTheSheetForALinkAndHomeForATap() {
        for path in ["subpackageMember/market/gift/index?token=abcdef", "pages/publish/activity/index?scope=MERCHANT",
                     "pages/userinfo/userinfo?userId=41&scope=MERCHANT", "pages/userinfo/userinfo?userId=41&preview=1",
                     "pages/publish/template-intro/index?scope=MERCHANT"] {
            XCTAssertNil(link(path), path)
            XCTAssertTrue(tap(path) == ("home", [:]), path)
        }
        // A token never becomes a param; `mode` alone opens the gift page empty.
        XCTAssertTrue(link("subpackageMember/market/gift/index?mode=send").map { $0 == ("market-gift", [:]) } ?? false)
    }

    /// links-1226c: a member link opens the tab it names (MP utils/merchant-home-link.js: a shop's card is `tab=about`).
    /// The first tab needs no word; an unknown word is left out (a link with one is refused by Core).
    func testAMemberLinkOpensItsTab() {
        let path = "pages/userinfo/userinfo"
        for key in ["userId", "id"] {
            for tab in ["about", "achievements"] {
                let expected = ("member-profile", ["id": "41", "tab": tab])
                XCTAssertTrue(link("\(path)?\(key)=41&tab=\(tab)").map { $0 == expected } ?? false, tab)
                XCTAssertTrue(tap("\(path)?\(key)=41&tab=\(tab)") == expected, tab)
            }
            for tab in ["posts", "projects", "", "x", "About"] {
                XCTAssertTrue(tap("\(path)?\(key)=41&tab=\(tab)") == ("member-profile", ["id": "41"]), tab)
            }
        }
        XCTAssertNil(link("\(path)?userId=41&tab=x"))
        // Without a member there is no page for the tab.
        XCTAssertTrue(tap("\(path)?tab=about") == ("home", [:]))
        XCTAssertTrue(tap("\(path)?userId=abc&tab=about") == ("home", [:]))
        // The code of a shop (`sh.<member>`), as a link to 首页.
        let scene = NativeNavigationContract.homeScene(["scene": "sh.41"])
        let shop = scene.flatMap { NativeSessionLinkPage.request($0) }
        XCTAssertEqual(shop?.page, "member-profile")
        XCTAssertEqual(shop?.params, ["id": "41", "tab": "about"])
    }

    /// links-1226c: a tap on a place path opens the place by its node. Made-up ids.
    func testAPlaceTapOpensThePlace() {
        let path = "subpackageRoam/poi-detail/index"
        XCTAssertTrue(tap("\(path)?poiId=41") == ("poi-detail", ["id": "41"]))
        XCTAssertTrue(tap("\(path)?id=41") == ("poi-detail", ["id": "41"]))
        XCTAssertTrue(tap("\(path)?poiId=41&merchantId=7") == ("poi-detail", ["id": "41"]))
        XCTAssertTrue(tap(path) == ("home", [:]))
        for bad in Self.badIDs {
            XCTAssertTrue(tap("\(path)?poiId=\(bad)") == ("home", [:]), bad)
        }
    }

    /// links-1226c: a shop's place is shared by `merchantId`, which Core refuses: the link opens the place all the same,
    /// after the saved sign-in is read. Any other link goes on to the session.
    func testASharedShopPlaceOpensThePlace() throws {
        let origins: Set<String> = ["https://www.example.com"]
        let path = "subpackageRoam/poi-detail/index"
        func shared(_ text: String) -> QuestOutsidePage? {
            URL(string: text).flatMap { NativeSessionLinkPage.sharedPage($0, origins: origins) }
        }
        for start in ["chein://mp/", "https://www.example.com/", "https://www.example.com/app/", "https://www.example.com/app/mp/"] {
            let page = try XCTUnwrap(shared("\(start)\(path)?merchantId=7"), start)
            XCTAssertEqual(page.request.page, "poi-detail", start)
            XCTAssertEqual(page.request.params, ["merchantId": "7"], start)
            XCTAssertEqual(page.path, path, start)
            XCTAssertEqual(NativeSessionLinkWait.step(page, restored: false, signedIn: false), .restore, start)
            XCTAssertEqual(NativeSessionLinkWait.step(page, restored: true, signedIn: false), .open, start)
        }
        XCTAssertNotNil(shared("https://www.example.com/\(path)?merchantId=7&from=singlemessage&isappinstalled=0"))
        for other in ["chein://mp/\(path)?poiId=41", "chein://mp/\(path)?merchantId=07", "chein://mp/\(path)?merchantId=7&poiId=41",
                      "chein://mp/\(path)", "chein://mp/pages/activity/list/index?merchantId=7", "chein://page/\(path)?merchantId=7",
                      "http://www.example.com/\(path)?merchantId=7", "https://example.org/\(path)?merchantId=7",
                      "https://user@www.example.com/\(path)?merchantId=7", "https://www.example.com/app/mp/app/\(path)?merchantId=7"] {
            XCTAssertNil(shared(other), other)
        }
    }

    /// links-1226c: a guide article, 我的举报 and 圣诞寻树 open from a tap as from a link; a share of one Christmas city,
    /// which Core refuses, opens that city, an unknown one the city list. Made-up ids.
    func testPagesWithTheirOwnLinkRuleOpenFromATapToo() throws {
        let cases: [(String, (String, [String: String]))] = [
            ("subpackageA/pages/infomation/infomation", ("info-guide", [:])),
            ("subpackageA/pages/infomationdetail/infomationdetail?id=41", ("info-detail", ["id": "41"])),
            ("subpackageMember/report-mine/index", ("report-list", [:])),
            ("subpackageJourney/pages/xmas/index", ("journey-xmas", [:])),
        ]
        for (path, expected) in cases {
            XCTAssertTrue(link(path).map { $0 == expected } ?? false, path)
            XCTAssertTrue(tap(path) == expected, path)
        }
        XCTAssertTrue(tap("subpackageA/pages/infomationdetail/infomationdetail?id=abc") == ("info-guide", [:]))
        let city = "subpackageJourney/pages/xmas/city/index"
        XCTAssertNil(link("\(city)?city=sh"))
        XCTAssertTrue(tap("\(city)?city=sh") == ("journey-xmas-city", ["city": "sh"]))
        XCTAssertTrue(tap(city) == ("journey-xmas", [:]))
        for (value, expected) in [("sh", "journey-xmas-city"), ("x", "journey-xmas"), ("", "journey-xmas")] {
            let url = try XCTUnwrap(URL(string: "chein://mp/\(city)?city=\(value)"))
            let page = try XCTUnwrap(NativeSessionLinkPage.sharedPage(url, origins: []), value)
            XCTAssertEqual(page.request.page, expected, value)
            XCTAssertEqual(page.request.params, expected == "journey-xmas" ? [:] : ["city": value], value)
            XCTAssertEqual(NativeSessionLinkWait.step(page, restored: false, signedIn: false), .open, value)
        }
    }

    /// links-1226c: a shop code that starts the app waits for the saved sign-in, as a link to the member's page does (the
    /// page reads once). A guest then opens it; a code with only the shop's number names no member. Made-up ids.
    func testAShopCodeWaitsLikeAMemberLink() throws {
        let owner = try XCTUnwrap(PublicMerchantOwnerID(41))
        let shop = NativeEntryIntent.publicMerchant(.ownerMemberID(owner))
        let page = try XCTUnwrap(MiniProgramPageLink(path: "pages/userinfo/userinfo", query: ["userId": "41", "tab": "about"]))
        for (restored, signedIn) in [(false, false), (true, false), (false, true)] {
            XCTAssertEqual(NativeSessionLinkWait.step(shop, restored: restored, signedIn: signedIn),
                           NativeSessionLinkWait.step(.miniProgramPage(page), restored: restored, signedIn: signedIn))
        }
        XCTAssertEqual(NativeSessionLinkWait.step(shop, restored: false, signedIn: false), .restore)
        let row = try XCTUnwrap(PublicMerchantRowID(7))
        XCTAssertEqual(NativeSessionLinkWait.step(.publicMerchant(.legacyMerchantRowID(row)), restored: false, signedIn: false), .open)
    }

    /// links-1226c: the card of 邀请好友 (`pages/index/index?inviter=`, MP myinvite.js) opens 首页 at once, signed in or
    /// not; a door code keeps the door sheet, which records the scan. Made-up ids.
    func testAnInvitationCardOpensHome() throws {
        for query in [["inviter": "41"], ["id": "41"]] {
            let door = try XCTUnwrap(NativeNavigationContract.homeReferral(query))
            let request = NativeSessionLinkPage.request(NativeEntryIntent.door(door))
            XCTAssertEqual(request?.page, "home")
            XCTAssertEqual(request?.params, [:])
            XCTAssertEqual(NativeSessionLinkWait.step(.door(door), restored: false, signedIn: false), .open)
        }
        XCTAssertEqual(NativeSessionLinkPage.request(NativeEntryIntent.door(DoorIntent(scene: "x", inviter: nil)))?.page, "home")
        let code = String(repeating: "a", count: 32)
        XCTAssertNil(NativeSessionLinkPage.request(NativeEntryIntent.door(DoorIntent(scene: code, inviter: nil))))
        XCTAssertNil(NativeSessionLinkPage.request(NativeEntryIntent.door(DoorIntent(scene: code, inviter: "41"))))
    }

    /// links-1226c: the general post card (MP square-share.js) names the 帖文 tab of 发现, the other tab is 俱乐部.
    func testTheDiscoverLinkOpensTheTabItNames() {
        let path = "pages/talent/list/index"
        XCTAssertTrue(link("\(path)?tab=feed").map { $0 == ("post-feed", [:]) } ?? false)
        XCTAssertTrue(tap("\(path)?tab=feed") == ("post-feed", [:]))
        for rest in ["", "?tab=club"] {
            XCTAssertTrue(link(path + rest).map { $0 == ("clubs", [:]) } ?? false, rest)
            XCTAssertTrue(tap(path + rest) == ("clubs", [:]), rest)
        }
        XCTAssertNil(link("\(path)?tab=x"))
        XCTAssertTrue(tap("\(path)?tab=x") == ("clubs", [:]))
    }

    /// links-next-1224: a profile link to the first tab drops the word; a payment number has
    /// no by-number read and opens 我的订单, never a param.
    func testProfileAndOrderLinksKeepOnlyTheirId() {
        XCTAssertTrue(link("pages/userinfo/userinfo?userId=41&tab=posts").map { $0 == ("member-profile", ["id": "41"]) } ?? false)
        XCTAssertTrue(link("pages/userinfo/userinfo?id=41&topicId=7&chapterId=8").map { $0 == ("member-profile", ["id": "41"]) } ?? false)
        XCTAssertTrue(tap("subpackageMember/orderinfo/orderinfo?outTradeNo=QA900001") == ("order-list", [:]))
        // QA-392: the post list opens the approved feed. Core accepts no key for it, so a link with an id is refused
        // and a tap ignores it; a post opens by its detail link.
        XCTAssertTrue(link("pages/square/list/index").map { $0 == ("post-feed", [:]) } ?? false)
        XCTAssertNil(link("pages/square/list/index?id=41"))
        XCTAssertTrue(tap("pages/square/list/index?id=41") == ("post-feed", [:]))
        XCTAssertTrue(tap("pages/square/detail/index?id=41") == ("post-detail", ["id": "41"]))
    }

    /// links-1226c: an agreement link opens the document it names (MP utils/agreement-docs.js), any other the service one.
    func testAnAgreementLinkOpensItsDocument() {
        let path = "pages/agreement/index"
        for type in ["cancellation_notice", "deregister"] {
            XCTAssertTrue(link("\(path)?type=\(type)").map { $0 == ("legal", ["type": "deregister"]) } ?? false, type)
            XCTAssertTrue(tap("\(path)?type=\(type)") == ("legal", ["type": "deregister"]), type)
        }
        for type in ["", "user_agreement", "service", "x"] {
            XCTAssertTrue(link("\(path)?type=\(type)").map { $0 == ("legal", [:]) } ?? false, type)
            XCTAssertTrue(tap("\(path)?type=\(type)") == ("legal", [:]), type)
        }
    }

    func testFreeTextNeverBecomesAParam() {
        for path in ["pages/search2/index?keyword=%E5%A4%96%E6%BB%A9", "pages/searchmap/index?params=x",
                     "subpackageRoam/citystamp/index?kind=a&place=b", "pages/agreement/index?type=user",
                     "subpackageMember/market/library/index?kind=x"] {
            XCTAssertTrue(link(path).map { $0.1.isEmpty } ?? false, path)
        }
    }

    func testPlayLinksOpenThePlayNotTheOldPage() {
        let cases: [(String, (String, [String: String]))] = [
            ("pages/play/index?activityId=8", ("play-session", ["activityId": "8"])),
            ("pages/play/index?topicId=7", ("play-session", ["topicId": "7"])),
            ("pages/play/index?activityId=8&topicId=7", ("play-session", ["activityId": "8"])),
            ("pages/play/index?topicId=7&inviteCode=AB12cd", ("play-session", ["topicId": "7", "inviteCode": "AB12cd"])),
            ("pages/play/index?topicId=7&topicName=%E5%A4%96%E6%BB%A9", ("play-session", ["topicId": "7"])),
            ("pages/play/index?registrationId=9", ("participation-detail", ["id": "9"])),
            ("pages/play/index?regId=9", ("participation-detail", ["id": "9"])),
            ("pages/play/index?inviteCode=AB12cd", ("home", [:])),
            ("pages/play/index", ("home", [:])),
            ("pages/play/circle/index?topicId=7", ("play-session", ["topicId": "7"])),
            ("pages/play/circle/index?topicId=7&inviteCode=AB12cd&registrationId=9", ("play-session", ["topicId": "7", "inviteCode": "AB12cd"])),
            // links-next-1224: without a topic the circle page is closed; its parent is 漫游.
            ("pages/play/circle/index?topicId=abc", ("roam", [:])),
        ]
        for (path, expected) in cases {
            XCTAssertTrue(link(path).map { $0 == expected } ?? false, path)
            XCTAssertTrue(tap(path) == expected, path)
        }
        for bad in Self.badIDs {
            XCTAssertTrue(tap("pages/play/index?topicId=\(bad)") == ("home", [:]), bad)
            XCTAssertTrue(tap("pages/play/index?registrationId=\(bad)") == ("home", [:]), bad)
            XCTAssertTrue(tap("pages/play/circle/index?topicId=\(bad)") == ("roam", [:]), bad)
        }
    }

    /// games-1226: the 同行 invitation goes along only with its topic and in the form of Core's `PlayCircleLegacyLink`;
    /// play-session reads it. Made-up codes.
    func testPlayInviteGoesAlongOnlyWithItsTopic() {
        XCTAssertTrue(NotificationTapPage.playSessionReadsInvite)
        XCTAssertEqual(NotificationTapPage.playInvite(["topicId": "7", "inviteCode": "AB12-cd_9"]), "AB12-cd_9")
        XCTAssertEqual(NotificationTapPage.playInvite(["topicId": "7", "inviteCode": String(repeating: "a", count: 64)]),
                       String(repeating: "a", count: 64))
        // Never without its topic.
        XCTAssertNil(NotificationTapPage.playInvite(["inviteCode": "AB12cd"]))
        XCTAssertNil(NotificationTapPage.playInvite(["activityId": "8", "inviteCode": "AB12cd"]))
        XCTAssertNil(NotificationTapPage.playInvite(["topicId": "07", "inviteCode": "AB12cd"]))
        XCTAssertNil(NotificationTapPage.playInvite(["topicId": "7"]))
        for bad in ["", "a b", "x/y", "a.b", String(repeating: "a", count: 65), "邀请"] {
            XCTAssertNil(NotificationTapPage.playInvite(["topicId": "7", "inviteCode": bad]), bad)
        }
        // Handed over with the topic; an activity never takes the code, and a broken one is left out.
        for path in ["pages/play/index?topicId=7&inviteCode=AB12cd", "pages/play/circle/index?topicId=7&inviteCode=AB12cd"] {
            XCTAssertTrue(link(path).map { $0 == ("play-session", ["topicId": "7", "inviteCode": "AB12cd"]) } ?? false, path)
            XCTAssertTrue(tap(path) == ("play-session", ["topicId": "7", "inviteCode": "AB12cd"]), path)
        }
        XCTAssertTrue(tap("pages/play/index?topicId=7&inviteCode=a.b") == ("play-session", ["topicId": "7"]))
        XCTAssertTrue(tap("pages/play/index?activityId=8&topicId=7&inviteCode=AB12cd") == ("play-session", ["activityId": "8"]))
    }

    func testSpecialRulesStayAndASharersRefNeverKeepsTheOldPage() {
        XCTAssertTrue(link("pages/play/poi-challenge/index?poiId=41").map { $0 == ("poi-challenge", ["poiId": "41"]) } ?? false)
        XCTAssertTrue(link("subpackageMember/report-mine/index").map { $0 == ("report-list", [:]) } ?? false)
        // links-1226: `ref` is recorded when the link arrives (`IncomingShareCaptureStore`), never by a screen.
        XCTAssertTrue(link("pages/activity/detail/index?id=12&ref=abc").map { $0 == ("activity-detail", ["id": "12"]) } ?? false)
    }

    /// links-1226: links that still opened an old screen although a native page shows the same. Made-up ids.
    func testLinksWithANativePageNeverOpenTheOldScreen() {
        let cases: [(String, (String, [String: String]))] = [
            ("pages/activity/detail/index?id=41", ("activity-detail", ["id": "41"])),
            ("pages/topic/index/index?id=41", ("topic-detail", ["id": "41"])),
            ("pages/topic/index/index?id=41&ref=abc&via=session", ("topic-detail", ["id": "41"])),
            ("pages/topic/catalog/index?id=41", ("topic-detail", ["id": "41"])),
            ("pages/topic/catalog/index", ("home", [:])),
            ("pages/square/detail/index?id=41", ("post-detail", ["id": "41"])),
            ("pages/templatedetail/templatedetail?id=41&readonly=1&tab=x", ("template-detail", ["id": "41"])),
            ("pages/templatedetail/topic-detail/index?id=41", ("topic-template-detail", ["id": "41"])),
            ("pages/templatedetail/topic-preview/index?id=41&readonly=1", ("topic-template-detail", ["id": "41"])),
            ("pages/templatedetail/topic-preview/index", ("template", [:])),
            ("pages/templatedetail2/templatedetail2", ("template", [:])),
            ("pages/search2/result/index?keyword=x&categoryId=3", ("search", [:])),
            ("pages/talent/search/index", ("search", [:])),
            ("pages/team/detail/index", ("my-teams", [:])),
            ("pages/team/detail/index?teamId=41", ("team-detail", ["teamId": "41"])),
            ("pages/addressinfo/addressinfo?id=41", ("address-edit", ["id": "41"])),
            ("pages/addressinfo/addressinfo", ("address-edit", [:])),
            ("pages/club/roles/index?clubId=41", ("club-roles", ["clubId": "41"])),
            ("pages/club/notify/index?clubId=41&activityId=52", ("club-notify", ["clubId": "41", "activityId": "52"])),
            ("pages/club/notify/index?clubId=41&silent=1", ("club-notify", ["clubId": "41"])),
            ("pages/club/join-requests/index?clubId=41", ("club-join-requests", ["clubId": "41"])),
            ("subpackageMember/coupon-qr/index?historyId=41", ("coupon-wallet", [:])),
            ("subpackageMember/invoice-apply/index", ("invoice-apply", [:])),
            ("subpackageMember/invoice-detail/index?id=41", ("invoice-detail", ["id": "41"])),
            ("subpackageMember/invoice-detail/index", ("invoice-list", [:])),
            ("subpackageMember/invoice/index?id=41", ("invoice-detail", ["id": "41"])),
            ("subpackageMember/invoice-title-edit/index", ("invoice-title-edit", [:])),
            ("subpackageMember/report-detail/index?reportId=41", ("report-detail", ["param": "41"])),
            ("subpackageMember/character/index?topicId=41", ("character", ["param": "41"])),
            ("subpackageMember/tixian/tixian", ("withdraw-apply", [:])),
            ("subpackageP3/pages/badge-3d/index", ("p3-badge-wall", [:])),
            ("subpackageRoam/official-route/index?id=41", ("official-route", ["id": "41"])),
            ("subpackageRoam/official-route/index", ("official-routes", [:])),
            ("pages/playkit/index/index", ("home", [:])), ("pages/publishkit/index/index", ("home", [:])),
            ("pages/crop/index", ("profile-edit", [:])),
        ]
        for (path, expected) in cases {
            XCTAssertTrue(link(path).map { $0 == expected } ?? false, path)
            XCTAssertTrue(tap(path) == expected, path)
        }
        // The settle card a player shares opens the event or the theme for everybody, never the own run.
        let settle = "subpackageJourney/pages/settle/index"
        XCTAssertTrue(link("\(settle)?activityId=8&topicId=7&pub=1&ref=abc").map { $0 == ("activity-detail", ["id": "8"]) } ?? false)
        XCTAssertTrue(link("\(settle)?topicId=7&pub=1").map { $0 == ("topic-detail", ["id": "7"]) } ?? false)
        XCTAssertNil(link("\(settle)?topicId=7&runId=9"))
        // A club's ticket card opens the native theme (waysin-1226), unless its source is one the server would refuse.
        XCTAssertTrue(link("pages/topic/index/index?id=41&sourceClubId=7").map { $0 == ("topic-detail", ["id": "41"]) } ?? false)
        // What the native page cannot take keeps the reviewed screen: such a card, the roles of one session.
        for path in ["pages/topic/index/index?id=41&sourceClubId=7&via=session", "pages/club/roles/index?clubId=41&activityId=52"] {
            XCTAssertNil(link(path), path)
        }
    }

    func testScanAsksTheTableFirst() throws {
        let target = try XCTUnwrap(NativeContentTarget(kind: .post, id: 6))
        XCTAssertEqual(NativeSessionLinkPage.request(NativeEntryIntent.content(target))?.page, "post-detail")
        let page = try XCTUnwrap(MiniProgramPageLink(path: "subpackageRoam/nearby/index", query: [:]))
        XCTAssertEqual(NativeSessionLinkPage.request(NativeEntryIntent.miniProgramPage(page))?.page, "roam-nearby")
        XCTAssertNil(NativeSessionLinkPage.request(NativeEntryIntent.routeError(.unsupported)))
        // links-next-1224: a city-node code opens the native place page with its id (both scans ask this).
        let place = try XCTUnwrap(NativeContentTarget(kind: .poi, id: 41))
        let request = try XCTUnwrap(NativeSessionLinkPage.request(NativeEntryIntent.content(place)))
        XCTAssertEqual(request.page, "poi-detail")
        XCTAssertEqual(request.params, ["id": "41"])
    }

    /// A page opened from outside closes the sheets above the shell (or above the top full-screen play), so it is never
    /// hidden by one. A sheet that must not be swiped away and an alert stay, and the page waits under them.
    func testAnOutsidePageClosesOnlySheetsThatMayClose() {
        typealias Layer = NativeSessionLinkSheets.Layer
        let sheet = Layer(cover: false, locked: false), busy = Layer(cover: false, locked: true)
        let play = Layer(cover: true, locked: false)
        XCTAssertFalse(NativeSessionLinkSheets.closes([]))
        XCTAssertTrue(NativeSessionLinkSheets.closes([sheet]))
        XCTAssertTrue(NativeSessionLinkSheets.closes([sheet, sheet]))
        XCTAssertFalse(NativeSessionLinkSheets.closes([sheet, busy]))
        XCTAssertFalse(NativeSessionLinkSheets.closes([busy, sheet]))
        XCTAssertFalse(NativeSessionLinkSheets.closes([play]))
        XCTAssertTrue(NativeSessionLinkSheets.closes([busy, play, sheet]))
    }
}
