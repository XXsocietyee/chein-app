import XCTest
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B contract pins for the CITY self-funded acquisition reads (`CityAcquisitionService` behind
/// `CityAcquisitionTransport`): `GET api/city-game/acquisition/quote/{quoteId}` and
/// `GET api/city-game/acquisition/request/{requestId}`. Points-only game reads; no write is sent.
@MainActor private final class K60CityAcquireWire: HTTPTransport {
    var requests: [URLRequest] = []
    var answer: (URLRequest) throws -> (Data, Int) = { _ in (Data(), 200) }
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        return try answer(request)
    }
}

@MainActor final class K60CityAcquisitionQuoteContractTests: XCTestCase {
    private let quoteID = "a1a1a1a1-1111-4111-8111-111111111111"
    private let confirmID = "B2B2B2B2-2222-4222-8222-222222222222"
    private let receiptID = UUID(uuidString: "C3C3C3C3-3333-4333-8333-333333333333")!

    private func service(_ wire: K60CityAcquireWire) throws -> CityAcquisitionService {
        let context = RuntimeDependencyContext(market: .china, baseURL: URL(string: "https://city.example.test/native")!, role: "player",
            session: try PlayExperienceSession(accountID: 7, epoch: 1, namespace: "k60-city-quote", token: "k60-dummy-token", role: "player"))
        let approval = try CityAcquisitionApproval(context: context, regionID: "city-1", expiresAt: Date().addingTimeInterval(600))
        return CityAcquisitionService(approval: approval, transport: CityAcquisitionTransport(approval: approval, underlying: wire,
            current: { approval.context }, selected: { _ in approval }))
    }

    private func quoteRow() -> [String: Any] {
        ["quoteId": quoteID, "confirmRequestId": confirmID, "quoteHash": String(repeating: "b", count: 64),
         "beneficiaryTeamId": "11111111-1111-4111-8111-111111111111", "sessionId": "22222222-2222-4222-8222-222222222222",
         "regionId": "city-1", "boardId": "board-1", "seasonId": "season-1", "roundId": "round-a", "pointId": "point-1",
         "contentHash": String(repeating: "a", count: 64), "policyHash": String(repeating: "c", count: 64),
         "taskInstanceId": "44444444-4444-4444-8444-444444444444", "taskResultId": "55555555-5555-4555-8555-555555555555",
         "evidenceId": "66666666-6666-4666-8666-666666666666", "evidenceAssurance": "MERCHANT_ATTESTED",
         "evidenceAcceptanceReason": "商家核验到店", "createdAt": "2026-11-29T10:00:00Z", "expiresAt": "2026-11-29T10:10:00Z",
         "mode": "TASK_ACTOR_SELF_PAY_FOR_ORIGINAL_TEAM_UNOWNED_ONLY", "releasePolicy": "CURRENT_FROZEN_RELEASE_ONLY",
         "termPolicy": "RETAIN_TITLE_PENDING_REVIEW", "pausePolicy": "FREEZE_TERM_REVIEW_BEFORE_RESUME", "rewardPolicy": "NONE",
         "payerMemberId": 7, "releaseId": 1, "merchantId": 88, "placeId": 99, "teamVersion": 3, "budgetVersion": 4,
         "pointVersion": 2, "merchantVersion": 1, "platformVersion": 1, "pointsBalanceAtQuote": 120,
         "pointCost": 30, "actionCost": 2, "maxHoldingsPerTeam": 1, "termSeconds": 600, "actionsRemainingAtQuote": 5,
         "writeApproved": false, "expired": false]
    }

    private func reply(_ value: [String: Any], status: Int = 200, errorCode: String? = nil) throws -> (Data, Int) {
        var root: [String: Any] = ["code": status, "data": value]
        if let errorCode { root["errorCode"] = errorCode }
        return (try JSONSerialization.data(withJSONObject: root), status)
    }

