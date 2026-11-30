import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 27): the CITY merchant
/// operations lease (`api/city-game/merchant/operations/{availability,intent,request/{id}}`). Merchant-only; the
/// intent is sent only on a test lease with `allowsIntent: true`. Synthetic host and token only.
@available(macOS 14.0, *) @MainActor final class K60CityMerchantOperationsContractTests: XCTestCase {
    @MainActor private final class CityOpsRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let next = replies.isEmpty ? "{\"code\":500}" : replies.removeFirst()
            return (Data(next.utf8), 200)
        }
    }

    private let cityOpsBase = URL(string: "https://cityops.example.test/native")!
    private let cityOpsHash = String(repeating: "c", count: 64)

    private func cityOpsGrant(writes: Bool) throws -> CityMerchantOperationsApproval {
        try CityMerchantOperationsApproval(context: .init(market: .china, baseURL: cityOpsBase, role: "merchant", session: .init(accountID: 7, epoch: 1, namespace: "k60-city-merchant", token: "synthetic-cityops-token")), regionID: "city-1", allowsIntent: writes, expiresAt: Date().addingTimeInterval(600))
    }

    private func cityOpsService(_ grant: CityMerchantOperationsApproval, _ wire: CityOpsRecorder) -> CityMerchantOperationsService {
        CityMerchantOperationsService(approval: grant, transport: CityMerchantOperationsTransport(approval: grant, underlying: wire, current: { grant.context }, selected: { _ in grant }))
    }

    private func cityOpsSnapshot(status: String, requestID: String?) -> String {
        var data = "\"merchantId\":\"41\",\"version\":3,\"status\":\"\(status)\",\"effectiveState\":\"INHERIT\",\"kind\":\"PAUSE_MERCHANT\",\"approvalHash\":\"\(cityOpsHash)\",\"availability\":\"AVAILABLE\",\"runtimeApplied\":false,\"relation\":{\"regionId\":\"city-1\",\"boardId\":\"board-1\",\"seasonId\":\"season-1\",\"rulesReleaseId\":\"release-1\",\"pointIds\":[\"point-1\",\"point-2\"]}"
        if let requestID { data += ",\"requestId\":\"\(requestID)\",\"originalRequestId\":\"\(requestID)\"" }
        return "{\"code\":200,\"data\":{" + data + "}}"
    }

    // MARK: api/city-game/merchant/operations/availability

    func testCityMerchantAvailabilityIsGetWithRegionOnlyAndDecodesRelation() async throws {
        let grant = try cityOpsGrant(writes: false)
        let wire = CityOpsRecorder()
        wire.replies = [cityOpsSnapshot(status: "NONE", requestID: nil)]
        let value = try await cityOpsService(grant, wire).availability()
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/merchant/operations/availability")
        XCTAssertEqual(request.url?.query, "regionId=city-1")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-cityops-token")
        XCTAssertEqual(value.merchantId, "41")
        XCTAssertEqual(value.version, 3)
        XCTAssertEqual(value.effectiveState, "INHERIT")
        XCTAssertEqual(value.kind, "PAUSE_MERCHANT")
        XCTAssertEqual(value.relation?.pointIds, ["point-1", "point-2"])
        XCTAssertEqual(value.relation?.rulesReleaseId, "release-1")
        XCTAssertTrue(value.available)
        XCTAssertFalse(value.pendingReview)
    }

    func testCityMerchantAvailabilityForAnotherRegionIsMalformed() async throws {
        let grant = try cityOpsGrant(writes: false)
        let wire = CityOpsRecorder()
        wire.replies = [cityOpsSnapshot(status: "NONE", requestID: nil).replacingOccurrences(of: "\"regionId\":\"city-1\"", with: "\"regionId\":\"city-2\"")]
        do {
            _ = try await cityOpsService(grant, wire).availability()
            XCTFail("relation for another region accepted")
        } catch let error as CityMerchantOperationError {
            XCTAssertEqual(error, .malformed)
        }
    }

    // MARK: api/city-game/merchant/operations/intent

    func testCityMerchantIntentIsJSONPostWithTheSixFieldsOnly() async throws {
        let grant = try cityOpsGrant(writes: true)
        let wire = CityOpsRecorder()
        let id = UUID()
        wire.replies = [cityOpsSnapshot(status: "IN_REVIEW", requestID: id.uuidString)]
        let value = try await cityOpsService(grant, wire).submit(id: id, version: 3, kind: .pause, reason: "close own shop", approvalHash: cityOpsHash)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/merchant/operations/intent")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: try XCTUnwrap(request.httpBody)) as? [String: Any])
        XCTAssertEqual(Set(body.keys), ["requestId", "expectedVersion", "regionId", "kind", "reason", "approvalHash"])
        XCTAssertEqual(body["requestId"] as? String, id.uuidString)
        XCTAssertEqual((body["expectedVersion"] as? NSNumber)?.int64Value, 3)
        XCTAssertEqual(body["regionId"] as? String, "city-1")
        XCTAssertEqual(body["kind"] as? String, "PAUSE_MERCHANT")
        XCTAssertEqual(body["reason"] as? String, "close own shop")
        XCTAssertEqual(body["approvalHash"] as? String, cityOpsHash)
        XCTAssertEqual(value.status, "IN_REVIEW")
        XCTAssertTrue(value.pendingReview)
    }

    func testCityMerchantIntentOnReadOnlyLeaseSendsNothing() async throws {
        let grant = try cityOpsGrant(writes: false)
        let wire = CityOpsRecorder()
        do {
            _ = try await cityOpsService(grant, wire).submit(id: UUID(), version: 3, kind: .restore, reason: "reopen", approvalHash: cityOpsHash)
            XCTFail("read-only lease sent an intent")
        } catch let error as CityMerchantOperationError {
            XCTAssertEqual(error, .disabled)
        }
        XCTAssertTrue(wire.requests.isEmpty)
    }

    // MARK: api/city-game/merchant/operations/request/{id} (and the `operations` / `request/` prefixes)

    func testCityMerchantReceiptIsGetOnRequestIDPathAndRequiresTheSameOriginalID() async throws {
        let grant = try cityOpsGrant(writes: false)
        let wire = CityOpsRecorder()
        let id = UUID()
        wire.replies = [cityOpsSnapshot(status: "APPROVED", requestID: id.uuidString)]
        let value = try await cityOpsService(grant, wire).receipt(id: id)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city-game/merchant/operations/request/" + id.uuidString)
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(value.requestId, id.uuidString)
        XCTAssertEqual(value.originalRequestId, id.uuidString)
        XCTAssertEqual(value.status, "APPROVED")
    }

    func testCityMerchantReceiptForAnotherRequestIsMalformedAndRejectionKeepsReason() async throws {
        let grant = try cityOpsGrant(writes: false)
        let wire = CityOpsRecorder()
        let id = UUID()
        wire.replies = [cityOpsSnapshot(status: "APPROVED", requestID: UUID().uuidString)]
        do {
            _ = try await cityOpsService(grant, wire).receipt(id: id)
            XCTFail("receipt for another request accepted")
        } catch let error as CityMerchantOperationError {
            XCTAssertEqual(error, .malformed)
        }
        let rejecting = CityOpsRecorder()
        rejecting.replies = ["{\"code\":200,\"data\":null}"]
        do {
            _ = try await cityOpsService(grant, rejecting).receipt(id: id)
            XCTFail("null data accepted")
        } catch {
            XCTAssertEqual(rejecting.requests.count, 1)
        }
    }
}
