import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/reward-pledge/*` and `api/rewards/noncash/*`
/// (receipt `docs/release/receipts/k60-contracts-d-r3.md`). These are reward writes and reads behind
/// release switches, so only the request shape the real `RewardPledgeRequests` builder produces is pinned.
/// Nothing is sent and no switch is changed.
@MainActor final class K60RewardPledgeContractTests: XCTestCase {
    private let pledgeBase = URL(string: "https://pledge.test/")!

    private func pledgeBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    func testNoncashClaimIsJSONPostWithRequestVersionBranchSubject() throws {
        let request = try RewardPledgeRequests.claim(requestID: "req_k60_claim_0001", versionID: "v_31", subjectID: "THEME-12",
                                                     baseURL: pledgeBase, token: "test-token")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/rewards/noncash/claims")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try pledgeBody(request)
        XCTAssertEqual(Set(body.keys), ["requestId", "versionId", "branch", "subjectId"])
        XCTAssertEqual(body["branch"] as? String, "THEME")
        XCTAssertEqual(body["versionId"] as? String, "v_31")
    }

    func testNoncashClaimRecoverIsJSONPostWithOriginalRequestIDOnly() throws {
        let key = RewardPledgeIdentity.businessKey(ruleVersion: "r1", eligibility: "THEME", beneficiary: "2", rewardScope: "THEME-12")
        let original = RewardPledgeUnknown(ownerID: "2", storeID: "8", businessKey: key,
                                           requestID: RewardPledgeIdentity.requestID(for: key), kind: "claim")
        let request = try RewardPledgeRequests.query(original: original, proposedRequestID: original.requestID,
                                                     baseURL: pledgeBase, token: "test-token")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/rewards/noncash/claims/recover")
        let body = try pledgeBody(request)
        XCTAssertEqual(Set(body.keys), ["requestId"])
        XCTAssertEqual(body["requestId"] as? String, original.requestID)
        XCTAssertThrowsError(try RewardPledgeRequests.query(original: original, proposedRequestID: "different",
                                                            baseURL: pledgeBase, token: "test-token"))
    }

    func testNoncashCaseOpenIsJSONPostWithAwardVersionReasonAndNeverCash() throws {
        let request = try RewardPledgeRequests.openCase(awardID: "aw_9", versionID: "v_31", reason: "NOT_HONOURED",
                                                        baseURL: pledgeBase, token: "test-token")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/rewards/noncash/cases")
        let body = try pledgeBody(request)
        XCTAssertEqual(Set(body.keys), ["awardId", "versionId", "reason"])
        XCTAssertEqual(body["reason"] as? String, "NOT_HONOURED")
        XCTAssertThrowsError(try RewardPledgeRequests.openCase(awardID: "aw_9", versionID: "v_31", reason: "CASH_REFUND",
                                                               baseURL: pledgeBase, token: "test-token"))
    }

    func testFulfilmentExpireIsJSONPostWithAwardIDOnly() throws {
        let request = try RewardPledgeRequests.expire(awardID: "aw_9", baseURL: pledgeBase, token: "test-token")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/reward-pledge/fulfilment/expire")
        XCTAssertNil(request.url?.query)
        let body = try pledgeBody(request)
        XCTAssertEqual(Set(body.keys), ["awardId"])
        XCTAssertEqual(body["awardId"] as? String, "aw_9")
    }

    func testOwnedPledgesIsGetWithoutQueryOrBody() throws {
        let request = try RewardPledgeRequests.ownedPledges(baseURL: pledgeBase, token: "test-token")
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/reward-pledge/pledges")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
    }

    func testReviewQueueIsGetWithoutQueryOrBody() throws {
        let request = try RewardPledgeRequests.reviewQueue(baseURL: pledgeBase, token: "test-token")
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/reward-pledge/review")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
    }
}
