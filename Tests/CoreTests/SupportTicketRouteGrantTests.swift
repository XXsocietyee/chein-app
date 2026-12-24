import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// G6 (docs/games/GAME-HOST-1222.md): `POST /api/support/ticket` (chengyin master `ApiSupportController`) sends a ticket.
/// st-support (客服记录): the two read-only projections `tickets/list` and `tickets/detail` (backend #438) join the same
/// grant. Every other child of the plural family stays refused.
final class SupportTicketRouteGrantTests: XCTestCase {
    func testTheSingularTicketRouteIsAdmittedAndServed() {
        XCTAssertEqual(ChinaReviewedRouteCapability.supportTicketOwnerGrant,
                       ["/api/support/ticket", "/api/support/tickets/list", "/api/support/tickets/detail"])
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/support/ticket"))
        XCTAssertFalse(ChinaReviewedRouteCapability.isBackendMissing("/api/support/ticket"))
        XCTAssertTrue(ChinaReviewedRouteCapability.admissionCandidatePaths.contains("/api/support/ticket"))
        XCTAssertNil(ChinaReviewedRouteCapability.mark(for: "/api/support/ticket"))
    }

    func testItIsNotMoney() {
        XCTAssertNil(ReleaseMoneyWriteSwitch.kind(for: "/api/support/ticket"))
        XCTAssertNil(ChinaReviewedRouteCapability.forcedOff("/api/support/ticket"))
    }

    func testTheTwoReadProjectionsAreAdmitted() {
        for path in ["/api/support/tickets/list", "/api/support/tickets/detail"] {
            XCTAssertFalse(ChinaReviewedRouteCapability.isBackendMissing(path), path)
            XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall(path), path)
            XCTAssertNil(ReleaseMoneyWriteSwitch.kind(for: path), path)
        }
    }

    func testTheRestOfThePluralTicketsFamilyStaysRefused() {
        XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: "/api/support/tickets"), .missing)
        XCTAssertFalse(ChinaReviewedRouteCapability.backendAbsentGrantPaths.contains("/api/support/tickets/"))
        for path in ["/api/support/tickets", "/api/support/tickets/request", "/api/support/tickets/reply",
                     "/api/support/tickets/attachments/bytes", "/api/support/tickets/list/1", "/api/support/tickets/detail/x"] {
            XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall(path), path)
        }
    }

    func testOnlyTheExactRouteIsGranted() {
        for path in ["/api/support", "/api/support/", "/api/support/ticket/12", "/api/support/ticket/list", "/api/support/other"] {
            XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall(path), path)
        }
    }

    func testCatalogCountsDoNotMove() {
        XCTAssertEqual(ChinaReviewedRouteCapability.callSiteCount, 998)  // 12-24: + privacy/analytics state and set (server #469)
        XCTAssertEqual(ChinaReviewedRouteCapability.wiredPatternCount, 680)
    }

    func testTheProductionTransportSendsItAndStillRefusesTheOtherPluralRoutes() async throws {
        let china = try XCTUnwrap(URL(string: ReviewedMarketLaunch.chinaProductionBaseURL))
        let wire = SupportTicketRecorder()
        let transport = ChinaReviewedProductionTransport(underlying: wire)
        var ticket = URLRequest(url: china.appendingPathComponent("api/support/ticket"))
        ticket.httpMethod = "POST"
        _ = try await transport.send(ticket)
        XCTAssertEqual(wire.calls, 1)
        do {
            _ = try await transport.send(URLRequest(url: china.appendingPathComponent("api/support/tickets/reply")))
            XCTFail("only the two read projections of the plural family are granted")
        } catch APIError.notConfigured {
        }
        XCTAssertEqual(wire.calls, 1)
    }
}

private final class SupportTicketRecorder: HTTPTransport {
    var calls = 0
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        calls += 1
        return (Data(), 200)
    }
}
