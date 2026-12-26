import XCTest
@testable import QuestifyCore

/// FP-C7: scanned text is classified by one pure router. Nothing here opens or writes anything.
final class ScanRouterTests: XCTestCase {
    private let verified = ScanRouter(links: NativeEntryLinkPolicy(verifiedHTTPSOrigins: ["https://example.test"]))
    func testDefaultRouterRoutesNoHTTPSLink() {
        let router = ScanRouter()
        XCTAssertEqual(router.route("https://example.test/pages/activity/detail/index?id=5"), .unrecognized)
        XCTAssertEqual(router.route("https://example.test/door?scene=abcdef0123456789abcdef0123456789"), .unrecognized)
    }
    func testVerifiedOriginRoutesDoorAndContentLinks() {
        guard case .entry(.door(let door)) = verified.route("https://example.test/door?scene=abcdef0123456789abcdef0123456789&inviter=42") else { return XCTFail() }
        XCTAssertEqual(door.inviter, "42")
        XCTAssertEqual(verified.route("https://example.test/pages/activity/detail/index?id=5"), .entry(.content(NativeContentTarget(kind: .activity, id: 5)!)))
        XCTAssertEqual(verified.route("  https://example.test/pages/club/detail/index?id=9 "), .entry(.content(NativeContentTarget(kind: .club, id: 9)!)))
    }
    func testMiniProgramSourcePathsRouteWithOrWithoutLeadingSlash() {
        for text in ["/pages/topic/index/index?id=3", "pages/topic/index/index?id=3"] {
            XCTAssertEqual(ScanRouter().route(text), .entry(.content(NativeContentTarget(kind: .topic, id: 3)!)), text)
        }
        XCTAssertEqual(ScanRouter().route("subpackageRoam/session/index?id=8"), .entry(.content(NativeContentTarget(kind: .roamSession, id: 8)!)))
    }
    func testEverythingElseIsUnrecognizedAndNeverGuessed() {
        let long = "https://example.test/" + String(repeating: "a", count: 9000)
        for text in [nil, "", "   ", "http://example.test/door?scene=abcdef0123456789abcdef0123456789", "https://evil.test/door?scene=abcdef0123456789abcdef0123456789",
                     "weixin://dl/business", "javascript:alert(1)", "TICKET-12345678", "0123456789abcdef", "pages/activity/detail/index?id=0",
                     "pages/unknown/page?id=1", "https://example.test/pages/activity/detail/index?id=1\n", long] as [String?] {
            XCTAssertEqual(verified.route(text), .unrecognized, text ?? "nil")
        }
    }

    // scan-1226 (question 1 of #1321): a scan takes every link form a tap takes, with the same gates.
    func testScanTakesTheAppUniversalLinkFormsOnTheVerifiedOriginOnly() {
        XCTAssertEqual(verified.route("https://example.test/app/activity/12"), .entry(.content(NativeContentTarget(kind: .activity, id: 12)!)))
        XCTAssertEqual(verified.route("https://example.test/app/topic/7"), .entry(.content(NativeContentTarget(kind: .topic, id: 7)!)))
        // A club join opens the same club page as the tapped link; the join still asks there.
        XCTAssertEqual(verified.route("https://example.test/app/club/3/join"), .entry(.content(NativeContentTarget(kind: .club, id: 3)!)))
        XCTAssertEqual(ScanRouter().route("https://example.test/app/activity/12"), .unrecognized)
        XCTAssertEqual(verified.route("https://evil.test/app/activity/12"), .unrecognized)
        // The WeChat SDK callback is never a scanned destination.
        XCTAssertEqual(verified.route("https://example.test/app/wx0123456789abcdef/pay/"), .unrecognized)
    }
    func testScannedShareLinkThatWentThroughWeChatStillOpensItsPage() {
        XCTAssertEqual(verified.route("https://example.test/pages/activity/detail/index?id=5&from=singlemessage&isappinstalled=0"),
                       .entry(.content(NativeContentTarget(kind: .activity, id: 5)!)))
    }
    func testScanTakesTheCheinAndChengyinForms() {
        for text in ["chein://activity/12", "chengyin://activity/12"] {
            XCTAssertEqual(ScanRouter().route(text), .entry(.content(NativeContentTarget(kind: .activity, id: 12)!)), text)
        }
        XCTAssertEqual(ScanRouter().route("chein://club/9/join"), .entry(.content(NativeContentTarget(kind: .club, id: 9)!)))
        guard case .entry(.miniProgramPage(let landing)) = ScanRouter().route("chein://landing?k=s&t=abc&aid=4") else { return XCTFail() }
        XCTAssertEqual(landing, MiniProgramPageLink(journey: JourneyLinkIntake(kind: .seat, token: "abc", activityID: 4, topicID: nil)))
        guard case .entry(.miniProgramPage(let page)) = ScanRouter().route("chein://mp/pages/club/detail/index?id=9") else { return XCTFail() }
        XCTAssertEqual(page.page, "pages/club/detail/index")
    }
    func testClosedOrMalformedCheinCodeSaysSoAndOpensNothingClosed() {
        for text in ["chein://login", "chein://mp/pages/pay/index", "chein://activity/12?password=x", "chein://activity/abc", "chein://nowhere"] {
            XCTAssertEqual(ScanRouter().route(text), .entry(.routeError(.unsupported)), text)
        }
        // No scanned destination for a ticket or a roam start: never guessed.
        XCTAssertEqual(ScanRouter().route("chein://ticket/5"), .unrecognized)
        XCTAssertEqual(ScanRouter().route("chein://roam/go"), .unrecognized)
    }
    func testEveryShareLinkTheAppMakesScansBackToItsPage() {
        let origin = PublicContentShareLink.httpsOrigin
        let router = ScanRouter(links: NativeEntryLinkPolicy(verifiedHTTPSOrigins: [origin]))
        let contents: [(URL?, NativeContentTarget.Kind, Int)] = [
            (PublicContentShareLink.activity(id: 12), .activity, 12),
            (PublicContentShareLink.topic(id: 7), .topic, 7),
            (PublicContentShareLink.discoveryTemplate(id: 4), .template, 4),
        ]
        for (url, kind, id) in contents {
            guard let url else { XCTFail("no share link for \(kind)"); continue }
            XCTAssertEqual(router.route(url.absoluteString), .entry(.content(NativeContentTarget(kind: kind, id: id)!)), url.absoluteString)
        }
        let pages: [URL?] = [
            PublicContentShareLink.topicTemplate(id: 3),
            PublicContentShareLink.officialEvent(id: 8),
            PublicContentShareLink.playerProfile(memberID: 21),
            PublicContentShareLink.club(ClubShareLink(clubID: 9, postID: nil)),
            PublicContentShareLink.journeyLanding(JourneyLinkIntake(kind: .referral, token: "a+b/c=", activityID: 2, topicID: nil)),
        ]
        for url in pages {
            guard let url else { XCTFail("a share link was nil"); continue }
            guard case .entry(let intent) = router.route(url.absoluteString) else { XCTFail(url.absoluteString); continue }
            XCTAssertNotEqual(intent, .routeError(.unsupported), url.absoluteString)
        }
    }
}
