import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins, slice 3: the leader routes `api/club/lead/*` that the MP play page
/// (`docs/mp-pages/pages/play/index.md`: leadStart, leadArrive, leadBroadcastFromTools, leadSettleFromTools,
/// leadUnlockFromTools, leadReleaseStation, retryLeadProgress) calls. Each test drives the real
/// `PlayExperienceService` through a recording transport and pins the method, the query or form field
/// names and the decoded fields. Receipt: `docs/release/receipts/k60-contracts-r3.md`.
private final class K60ClubLeadRecorder: HTTPTransport {
    var requests: [URLRequest] = []
    var reply = Data(#"{"code":200,"msg":"操作成功","data":null}"#.utf8)
    func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
}

@MainActor final class K60ClubLeadContractTests: XCTestCase {
    private let base = URL(string: "https://lead.example.test/prod-api")!
    private let leadToken = "k60-lead-test-token"

    private func service(_ recorder: K60ClubLeadRecorder, _ capability: PlayExperienceCapability) throws -> PlayExperienceService {
        PlayExperienceService(configuration: try APIConfiguration(baseURL: base), transport: recorder, enabled: [capability])
    }

    private func queryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func queryValue(_ request: URLRequest, _ name: String) -> String? {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        return parts.queryItems?.first { $0.name == name }?.value
    }

    /// Field names of a multipart/form-data body built by `AuthRequestBuilder.makeFormRequest`.
    private func formNames(_ request: URLRequest) throws -> Set<String> {
        let text = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        let regex = try NSRegularExpression(pattern: "name=\"([A-Za-z0-9_]+)\"")
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return Set(regex.matches(in: text, range: range).compactMap { match in
            Range(match.range(at: 1), in: text).map { String(text[$0]) }
        })
    }

    private func formBody(_ request: URLRequest) throws -> String {
        String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
    }

