import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 26): the cooperation writes
/// of MP `pages/coop/list` (`declineApply`, `withdrawApply`, `confirmReg`), `pages/coop/invite-detail`
/// (`submitPerks`, review, read receipt, handle), `pages/merchant/decor/perks` (template save/delete),
/// `pages/topic/merchantinfo` (offer enroll/withdraw, circle-supply reconfirm/pause) and
/// `subpackageMember/complaint` (report). Request shape only: every write goes through the real
/// `CoopFlowService.perform` on a recording transport that is opened inside the test; the shipped default
/// (`dormantWritesEnabled: false`, no approval) still sends nothing. Synthetic host and token only.
@MainActor final class K60CoopMerchantWriteContractTests: XCTestCase {
    private final class CoopWriteRecorder: CoopFlowOfflineHTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let next = replies.isEmpty ? "{\"code\":500}" : replies.removeFirst()
            return (Data(next.utf8), 200)
        }
    }

    private let coopWriteBase = URL(string: "https://coop.example.test/")!

    /// Opens the dormant writes for this test only, and grants the protected kinds for the same endpoint.
    private func openCoopWriter(_ t: CoopWriteRecorder) throws -> CoopFlowService {
        CoopFlowService(configuration: try APIConfiguration(baseURL: coopWriteBase), transport: t,
                        dormantWritesEnabled: true,
                        protectedDispatch: CoopFlowProtectedDispatch(operations: Set(CoopFlowProtectedOperation.allCases), endpoint: coopWriteBase))
    }

    private func shippedCoopWriter(_ t: CoopWriteRecorder) throws -> CoopFlowService {
        CoopFlowService(configuration: try APIConfiguration(baseURL: coopWriteBase), transport: t)
    }

    private func coopWriteSession() throws -> CoopFlowSession {
        try CoopFlowSession(accountID: 31, epoch: 1, token: "synthetic-coop-token")
    }

    private func coopWriteBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    private func assertCoopWrite(_ request: URLRequest, _ path: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(request.httpMethod, "POST", file: file, line: line)
        XCTAssertEqual(request.url?.path, path, file: file, line: line)
        XCTAssertNil(request.url?.query, file: file, line: line)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json", file: file, line: line)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-coop-token", file: file, line: line)
    }

    // MARK: pages/coop/list

    func testPoolDeclineIsJSONPostWithApplyIDAndScope() async throws {
        let t = CoopWriteRecorder()
        t.replies = [#"{"code":200,"msg":"已拒绝","data":{"applyId":611,"status":2}}"#]
        let result = try await openCoopWriter(t).perform(.decline(applyID: 611, scope: "CHAPTER"), session: try coopWriteSession())
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        assertCoopWrite(request, "/api/coop/pool/decline")
        let body = try coopWriteBody(request)
        XCTAssertEqual(Set(body.keys), ["applyId", "scope"])
        XCTAssertEqual(body["applyId"] as? Int, 611)
        XCTAssertEqual(body["scope"] as? String, "CHAPTER")
        XCTAssertEqual(result["status"].integer, 2)
    }

    func testPoolDeclineWithoutScopeSendsApplyIDOnly() async throws {
        let t = CoopWriteRecorder()
        t.replies = [#"{"code":200,"data":{}}"#]
        _ = try await openCoopWriter(t).perform(.decline(applyID: 611, scope: ""), session: try coopWriteSession())
        let body = try coopWriteBody(try XCTUnwrap(t.requests.first))
        XCTAssertEqual(Set(body.keys), ["applyId"])
    }

    func testPoolWithdrawIsJSONPostWithTopicAndClubID() async throws {
        let t = CoopWriteRecorder()
        t.replies = [#"{"code":200,"msg":"已撤回","data":{"topicId":5012,"withdrawn":true}}"#]
        let result = try await openCoopWriter(t).perform(.withdraw(topicID: 5012, clubID: 77), session: try coopWriteSession())
        let request = try XCTUnwrap(t.requests.first)
        assertCoopWrite(request, "/api/coop/pool/withdraw")
        let body = try coopWriteBody(request)
        XCTAssertEqual(Set(body.keys), ["topicId", "clubId"])
        XCTAssertEqual(body["topicId"] as? Int, 5012)
        XCTAssertEqual(body["clubId"] as? Int, 77)
        XCTAssertEqual(result["withdrawn"].flag, true)
    }

    func testCandidatesConfirmIsJSONPostWithRegistrationIDAndScope() async throws {
        let t = CoopWriteRecorder()
        t.replies = [#"{"code":200,"msg":"已占位","data":{"registrationId":712,"status":"CONFIRMED","autoRejected":2}}"#]
        let result = try await openCoopWriter(t).perform(.confirm(registrationID: 712, scope: "NODE"), session: try coopWriteSession())
        let request = try XCTUnwrap(t.requests.first)
        assertCoopWrite(request, "/api/coop/candidates/confirm")
        let body = try coopWriteBody(request)
        XCTAssertEqual(Set(body.keys), ["registrationId", "scope"])
        XCTAssertEqual(body["registrationId"] as? Int, 712)
        XCTAssertEqual(body["scope"] as? String, "NODE")
        XCTAssertEqual(result["status"].text, "CONFIRMED")
        XCTAssertEqual(result["autoRejected"].integer, 2)
    }

    func testCandidatesRejectIsJSONPostWithRegistrationIDOnly() async throws {
        let t = CoopWriteRecorder()
        t.replies = [#"{"code":200,"data":{"registrationId":713,"status":"REJECTED"}}"#]
        let result = try await openCoopWriter(t).perform(.reject(registrationID: 713, scope: nil), session: try coopWriteSession())
        let request = try XCTUnwrap(t.requests.first)
        assertCoopWrite(request, "/api/coop/candidates/reject")
        let body = try coopWriteBody(request)
        XCTAssertEqual(Set(body.keys), ["registrationId"])
        XCTAssertEqual(body["registrationId"] as? Int, 713)
        XCTAssertEqual(result["status"].text, "REJECTED")
    }

    func testPoolAndCandidateWritesWithoutPositiveIDSendNothing() async throws {
        let t = CoopWriteRecorder()
        let service = try openCoopWriter(t)
        let session = try coopWriteSession()
        let operations: [CoopFlowMutation] = [.decline(applyID: 0, scope: nil), .withdraw(topicID: 0, clubID: 77), .withdraw(topicID: 5012, clubID: 0),
                                              .confirm(registrationID: 0, scope: nil), .reject(registrationID: -1, scope: nil)]
        for operation in operations {
            do { _ = try await service.perform(operation, session: session); XCTFail("id must be positive") }
            catch { XCTAssertEqual(error as? CoopFlowFailure, .invalid("id")) }
        }
        XCTAssertTrue(t.requests.isEmpty)
    }

    // MARK: pages/merchant/decor/perks

    func testPerkTemplateSaveIsJSONPostWithMPFieldsAndDecodesNewID() async throws {
        let t = CoopWriteRecorder()
        t.replies = [#"{"code":200,"msg":"保存成功","data":{"id":91}}"#]
        let template = try CoopFlowPerkTemplate(name: "  招牌拿铁一杯 ", type: 1, retailValue: Decimal(string: "32.5")!,
                                                unitCost: Decimal(string: "9.8")!, quota: 50, validEnd: nil)
        let result = try await openCoopWriter(t).perform(.createTemplate(template), session: try coopWriteSession())
        let request = try XCTUnwrap(t.requests.first)
        assertCoopWrite(request, "/api/coop/perk-template/save")
        let body = try coopWriteBody(request)
        XCTAssertEqual(Set(body.keys), ["name", "perkType", "retailValue", "unitCost", "quota", "validEnd"])
        XCTAssertEqual(body["name"] as? String, "招牌拿铁一杯")
        XCTAssertEqual(body["perkType"] as? Int, 1)
        XCTAssertEqual((body["retailValue"] as? NSNumber)?.doubleValue, 32.5)
        XCTAssertEqual((body["unitCost"] as? NSNumber)?.doubleValue, 9.8)
        XCTAssertEqual(body["quota"] as? Int, 50)
        XCTAssertTrue(body["validEnd"] is NSNull)
        XCTAssertEqual(result["id"].integer, 91)
    }

    func testPerkTemplateSaveWithoutCostOmitsUnitCostAndZeroIDIsAmbiguous() async throws {
        let t = CoopWriteRecorder()
        t.replies = [#"{"code":200,"data":{"id":0}}"#]
        let template = try CoopFlowPerkTemplate(name: "甜点", type: 0, retailValue: 18, unitCost: nil, quota: 5, validEnd: nil)
        do {
            _ = try await openCoopWriter(t).perform(.createTemplate(template), session: try coopWriteSession())
            XCTFail("a save without a new id is not confirmed")
        } catch { XCTAssertEqual(error as? CoopFlowFailure, .ambiguous) }
        let body = try coopWriteBody(try XCTUnwrap(t.requests.first))
        XCTAssertEqual(Set(body.keys), ["name", "perkType", "retailValue", "quota", "validEnd"])
    }

    func testPerkTemplateDeleteIsJSONPostWithIDOnly() async throws {
        let t = CoopWriteRecorder()
        t.replies = [#"{"code":200,"msg":"删除成功","data":{"id":91,"deleted":true}}"#]
        let result = try await openCoopWriter(t).perform(.deleteTemplate(id: 91), session: try coopWriteSession())
        let request = try XCTUnwrap(t.requests.first)
        assertCoopWrite(request, "/api/coop/perk-template/delete")
        let body = try coopWriteBody(request)
        XCTAssertEqual(Set(body.keys), ["id"])
        XCTAssertEqual(body["id"] as? Int, 91)
        XCTAssertEqual(result["deleted"].flag, true)
    }

    // MARK: pages/coop/invite-detail

    func testPerksAttachIsJSONPostWithInviteIDAndTemplateIDsAndDecodesCount() async throws {
        let t = CoopWriteRecorder()
        t.replies = [#"{"code":200,"data":{"count":2}}"#]
        let result = try await openCoopWriter(t).perform(.attachPerks(inviteID: 802, templateIDs: [91, 93]), session: try coopWriteSession())
        let request = try XCTUnwrap(t.requests.first)
        assertCoopWrite(request, "/api/coop/perks/attach")
        let body = try coopWriteBody(request)
        XCTAssertEqual(Set(body.keys), ["inviteId", "templateIds"])
        XCTAssertEqual(body["inviteId"] as? Int, 802)
        XCTAssertEqual(body["templateIds"] as? [Int], [91, 93])
        XCTAssertEqual(result["count"].integer, 2)
    }

    func testPerksAttachWithEmptyOrDuplicateTemplatesSendsNothing() async throws {
        let t = CoopWriteRecorder()
        let service = try openCoopWriter(t)
        let session = try coopWriteSession()
        for templates in [[Int](), [91, 91]] {
            do { _ = try await service.perform(.attachPerks(inviteID: 802, templateIDs: templates), session: session); XCTFail("invalid templates") }
            catch { XCTAssertEqual(error as? CoopFlowFailure, .invalid("templates")) }
        }
        XCTAssertTrue(t.requests.isEmpty)
    }

    func testReviewSaveIsJSONPostWithTopicToIDRatingAndComment() async throws {
        let t = CoopWriteRecorder()
        t.replies = [#"{"code":200,"msg":"评价成功","data":{"id":301,"rating":5}}"#]
        let result = try await openCoopWriter(t).perform(.review(topicID: 5013, memberID: 77, rating: 5, comment: "准时又热情"), session: try coopWriteSession())
        let request = try XCTUnwrap(t.requests.first)
        assertCoopWrite(request, "/api/coop/review/save")
        let body = try coopWriteBody(request)
        XCTAssertEqual(Set(body.keys), ["topicId", "toId", "rating", "comment"])
        XCTAssertEqual(body["topicId"] as? Int, 5013)
        XCTAssertEqual(body["toId"] as? Int, 77)
        XCTAssertEqual(body["rating"] as? Int, 5)
        XCTAssertEqual(body["comment"] as? String, "准时又热情")
        XCTAssertEqual(result["id"].integer, 301)
    }

    func testReviewSaveOutOfRangeRatingSendsNothing() async throws {
        let t = CoopWriteRecorder()
        do {
            _ = try await openCoopWriter(t).perform(.review(topicID: 5013, memberID: 77, rating: 6, comment: nil), session: try coopWriteSession())
            XCTFail("rating 6 must not be sent")
        } catch { XCTAssertEqual(error as? CoopFlowFailure, .invalid("rating")) }
        XCTAssertTrue(t.requests.isEmpty)
    }

    /// The invitee's read receipt is not a merchant or money write, so it is sent by the shipped default service.
    func testInviteReadIsJSONPostWithIDOnlyEvenWithWritesClosed() async throws {
        let t = CoopWriteRecorder()
        t.replies = [#"{"code":200,"data":{"id":802,"readAt":"2026-11-30 09:00:00"}}"#]
        let result = try await shippedCoopWriter(t).markInviteRead(inviteID: 802, session: try coopWriteSession())
        let request = try XCTUnwrap(t.requests.first)
        assertCoopWrite(request, "/api/coop/invite/read")
        let body = try coopWriteBody(request)
        XCTAssertEqual(Set(body.keys), ["id"])
        XCTAssertEqual(body["id"] as? Int, 802)
        XCTAssertEqual(result["readAt"].text, "2026-11-30 09:00:00")
    }

    func testHandleAcceptIsJSONPostWithIDStatusAndHandleReason() async throws {
        let t = CoopWriteRecorder()
        t.replies = [#"{"code":200,"msg":"已接受","data":{"id":802,"status":1}}"#]
        let result = try await openCoopWriter(t).perform(.handle(inviteID: 802, action: .accept, reason: "周末可承接"), session: try coopWriteSession())
        let request = try XCTUnwrap(t.requests.first)
        assertCoopWrite(request, "/api/coop/handle")
        let body = try coopWriteBody(request)
        XCTAssertEqual(Set(body.keys), ["id", "status", "handleReason"])
        XCTAssertEqual(body["id"] as? Int, 802)
        XCTAssertEqual(body["status"] as? Int, 1)
        XCTAssertEqual(body["handleReason"] as? String, "周末可承接")
        XCTAssertEqual(result["status"].integer, 1)
    }

    func testHandleCancelSendsReasonAsMessage() async throws {
        let t = CoopWriteRecorder()
        t.replies = [#"{"code":200,"data":{"id":801,"status":3}}"#]
        _ = try await openCoopWriter(t).perform(.handle(inviteID: 801, action: .cancel, reason: "时间冲突"), session: try coopWriteSession())
        let body = try coopWriteBody(try XCTUnwrap(t.requests.first))
        XCTAssertEqual(Set(body.keys), ["id", "status", "message"])
        XCTAssertEqual(body["status"] as? Int, 3)
        XCTAssertEqual(body["message"] as? String, "时间冲突")
    }

    func testSupplyStationAcceptAddsStationIDOnTheHandlePath() async throws {
        let t = CoopWriteRecorder()
        t.replies = [#"{"code":200,"data":{"id":802,"status":1,"supplyStationId":12}}"#]
        _ = try await openCoopWriter(t).acceptSupplyStation(inviteID: 802, reason: nil, supplyStationID: 12, session: try coopWriteSession())
        let request = try XCTUnwrap(t.requests.first)
        assertCoopWrite(request, "/api/coop/handle")
        let body = try coopWriteBody(request)
        XCTAssertEqual(Set(body.keys), ["id", "status", "supplyStationId"])
        XCTAssertEqual(body["supplyStationId"] as? Int, 12)
    }

    // MARK: pages/topic/merchantinfo

    func testOfferEnrollPerkIsJSONPostWithChapterTermsTemplateAndQuota() async throws {
        let t = CoopWriteRecorder()
        t.replies = [#"{"code":200,"msg":"报名成功","data":{"offerId":4401,"status":"PENDING"}}"#]
        let fields: [String: CoopFlowJSON] = ["chapterId": .id(220), "termsMode": .string("PERK"), "perkTemplateId": .id(91),
                                             "quotaTotal": .id(30), "id": .id(9), "merchantId": .id(31), "status": .id(1)]
        let result = try await openCoopWriter(t).perform(.enrollOffer(fields: fields), session: try coopWriteSession())
        let request = try XCTUnwrap(t.requests.first)
        assertCoopWrite(request, "/api/coop/offer/enroll")
        let body = try coopWriteBody(request)
        XCTAssertEqual(Set(body.keys), ["chapterId", "termsMode", "perkTemplateId", "quotaTotal"])
        XCTAssertEqual(body["chapterId"] as? Int, 220)
        XCTAssertEqual(body["termsMode"] as? String, "PERK")
        XCTAssertEqual(body["perkTemplateId"] as? Int, 91)
        XCTAssertEqual(body["quotaTotal"] as? Int, 30)
        XCTAssertEqual(result["offerId"].integer, 4401)
        XCTAssertEqual(result["status"].text, "PENDING")
    }

    func testOfferEnrollRevshareSendsPerHeadFeeAndRejectsPerkFields() async throws {
        let t = CoopWriteRecorder()
        t.replies = [#"{"code":200,"data":{"offerId":4402}}"#]
        let service = try openCoopWriter(t)
        let session = try coopWriteSession()
        _ = try await service.perform(.enrollOffer(fields: ["chapterId": .id(220), "termsMode": .string("REVSHARE"), "perHeadFee": .number(Decimal(string: "12.5")!)]), session: session)
        let body = try coopWriteBody(try XCTUnwrap(t.requests.first))
        XCTAssertEqual(Set(body.keys), ["chapterId", "termsMode", "perHeadFee"])
        XCTAssertEqual((body["perHeadFee"] as? NSNumber)?.doubleValue, 12.5)
        do {
            _ = try await service.perform(.enrollOffer(fields: ["chapterId": .id(220), "termsMode": .string("REVSHARE"), "perHeadFee": .id(5), "quotaTotal": .id(3)]), session: session)
            XCTFail("revshare with a quota must not be sent")
        } catch { XCTAssertEqual(error as? CoopFlowFailure, .invalid("perHeadFee")) }
        XCTAssertEqual(t.requests.count, 1)
    }

    func testOfferWithdrawIsJSONPostWithOfferIDAndTrimmedReasonAndNeedsEnrollmentPaused() async throws {
        let t = CoopWriteRecorder()
        t.replies = [#"{"code":200,"msg":"已退出","data":{"offerId":4401,"enrollmentPaused":true}}"#]
        let result = try await openCoopWriter(t).perform(.withdrawOffer(id: 4401, reason: "  店铺装修 "), session: try coopWriteSession())
        let request = try XCTUnwrap(t.requests.first)
        assertCoopWrite(request, "/api/coop/offer/withdraw")
        let body = try coopWriteBody(request)
        XCTAssertEqual(Set(body.keys), ["offerId", "reason"])
        XCTAssertEqual(body["offerId"] as? Int, 4401)
        XCTAssertEqual(body["reason"] as? String, "店铺装修")
        XCTAssertEqual(result["enrollmentPaused"].flag, true)
    }

    func testOfferWithdrawWithoutEnrollmentPausedIsAmbiguousAndBlankReasonSendsNothing() async throws {
        let t = CoopWriteRecorder()
        t.replies = [#"{"code":200,"data":{"offerId":4401}}"#]
        let service = try openCoopWriter(t)
        let session = try coopWriteSession()
        do { _ = try await service.perform(.withdrawOffer(id: 4401, reason: "店铺装修"), session: session); XCTFail("unconfirmed") }
        catch { XCTAssertEqual(error as? CoopFlowFailure, .ambiguous) }
        do { _ = try await service.perform(.withdrawOffer(id: 4401, reason: "   "), session: session); XCTFail("blank reason") }
        catch { XCTAssertEqual(error as? CoopFlowFailure, .invalid("reason")) }
        XCTAssertEqual(t.requests.count, 1)
    }

    func testCircleSupplyReconfirmAndPauseAreJSONPostsWithOfferIDOnly() async throws {
        let t = CoopWriteRecorder()
        t.replies = [#"{"code":200,"data":{"offerId":4401,"circleSupplyStatus":"ACTIVE"}}"#,
                     #"{"code":200,"data":{"offerId":4401,"circleSupplyStatus":"PAUSED"}}"#]
        let service = try openCoopWriter(t)
        let session = try coopWriteSession()
        let reconfirmed = try await service.perform(.reconfirmOffer(id: 4401), session: session)
        let paused = try await service.perform(.pauseOffer(id: 4401), session: session)
        XCTAssertEqual(t.requests.count, 2)
        assertCoopWrite(t.requests[0], "/api/coop/offer/circle-supply/reconfirm-current")
        assertCoopWrite(t.requests[1], "/api/coop/offer/circle-supply/pause")
        for request in t.requests {
            let body = try coopWriteBody(request)
            XCTAssertEqual(Set(body.keys), ["offerId"])
            XCTAssertEqual(body["offerId"] as? Int, 4401)
        }
        XCTAssertEqual(reconfirmed["circleSupplyStatus"].text, "ACTIVE")
        XCTAssertEqual(paused["circleSupplyStatus"].text, "PAUSED")
    }

    // MARK: subpackageMember/complaint

    func testComplaintReportIsJSONPostWithTopicIDAndReason() async throws {
        let t = CoopWriteRecorder()
        t.replies = [#"{"code":200,"msg":"已提交","data":{"id":55,"status":"PENDING"}}"#]
        let result = try await openCoopWriter(t).perform(.complaint(topicID: 5012, reason: "商家未按约提供权益"), session: try coopWriteSession())
        let request = try XCTUnwrap(t.requests.first)
        assertCoopWrite(request, "/api/coop/complaint/report")
        let body = try coopWriteBody(request)
        XCTAssertEqual(Set(body.keys), ["topicId", "reason"])
        XCTAssertEqual(body["topicId"] as? Int, 5012)
        XCTAssertEqual(body["reason"] as? String, "商家未按约提供权益")
        XCTAssertEqual(result["id"].integer, 55)
        XCTAssertEqual(result["status"].text, "PENDING")
    }

    func testComplaintRefusalKeepsServerSentence() async throws {
        let t = CoopWriteRecorder()
        t.replies = [#"{"code":409,"msg":"该主题已有处理中的投诉"}"#]
        do {
            _ = try await openCoopWriter(t).perform(.complaint(topicID: 5012, reason: "重复"), session: try coopWriteSession())
            XCTFail("refusal must surface")
        } catch { XCTAssertEqual(error as? CoopFlowFailure, .server(409, "该主题已有处理中的投诉")) }
    }

    // MARK: shipped default

    func testShippedServiceSendsNoCoopMerchantWrite() async throws {
        let t = CoopWriteRecorder()
        let service = try shippedCoopWriter(t)
        let session = try coopWriteSession()
        let operations: [CoopFlowMutation] = [
            .decline(applyID: 611, scope: nil), .withdraw(topicID: 5012, clubID: 77), .confirm(registrationID: 712, scope: nil),
            .reject(registrationID: 713, scope: nil), .deleteTemplate(id: 91), .attachPerks(inviteID: 802, templateIDs: [91]),
            .reconfirmOffer(id: 4401), .pauseOffer(id: 4401), .withdrawOffer(id: 4401, reason: "店铺装修"),
            .review(topicID: 5013, memberID: 77, rating: 4, comment: nil), .complaint(topicID: 5012, reason: "原因"),
            .handle(inviteID: 802, action: .accept, reason: nil),
            .enrollOffer(fields: ["chapterId": .id(220), "termsMode": .string("TRAFFIC")])
        ]
        for operation in operations {
            do { _ = try await service.perform(operation, session: session); XCTFail("\(operation.path) must stay closed") }
            catch { XCTAssertEqual(error as? CoopFlowFailure, .disabled) }
        }
        XCTAssertTrue(t.requests.isEmpty)
    }
}
