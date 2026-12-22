import Foundation
import XCTest
import L19Games
@testable import Questify

// G6 (docs/games/GAME-HOST-1222.md): the report sheet's live sender. Every request goes to a fake wire; nothing leaves
// the test.

@MainActor private final class GameReportVault: AppTokenStorage {
    var value: String?
    init(_ value: String?) { self.value = value }
    func read() throws -> String? { value }
    func write(_ value: String) throws { self.value = value }
    func clear() throws { value = nil }
}

@MainActor private final class GameReportWire: HTTPTransport {
    var requests: [URLRequest] = []
    var answer = Data(#"{"code":200,"msg":"工单提交成功","data":{"ticketNo":"CK20261222-000123"}}"#.utf8)
    var status = 200
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        if request.url?.lastPathComponent == "userInfo" { return (Data("{\"code\":200,\"appUser\":{\"userId\":7,\"role\":\"player\"}}".utf8), 200) }
        requests.append(request)
        return (answer, status)
    }
}

@MainActor private final class GameReportFixture {
    let wire = GameReportWire()
    let vault: GameReportVault
    let root: AppCompositionRoot
    let suite = "game-report-" + UUID().uuidString
    let defaults: UserDefaults
    static let base = "https://game-report.example.test/native"

    init(token: String?) throws {
        vault = GameReportVault(token)
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let deployment = try ReviewedAppDeployment(market: .china, baseURL: Self.base, approvedBaseURLs: [.china: [Self.base]],
                                                   verifiedCapabilities: [.domesticChinaPhone],
                                                   bundleIdentifier: "test.game.report." + UUID().uuidString.lowercased(), realm: "synthetic")
        let wire = wire, vault = vault
        root = .init(deployment: .reviewed(deployment), storage: .init(defaults: defaults, tokenStore: { _ in vault }), makeTransport: { wire })
    }

    func boot() async -> AppSession { let s = root.makeSession(); await s.bootstrap(); wire.requests = []; return s }
    func cleanup() { defaults.removePersistentDomain(forName: suite) }
}

@MainActor final class GameReportG6Tests: XCTestCase {
    private let base = URL(string: GameReportFixture.base)!
    private let ticket = L19GameReportTicket(type: "consult", contact: "13800000000", orderId: "",
                                             content: "游戏 Game: 城市迷雾 (mist)\n原因 Reason: 卡住了 (stuck)\nApp: 1.0 (1)\n系统 OS: iOS 17.5.0")

    private func fixture(token: String?) throws -> GameReportFixture {
        let f = try GameReportFixture(token: token)
        addTeardownBlock { @MainActor in f.cleanup() }
        return f
    }

    // MARK: Route shape

    func testTheRouteAcceptsOnlyItsOwnForm() {
        let good = ReviewedSupportTicketRoute.request(baseURL: base, ticket: ticket, token: nil)
        XCTAssertTrue(ReviewedSupportTicketRoute.accepts(good, baseURL: base))
        XCTAssertEqual(good.url?.path, "/native/api/support/ticket")
        XCTAssertEqual(good.httpMethod, "POST")
        XCTAssertEqual(good.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded; charset=utf-8")
        XCTAssertNil(good.value(forHTTPHeaderField: "Authorization"))
        XCTAssertNil(good.url?.query)

        var get = good; get.httpMethod = "GET"
        XCTAssertFalse(ReviewedSupportTicketRoute.accepts(get, baseURL: base))
        var json = good; json.setValue("application/json", forHTTPHeaderField: "Content-Type")
        XCTAssertFalse(ReviewedSupportTicketRoute.accepts(json, baseURL: base))
        var query = good; query.url = URL(string: GameReportFixture.base + "/api/support/ticket?contact=1")
        XCTAssertFalse(ReviewedSupportTicketRoute.accepts(query, baseURL: base))
        var plural = good; plural.url = base.appendingPathComponent("api/support/tickets")
        XCTAssertFalse(ReviewedSupportTicketRoute.accepts(plural, baseURL: base))
        var extra = good; extra.httpBody = Data((ticket.formBody + "&memberId=7").utf8)
        XCTAssertFalse(ReviewedSupportTicketRoute.accepts(extra, baseURL: base))
        let refund = L19GameReportTicket(type: "refund", contact: ticket.contact, orderId: "", content: ticket.content)
        XCTAssertFalse(ReviewedSupportTicketRoute.accepts(ReviewedSupportTicketRoute.request(baseURL: base, ticket: refund, token: nil), baseURL: base))
        let order = L19GameReportTicket(type: "consult", contact: ticket.contact, orderId: "ORD-1", content: ticket.content)
        XCTAssertFalse(ReviewedSupportTicketRoute.accepts(ReviewedSupportTicketRoute.request(baseURL: base, ticket: order, token: nil), baseURL: base))
        let long = L19GameReportTicket(type: "consult", contact: String(repeating: "1", count: 121), orderId: "", content: ticket.content)
        XCTAssertFalse(ReviewedSupportTicketRoute.accepts(ReviewedSupportTicketRoute.request(baseURL: base, ticket: long, token: nil), baseURL: base))
        let empty = L19GameReportTicket(type: "consult", contact: ticket.contact, orderId: "", content: "")
        XCTAssertFalse(ReviewedSupportTicketRoute.accepts(ReviewedSupportTicketRoute.request(baseURL: base, ticket: empty, token: nil), baseURL: base))
    }

    // MARK: Live sender through the composition transport

    func testSignedInSendsOneFormWithTheOwnTokenAndShowsTheTicketNumber() async throws {
        let f = try fixture(token: "synthetic-game-report-token")
        let session = await f.boot()
        let outcome = await L19GameReportLive(session: session).l19SendReport(ticket)
        XCTAssertEqual(outcome, .sent(ticketNo: "CK20261222-000123"))
        XCTAssertEqual(f.wire.requests.count, 1)
        let sent = try XCTUnwrap(f.wire.requests.first)
        XCTAssertEqual(sent.url?.path, "/native/api/support/ticket")
        XCTAssertEqual(sent.value(forHTTPHeaderField: "Authorization"), "synthetic-game-report-token")
        XCTAssertEqual(sent.httpBody, Data(ticket.formBody.utf8))
    }

    func testAServerRefusalIsFailedNotSent() async throws {
        let f = try fixture(token: "synthetic-game-report-token")
        f.wire.answer = Data(#"{"code":500,"msg":"请填写有效的联系方式（1-120字）"}"#.utf8)
        let session = await f.boot()
        let outcome = await L19GameReportLive(session: session).l19SendReport(ticket)
        XCTAssertEqual(outcome, .failed)
        XCTAssertEqual(f.wire.requests.count, 1)
    }

    func testAnHTTPErrorIsFailed() async throws {
        let f = try fixture(token: "synthetic-game-report-token")
        f.wire.status = 502
        let session = await f.boot()
        let outcome = await L19GameReportLive(session: session).l19SendReport(ticket)
        XCTAssertEqual(outcome, .failed)
    }

    func testAGuestSendsWithoutAnAuthorizationHeader() async throws {
        let f = try fixture(token: nil)
        let session = await f.boot()
        let outcome = await L19GameReportLive(session: session).l19SendReport(ticket)
        XCTAssertEqual(outcome, .sent(ticketNo: "CK20261222-000123"))
        XCTAssertNil(f.wire.requests.first?.value(forHTTPHeaderField: "Authorization"))
    }
}