    private func assertFormPost(_ request: URLRequest, path: String) {
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/" + path)
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), leadToken)
        let contentType = request.value(forHTTPHeaderField: "Content-Type") ?? ""
        XCTAssertTrue(contentType.hasPrefix("multipart/form-data; boundary="))
    }

    func testTeamProgressIsGetWithActivityIDAndDecodesMPLeadFields() async throws {
        let recorder = K60ClubLeadRecorder()
        recorder.reply = Data(#"{"code":200,"msg":"操作成功","data":{"exists":true,"isLeader":true,"leaderMemberId":7,"status":2,"chapterName":"第二章 老街","broadcast":"在桥头集合","arrived":2,"meArrived":1,"total":12,"sessionEnded":false,"freeEntry":false,"currentChapterId":31,"nextChapterId":32,"members":[{"memberId":7,"nickname":"领队小林","done":3,"arrived":true,"isLeader":true,"avatar":"https://cdn.example.test/a7.png"},{"memberId":8,"nickname":"Mia","done":2,"arrived":true,"isLeader":false,"avatar":""}],"skipRequests":[{"memberId":8,"nodeId":501,"nickname":"Mia"}]}}"#.utf8)
        let progress = try await service(recorder, .reads).teamProgress(activityID: 66, token: leadToken)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(recorder.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/lead/team-progress")
        XCTAssertEqual(queryNames(request), ["activityId"])
        XCTAssertEqual(queryValue(request, "activityId"), "66")
        XCTAssertNil(request.httpBody)
        XCTAssertTrue(progress.exists)
        XCTAssertTrue(progress.isLeader)
        XCTAssertEqual(progress.leaderMemberID, 7)
        XCTAssertEqual(progress.status, 2)
        XCTAssertEqual(progress.chapterName, "第二章 老街")
        XCTAssertEqual(progress.broadcast, "在桥头集合")
        XCTAssertEqual(progress.arrived, 2)
        XCTAssertTrue(progress.meArrived)
        XCTAssertEqual(progress.total, 12)
        XCTAssertFalse(progress.ended)
        XCTAssertFalse(progress.freeEntry)
        XCTAssertEqual(progress.currentChapterID, 31)
        XCTAssertEqual(progress.nextChapterID, 32)
        XCTAssertEqual(progress.members.map(\.id), [7, 8])
        XCTAssertEqual(progress.members.first?.name, "领队小林")
        XCTAssertEqual(progress.members.first?.done, 3)
        XCTAssertEqual(progress.members.first?.avatar, "https://cdn.example.test/a7.png")
        XCTAssertNil(progress.members.last?.avatar)
        XCTAssertEqual(progress.skipRequests.first?.memberID, 8)
        XCTAssertEqual(progress.skipRequests.first?.nodeID, 501)
        XCTAssertEqual(progress.skipRequests.first?.nickname, "Mia")
        XCTAssertTrue(progress.showsLeadBar)
        XCTAssertTrue(progress.allArrived)
    }

    func testStartIsPostFormWithActivityIDOnly() async throws {
        let recorder = K60ClubLeadRecorder()
        try await service(recorder, .leader).lead(activityID: 66, action: .start, text: nil, token: leadToken)
        let request = try XCTUnwrap(recorder.requests.first)
        assertFormPost(request, path: "api/club/lead/start")
        let names = try formNames(request)
        XCTAssertEqual(names, ["activityId"])
    }

    func testArriveIsPostFormWithActivityIDOnly() async throws {
        let recorder = K60ClubLeadRecorder()
        try await service(recorder, .leader).lead(activityID: 66, action: .arrive, text: nil, token: leadToken)
        let request = try XCTUnwrap(recorder.requests.first)
        assertFormPost(request, path: "api/club/lead/arrive")
        let names = try formNames(request)
        XCTAssertEqual(names, ["activityId"])
    }

    func testBroadcastIsPostFormWithActivityIDAndText() async throws {
        let recorder = K60ClubLeadRecorder()
        try await service(recorder, .leader).lead(activityID: 66, action: .broadcast, text: "在桥头集合", token: leadToken)
        let request = try XCTUnwrap(recorder.requests.first)
        assertFormPost(request, path: "api/club/lead/broadcast")
        let names = try formNames(request)
        XCTAssertEqual(names, ["activityId", "text"])
        let body = try formBody(request)
        XCTAssertTrue(body.contains("在桥头集合"))
    }

    func testBroadcastWithoutTextIsNotSent() async throws {
        let recorder = K60ClubLeadRecorder()
        do {
            try await service(recorder, .leader).lead(activityID: 66, action: .broadcast, text: "  ", token: leadToken)
            XCTFail("blank broadcast must not be sent")
        } catch {
            XCTAssertEqual(error as? APIError, .invalidRequest)
        }
        XCTAssertTrue(recorder.requests.isEmpty)
    }

    func testSettleIsPostFormWithActivityIDOnly() async throws {
        let recorder = K60ClubLeadRecorder()
        try await service(recorder, .leader).lead(activityID: 66, action: .settle, text: nil, token: leadToken)
        let request = try XCTUnwrap(recorder.requests.first)
        assertFormPost(request, path: "api/club/lead/settle")
        let names = try formNames(request)
        XCTAssertEqual(names, ["activityId"])
    }

    func testEditOpsIsPostJSONWithActivityIDAndStartDate() async throws {
        let recorder = K60ClubLeadRecorder()
        try await service(recorder, .leader).lead(activityID: 66, action: .editTime, text: "2026-12-01 19:00", token: leadToken)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/lead/edit-ops")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try XCTUnwrap(request.httpBody)
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(Set(object.keys), ["activityId", "startDate"])
        XCTAssertEqual(object["activityId"] as? Int, 66)
        XCTAssertEqual(object["startDate"] as? String, "2026-12-01 19:00")
    }

    func testBareUnlockChapterIsRefusedBeforeTransport() async throws {
        let recorder = K60ClubLeadRecorder()
        do {
            try await service(recorder, .leader).lead(activityID: 66, action: .unlockChapter, text: nil, token: leadToken)
            XCTFail("bare unlock must be refused")
        } catch {
            XCTAssertEqual(error as? APIError, .invalidRequest)
        }
        XCTAssertTrue(recorder.requests.isEmpty)
    }

    func testUnlockChapterIsPostFormWithFrozenCommandFields() async throws {
        let recorder = K60ClubLeadRecorder()
        recorder.reply = Data(#"{"code":200,"msg":"操作成功","data":{"commandId":"k60-unlock-1","chapterId":32}}"#.utf8)
        let command = try XCTUnwrap(PlayLeadUnlockCommand(commandID: "k60-unlock-1", activityID: 66, expectedChapterID: 31, targetChapterID: 32))
        let value = try await service(recorder, .leader).unlockChapter(command, token: leadToken)
        let request = try XCTUnwrap(recorder.requests.first)
        assertFormPost(request, path: "api/club/lead/unlock-chapter")
        let names = try formNames(request)
        XCTAssertEqual(names, ["activityId", "commandId", "expectedChapterId", "targetChapterId"])
        let body = try formBody(request)
        XCTAssertTrue(body.contains("k60-unlock-1"))
        XCTAssertEqual(value["commandId"].text, "k60-unlock-1")
        XCTAssertEqual(value["chapterId"].integer, 32)
    }

    func testUnlockChapterReceiptIsGetWithActivityAndCommandID() async throws {
        let recorder = K60ClubLeadRecorder()
        recorder.reply = Data(#"{"code":200,"msg":"操作成功","data":{"commandId":"k60-unlock-1","chapterId":32,"applied":true}}"#.utf8)
        let command = try XCTUnwrap(PlayLeadUnlockCommand(commandID: "k60-unlock-1", activityID: 66, expectedChapterID: 31, targetChapterID: 32))
        let value = try await service(recorder, .leader).unlockChapterReceipt(command, token: leadToken)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/lead/unlock-chapter-receipt")
        XCTAssertEqual(queryNames(request), ["activityId", "commandId"])
        XCTAssertEqual(queryValue(request, "commandId"), "k60-unlock-1")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(value["applied"].bool, true)
    }

    func testReleaseStationIsPostFormWithActivityMemberNode() async throws {
        let recorder = K60ClubLeadRecorder()
        try await service(recorder, .leader).releaseStation(activityID: 66, memberID: 8, nodeID: 501, token: leadToken)
        let request = try XCTUnwrap(recorder.requests.first)
        assertFormPost(request, path: "api/club/lead/release-station")
        let names = try formNames(request)
        XCTAssertEqual(names, ["activityId", "memberId", "nodeId"])
    }

    func testLeaderWritesStayClosedWithoutLeaderCapability() async throws {
        let recorder = K60ClubLeadRecorder()
        do {
            try await service(recorder, .reads).lead(activityID: 66, action: .start, text: nil, token: leadToken)
            XCTFail("leader write must need the leader capability")
        } catch {
            XCTAssertEqual(error as? PlayExperienceError, .disabled)
        }
        XCTAssertTrue(recorder.requests.isEmpty)
    }

    /// The member check-in (`PlayerGapService.leadArrive`) carries the MP coordinates
    /// (`pages/play/index.js` `req('/api/club/lead/arrive', 'POST', { activityId, latitude, longitude })`).
    func testMemberArriveIsPostFormWithActivityLatitudeLongitude() async throws {
        let recorder = K60ClubLeadRecorder()
        recorder.reply = Data(#"{"code":200,"msg":"已到集合点","data":null}"#.utf8)
        let token = leadToken
        let gap = PlayerGapService(baseURL: base, accountID: 8, token: { token }, transport: recorder)
        let reply = await gap.leadArrive(activityID: 66, latitude: 31.2304, longitude: 121.4737)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/lead/arrive")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded")
        var parts = URLComponents()
        parts.percentEncodedQuery = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        let names = Set((parts.queryItems ?? []).map(\.name))
        XCTAssertEqual(names, ["activityId", "latitude", "longitude"])
        XCTAssertEqual(parts.queryItems?.first { $0.name == "activityId" }?.value, "66")
        XCTAssertEqual(parts.queryItems?.first { $0.name == "latitude" }?.value, "31.2304")
        guard case .ok(_, let message) = reply else { return XCTFail("expected ok, got \(reply)") }
        XCTAssertEqual(message, "已到集合点")
    }
}
