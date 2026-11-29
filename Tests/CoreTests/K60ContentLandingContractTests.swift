import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the author content-landing domain (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 10).
/// Drives `ContentLandingSource` through a recording transport. No price, sale or refund field is ever sent,
/// and a translation save never carries `APPROVED`.
final class K60ContentLandingContractTests: XCTestCase {
    private final class LandingRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let next = replies.isEmpty ? "{\"code\":500}" : replies.removeFirst()
            return (Data(next.utf8), 200)
        }
    }

    private func landingSource(_ t: LandingRecorder) throws -> ContentLandingSource {
        ContentLandingSource(configuration: try APIConfiguration(baseURL: URL(string: "https://landing.example.test/")!), transport: t)
    }

    private func landingBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    func testInfoIsPostJSONWithTopicIDOnlyAndDecodesLandingFact() async throws {
        let t = LandingRecorder()
        t.replies = ["{\"code\":200,\"msg\":\"ok\",\"data\":{\"topicId\":12,\"expectedVersion\":3,\"landingSummary\":\"沿外滩走一圈，解开五个灯谜\",\"groupEligible\":true,\"schoolEligible\":false,\"groupMinPeople\":4,\"groupMaxPeople\":30,\"ageMin\":10,\"ageMax\":null,\"accessibilityNote\":\"全程平路，可推轮椅\",\"canonicalPath\":\"/t/12\",\"translationState\":\"APPROVED\",\"locale\":\"en\",\"title\":\"Bund Lantern Walk\",\"subtitle\":\"Five riddles\",\"summary\":\"Walk the Bund and solve five lantern riddles\"}}"]
        let envelope = try await landingSource(t).info(topicID: "12", token: "synthetic-landing-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/content-landing/info")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try landingBody(request)
        XCTAssertEqual(Set(body.keys), ["topicId"])
        XCTAssertEqual(body["topicId"] as? Int, 12)
        XCTAssertTrue(envelope.ok)
        let fact = try XCTUnwrap(ContentLandingSource.fact(topicID: "12", in: envelope))
        XCTAssertEqual(fact.versionText, "3")
        XCTAssertEqual(fact.summary, "沿外滩走一圈，解开五个灯谜")
        XCTAssertEqual(fact.groupEligible, .yes)
        XCTAssertEqual(fact.schoolEligible, .no)
        XCTAssertEqual(fact.groupMin, "4")
        XCTAssertEqual(fact.groupMax, "30")
        XCTAssertEqual(fact.ageMin, "10")
        XCTAssertEqual(fact.ageMax, "")
        XCTAssertEqual(fact.accessibilityNote, "全程平路，可推轮椅")
        XCTAssertEqual(fact.canonicalPath, "/t/12")
        XCTAssertEqual(fact.translationState, "APPROVED")
        XCTAssertTrue(fact.needsReviewAgain)
        XCTAssertEqual(fact.locale, "en")
        XCTAssertEqual(fact.title, "Bund Lantern Walk")
        XCTAssertEqual(fact.subtitle, "Five riddles")
        XCTAssertEqual(fact.translationSummary, "Walk the Bund and solve five lantern riddles")
    }

    func testSaveIsPostJSONWithVersionedLandingKeysAndNoMoneyKeys() async throws {
        let t = LandingRecorder()
        t.replies = ["{\"code\":200,\"msg\":\"ok\",\"data\":{\"topicId\":12,\"version\":4,\"landingSummary\":\"沿外滩走一圈\"}}"]
        let envelope = try await landingSource(t).save(topicID: "12", expectedVersion: "3", summary: " 沿外滩走一圈 ", group: .yes,
            school: .undeclared, groupMin: "4", groupMax: "30", ageMin: "", ageMax: "", accessibility: " 全程平路 ", token: "synthetic-landing-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/content-landing/save")
        let body = try landingBody(request)
        XCTAssertEqual(Set(body.keys), ["topicId", "expectedVersion", "landingSummary", "groupEligible", "schoolEligible",
                                        "groupMinPeople", "groupMaxPeople", "accessibilityNote"])
        XCTAssertEqual(body["topicId"] as? Int, 12)
        XCTAssertEqual(body["expectedVersion"] as? Int, 3)
        XCTAssertEqual(body["landingSummary"] as? String, "沿外滩走一圈")
        XCTAssertEqual(body["groupEligible"] as? Bool, true)
        XCTAssertTrue(body["schoolEligible"] is NSNull)
        XCTAssertEqual(body["groupMinPeople"] as? Int, 4)
        XCTAssertEqual(body["groupMaxPeople"] as? Int, 30)
        XCTAssertEqual(body["accessibilityNote"] as? String, "全程平路")
        XCTAssertNil(body["price"])
        XCTAssertNil(body["status"])
        let fact = try XCTUnwrap(ContentLandingSource.fact(topicID: "12", in: envelope))
        XCTAssertEqual(fact.versionText, "4")
    }

    func testTranslationSaveIsPostJSONWithLocaleTitleSubtitleSummaryOnly() async throws {
        let t = LandingRecorder()
        t.replies = ["{\"code\":200,\"msg\":\"ok\",\"data\":{\"topicId\":12,\"locale\":\"en\",\"translationState\":\"PENDING\",\"title\":\"Bund Lantern Walk\",\"subtitle\":\"\",\"summary\":\"Five riddles\"}}"]
        let envelope = try await landingSource(t).saveTranslation(topicID: "12", locale: " en ", title: " Bund Lantern Walk ",
            subtitle: "", summary: "Five riddles", token: "synthetic-landing-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/content-landing/translation/save")
        let body = try landingBody(request)
        XCTAssertEqual(Set(body.keys), ["topicId", "locale", "title", "subtitle", "summary"])
        XCTAssertEqual(body["locale"] as? String, "en")
        XCTAssertEqual(body["title"] as? String, "Bund Lantern Walk")
        XCTAssertEqual(body["subtitle"] as? String, "")
        XCTAssertNil(body["translationState"])
        let fact = try XCTUnwrap(ContentLandingSource.fact(topicID: "12", in: envelope))
        XCTAssertEqual(fact.translationState, "PENDING")
        XCTAssertFalse(fact.needsReviewAgain)
        XCTAssertEqual(fact.versionText, ContentLandingFact.unknownMark)
    }
}
