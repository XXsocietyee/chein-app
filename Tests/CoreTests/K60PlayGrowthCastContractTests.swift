import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the growth-center play reads and the cast run writes
/// (receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 20). Each test drives the real
/// Core service through a recording transport and pins the HTTP method, the body parameter names
/// and the fields decoded from a realistic fixture.
@MainActor final class K60PlayGrowthCastContractTests: XCTestCase {
    private final class GrowthCastRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let growthCastBase = URL(string: "https://play.test/")!

    private func growthCastEnvelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func growthCastJSON(_ request: URLRequest) -> [String: Any] {
        guard let body = request.httpBody,
              let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else { return [:] }
        return object
    }

    private func growth(_ t: GrowthCastRecorder) throws -> GrowthCenterService {
        GrowthCenterService(configuration: try APIConfiguration(baseURL: growthCastBase), transport: t)
    }

    private func cast(_ t: GrowthCastRecorder) throws -> CastService {
        CastService(configuration: try APIConfiguration(baseURL: growthCastBase), transport: t,
                    enabled: [.castProfile, .castBranch, .castVoice])
    }

    // MARK: growth center play reads

    func testGrowthIsJSONPostWithEmptyObjectAndDecodesPlayProgress() async throws {
        let t = GrowthCastRecorder()
        t.reply = growthCastEnvelope(#"{"level":4,"totalCheckins":"27","totalMileage":42.5,"streakDays":3}"#)
        let progress = try await growth(t).progress(token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/growth")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.httpBody, Data("{}".utf8))
        XCTAssertEqual(progress.level, 4)
        XCTAssertEqual(progress.totalCheckins, 27)
        XCTAssertEqual(progress.totalMileage, 42.5)
        XCTAssertEqual(progress.streakDays, 3)
    }

    func testMyCompletedIsJSONPostWithEmptyObjectAndDecodesActivities() async throws {
        let t = GrowthCastRecorder()
        t.reply = growthCastEnvelope(#"[{"activityId":31,"topicId":12,"name":"Old Town Walk","cover":"https://cdn.play.test/t12.jpg","total":6,"doneCount":6},{"activityId":null,"topicId":"14","name":"Harbour Lights","total":5,"doneCount":5}]"#)
        let rows = try await growth(t).completed(token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/my-completed")
        XCTAssertEqual(request.httpBody, Data("{}".utf8))
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows.first?.activityID, 31)
        XCTAssertEqual(rows.first?.topicID, 12)
        XCTAssertEqual(rows.first?.name, "Old Town Walk")
        XCTAssertEqual(rows.first?.cover, "https://cdn.play.test/t12.jpg")
        XCTAssertEqual(rows.first?.total, 6)
        XCTAssertEqual(rows.first?.doneCount, 6)
        XCTAssertNil(rows.last?.activityID)
        XCTAssertEqual(rows.last?.topicID, 14)
    }

    // MARK: cast run writes

    func testRunProfileIsJSONPostWithRunNameAndIdentityKey() async throws {
        let t = GrowthCastRecorder()
        t.reply = growthCastEnvelope(#"{"runId":901,"name":"Lin","identityKey":"detective","identityTitle":"Detective"}"#)
        try await cast(t).saveCastProfile(runID: 901, profile: CastPlayerProfile(name: " Lin ", identityKey: "detective"), token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/run/profile")
        XCTAssertNil(request.url?.query)
        let body = growthCastJSON(request)
        XCTAssertEqual(Set(body.keys), ["runId", "name", "identityKey"])
        XCTAssertEqual(body["runId"] as? Int, 901)
        XCTAssertEqual(body["name"] as? String, "Lin")
        XCTAssertEqual(body["identityKey"] as? String, "detective")
    }

    func testRunProfileWithoutNameSendsStoryFallbackAndNoIdentityKey() async throws {
        let t = GrowthCastRecorder()
        t.reply = growthCastEnvelope("null")
        try await cast(t).saveCastProfile(runID: 901, profile: CastPlayerProfile(name: "  ", identityKey: nil), token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        let body = growthCastJSON(request)
        XCTAssertEqual(Set(body.keys), ["runId", "name"])
        XCTAssertEqual(body["name"] as? String, CastStoryVariables.playerFallback)
    }

    func testRunBranchIsJSONPostWithRunChapterBlockAndOptionAndAdoptsServerPick() async throws {
        let t = GrowthCastRecorder()
        t.reply = growthCastEnvelope(#"{"runId":901,"chapterId":3,"blockKey":"b-ferry","optionIndex":1,"trust":2}"#)
        let picked = try await cast(t).recordCastBranch(runID: 901, chapterID: 3, blockKey: " b-ferry ", optionIndex: 2, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/run/branch")
        let body = growthCastJSON(request)
        XCTAssertEqual(Set(body.keys), ["runId", "chapterId", "blockKey", "optionIndex"])
        XCTAssertEqual(body["blockKey"] as? String, "b-ferry")
        XCTAssertEqual(body["optionIndex"] as? Int, 2)
        XCTAssertEqual(picked, 1)
    }

    // MARK: api/topic/cast/voice

    func testCastVoiceIsGetWithTopicChapterBlockAndRunAndDecodesHTTPSURL() async throws {
        let t = GrowthCastRecorder()
        t.reply = growthCastEnvelope(#"{"url":"https://cdn.play.test/voice/b-ferry-901.mp3","durationMs":4200}"#)
        let url = try await cast(t).castVoice(topicID: 4012, chapterID: 3, blockKey: " b-ferry ", runID: 901, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/topic/cast/voice")
        XCTAssertNil(request.httpBody)
        let items = URLComponents(url: try XCTUnwrap(request.url), resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(Set(items.map(\.name)), ["topicId", "chapterId", "blockKey", "runId"])
        XCTAssertEqual(items.first(where: { $0.name == "blockKey" })?.value, "b-ferry")
        XCTAssertEqual(url, "https://cdn.play.test/voice/b-ferry-901.mp3")
    }

    func testCastVoiceWithoutRunSendsNoRunIDAndPlainHTTPIsNoVoice() async throws {
        let t = GrowthCastRecorder()
        t.reply = growthCastEnvelope(#"{"url":"http://cdn.play.test/voice/b-ferry.mp3"}"#)
        let url = try await cast(t).castVoice(topicID: 4012, chapterID: 3, blockKey: "b-ferry", token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        let items = URLComponents(url: try XCTUnwrap(request.url), resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(Set(items.map(\.name)), ["topicId", "chapterId", "blockKey"])
        XCTAssertNil(url)
    }
}
