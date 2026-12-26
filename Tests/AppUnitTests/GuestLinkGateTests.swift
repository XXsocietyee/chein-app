import XCTest
import CheinRoute
@testable import Questify

/// qa-1222 guest links and sign-in gates (QA-310 … QA-314, QA-226, QA-227).
@MainActor final class GuestLinkGateTests: XCTestCase {
    // MARK: QA-310

    private func clubRequest(_ raw: String) -> CheinOpenRequest? {
        let url = try! XCTUnwrap(URL(string: raw))
        if let link = MiniProgramPageLink(cheinURL: url) { return NativeSessionLinkPage.request(link) }
        guard case .entry(.content(let target))? = AppUniversalLinkRouter.cheinContent(url) else { return nil }
        return NativeSessionLinkPage.request(target)
    }

    func testBothClubLinksOpenTheSameNativeClubPage() throws {
        let short = try XCTUnwrap(clubRequest("chein://club/7006"))
        let mp = try XCTUnwrap(clubRequest("chein://mp/pages/club/detail/index?id=7006"))
        XCTAssertEqual(short.page, "club-detail")
        XCTAssertEqual(mp.page, short.page)
        XCTAssertEqual(mp.params, ["id": "7006"])
        XCTAssertEqual(mp.params, short.params)
    }

    func testClubLinkTabAndPostIdOpenTheSamePageOnItsDefaultTab() throws {
        // The native club page reads only `id`; `tab` / `postId` are listed as unsupported, not forwarded.
        let request = try XCTUnwrap(clubRequest("chein://mp/pages/club/detail/index?id=7006&tab=posts&postId=12"))
        XCTAssertEqual(request.page, "club-detail")
        XCTAssertEqual(request.params, ["id": "7006"])
        XCTAssertTrue(NativeSessionLinkPage.clubDetailUnsupportedKeys.isSuperset(of: ["tab", "postId"]))
    }

    /// QA-524: 扫码核销 links open the native club page too; the old one's scanner never started.
    func testClubScanLinksOpenTheNativePage() throws {
        let scan = try XCTUnwrap(clubRequest("chein://mp/pages/club/detail/index?id=7006&scan=1"))
        XCTAssertEqual(scan.page, "club-detail")
        XCTAssertEqual(scan.params, ["id": "7006"])
        for raw in ["chein://mp/pages/club/detail/index?id=7006&scope=club", "chein://mp/pages/club/detail/index"] {
            guard let link = MiniProgramPageLink(cheinURL: try XCTUnwrap(URL(string: raw))) else { continue }
            XCTAssertEqual(NativeSessionLinkPage.request(link)?.page, raw.contains("id=") ? "club-detail" : nil, raw)
        }
    }

    /// club-links-1224: an owner link opens the club page (its role from the server decides what it shows), or
    /// 我的俱乐部 without an id. The link grants nothing.
    func testClubOwnerLinksOpenTheNativePages() throws {
        let owned = try XCTUnwrap(clubRequest("chein://mp/pages/club/detail/index?id=7006&owner=1&tab=manage"))
        XCTAssertEqual(owned.page, "club-detail")
        XCTAssertEqual(owned.params, ["id": "7006"])
        let mine = try XCTUnwrap(clubRequest("chein://mp/pages/club/detail/index?owner=1"))
        XCTAssertEqual(mine.page, "club-mine")
        XCTAssertEqual(mine.params, [:])
        let manage = try XCTUnwrap(clubRequest("chein://mp/pages/club/detail/index?tab=manage"))
        XCTAssertEqual(manage.page, "club-mine")
        XCTAssertNil(clubRequest("chein://mp/pages/club/detail/index?tab=overview"))
    }

    func testOtherMiniProgramPagesAreNotRoutedAsClubs() throws {
        // links-1226: a club notice opens its own native page, not the club.
        let link = try XCTUnwrap(MiniProgramPageLink(cheinURL: try XCTUnwrap(URL(string: "chein://mp/pages/club/notify/index?clubId=7006"))))
        XCTAssertEqual(NativeSessionLinkPage.request(link)?.page, "club-notify")
    }

    // MARK: QA-312

    /// The links QA saw with a dead 请登录后继续 sheet; each still resolves to a page that a guest cannot open.
    private static let gatedLinks = [
        "chein://mp/pages/publish/activity/index", "chein://mp/pages/publish/topicadd/topicadd",
        "chein://mp/pages/club/notify/index?clubId=7006", "chein://mp/pages/club/create/index",
        "chein://mp/subpackageMember/invoice/index", "chein://mp/subpackageMember/invoice-detail/index?id=1",
        "chein://mp/subpackageMember/invoice-titles/index",
    ]

    func testEveryAccountLinkIsStillGatedWhenSignedOut() throws {
        for raw in Self.gatedLinks {
            let link = try XCTUnwrap(MiniProgramPageLink(cheinURL: try XCTUnwrap(URL(string: raw))), raw)
            guard case .screen(let page, _)? = MPParityRoute(link: link) else { return XCTFail("not a reviewed page: \(raw)") }
            XCTAssertTrue(MPReviewedPageScreen.showsGuestGate(page: page, signedIn: false), raw)
            XCTAssertFalse(MPReviewedPageScreen.showsGuestGate(page: page, signedIn: true), raw)
        }
    }

    /// 我的 and 消息 keep their own signed-out states (QA-215 / MP im/list); they still parse to their reviewed pages.
    func testMineAndMessagesLinksStillReachTheirOwnSignedOutStates() throws {
        for raw in ["chein://mp/pages/member/index/index", "chein://mp/subpackageB/pages/im/list/index"] {
            let link = try XCTUnwrap(MiniProgramPageLink(cheinURL: try XCTUnwrap(URL(string: raw))), raw)
            guard case .screen(let page, _)? = MPParityRoute(link: link) else { return XCTFail(raw) }
            XCTAssertFalse(MPReviewedPageScreen.showsGuestGate(page: page, signedIn: false), raw)
        }
    }

