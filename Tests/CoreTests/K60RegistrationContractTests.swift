import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the registration domain (receipt `docs/release/receipts/k60-contracts-d-r3.md`).
/// `api/registration/explore-completion` through the real `ExploreCompletionSessionReader` and a recording transport.
@MainActor final class K60RegistrationContractTests: XCTestCase {
    private final class RegistrationRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let registrationBase = URL(string: "https://registration.test/")!

    private func registrationContext() throws -> RuntimeDependencyContext {
        .init(market: .china, baseURL: registrationBase, role: "player",
              session: try .init(accountID: 7, epoch: 1, namespace: "k60-registration", token: "test-token"))
    }

    private func exploreTarget() throws -> ExploreCompletionTarget {
        let row: [String: Any] = ["id": 41, "memberId": 7, "purchaseKind": 3, "paymentStatus": 2, "registrationStatus": 2]
        let order = try JSONDecoder().decode(ProfileOrder.self, from: JSONSerialization.data(withJSONObject: row))
        return try XCTUnwrap(ExploreCompletionTarget(order: order, requestedID: 41, accountID: 7))
    }

    func testExploreCompletionIsMultipartPostWithIDOnlyAndDecodesStampsAwardsAndRevisit() async throws {
        let c = try registrationContext(), t = RegistrationRecorder()
        let approval = try ExploreCompletionReadApproval(context: c, expiresAt: Date().addingTimeInterval(600))
        let reader = ExploreCompletionSessionReader(configuration: try APIConfiguration(baseURL: registrationBase), http: t,
                                                    approval: approval, current: { c })
        let body: [String: Any] = [
            "registrationId": 41, "topicId": 990014, "completed": true, "requiredChapterCount": 3, "redeemedChapterCount": 3,
            "stamps": [["chapterId": 10, "title": "外白渡桥", "collected": true, "obtainedAt": "2026-11-20 10:00:00"],
                       ["chapterId": 11, "title": "和平饭店", "collected": true, "obtainedAt": "2026-11-20 10:40:00"],
                       ["chapterId": 12, "title": "外滩源", "collected": true, "obtainedAt": "2026-11-20 11:15:00"]],
            "awards": ["credited": true, "points": 30, "earnedXp": 120, "couponGranted": false,
                       "items": [["kind": "BADGE", "title": "外滩夜行者", "iconUrl": "https://cdn.registration.test/b.png"]]],
            "revisit": ["clubId": 501, "clubName": "城市漫步社", "clubLogo": "https://cdn.registration.test/club.png",
                        "clubLeaderMemberId": 88, "followed": true, "joined": false,
                        "nextEdition": ["topicId": 990015, "name": "外滩夜行 · 冬季版", "imgUrl": "https://cdn.registration.test/n.jpg"]]]
        t.reply = try JSONSerialization.data(withJSONObject: ["code": 200, "msg": "ok", "data": body])
        let snapshot = try await reader.read(try exploreTarget())
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/registration/explore-completion")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue((request.value(forHTTPHeaderField: "Content-Type") ?? "").hasPrefix("multipart/form-data; boundary="))
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        let route = try XCTUnwrap(ExploreCompletionReadRoute(request: request, baseURL: registrationBase))
        XCTAssertEqual(route.registrationID, 41)
        XCTAssertEqual(snapshot.registrationID, 41)
        XCTAssertEqual(snapshot.topicID, 990014)
        XCTAssertTrue(snapshot.completed)
        XCTAssertEqual(snapshot.requiredChapterCount, 3)
        XCTAssertEqual(snapshot.redeemedChapterCount, 3)
        XCTAssertEqual(snapshot.stamps.map(\.chapterID), [10, 11, 12])
        XCTAssertEqual(snapshot.stamps.first?.title, "外白渡桥")
        XCTAssertTrue(snapshot.stamps.allSatisfy(\.collected))
        XCTAssertNotNil(snapshot.stamps.first?.obtainedAt)
        XCTAssertTrue(snapshot.awards.credited)
        XCTAssertEqual(snapshot.awards.points, 30)
        XCTAssertEqual(snapshot.awards.earnedXP, 120)
        XCTAssertEqual(snapshot.awards.couponGranted, false)
        XCTAssertEqual(snapshot.awards.items.map(\.kind), ["BADGE"])
        XCTAssertEqual(snapshot.awards.items.first?.title, "外滩夜行者")
        XCTAssertEqual(snapshot.revisit?.clubID, 501)
        XCTAssertEqual(snapshot.revisit?.clubName, "城市漫步社")
        XCTAssertEqual(snapshot.revisit?.clubLeaderMemberID, 88)
        XCTAssertEqual(snapshot.revisit?.followed, true)
        XCTAssertEqual(snapshot.revisit?.joined, false)
        XCTAssertEqual(snapshot.revisit?.nextEdition?.topicID, 990015)
        XCTAssertEqual(snapshot.revisit?.nextEdition?.name, "外滩夜行 · 冬季版")
    }
}
