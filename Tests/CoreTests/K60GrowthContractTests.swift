import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/growth/*` (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Drives the real `GrowthCenterService` through a recording transport. MP page
/// `subpackageP3/pages/growthcenter/index` + `/leaderboard`. Reads only; no reward or check-in write.
@MainActor final class K60GrowthContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private func service(_ t: Recorder, contract: GrowthLeaderboardReadContract = .legacy) throws -> GrowthCenterService {
        GrowthCenterService(configuration: try APIConfiguration(baseURL: URL(string: "https://growth.test/")!), transport: t,
                            leaderboardContract: contract)
    }

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func multipartNames(_ request: URLRequest) -> Set<String> {
        guard let body = request.httpBody, let text = String(data: body, encoding: .utf8) else { return [] }
        let pattern = try? NSRegularExpression(pattern: "name=\"([A-Za-z0-9_]+)\"")
        let range = NSRange(text.startIndex..., in: text)
        let matches = pattern?.matches(in: text, range: range) ?? []
        return Set(matches.compactMap { Range($0.range(at: 1), in: text).map { String(text[$0]) } })
    }

    private func urlFormNames(_ request: URLRequest) -> Set<String> {
        let text = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        return Set(text.split(separator: "&").compactMap { pair in pair.split(separator: "=", maxSplits: 1).first.map(String.init) })
    }

    func testCenterIsPostWithEmptyJSONBodyAndDecodesGrowthPointsBadgesMissions() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"growth":{"levelNo":6,"expValue":"2380"},"points":915,"badges":[{"badgeName":"西湖漫步者","badgeCode":"walk_westlake","iconUrl":"https://img.test/b.png","obtainTime":"2026-11-20 08:30:00"}],"missions":[{"missionName":"完成一次城市定向","missionDesc":"任意城市定向活动","expReward":120}]}"#)
        let value = try await service(t).center(token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/growth/center")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.httpBody, Data("{}".utf8))
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(value.level, 6)
        XCTAssertEqual(value.experience, 2380)
        XCTAssertEqual(value.points, 915)
        XCTAssertEqual(value.badges.count, 1)
        XCTAssertEqual(value.badges.first?.name, "西湖漫步者")
        XCTAssertEqual(value.badges.first?.code, "walk_westlake")
        XCTAssertEqual(value.badges.first?.iconURL, "https://img.test/b.png")
        XCTAssertEqual(value.badges.first?.obtainedAt, "2026-11-20 08:30:00")
        XCTAssertEqual(value.missions.first?.name, "完成一次城市定向")
        XCTAssertEqual(value.missions.first?.description, "任意城市定向活动")
        XCTAssertEqual(value.missions.first?.experienceReward, 120)
    }

    func testLeaderboardIsPostFormWithMetricPeriodLimitAndDecodesListAndMe() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"metric":"exp","period":"week","list":[{"rank":1,"memberId":88,"nickname":"阿青","avatar":"https://img.test/a.png","score":4200,"rankPercentage":"1%"},{"rank":2,"memberId":12,"nickname":"小周","avatar":null,"score":"3900"}],"me":{"rank":2,"memberId":12,"nickname":"小周","score":3900,"rankPercentage":"5%"}}"#)
        let board = try await service(t).leaderboard(query: GrowthBoardQuery(metric: .exp, period: .week), limit: 20, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/growth/leaderboard")
        XCTAssertEqual(multipartNames(request), ["metric", "period", "limit"])
        XCTAssertEqual(board.metric, .exp)
        XCTAssertEqual(board.period, .week)
        XCTAssertEqual(board.list.count, 2)
        XCTAssertEqual(board.list[0].rank, 1)
        XCTAssertEqual(board.list[0].memberID, 88)
        XCTAssertEqual(board.list[0].nickname, "阿青")
        XCTAssertEqual(board.list[0].avatar, "https://img.test/a.png")
        XCTAssertEqual(board.list[0].score, 4200)
        XCTAssertEqual(board.list[0].rankPercentage, "1%")
        XCTAssertEqual(board.list[1].score, 3900)
        XCTAssertNil(board.list[1].avatar)
        XCTAssertEqual(board.me.rank, 2)
        XCTAssertEqual(board.me.score, 3900)
        XCTAssertEqual(board.me.rankPercentage, "5%")
    }

    func testLeaderboardWithAnotherMetricThanAskedIsRejected() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"metric":"point","period":"week","list":[],"me":{"rank":0}}"#)
        do {
            _ = try await service(t).leaderboard(query: GrowthBoardQuery(metric: .exp, period: .week), token: "test-token")
            XCTFail("metric mismatch must be refused")
        } catch {
            XCTAssertEqual(error as? APIError, .malformedResponse)
        }
        XCTAssertEqual(t.requests.count, 1)
    }

    func testAnonymousLeaderboardIsPostURLEncodedAndDecodesAnonymousRows() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"metric":"point","period":"total","list":[{"rank":1,"score":5100,"nickname":"匿名玩家","self":false},{"rank":2,"score":4800,"nickname":"我","avatar":"https://img.test/me.png","rankPercentage":"3%","self":true}],"me":{"rank":2,"score":4800,"nickname":"我","rankPercentage":"3%","self":true}}"#)
        let board = try await service(t, contract: .anonymous).leaderboard(query: GrowthBoardQuery(), limit: 10, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/growth/leaderboard/anonymous")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded")
        XCTAssertEqual(urlFormNames(request), ["limit", "metric", "period"])
        XCTAssertEqual(board.metric, .point)
        XCTAssertEqual(board.period, .total)
        XCTAssertEqual(board.list.count, 2)
        XCTAssertEqual(board.list[0].rank, 1)
        XCTAssertEqual(board.list[0].score, 5100)
        XCTAssertNil(board.list[0].memberID)
        XCTAssertNil(board.list[0].nickname)
        XCTAssertEqual(board.me.rank, 2)
        XCTAssertEqual(board.me.score, 4800)
        XCTAssertEqual(board.me.rankPercentage, "3%")
    }
}
