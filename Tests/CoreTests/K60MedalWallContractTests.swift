import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pin for `api/medal/wall` (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Drives the real `ProfileService.badgeWall` (identity wall first, then medals) through a recording transport.
/// MP page `subpackageP3/pages/badge-wall/index` (勋章墙, 获得时间).
@MainActor final class K60MedalWallContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String: Data] = [:]
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (replies[request.url?.path ?? ""] ?? Data(), 200)
        }
    }

    private func service(_ t: Recorder) throws -> ProfileService {
        ProfileService(configuration: try APIConfiguration(baseURL: URL(string: "https://profile.test/")!), transport: t)
    }

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    func testMedalWallIsPostWithEmptyJSONAndDecodesMedalRows() async throws {
        let t = Recorder()
        t.replies["/api/badge/wall-v2"] = envelope(#"{"identity":[{"badgeCode":"pioneer","badgeName":"先行者","nameEn":"Pioneer","statement":"首批玩家","iconUrl":"https://img.test/p.png","category":"identity","unlockHint":"","unlocked":true,"unlockTime":"2026-10-01 09:00:00"}]}"#)
        t.replies["/api/medal/wall"] = envelope(#"{"medals":[{"templateId":"301","medalImg":"https://img.test/m301.png","medalName":"西湖十景","style":"gold","topicId":12,"getTime":"2026-11-02 17:40:00","condition":"打卡全部十个点位","kind":"city","badgeCode":""},{"templateId":302,"medalImg":"https://img.test/m302.png","medalName":"百公里","style":"silver","getTime":null,"condition":"","kind":"achievement","badgeCode":"km_100"}]}"#)
        let wall = try await service(t).badgeWall(token: "test-token")
        XCTAssertEqual(t.requests.count, 2)
        let request = try XCTUnwrap(t.requests.last)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/medal/wall")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.httpBody, Data("{}".utf8))
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        let medals = try XCTUnwrap(wall.medals)
        XCTAssertEqual(medals.count, 2)
        XCTAssertEqual(medals[0].templateID, 301)
        XCTAssertEqual(medals[0].medalImage, "https://img.test/m301.png")
        XCTAssertEqual(medals[0].medalName, "西湖十景")
        XCTAssertEqual(medals[0].style, "gold")
        XCTAssertEqual(medals[0].topicID, 12)
        XCTAssertEqual(medals[0].getTime, "2026-11-02 17:40:00")
        XCTAssertEqual(medals[0].displayCondition, "打卡全部十个点位")
        XCTAssertEqual(medals[1].templateID, 302)
        XCTAssertNil(medals[1].getTime)
        XCTAssertTrue(medals[1].isAchievement)
        XCTAssertEqual(medals[1].badgeCode, "km_100")
        XCTAssertEqual(wall.identities.first?.badgeCode, "pioneer")
        XCTAssertFalse(wall.isPartial)
    }

    func testMedalWallDenialKeepsIdentitiesAndMarksPartial() async throws {
        let t = Recorder()
        t.replies["/api/badge/wall-v2"] = envelope(#"{"identity":[]}"#)
        t.replies["/api/medal/wall"] = Data(#"{"code":403,"msg":"当前账号无法查看"}"#.utf8)
        let wall = try await service(t).badgeWall(token: "test-token")
        XCTAssertEqual(t.requests.last?.url?.path, "/api/medal/wall")
        XCTAssertNil(wall.medals)
        XCTAssertTrue(wall.isPartial)
        XCTAssertEqual(wall.medalFailureMessage, "当前账号无法查看")
        XCTAssertEqual(wall.medalReadRestriction, .denied)
    }
}
