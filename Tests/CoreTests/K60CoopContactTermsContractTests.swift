import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 24) for
/// `api/coop/contact` (MP `pages/coop/invite-detail` `contactPartner`, `pages/topic/merchantinfo`) driven through
/// `PlayerContentRound4Service`, and the `PlayerContentMPContract` request builders for
/// `api/coop/offer/display-terms` (MP `pages/topic/merchantinfo/merchantinfo.js`) and
/// `api/fe/reference-settlement/note` (MP `pages/topic/components/cy/chapter-node-form`). The builders have no live
/// sender yet, so only the request shape is pinned for them.
@MainActor final class K60CoopContactTermsContractTests: XCTestCase {
    private final class ContactRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let next = replies.isEmpty ? "{\"code\":500}" : replies.removeFirst()
            return (Data(next.utf8), 200)
        }
    }

    private let contactBase = URL(string: "https://coop.example.test")!

    private func contactService(_ t: ContactRecorder) -> PlayerContentRound4Service {
        PlayerContentRound4Service(baseURL: contactBase, token: { "synthetic-coop-token" }, transport: t)
    }

    private func contactQuery(_ request: URLRequest) -> [String: String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        var values: [String: String] = [:]
        for item in parts.queryItems ?? [] { values[item.name] = item.value ?? "" }
        return values
    }

    private func contactBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    // MARK: api/coop/contact

    func testCoopContactIsJSONPostWithInviteIDOnlyAndDecodesConversationID() async throws {
        let t = ContactRecorder()
        t.replies = ["{\"code\":200,\"msg\":\"ok\",\"data\":{\"conversationId\":\"c2c_31_88\",\"peerMemberId\":88}}"]
        let reply = await contactService(t).contactHost(inviteID: 31)
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/coop/contact")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-coop-token")
        let body = try contactBody(request)
        XCTAssertEqual(Set(body.keys), ["id"])
        XCTAssertEqual(body["id"] as? Int, 31)
        let data = try XCTUnwrap(reply.data)
        XCTAssertEqual(data["conversationId"].text, "c2c_31_88")
        XCTAssertEqual(data["peerMemberId"].tolerantInteger, 88)
    }

    func testCoopContactRefusalKeepsServerSentenceAndOffersRetry() async throws {
        let t = ContactRecorder()
        t.replies = ["{\"code\":403,\"msg\":\"合作已结束，无法联系\"}"]
        let reply = await contactService(t).contactHost(inviteID: 31)
        XCTAssertEqual(reply, .refused(code: 403, message: "合作已结束，无法联系"))
        XCTAssertTrue(reply.offersRetry)
        XCTAssertNil(reply.data)
    }

    func testCoopContactWithoutTokenSendsNothing() async throws {
        let t = ContactRecorder()
        let service = PlayerContentRound4Service(baseURL: contactBase, token: { nil }, transport: t)
        let reply = await service.contactHost(inviteID: 31)
        XCTAssertEqual(reply, .unauthorized)
        XCTAssertTrue(t.requests.isEmpty)
    }

    // MARK: api/coop/offer/display-terms (builder only)

    func testDisplayTermsReadIsGetWithOfferIDOnly() throws {
        let request = try PlayerContentMPContract.displayTermsRead(baseURL: contactBase, offerID: 204)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/coop/offer/display-terms")
        XCTAssertEqual(contactQuery(request), ["offerId": "204"])
        XCTAssertNil(request.httpBody)
    }

    func testDisplayTermsWriteIsJSONPostWithPageKeysAndNullDailyCapacity() throws {
        let request = try PlayerContentMPContract.displayTermsWrite(
            baseURL: contactBase, offerID: 204, included: 1, extraSpendText: "饮品另付", reserveRequired: 0,
            dailyCapacity: nil, validStart: "2026-12-01", soldOutRuleText: "当日售罄即止", storefrontImg: "https://img.example.test/s.jpg")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/coop/offer/display-terms")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("application/json"), true)
        let body = try contactBody(request)
        XCTAssertEqual(Set(body.keys), ["offerId", "included", "extraSpendText", "reserveRequired", "dailyCapacity",
                                        "validStart", "soldOutRuleText", "storefrontImg"])
        XCTAssertEqual(body["offerId"] as? Int, 204)
        XCTAssertEqual(body["included"] as? Int, 1)
        XCTAssertEqual(body["reserveRequired"] as? Int, 0)
        XCTAssertTrue(body["dailyCapacity"] is NSNull)
        XCTAssertEqual(body["extraSpendText"] as? String, "饮品另付")
        XCTAssertEqual(body["validStart"] as? String, "2026-12-01")
        XCTAssertEqual(body["soldOutRuleText"] as? String, "当日售罄即止")
        XCTAssertEqual(body["storefrontImg"] as? String, "https://img.example.test/s.jpg")
    }

    func testDisplayTermsWriteKeepsDailyCapacityNumber() throws {
        let request = try PlayerContentMPContract.displayTermsWrite(
            baseURL: contactBase, offerID: 204, included: 0, extraSpendText: "", reserveRequired: 1,
            dailyCapacity: 30, validStart: "2026-12-01", soldOutRuleText: "", storefrontImg: "")
        let body = try contactBody(request)
        XCTAssertEqual(body["dailyCapacity"] as? Int, 30)
    }

    // MARK: api/fe/reference-settlement/note (builder only)

    func testReferenceSettlementNoteIsGetWithChapterIDOnly() throws {
        let request = try PlayerContentMPContract.referenceSettlementNote(baseURL: contactBase, chapterID: 5120)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/fe/reference-settlement/note")
        XCTAssertEqual(contactQuery(request), ["chapterId": "5120"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(PlayerContentMPContract.referenceSettlementNotePath, "api/fe/reference-settlement/note")
    }
}