    /// The entry sheet's sign-in is available (so the gate draws 登录) and opens over the entry instead of closing it.
    func testEntrySheetSignInGivesTheGateALoginButton() throws {
        final class Count { var value = 0 }
        let asked = Count()
        let signIn = RootSignIn(presentsOverEntry: true) { _ in asked.value += 1 }
        XCTAssertTrue(signIn.isAvailable)
        XCTAssertTrue(signIn.presentsOverEntry)
        let action = try XCTUnwrap(signIn.signedOutAction(fallback: .unavailable))
        action()
        XCTAssertEqual(asked.value, 1)
        XCTAssertNil(RootSignIn.unavailable.signedOutAction(fallback: .unavailable))
        XCTAssertFalse(RootSignIn { _ in }.presentsOverEntry)
    }

    // MARK: QA-311

    func testMessagesMoreMenuIsForSignedInAccountsOnly() {
        XCTAssertFalse(SessionMessagingHome.showsMoreMenu(signedIn: false))
        XCTAssertTrue(SessionMessagingHome.showsMoreMenu(signedIn: true))
    }

    // MARK: QA-313

    func testSearchMapOpensOnTheHomeCityCentre() throws {
        let area = try XCTUnwrap(SearchMapStartArea.resolve(homeCity: "北京", roamArea: nil))
        XCTAssertEqual(area.label, "北京")
        XCTAssertEqual(area.coordinate, HomeCityCentre.coordinate(for: "北京"))
    }

    func testSearchMapFallsBackToTheRoamAreaThenShanghai() throws {
        let roam = RoamSearchArea(coordinate: try XCTUnwrap(RoamCoordinate(latitude: 30.27, longitude: 120.15)), label: "西湖")
        XCTAssertEqual(SearchMapStartArea.resolve(homeCity: nil, roamArea: roam), roam)
        XCTAssertEqual(SearchMapStartArea.resolve(homeCity: "不存在的城市", roamArea: roam), roam)
        let fallback = try XCTUnwrap(SearchMapStartArea.resolve(homeCity: "  ", roamArea: nil))
        XCTAssertEqual(fallback.label, "上海")
        XCTAssertEqual(fallback.coordinate, HomeCityCentre.coordinate(for: "上海"))
    }

    // MARK: QA-226

    private static let signature = String(repeating: "A", count: 43)

    func testInvalidSeatTokenFromTheLinkIsTheMissingLinkState() throws {
        let url = try XCTUnwrap(URL(string: "chein://seat/QA-INVALID-TOKEN"))
        guard case .seat(let token, _, _)? = CheinDeepLink(url: url) else { return XCTFail("seat link no longer parses") }
        XCTAssertEqual(token, "QA-INVALID-TOKEN")
        XCTAssertEqual(JourneySeatTokenFormat.check(token, now: Date()), .malformed)
    }

    func testSeatTokenFormatFollowsTheServerCodec() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertEqual(JourneySeatTokenFormat.check("st1.abcdefghij012345.0.\(Self.signature)", now: now), .plausible)
        XCTAssertEqual(JourneySeatTokenFormat.check("st1.abcdefghij012345.1900000000.\(Self.signature)", now: now), .plausible)
        XCTAssertEqual(JourneySeatTokenFormat.check("st1.abcdefghij012345.1700000000.\(Self.signature)", now: now), .expired)
        for bad in ["", "tok", "gt1.abcdefghij012345.0.\(Self.signature)", "st1.SHORT.0.\(Self.signature)",
                    "st1.abcdefghij012345.-1.\(Self.signature)", "st1.abcdefghij012345.0", "st1.abcdefghij012345.0.sig!",
                    "st1.abcdefghij012345.0.\(String(repeating: "A", count: 120))"] {
            XCTAssertEqual(JourneySeatTokenFormat.check(bad, now: now), .malformed, bad)
        }
    }

    func testServerRefusalOfTheCodeIsTheInvalidLinkButOtherRefusalsAreNot() {
        XCTAssertTrue(JourneySeatTokenFormat.isInvalidLinkRefusal("席位邀请码无效"))
        XCTAssertTrue(JourneySeatTokenFormat.isInvalidLinkRefusal(" 席位邀请码已过期 "))
        XCTAssertFalse(JourneySeatTokenFormat.isInvalidLinkRefusal("席位邀请与原订单范围不一致"))
        XCTAssertFalse(JourneySeatTokenFormat.isInvalidLinkRefusal(nil))
        XCTAssertFalse(JourneySeatTokenFormat.isInvalidLinkRefusal(""))
    }

    // MARK: QA-227

    func testShellDrawsTheOfflineBannerOnlyWhenNoStackDrawsItUnderItsBar() {
        XCTAssertTrue(OfflineCapsuleInset.shellShowsBanner(offline: true, stackShowsBanner: false))
        XCTAssertFalse(OfflineCapsuleInset.shellShowsBanner(offline: true, stackShowsBanner: true))
        XCTAssertFalse(OfflineCapsuleInset.shellShowsBanner(offline: false, stackShowsBanner: false))
        XCTAssertFalse(OfflineCapsuleInset.shellShowsBanner(offline: false, stackShowsBanner: true))
    }

    func testStackBannerPreferenceIsAnyStackOnScreen() {
        var value = CheinStackShowsTopBanner.defaultValue
        XCTAssertFalse(value)
        CheinStackShowsTopBanner.reduce(value: &value) { true }
        CheinStackShowsTopBanner.reduce(value: &value) { false }
        XCTAssertTrue(value)
    }
}
