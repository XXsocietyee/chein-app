import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the cooperation reads (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 12):
/// MP `pages/coop/list`, `pages/coop/settlement-detail`, `pages/coop/invite`, `pages/coop/invite-detail`.
/// Drives the real `CoopFlowService.read` / `.settlement` through a recording transport. Reads only: no coop
/// write, deposit payment or settlement withdrawal is sent. Synthetic host and token only.
@MainActor final class K60CoopFlowReadContractTests: XCTestCase {
    private final class CoopReadRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let next = replies.isEmpty ? "{\"code\":500}" : replies.removeFirst()
            return (Data(next.utf8), 200)
        }
    }

    private func coopService(_ t: CoopReadRecorder) throws -> CoopFlowService {
        CoopFlowService(configuration: try APIConfiguration(baseURL: URL(string: "https://coop.example.test/")!), transport: t)
    }

    private func coopSession() throws -> CoopFlowSession {
        try CoopFlowSession(accountID: 31, epoch: 1, token: "synthetic-coop-token")
    }

    private func coopBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    private func coopQuery(_ request: URLRequest) -> [String: String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        var out: [String: String] = [:]
        for item in parts.queryItems ?? [] { out[item.name] = item.value ?? "" }
        return out
    }

    /// Every POST read: JSON content type, the raw token header, no query string.
    private func assertCoopPost(_ request: URLRequest, _ path: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(request.httpMethod, "POST", file: file, line: line)
        XCTAssertEqual(request.url?.path, path, file: file, line: line)
        XCTAssertNil(request.url?.query, file: file, line: line)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json", file: file, line: line)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-coop-token", file: file, line: line)
    }

    // MARK: pages/coop/list legs

    func testCoopListIsPostWithEmptyBodyAndDecodesSentAndReceivedInvites() async throws {
        let t = CoopReadRecorder()
        t.replies = [#"{"code":200,"msg":"操作成功","data":{"sent":[{"id":801,"topicId":5012,"topicName":"外滩夜游","chapterName":"第二章","status":0,"toName":"黄浦读书会","shareMode":2,"depositOwed":"50.00","createTime":"2026-11-20 10:00:00"}],"received":[{"id":802,"topicId":5013,"topicName":"武康路寻光","status":1,"fromName":"梧桐咖啡","message":"周末可承接","supplyStationId":12}]}}"#]
        let value = try await coopService(t).read(.invitations, session: try coopSession())
        let request = try XCTUnwrap(t.requests.first)
        assertCoopPost(request, "/api/coop/list")
        let body = try coopBody(request)
        XCTAssertTrue(body.isEmpty)
        let sent = try XCTUnwrap(value["sent"].rows)
        let received = try XCTUnwrap(value["received"].rows)
        XCTAssertEqual(sent.count, 1)
        XCTAssertEqual(sent[0]["id"].integer, 801)
        XCTAssertEqual(sent[0]["topicName"].text, "外滩夜游")
        XCTAssertEqual(sent[0]["chapterName"].text, "第二章")
        XCTAssertEqual(sent[0]["depositOwed"].text, "50.00")
        XCTAssertEqual(received[0]["fromName"].text, "梧桐咖啡")
        XCTAssertEqual(received[0]["message"].text, "周末可承接")
        XCTAssertEqual(received[0]["supplyStationId"].integer, 12)
    }

    func testPoolListIsPostWithEmptyBodyAndDecodesRows() async throws {
        let t = CoopReadRecorder()
        t.replies = [#"{"code":200,"data":{"total":1,"rows":[{"id":71,"topicId":5012,"topicTitle":"外滩夜游","reward":"每单 8 元","placeText":"黄浦区","canWithdraw":false}]}}"#]
        let value = try await coopService(t).read(.pool, session: try coopSession())
        let request = try XCTUnwrap(t.requests.first)
        assertCoopPost(request, "/api/coop/pool/list")
        let body = try coopBody(request)
        XCTAssertTrue(body.isEmpty)
        let rows = try XCTUnwrap(value["rows"].rows)
        XCTAssertEqual(value["total"].integer, 1)
        XCTAssertEqual(rows[0]["topicTitle"].text, "外滩夜游")
        XCTAssertEqual(rows[0]["reward"].text, "每单 8 元")
        XCTAssertEqual(rows[0]["canWithdraw"].flag, false)
    }

    func testPoolMineIsPostWithEmptyBodyAndDecodesApplicationArray() async throws {
        let t = CoopReadRecorder()
        t.replies = [#"{"code":200,"data":[{"applyId":91,"topicId":5012,"clubId":44,"clubName":"黄浦读书会","status":0,"canWithdraw":true}]}"#]
        let value = try await coopService(t).read(.applications, session: try coopSession())
        let request = try XCTUnwrap(t.requests.first)
        assertCoopPost(request, "/api/coop/pool/mine")
        let body = try coopBody(request)
        XCTAssertTrue(body.isEmpty)
        let rows = try XCTUnwrap(value.rows)
        XCTAssertEqual(rows[0]["applyId"].integer, 91)
        XCTAssertEqual(rows[0]["clubName"].text, "黄浦读书会")
        XCTAssertEqual(rows[0]["canWithdraw"].flag, true)
    }

    func testPoolReceivedIsPostWithEmptyBodyAndDecodesApplicationArray() async throws {
        let t = CoopReadRecorder()
        t.replies = [#"{"code":200,"data":[{"applyId":92,"topicId":5013,"clubId":45,"clubName":"徐汇夜跑团","scope":"MERCHANT","status":0}]}"#]
        let value = try await coopService(t).read(.receivedApplications, session: try coopSession())
        let request = try XCTUnwrap(t.requests.first)
        assertCoopPost(request, "/api/coop/pool/received")
        let rows = try XCTUnwrap(value.rows)
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows[0]["clubId"].integer, 45)
        XCTAssertEqual(rows[0]["scope"].text, "MERCHANT")
    }

    func testCandidatesReceivedIsPostWithEmptyBodyAndDecodesRegistrationRows() async throws {
        let t = CoopReadRecorder()
        t.replies = [#"{"code":200,"data":{"rows":[{"id":61,"topicId":5012,"memberId":2201,"name":"阿青","meta":"已完成 3 次承接","linkedInviteId":801}]}}"#]
        let value = try await coopService(t).read(.registrations, session: try coopSession())
        let request = try XCTUnwrap(t.requests.first)
        assertCoopPost(request, "/api/coop/candidates/received")
        let rows = try XCTUnwrap(value["rows"].rows)
        XCTAssertEqual(rows[0]["memberId"].integer, 2201)
        XCTAssertEqual(rows[0]["meta"].text, "已完成 3 次承接")
        XCTAssertEqual(rows[0]["linkedInviteId"].integer, 801)
    }

    func testCoopListWithoutSentRowsIsMalformed() async throws {
        let t = CoopReadRecorder()
        t.replies = [#"{"code":200,"data":{"received":[]}}"#]
        do {
            _ = try await coopService(t).read(.invitations, session: try coopSession())
            XCTFail("missing sent rows must not decode as an empty invite list")
        } catch {
            XCTAssertEqual(error as? CoopFlowFailure, .malformed)
        }
    }

    // MARK: pages/coop/settlement-detail (finance / mybiz / club summary)

    func testFinanceIsPostWithEmptyBodyAndSettlementDecodesIncomeAndArrival() async throws {
        let t = CoopReadRecorder()
        t.replies = [#"{"code":200,"data":{"topics":[{"topicId":5012,"topicName":"外滩夜游","myIncome":"128.50","settled":true,"myIncomeArrived":true},{"topicId":5013,"topicName":"武康路寻光","myIncome":null,"settled":false}]}}"#]
        let settlement = try await coopService(t).settlement(source: .finance, id: 5012, session: try coopSession())
        let request = try XCTUnwrap(t.requests.first)
        assertCoopPost(request, "/api/coop/finance")
        let body = try coopBody(request)
        XCTAssertTrue(body.isEmpty)
        XCTAssertEqual(settlement.id, 5012)
        XCTAssertEqual(settlement.amount.amount, Decimal(string: "128.50"))
        XCTAssertEqual(settlement.amount.currency, "CNY")
        XCTAssertEqual(settlement.status, "credited")
        XCTAssertEqual(settlement.payee, "organizer")
        XCTAssertEqual(settlement.record["topicName"].text, "外滩夜游")
    }

    func testMyBizIsPostWithEmptyBodyAndSettlementDecodesAmountPayeeAndStatus() async throws {
        let t = CoopReadRecorder()
        t.replies = [#"{"code":200,"data":{"settlements":[{"id":3301,"topicId":5012,"amount":"36.00","payeeType":"MERCHANT","status":0,"createTime":"2026-11-22 18:00:00"}]}}"#]
        let settlement = try await coopService(t).settlement(source: .mybiz, id: 3301, session: try coopSession())
        let request = try XCTUnwrap(t.requests.first)
        assertCoopPost(request, "/api/coop/mybiz")
        let body = try coopBody(request)
        XCTAssertTrue(body.isEmpty)
        XCTAssertEqual(settlement.amount.amount, Decimal(string: "36.00"))
        XCTAssertEqual(settlement.payee, "MERCHANT")
        XCTAssertEqual(settlement.status, "inTransit")
        XCTAssertEqual(settlement.record["createTime"].text, "2026-11-22 18:00:00")
    }

    func testClubSettlementSummaryIsPostWithClubIDAndOptionalPersonalFlag() async throws {
        let t = CoopReadRecorder()
        let reply = #"{"code":200,"data":{"topics":[{"topicId":5012,"topicName":"外滩夜游","income":"88.00","withdrawable":"40.00"}],"totalIncome":"88.00"}}"#
        t.replies = [reply, reply]
        let club = try await coopService(t).read(.clubSettlementSummary(clubID: 44, personal: false), session: try coopSession())
        let personal = try await coopService(t).read(.clubSettlementSummary(clubID: 44, personal: true), session: try coopSession())
        XCTAssertEqual(t.requests.count, 2)
        assertCoopPost(t.requests[0], "/api/club/settlement/summary")
        let first = try coopBody(t.requests[0])
        XCTAssertEqual(Set(first.keys), ["clubId"])
        XCTAssertEqual(first["clubId"] as? Int, 44)
        let second = try coopBody(t.requests[1])
        XCTAssertEqual(Set(second.keys), ["clubId", "personal"])
        XCTAssertEqual(second["personal"] as? Bool, true)
        let topics = try XCTUnwrap(club["topics"].rows)
        XCTAssertEqual(topics[0]["income"].text, "88.00")
        XCTAssertEqual(topics[0]["withdrawable"].text, "40.00")
        XCTAssertEqual(personal["totalIncome"].text, "88.00")
    }

    // MARK: perks, templates, review, credit, complaints, deposit

    func testPerkTemplateListIsPostWithEmptyBodyAndDecodesTemplateArray() async throws {
        let t = CoopReadRecorder()
        t.replies = [#"{"code":200,"data":[{"id":15,"name":"到店饮品立减","type":0,"retailValue":"18.00","quota":50,"validEnd":"2026-12-31"}]}"#]
        let value = try await coopService(t).read(.templates, session: try coopSession())
        let request = try XCTUnwrap(t.requests.first)
        assertCoopPost(request, "/api/coop/perk-template/list")
        let rows = try XCTUnwrap(value.rows)
        XCTAssertEqual(rows[0]["name"].text, "到店饮品立减")
        XCTAssertEqual(rows[0]["retailValue"].text, "18.00")
        XCTAssertEqual(rows[0]["quota"].integer, 50)
    }

    func testPerksListIsPostWithInviteIDAndDecodesPerkArray() async throws {
        let t = CoopReadRecorder()
        t.replies = [#"{"code":200,"data":[{"id":21,"templateId":15,"name":"到店饮品立减","quotaTotal":20,"quotaUsed":3}]}"#]
        let value = try await coopService(t).read(.perks(inviteID: 801), session: try coopSession())
        let request = try XCTUnwrap(t.requests.first)
        assertCoopPost(request, "/api/coop/perks/list")
        let body = try coopBody(request)
        XCTAssertEqual(Set(body.keys), ["inviteId"])
        XCTAssertEqual(body["inviteId"] as? Int, 801)
        let rows = try XCTUnwrap(value.rows)
        XCTAssertEqual(rows[0]["quotaTotal"].integer, 20)
        XCTAssertEqual(rows[0]["quotaUsed"].integer, 3)
    }

    func testReviewSummaryIsPostWithToIDAndDecodesScore() async throws {
        let t = CoopReadRecorder()
        t.replies = [#"{"code":200,"data":{"toId":2201,"avgRating":"4.8","count":12,"tags":["守时","讲解清楚"]}}"#]
        let value = try await coopService(t).read(.reviewSummary(memberID: 2201), session: try coopSession())
        let request = try XCTUnwrap(t.requests.first)
        assertCoopPost(request, "/api/coop/review/summary")
        let body = try coopBody(request)
        XCTAssertEqual(Set(body.keys), ["toId"])
        XCTAssertEqual(body["toId"] as? Int, 2201)
        XCTAssertEqual(value["avgRating"].text, "4.8")
        XCTAssertEqual(value["count"].integer, 12)
        XCTAssertEqual(value["tags"].rows?.count, 2)
    }

    func testCreditIsPostWithOptionalMemberIDAndDecodesLevel() async throws {
        let t = CoopReadRecorder()
        let reply = #"{"code":200,"data":{"memberId":2201,"score":92,"level":"A","completed":18,"complaints":0}}"#
        t.replies = [reply, reply]
        let other = try await coopService(t).read(.credit(memberID: 2201), session: try coopSession())
        _ = try await coopService(t).read(.credit(memberID: nil), session: try coopSession())
        assertCoopPost(t.requests[0], "/api/coop/credit")
        let first = try coopBody(t.requests[0])
        XCTAssertEqual(Set(first.keys), ["memberId"])
        XCTAssertEqual(first["memberId"] as? Int, 2201)
        let mine = try coopBody(t.requests[1])
        XCTAssertTrue(mine.isEmpty)
        XCTAssertEqual(other["score"].integer, 92)
        XCTAssertEqual(other["level"].text, "A")
        XCTAssertEqual(other["completed"].integer, 18)
    }

    func testComplaintTopicsIsPostWithEmptyBodyAndDecodesTopicArray() async throws {
        let t = CoopReadRecorder()
        t.replies = [#"{"code":200,"data":[{"topicId":5012,"topicName":"外滩夜游","partnerName":"梧桐咖啡"}]}"#]
        let value = try await coopService(t).read(.complaintTopics, session: try coopSession())
        let request = try XCTUnwrap(t.requests.first)
        assertCoopPost(request, "/api/coop/complaint/topics")
        let rows = try XCTUnwrap(value.rows)
        XCTAssertEqual(rows[0]["topicId"].integer, 5012)
        XCTAssertEqual(rows[0]["partnerName"].text, "梧桐咖啡")
    }

    func testComplaintMineIsPostWithEmptyBodyAndDecodesProgressArray() async throws {
        let t = CoopReadRecorder()
        t.replies = [#"{"code":200,"data":[{"id":401,"topicId":5012,"reason":"未按约定提供饮品","status":1,"statusText":"处理中","createTime":"2026-11-23 12:00:00"}]}"#]
        let value = try await coopService(t).read(.complaintProgress, session: try coopSession())
        let request = try XCTUnwrap(t.requests.first)
        assertCoopPost(request, "/api/coop/complaint/mine")
        let rows = try XCTUnwrap(value.rows)
        XCTAssertEqual(rows[0]["reason"].text, "未按约定提供饮品")
        XCTAssertEqual(rows[0]["statusText"].text, "处理中")
    }

    func testDepositStatusIsPostWithInviteIDAndDecodesDueAndState() async throws {
        let t = CoopReadRecorder()
        t.replies = [#"{"code":200,"data":{"inviteId":801,"status":"PAID","amount":"50.00","depositDueText":"已缴纳","refundable":false}}"#]
        let value = try await coopService(t).read(.depositStatus(inviteID: 801), session: try coopSession())
        let request = try XCTUnwrap(t.requests.first)
        assertCoopPost(request, "/api/coop/deposit/status")
        let body = try coopBody(request)
        XCTAssertEqual(Set(body.keys), ["inviteId"])
        XCTAssertEqual(body["inviteId"] as? Int, 801)
        XCTAssertEqual(value["status"].text, "PAID")
        XCTAssertEqual(value["amount"].text, "50.00")
        XCTAssertEqual(value["depositDueText"].text, "已缴纳")
        XCTAssertEqual(value["refundable"].flag, false)
    }

    // MARK: GET reads (invite request recovery, supply stations)

    func testInviteRequestIsGetWithRequestIDQueryAndNoBody() async throws {
        let t = CoopReadRecorder()
        t.replies = [#"{"code":200,"data":{"requestId":"invite-req-01","state":"APPLIED","inviteId":801,"recordedAt":1764400000000}}"#]
        let value = try await coopService(t).read(.inviteRequest(requestID: "invite-req-01"), session: try coopSession())
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/coop/invite/request")
        XCTAssertEqual(coopQuery(request), ["requestId": "invite-req-01"])
        XCTAssertNil(request.httpBody)
        XCTAssertNil(request.value(forHTTPHeaderField: "Content-Type"))
        XCTAssertEqual(value["state"].text, "APPLIED")
        XCTAssertEqual(value["inviteId"].integer, 801)
    }

    func testInviteRequestsIsGetWithLimitAndOptionalBeforeCursor() async throws {
        let t = CoopReadRecorder()
        let reply = #"{"code":200,"data":{"items":[{"requestId":"invite-req-01","state":"UNKNOWN","topicId":5012}],"nextCursor":"9001"}}"#
        t.replies = [reply, reply]
        let first = try await coopService(t).read(.inviteRequests(before: nil, limit: 20), session: try coopSession())
        _ = try await coopService(t).read(.inviteRequests(before: "9001", limit: 20), session: try coopSession())
        XCTAssertEqual(t.requests.count, 2)
        XCTAssertEqual(t.requests[0].httpMethod, "GET")
        XCTAssertEqual(t.requests[0].url?.path, "/api/coop/invite/requests")
        XCTAssertEqual(coopQuery(t.requests[0]), ["limit": "20"])
        XCTAssertEqual(coopQuery(t.requests[1]), ["limit": "20", "before": "9001"])
        XCTAssertNil(t.requests[1].httpBody)
        XCTAssertEqual(first["nextCursor"].text, "9001")
        XCTAssertEqual(first["items"].rows?.count, 1)
    }

    func testSupplyStationsIsGetWithTopicIDAndMerchantMemberID() async throws {
        let t = CoopReadRecorder()
        t.replies = [#"{"code":200,"data":{"stations":[{"id":12,"name":"梧桐咖啡·武康路店","address":"武康路 100 号","supplyStationNote":"18:00 前可取"}]}}"#]
        let value = try await coopService(t).read(.supplyStations(topicID: 5012, merchantMemberID: 3301), session: try coopSession())
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/coop/supply-stations")
        XCTAssertEqual(coopQuery(request), ["topicId": "5012", "merchantMemberId": "3301"])
        XCTAssertNil(request.httpBody)
        let stations = try XCTUnwrap(value["stations"].rows)
        XCTAssertEqual(stations[0]["name"].text, "梧桐咖啡·武康路店")
        XCTAssertEqual(stations[0]["supplyStationNote"].text, "18:00 前可取")
    }
}
