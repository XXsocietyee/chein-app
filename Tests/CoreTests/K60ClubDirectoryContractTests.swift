import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the club directory reads (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 5).
/// Drives `ClubService` through a recording transport: home / my / list / detail / members. MP spec
/// `docs/mp-pages/pages/club/detail/index.md` (cover + logo hero, join policy and review reason, welcome note,
/// member strip with level and join time, owner/admin entries).
final class K60ClubDirectoryContractTests: XCTestCase {
    private actor Recorder: HTTPTransport {
        private(set) var requests: [URLRequest] = []
        private let reply: Data
        init(_ json: String) { reply = Data(json.utf8) }
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let baseURL = URL(string: "https://8120.example.test/prod-api/")!
    private let token = "club-k60-token"

    private func envelope(_ data: String) -> String { "{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}" }

    private func service(_ t: Recorder) throws -> ClubService {
        ClubService(configuration: try APIConfiguration(baseURL: baseURL), transport: t)
    }

    private func firstRequest(_ t: Recorder) async throws -> URLRequest {
        let requests = await t.requests
        XCTAssertEqual(requests.count, 1)
        return try XCTUnwrap(requests.first)
    }

    private func jsonBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    private let clubJSON = #"{"id":7,"name":"西湖夜行社","logo":"https://friend.test/club-7-logo.png","cover":"https://friend.test/club-7-cover.jpg","description":"每周五夜走西湖","clubTypes":"citywalk","clubType":"1","address":"杭州市西湖区北山街","city":"杭州","style":"轻松","leaderName":"阿青","keywords":"夜走,西湖","activityPrefs":"citywalk, ,photo","memberCount":42,"isJoined":true,"isOwner":false,"viewerIsAdmin":true,"level":3,"joinPolicy":1,"joinPolicySupported":true,"myJoinStatus":2,"myJoinReviewReason":"  请补充自我介绍  ","welcomeNote":"欢迎来夜走","memberPostAllowed":1,"prioritySignupEnabled":0,"status":1,"pendingJoinRequestCount":0,"viewerCanGovern":true,"memberDiscountPrice":9.9,"memberDiscountPriceText":" 会员价 9.9 元 "}"#

    private func assertClub(_ club: ClubRecord, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(club.id, 7, file: file, line: line)
        XCTAssertEqual(club.name, "西湖夜行社", file: file, line: line)
        XCTAssertEqual(club.logo, "https://friend.test/club-7-logo.png", file: file, line: line)
        XCTAssertEqual(club.cover, "https://friend.test/club-7-cover.jpg", file: file, line: line)
        XCTAssertEqual(club.description, "每周五夜走西湖", file: file, line: line)
        XCTAssertEqual(club.city, "杭州", file: file, line: line)
        XCTAssertEqual(club.address, "杭州市西湖区北山街", file: file, line: line)
        XCTAssertEqual(club.leaderName, "阿青", file: file, line: line)
        XCTAssertEqual(club.activityPrefs, ["citywalk", "photo"], file: file, line: line)
        XCTAssertEqual(club.memberCount, 42, file: file, line: line)
        XCTAssertTrue(club.isJoined, file: file, line: line)
        XCTAssertTrue(club.viewerIsAdmin, file: file, line: line)
        XCTAssertTrue(club.canGovern, file: file, line: line)
        XCTAssertEqual(club.level, 3, file: file, line: line)
        XCTAssertTrue(club.needsApproval, file: file, line: line)
        XCTAssertEqual(club.myJoinStatus, 2, file: file, line: line)
        XCTAssertEqual(club.myJoinReviewReason, "请补充自我介绍", file: file, line: line)
        XCTAssertEqual(club.welcomeNote, "欢迎来夜走", file: file, line: line)
        XCTAssertEqual(club.memberPostAllowed, true, file: file, line: line)
        XCTAssertEqual(club.prioritySignupEnabled, false, file: file, line: line)
        XCTAssertEqual(club.pendingJoinRequestCount, 0, file: file, line: line)
        XCTAssertEqual(club.memberDiscountPrice, 9.9, file: file, line: line)
        XCTAssertEqual(club.memberDiscountPriceText, "会员价 9.9 元", file: file, line: line)
    }

    func testHomeIsPostJSONWithEmptyBodyAndDecodesFourSections() async throws {
        let t = Recorder(envelope("{\"owned\":[],\"joined\":[" + clubJSON + "],\"nearby\":[{\"id\":9,\"name\":\"湖滨跑团\",\"memberCount\":0}],\"events\":[{\"id\":31,\"title\":\"周五夜走\",\"cover\":\"https://friend.test/e31.jpg\",\"clubId\":7}]}"))
        let home = try await service(t).home(token: token)
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/home")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try jsonBody(request).count, 0)
        XCTAssertTrue(home.owned.isEmpty)
        XCTAssertEqual(home.joined.count, 1)
        if let joined = home.joined.first { assertClub(joined) }
        XCTAssertEqual(home.nearby.first?.id, 9)
        XCTAssertEqual(home.nearby.first?.memberCount, 0)
        XCTAssertEqual(home.events.first?.id, 31)
        XCTAssertEqual(home.events.first?.title, "周五夜走")
        XCTAssertEqual(home.events.first?.cover, "https://friend.test/e31.jpg")
        XCTAssertEqual(home.events.first?.clubId, 7)
    }

    func testMyIsPostJSONWithEmptyBodyAndDecodesOwnedWithReviewStatus() async throws {
        let t = Recorder(envelope(#"{"owned":[{"id":12,"name":"我的新社团","status":2,"isOwner":true,"memberCount":1}]}"#))
        let owned = try await service(t).owned(token: token)
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/my")
        XCTAssertEqual(try jsonBody(request).count, 0)
        XCTAssertEqual(owned.count, 1)
        XCTAssertEqual(owned.first?.id, 12)
        XCTAssertEqual(owned.first?.status, 2)
        XCTAssertEqual(owned.first?.isOwner, true)
        XCTAssertEqual(owned.first?.canSeeMembers, true)
    }

    func testListIsPostJSONWithOptionalNameAndDecodesRows() async throws {
        let t = Recorder(envelope("[" + clubJSON + "]"))
        let svc = try service(t)
        let filtered = try await svc.directory(name: "西湖", token: token)
        _ = try await svc.directory(name: "   ", token: token)
        let requests = await t.requests
        XCTAssertEqual(requests.count, 2)
        let first = try XCTUnwrap(requests.first), second = try XCTUnwrap(requests.last)
        XCTAssertEqual(first.httpMethod, "POST")
        XCTAssertEqual(first.url?.path, "/prod-api/api/club/list")
        let firstBody = try jsonBody(first)
        XCTAssertEqual(Set(firstBody.keys), ["name"])
        XCTAssertEqual(firstBody["name"] as? String, "西湖")
        XCTAssertEqual(try jsonBody(second).count, 0)
        XCTAssertEqual(filtered.count, 1)
        if let club = filtered.first { assertClub(club) }
    }

    func testDetailIsPostJSONWithIDAndDecodesMPDetailFields() async throws {
        let t = Recorder(envelope(clubJSON))
        let club = try await service(t).detail(id: 7, token: token)
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/detail")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["id"])
        XCTAssertEqual(body["id"] as? Int, 7)
        assertClub(club)
    }

    func testMembersIsPostJSONWithClubIDAndDecodesMemberStrip() async throws {
        let detailRecorder = Recorder(envelope(clubJSON))
        let club = try await service(detailRecorder).detail(id: 7, token: token)
        let t = Recorder(envelope(#"[{"memberId":101,"nickname":"阿青","avatar":"https://friend.test/a101.png","levelId":4,"joinTime":"2026-01-02 10:00:00","role":1,"isOwner":true},{"memberId":102,"nickname":"  小周 ","avatar":null,"levelId":0,"joinTime":"2026-03-04 18:30:00","role":0,"isOwner":false}]"#))
        let members = try await service(t).members(in: club, token: token)
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/members")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["clubId"])
        XCTAssertEqual(body["clubId"] as? Int, 7)
        XCTAssertEqual(members.map(\.memberId), [101, 102])
        let owner = try XCTUnwrap(members.first), member = try XCTUnwrap(members.last)
        XCTAssertEqual(owner.avatar, "https://friend.test/a101.png")
        XCTAssertTrue(owner.isAdmin)
        XCTAssertTrue(owner.isOwner)
        XCTAssertEqual(owner.displayedLevel, 4)
        XCTAssertNil(owner.displayedJoinTime)
        XCTAssertEqual(member.trimmedNickname, "小周")
        XCTAssertNil(member.displayedLevel)
        XCTAssertEqual(member.displayedJoinTime, "2026-03-04 18:30:00")
        XCTAssertFalse(member.isAdmin)
    }
}
