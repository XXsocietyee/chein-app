import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// G6 (docs/games/GAME-HOST-1222.md): `POST /api/support/ticket` (chengyin master `ApiSupportController`) is the one
/// support route the China production composition may call. The plural `/api/support/tickets` family has no controller
/// and stays refused.
final class SupportTicketRouteGrantTests: XCTestCase {
    func testTheSingularTicketRouteIsAdmittedAndServed() {
        XCTAssertEqual(ChinaReviewedRouteCapability.supportTicketOwnerGrant, ["/api/support/ticket"])
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/support/ticket"))
        XCTAssertFalse(ChinaReviewedRouteCapability.isBackendMissing("/api/support/ticket"))
        XCTAssertTrue(ChinaReviewedRouteCapability.admissionCandidatePaths.contains("/api/support/ticket"))
        XCTAssertNil(ChinaReviewedRouteCapability.mark(for: "/api/support/ticket"))
    }

    func testItIsNotMoney() {
        XCTAssertNil(ReleaseMoneyWriteSwitch.kind(for: "/api/support/ticket"))
        XCTAssertNil(ChinaReviewedRouteCapability.forcedOff("/api/support/ticket"))
    }

    func testThePluralTicketsFamilyStaysRefused() {
        XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: "/api/support/tickets"), .missing)
        for path in ["/api/support/tickets", "/api/support/tickets/list", "/api/support/tickets/detail",
                     "/api/support/tickets/request", "/api/support/tickets/reply", "/api/support/tickets/attachments/bytes"] {
            XCTAssertTrue(ChinaReviewedRouteCapability.isBackendMissing(path), path)
            XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall(path), path)
        }
    }

    func testOnlyTheExactRouteIsGranted() {
        for path in ["/api/support", "/api/support/", "/api/support/ticket/12", "/api/support/ticket/list", "/api/support/other"] {
            XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall(path), path)
        }
    }

    func testCatalogCountsDoNotMove() {
        XCTAssertEqual(ChinaReviewedRouteCapability.callSiteCount, 996)
        XCTAssertEqual(ChinaReviewedRouteCapability.wiredPatternCount, 680)
    }

    func testTheProductionTransportSendsItAndStillRefusesThePluralRoute() async throws {
        let china = try XCTUnwrap(URL(string: ReviewedMarketLaunch.chinaProductionBaseURL))
        let wire = SupportTicketRecorder()
        let transport = ChinaReviewedProductionTransport(underlying: wire)
        var ticket = URLRequest(url: china.appendingPathComponent("api/support/ticket"))
        ticket.httpMethod = "POST"
        _ = try await transport.send(ticket)
        XCTAssertEqual(wire.calls, 1)
        do {
            _ = try await transport.send(URLRequest(url: china.appendingPathComponent("api/support/tickets/list")))
            XCTFail("the plural tickets family has no backend")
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
