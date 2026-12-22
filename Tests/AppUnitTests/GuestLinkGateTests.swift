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

    func testClubOwnerAndScanLinksKeepTheReviewedPage() throws {
        for raw in ["chein://mp/pages/club/detail/index?id=7006&scan=1", "chein://mp/pages/club/detail/index?owner=1",
                    "chein://mp/pages/club/detail/index"] {
            if let link = MiniProgramPageLink(cheinURL: try XCTUnwrap(URL(string: raw))) {
                XCTAssertNil(NativeSessionLinkPage.request(link), raw)
            }
        }
    }

    func testOtherMiniProgramPagesAreNotRoutedAsClubs() throws {
        let link = try XCTUnwrap(MiniProgramPageLink(cheinURL: try XCTUnwrap(URL(string: "chein://mp/pages/club/notify/index?clubId=7006"))))
        XCTAssertNil(NativeSessionLinkPage.request(link))
    }
}
