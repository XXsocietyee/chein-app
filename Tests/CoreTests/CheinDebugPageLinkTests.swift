#if DEBUG
import XCTest
@testable import QuestifyCore

/// QA-290 / QA-270: DEBUG page entries (`--open-page`, `chein://page/…`, fixture `chein://ticket/k1`).
final class CheinDebugPageLinkTests: XCTestCase {
    func testLaunchArgumentOpensAnyPageWithState() {
        let link = CheinDebugPageLink.fromLaunchArguments(["app", "--fixture-world", "--open-page", "play-hub?state=empty&id=k1"])
        XCTAssertEqual(link?.page, "play-hub")
        XCTAssertEqual(link?.state, "empty")
        XCTAssertEqual(link?.params["id"], "k1")
        XCTAssertEqual(CheinDebugPageLink.fromLaunchArguments(["app", "--open-page", "theme-picker"]), CheinDebugPageLink(page: "theme-picker"))
        XCTAssertNil(CheinDebugPageLink.fromLaunchArguments(["app", "--open-page"]))
        XCTAssertNil(CheinDebugPageLink.fromLaunchArguments(["app"]))
    }

    func testMalformedPageIDsAreRejected() {
        XCTAssertNil(CheinDebugPageLink(spec: ""))
        XCTAssertNil(CheinDebugPageLink(spec: "../etc"))
        XCTAssertNil(CheinDebugPageLink(spec: "play hub"))
        XCTAssertNil(CheinDebugPageLink(spec: "-play"))
        XCTAssertNil(CheinDebugPageLink(spec: "play-kit?state=a&state=b"))
        XCTAssertEqual(CheinDebugPageLink(spec: "Play-Kit")?.page, "play-kit")
    }

    func testPageURL() {
        let link = URL(string: "chein://page/play-session?state=intro").flatMap(CheinDebugPageLink.init(url:))
        XCTAssertEqual(link, CheinDebugPageLink(page: "play-session", params: ["state": "intro"]))
        XCTAssertEqual(URL(string: "chengyin://page/play-kit").flatMap(CheinDebugPageLink.init(url:))?.page, "play-kit")
        XCTAssertNil(URL(string: "chein://page/a/b").flatMap(CheinDebugPageLink.init(url:)))
        XCTAssertNil(URL(string: "chein://roam/go").flatMap(CheinDebugPageLink.init(url:)))
        XCTAssertNil(URL(string: "https://page/play-hub").flatMap(CheinDebugPageLink.init(url:)))
    }

    func testFixtureTicketIDsAreStrings() {
        let link = URL(string: "chein://ticket/k1").flatMap(CheinDebugPageLink.init(fixtureTicketURL:))
        XCTAssertEqual(link, CheinDebugPageLink(page: "ticket-detail", params: ["id": "k1"]))
        // Numeric ids stay with the real registration link.
        XCTAssertNil(URL(string: "chein://ticket/42").flatMap(CheinDebugPageLink.init(fixtureTicketURL:)))
        XCTAssertEqual(URL(string: "chein://ticket/42").flatMap(CheinDeepLink.init(url:)), .ticket(id: 42))
    }
}
#endif