    func testQuoteIsBareGetOnLowercaseQuoteIDAndDecodesThePricedTerms() async throws {
        let wire = K60CityAcquireWire()
        wire.answer = { request in
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.url?.path, "/native/api/city-game/acquisition/quote/" + self.quoteID)
            XCTAssertNil(request.url?.query); XCTAssertNil(request.httpBody)
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-dummy-token")
            return try self.reply(["contract": "CITY_ACQUISITION_V1", "quote": self.quoteRow()])
        }
        let quote = try await service(wire).quote(quoteID)
        XCTAssertEqual(quote.quoteId, quoteID); XCTAssertEqual(quote.confirmRequestId, confirmID)
        XCTAssertEqual(quote.pointId, "point-1"); XCTAssertEqual(quote.roundId, "round-a")
        XCTAssertEqual(quote.pointCost, 30); XCTAssertEqual(quote.actionCost, 2); XCTAssertEqual(quote.termSeconds, 600)
        XCTAssertEqual(quote.pointsBalanceAtQuote, 120); XCTAssertEqual(quote.actionsRemainingAtQuote, 5)
        XCTAssertEqual(quote.payerMemberId, 7); XCTAssertEqual(quote.merchantId, 88); XCTAssertEqual(quote.placeId, 99)
        XCTAssertEqual(quote.evidenceAcceptanceReason, "商家核验到店"); XCTAssertEqual(quote.rewardPolicy, "NONE")
        XCTAssertFalse(quote.writeApproved); XCTAssertFalse(quote.expired)
        let command = CityAcquisitionCommand(quote: quote)
        XCTAssertEqual(command.kind, .confirm); XCTAssertEqual(command.requestId, confirmID)
        XCTAssertEqual(command.quoteHash, String(repeating: "b", count: 64)); XCTAssertEqual(command.confirmed, true)
        XCTAssertEqual(wire.requests.count, 1)
    }

    func testQuoteWithUppercaseOrForeignIDIsNotSentAndMismatchedQuoteIsRejected() async throws {
        let wire = K60CityAcquireWire()
        do { _ = try await service(wire).quote(quoteID.uppercased()); XCTFail("Server ids are lowercase UUIDs") }
        catch { XCTAssertEqual(error as? CityAcquisitionError, .malformed) }
        XCTAssertTrue(wire.requests.isEmpty)
        wire.answer = { _ in
            var row = self.quoteRow(); row["quoteId"] = "d4d4d4d4-4444-4444-8444-444444444444"
            return try self.reply(["contract": "CITY_ACQUISITION_V1", "quote": row])
        }
        do { _ = try await service(wire).quote(quoteID); XCTFail("Another quote id is not this quote") }
        catch { XCTAssertEqual(error as? CityAcquisitionError, .server(200, "UNAVAILABLE")) }
    }

    func testRequestReceiptIsBareGetOnRequestUUIDAndDecodesNotExecutedQuote() async throws {
        let wire = K60CityAcquireWire()
        wire.answer = { request in
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.url?.path, "/native/api/city-game/acquisition/request/" + self.receiptID.uuidString)
            XCTAssertNil(request.url?.query); XCTAssertNil(request.httpBody)
            return try self.reply(["requestId": self.receiptID.uuidString, "requestStatus": "COMPLETE",
                "contract": "CITY_ACQUISITION_V1", "effectsStatus": "NOT_EXECUTED", "quote": self.quoteRow()])
        }
        let receipt = try await service(wire).receipt(receiptID)
        XCTAssertEqual(receipt.requestId, receiptID.uuidString); XCTAssertTrue(receipt.succeeded)
        XCTAssertNil(receipt.errorCode); XCTAssertEqual(receipt.quote?.quoteId, quoteID); XCTAssertNil(receipt.title)
    }

    func testRequestReceiptBusinessRejectionCarriesErrorCodeWithoutQuote() async throws {
        let wire = K60CityAcquireWire()
        wire.answer = { _ in
            try self.reply(["requestId": self.receiptID.uuidString, "requestStatus": "COMPLETE"], status: 409, errorCode: "CITY_QUOTE_EXPIRED")
        }
        let receipt = try await service(wire).receipt(receiptID)
        XCTAssertFalse(receipt.succeeded); XCTAssertEqual(receipt.errorCode, "CITY_QUOTE_EXPIRED")
        XCTAssertNil(receipt.quote); XCTAssertNil(receipt.title)
    }
}
