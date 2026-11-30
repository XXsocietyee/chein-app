import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pin (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 27): the merchant circle-theme
/// review (`MerchantContentCommand.reviewCircle`, MP `pages/topic/merchantinfo`). Driven through
/// `MerchantContentService.perform` on the injected offline harness, after the fresh project read-back.
@MainActor final class K60CircleThemeReviewContractTests: XCTestCase {
    private final class CircleReviewRecorder: MerchantContentOfflineTransport {
        var requests: [URLRequest] = []
        var replies: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let next = replies.isEmpty ? "{\"code\":500}" : replies.removeFirst()
            return (Data(next.utf8), 200)
        }
    }

    private let circleBase = URL(string: "https://circle.example.test/")!
    private let circleProject = #"{"topic":{"id":70,"name":"老城夜游","circleThemeCode":"CIRCLE_NIGHT"},"host":{"memberId":7,"nickname":"主理人"}}"#

    private func circleService(_ wire: CircleReviewRecorder) throws -> MerchantContentService {
        let session = try MerchantContentSession(accountID: 7, epoch: 1, storageScope: "k60-circle", token: "synthetic-circle-token")
        return MerchantContentService(configuration: try APIConfiguration(baseURL: circleBase), transport: wire, currentSession: { session },
                                      journal: MerchantContentMemoryPendingStorage(), execution: .injectedOfflineHarness)
    }

    private func circleRead(_ wire: CircleReviewRecorder) {
        wire.replies.append("{\"code\":200,\"data\":" + MerchantContentFixtureData.access + "}")
        wire.replies.append("{\"code\":200,\"data\":" + circleProject + "}")
    }

    func testCircleReviewIsJSONPostWithTopicIDAndMerchantScopeAfterProjectReadBack() async throws {
        let wire = CircleReviewRecorder()
        let service = try circleService(wire)
        circleRead(wire)
        let baseline = try await service.load(.project(topicID: 70))
        circleRead(wire)
        wire.replies.append(#"{"code":200,"msg":"已提交审核","data":null}"#)
        let receipt = try await service.perform(.reviewCircle(topicID: 70, scope: "MERCHANT"), baseline: baseline)
        XCTAssertEqual(wire.requests.count, 5)
        XCTAssertEqual(wire.requests.map { $0.url?.path ?? "" }, ["/api/merchant/access/me", "/api/project/home", "/api/merchant/access/me", "/api/project/home", "/api/circle-theme/instance/review"])
        let request = try XCTUnwrap(wire.requests.last)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-circle-token")
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: try XCTUnwrap(request.httpBody)) as? [String: Any])
        XCTAssertEqual(Set(body.keys), ["topicId", "scope"])
        XCTAssertEqual(body["topicId"] as? Int, 70)
        XCTAssertEqual(body["scope"] as? String, "MERCHANT")
        XCTAssertEqual(receipt.message, "已提交审核")
        let left = try service.pending()
        XCTAssertTrue(left.isEmpty)
    }

    func testCircleReviewWithoutHostOrWithOtherScopeSendsNoReview() async throws {
        XCTAssertThrowsError(try MerchantContentCommand.reviewCircle(topicID: 70, scope: "SELF").request())
        XCTAssertThrowsError(try MerchantContentCommand.reviewCircle(topicID: 0, scope: "MERCHANT").request())
        let wire = CircleReviewRecorder()
        let service = try circleService(wire)
        let guest = #"{"topic":{"id":70,"circleThemeCode":"CIRCLE_NIGHT"},"join":{}}"#
        wire.replies = ["{\"code\":200,\"data\":" + MerchantContentFixtureData.access + "}", "{\"code\":200,\"data\":" + guest + "}"]
        let baseline = try await service.load(.project(topicID: 70))
        wire.replies = ["{\"code\":200,\"data\":" + MerchantContentFixtureData.access + "}", "{\"code\":200,\"data\":" + guest + "}"]
        do {
            _ = try await service.perform(.reviewCircle(topicID: 70, scope: "MERCHANT"), baseline: baseline)
            XCTFail("review without host context sent")
        } catch let error as MerchantContentFailure {
            XCTAssertEqual(error, .denied)
        }
        XCTAssertFalse(wire.requests.contains { $0.url?.path == "/api/circle-theme/instance/review" })
    }
}
