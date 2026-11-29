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

    // MARK: Slice 2 (11-29): fulfilment, ops, pledge lifecycle, noncash reads. Request shape plus list decoders only.

    private let pledgeAwardsJSON = #"{"code":200,"msg":"ok","data":[{"awardId":"aw_9","versionId":"v_31","ruleVersion":"r1","rewardScope":"THEME-12","factRef":"THEME:12:session:880","state":"GRANTED","requestId":"req_k60_claim_0001","historyId":5521},{"awardId":"aw_10","versionId":"v_31","ruleVersion":"r1","rewardScope":"THEME-12","factRef":"THEME:12:session:881","state":"REDEEMED","requestId":"req_k60_claim_0002","historyId":null}]}"#

    private func assertPledgeAwardRows(_ rows: [RewardPledgeAwardRow]) {
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows.first?.awardId, "aw_9")
        XCTAssertEqual(rows.first?.versionId, "v_31")
        XCTAssertEqual(rows.first?.ruleVersion, "r1")
        XCTAssertEqual(rows.first?.rewardScope, "THEME-12")
        XCTAssertEqual(rows.first?.factRef, "THEME:12:session:880")
        XCTAssertEqual(rows.first?.themeSubjectID, "12")
        XCTAssertEqual(rows.first?.state, "GRANTED")
        XCTAssertEqual(rows.first?.requestId, "req_k60_claim_0001")
        XCTAssertEqual(rows.first?.historyId, "5521")
        XCTAssertEqual(rows.last?.state, "REDEEMED")
        XCTAssertNil(rows.last?.historyId)
    }

    private func assertPledgeBareGet(_ request: URLRequest, path: String) {
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, path)
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
    }

    private func assertPledgeBarePost(_ request: URLRequest, path: String) {
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, path)
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
    }

    func testFulfilmentPreviewIsJSONPostWithAwardIDOnly() throws {
        let request = try RewardPledgeRequests.preview(awardID: "aw_9", baseURL: pledgeBase, token: "test-token")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/reward-pledge/fulfilment/preview")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try pledgeBody(request)
        XCTAssertEqual(Set(body.keys), ["awardId"])
        XCTAssertEqual(body["awardId"] as? String, "aw_9")
    }

    func testFulfilmentRedeemIsJSONPostWithAwardIDAndExplicitConfirm() throws {
        let request = try RewardPledgeRequests.redeem(awardID: "aw_9", baseURL: pledgeBase, token: "test-token")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/reward-pledge/fulfilment/redeem")
        XCTAssertNil(request.url?.query)
        let body = try pledgeBody(request)
        XCTAssertEqual(Set(body.keys), ["awardId", "confirm"])
        XCTAssertEqual(body["confirm"] as? String, "true")
        XCTAssertThrowsError(try RewardPledgeRequests.redeem(awardID: " ", baseURL: pledgeBase, token: "test-token"))
    }

    func testFulfilmentStoreAwardsIsBareGetAndDecodesAwardRows() throws {
        let request = try RewardPledgeRequests.storeAwards(baseURL: pledgeBase, token: "test-token")
        assertPledgeBareGet(request, path: "/api/reward-pledge/fulfilment/awards")
        let rows = try RewardPledgeAwardRow.decodeList(Data(pledgeAwardsJSON.utf8))
        assertPledgeAwardRows(rows)
    }

    func testFulfilmentResolveIsJSONPostWithTrimmedCodeOnly() throws {
        let request = try RewardPledgeRequests.resolve(code: "  QR-7781-K60  ", baseURL: pledgeBase, token: "test-token")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/reward-pledge/fulfilment/resolve")
        let body = try pledgeBody(request)
        XCTAssertEqual(Set(body.keys), ["code"])
        XCTAssertEqual(body["code"] as? String, "QR-7781-K60")
        XCTAssertThrowsError(try RewardPledgeRequests.resolve(code: "   ", baseURL: pledgeBase, token: "test-token"))
    }

    func testOpsReceiptIsBareGetWithOpAndKeyInPath() throws {
        let request = try RewardPledgeRequests.readOp(op: "submit", key: "pl_4_v2", baseURL: pledgeBase, token: "test-token")
        assertPledgeBareGet(request, path: "/api/reward-pledge/ops/submit/pl_4_v2")
        XCTAssertThrowsError(try RewardPledgeRequests.readOp(op: "payout", key: "pl_4_v2", baseURL: pledgeBase, token: "test-token"))
        XCTAssertThrowsError(try RewardPledgeRequests.readOp(op: "submit", key: "../x", baseURL: pledgeBase, token: "test-token"))
    }

    func testPledgeSubmitIsBarePostWithPledgeIDInPath() throws {
        let request = try RewardPledgeRequests.submit(pledgeID: "pl_4", baseURL: pledgeBase, token: "test-token")
        assertPledgeBarePost(request, path: "/api/reward-pledge/pl_4/submit")
    }

    func testPledgeConfirmIsBarePostWithPledgeIDInPath() throws {
        let request = try RewardPledgeRequests.confirm(pledgeID: "pl_4", baseURL: pledgeBase, token: "test-token")
        assertPledgeBarePost(request, path: "/api/reward-pledge/pl_4/confirm")
    }

    func testPledgeReadIsBareGetWithPledgeIDInPath() throws {
        let request = try RewardPledgeRequests.readPledge(pledgeID: "pl_4", baseURL: pledgeBase, token: "test-token")
        assertPledgeBareGet(request, path: "/api/reward-pledge/pl_4")
        XCTAssertEqual(RewardPledgeRoutes.operation(request, baseURL: pledgeBase), "readPledge")
    }

    func testPledgeFreezeIsJSONPostWithRuleVersionOnly() throws {
        let request = try RewardPledgeRequests.freeze(pledgeID: "pl_4", ruleVersion: " r2 ", baseURL: pledgeBase, token: "test-token")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/reward-pledge/pl_4/freeze")
        let body = try pledgeBody(request)
        XCTAssertEqual(Set(body.keys), ["ruleVersion"])
        XCTAssertEqual(body["ruleVersion"] as? String, "r2")
    }

    func testPledgeStatsIsBareGetWithPledgeIDInPath() throws {
        let request = try RewardPledgeRequests.stats(pledgeID: "pl_4", baseURL: pledgeBase, token: "test-token")
        assertPledgeBareGet(request, path: "/api/reward-pledge/pl_4/stats")
    }

    func testVersionHoldIsBarePostWithVersionIDInPath() throws {
        let request = try RewardPledgeRequests.hold(versionID: "v_31", baseURL: pledgeBase, token: "test-token")
        assertPledgeBarePost(request, path: "/api/reward-pledge/versions/v_31/hold")
        XCTAssertEqual(RewardPledgeRoutes.operation(request, baseURL: pledgeBase), "hold")
    }

    func testVersionWithdrawIsBarePostWithVersionIDInPath() throws {
        let request = try RewardPledgeRequests.withdraw(versionID: "v_31", baseURL: pledgeBase, token: "test-token")
        assertPledgeBarePost(request, path: "/api/reward-pledge/versions/v_31/withdraw")
        XCTAssertEqual(RewardPledgeRoutes.operation(request, baseURL: pledgeBase), "withdraw")
    }

    func testAwardReturnToPoolIsBarePostWithAwardIDInPath() throws {
        let request = try RewardPledgeRequests.returnToPool(awardID: "aw_9", baseURL: pledgeBase, token: "test-token")
        assertPledgeBarePost(request, path: "/api/reward-pledge/awards/aw_9/return-to-pool")
        XCTAssertEqual(RewardPledgeRoutes.operation(request, baseURL: pledgeBase), "return")
    }

    func testReviewVersionIsBareGetWithVersionIDInPath() throws {
        let request = try RewardPledgeRequests.reviewVersion(versionID: "v_31", baseURL: pledgeBase, token: "test-token")
        assertPledgeBareGet(request, path: "/api/reward-pledge/review/v_31")
    }

    func testNoncashCaseReadIsBareGetWithCaseIDInPath() throws {
        let request = try RewardPledgeRequests.readCase(caseID: "case_77", baseURL: pledgeBase, token: "test-token")
        assertPledgeBareGet(request, path: "/api/rewards/noncash/cases/case_77")
    }

    func testNoncashListIsBareGetAndDecodesAwardRows() throws {
        let request = try RewardPledgeRequests.list(baseURL: pledgeBase, token: "test-token")
        assertPledgeBareGet(request, path: "/api/rewards/noncash")
        let rows = try RewardPledgeAwardRow.decodeList(Data(pledgeAwardsJSON.utf8))
        assertPledgeAwardRows(rows)
    }

    func testNoncashDetailIsBareGetWithAwardIDInPath() throws {
        let request = try RewardPledgeRequests.detail(awardID: "aw_9", baseURL: pledgeBase, token: "test-token")
        assertPledgeBareGet(request, path: "/api/rewards/noncash/aw_9")
        XCTAssertThrowsError(try RewardPledgeRequests.detail(awardID: "aw/9", baseURL: pledgeBase, token: "test-token"))
    }

    func testNoncashOfferIsGetWithBranchAndSubjectQuery() throws {
        let request = try RewardPledgeRequests.offer(versionID: "v_31", subjectID: "12", baseURL: pledgeBase, token: "test-token")
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/rewards/noncash/versions/v_31")
        XCTAssertEqual(request.url?.query, "branch=THEME&subjectId=12")
        XCTAssertNil(request.httpBody)
    }

    func testNoncashSubjectCatalogIsBareGetWithSubjectIDInPath() throws {
        let request = try RewardPledgeRequests.catalog(subjectID: "12", baseURL: pledgeBase, token: "test-token")
        assertPledgeBareGet(request, path: "/api/rewards/noncash/subjects/12")
        XCTAssertThrowsError(try RewardPledgeRequests.catalog(subjectID: "12/x", baseURL: pledgeBase, token: "test-token"))
    }

    func testPledgeDraftIsJSONPostWithCouponSupplyAndWindowFromCoupon() throws {
        let couponJSON = #"{"id":3,"name":"Free tea","startTime":"2026-10-21 00:00:00","endTime":"2026-10-22 00:00:00"}"#
        let coupon = try JSONDecoder().decode(CouponDefinition.self, from: Data(couponJSON.utf8))
        let supply = try RewardPledgeRequests.Supply(coupon: coupon, supplyRef: " counter ", terms: " show the card ", quantity: 2,
                                                     requestID: "draft-k60-1")
        let request = try RewardPledgeRequests.draft(supply, baseURL: pledgeBase, token: "test-token")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/reward-pledge/drafts")
        XCTAssertNil(request.url?.query)
        let body = try pledgeBody(request)
        XCTAssertEqual(Set(body.keys), ["requestId", "couponId", "supplyRef", "terms", "quantity", "serviceStart", "serviceEnd",
                                        "redeemStart", "redeemEnd", "rewardKind"])
        XCTAssertEqual(body["requestId"] as? String, "draft-k60-1")
        XCTAssertEqual(body["couponId"] as? Int, 3)
        XCTAssertEqual(body["supplyRef"] as? String, "counter")
        XCTAssertEqual(body["terms"] as? String, "show the card")
        XCTAssertEqual(body["quantity"] as? Int, 2)
        XCTAssertEqual(body["rewardKind"] as? String, "NON_CASH")
        let start = (body["serviceStart"] as? NSNumber)?.int64Value ?? 0
        let end = (body["serviceEnd"] as? NSNumber)?.int64Value ?? 0
        XCTAssertGreaterThan(end, start)
        XCTAssertEqual((body["redeemStart"] as? NSNumber)?.int64Value, start)
        XCTAssertEqual((body["redeemEnd"] as? NSNumber)?.int64Value, end)
        XCTAssertThrowsError(try RewardPledgeRequests.Supply(coupon: coupon, supplyRef: "counter", terms: "card", quantity: 0, requestID: "draft-k60-2"))
    }
}
