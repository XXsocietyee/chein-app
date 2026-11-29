import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the g–o routes of `PlayerGapService` (receipt `docs/release/receipts/k60-contracts-c-r3.md`):
/// `api/official/active-for-roam`, `api/official/signup-command{,/query,/cancel}`, `api/media/asset/attribution`,
/// `api/object-card/rename`. Drives the real service through a recording transport. No money route; no secrets.
@MainActor final class K60PlayerGapContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private func service(_ t: Recorder) -> PlayerGapService {
        PlayerGapService(baseURL: URL(string: "https://gap.test/")!, accountID: 2, token: { "test-token" }, transport: t)
    }

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func queryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func bodyKeys(_ request: URLRequest) throws -> Set<String> {
        let body = try XCTUnwrap(request.httpBody)
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        return Set(object.keys)
    }

    private func urlFormNames(_ request: URLRequest) -> Set<String> {
        let text = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        return Set(text.split(separator: "&").compactMap { pair in pair.split(separator: "=", maxSplits: 1).first.map(String.init) })
    }

    private let requestID = "0123456789abcdef0123456789abcdef"

    func testActiveForRoamIsGetWithoutQueryAndDecodesFirstTitleCountCover() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"list":[{"id":501,"title":" 西湖夜跑官方赛 ","coverImg":"https://img.test/e501.jpg","startTime":"2026-12-01 19:00:00"},{"id":502,"title":"运河城市定向","coverImg":""}]}"#)
        let card = await service(t).activeOfficialForRoam()
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/official/active-for-roam")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(card?.firstTitle, "西湖夜跑官方赛")
        XCTAssertEqual(card?.count, 2)
        XCTAssertEqual(card?.cover, "https://img.test/e501.jpg")
        XCTAssertNil(card?.eventID)
    }

    func testActiveForRoamWithOneEventCarriesItsID() async throws {
        let t = Recorder()
        t.reply = envelope(#"[{"id":"777","title":"钱塘江徒步","coverImg":"https://img.test/e777.jpg"}]"#)
        let card = await service(t).activeOfficialForRoam()
        XCTAssertEqual(t.requests.first?.url?.path, "/api/official/active-for-roam")
        XCTAssertEqual(card?.count, 1)
        XCTAssertEqual(card?.eventID, 777)
    }

    func testSignupCommandIsPostJSONWithTargetActionRequestIDAndDecodesApplied() async throws {
        let t = Recorder()
        let command = try XCTUnwrap(OfficialSignupCommand(eventID: 501, requestID: requestID))
        t.reply = envelope("{\"requestId\":\"\(requestID)\",\"state\":\"APPLIED\",\"message\":\"报名成功\"}")
        let receipt = await service(t).signupCommand(.submit, command: command)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/official/signup-command")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try bodyKeys(request), ["targetId", "action", "requestId"])
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: try XCTUnwrap(request.httpBody)) as? [String: Any])
        XCTAssertEqual(body["targetId"] as? String, "501")
        XCTAssertEqual(body["action"] as? String, "signup")
        XCTAssertEqual(receipt?.state, .applied)
        XCTAssertEqual(receipt?.message, "报名成功")
        XCTAssertNil(receipt?.errorCode)
    }

    func testSignupQueryIsPostJSONWithOnlyRequestIDAndDecodesSafetyRejection() async throws {
        let t = Recorder()
        let command = try XCTUnwrap(OfficialSignupCommand(eventID: 501, requestID: requestID))
        t.reply = envelope("{\"requestId\":\"\(requestID)\",\"state\":\"REJECTED\",\"message\":\"当前区域不安全\",\"errorCode\":\"ORIENT_SAFETY_BLOCKED\"}")
        let receipt = await service(t).signupCommand(.query, command: command)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/official/signup-command/query")
        XCTAssertEqual(try bodyKeys(request), ["requestId"])
        XCTAssertEqual(receipt?.state, .rejected)
        XCTAssertEqual(receipt?.errorCode, "ORIENT_SAFETY_BLOCKED")
        XCTAssertEqual(receipt?.safetyBlocked, true)
    }

    func testSignupCancelIsPostJSONWithFrozenCommandAndDecodesCancelled() async throws {
        let t = Recorder()
        let command = try XCTUnwrap(OfficialSignupCommand(eventID: 501, requestID: requestID, action: "cancel"))
        t.reply = envelope("{\"requestId\":\"\(requestID)\",\"state\":\"CANCELLED\",\"message\":\"已取消报名\"}")
        let receipt = await service(t).signupCommand(.cancel, command: command)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/official/signup-command/cancel")
        XCTAssertEqual(try bodyKeys(request), ["targetId", "action", "requestId"])
        XCTAssertEqual(receipt?.state, .cancelled)
        XCTAssertEqual(receipt?.message, "已取消报名")
    }

    func testSignupReceiptForAnotherRequestIsNotAResult() async throws {
        let t = Recorder()
        let command = try XCTUnwrap(OfficialSignupCommand(eventID: 501, requestID: requestID))
        t.reply = envelope(#"{"requestId":"ffffffffffffffffffffffffffffffff","state":"APPLIED"}"#)
        let receipt = await service(t).signupCommand(.query, command: command)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertNil(receipt)
    }

    func testMediaAssetAttributionIsGetWithReferenceAndDecodesCreditLine() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"reference":"asset:9001","attribution":"  摄影 / 王小山 · CC BY 4.0  ","license":"CC-BY-4.0"}"#)
        let credit = await service(t).assetCredit(reference: " asset:9001 ")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/media/asset/attribution")
        XCTAssertEqual(queryNames(request), ["reference"])
        let items = URLComponents(url: try XCTUnwrap(request.url), resolvingAgainstBaseURL: false)?.queryItems
        XCTAssertEqual(items?.first?.value, "asset:9001")
        XCTAssertEqual(credit, "摄影 / 王小山 · CC BY 4.0")
    }

    func testObjectCardRenameIsPostFormWithIDAndTitleAndDecodesSavedTitle() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"id":88,"title":"我的旧相机"}"#)
        let result = await service(t).renameObjectCard(id: 88, title: "我的旧相机")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/object-card/rename")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded")
        XCTAssertEqual(urlFormNames(request), ["id", "title"])
        XCTAssertEqual(result, .renamed("我的旧相机"))
    }

    func testObjectCardRenameRefusalKeepsServerSentence() async throws {
        let t = Recorder()
        t.reply = Data(#"{"code":400,"msg":"名称包含敏感词"}"#.utf8)
        let result = await service(t).renameObjectCard(id: 88, title: "x")
        XCTAssertEqual(t.requests.first?.url?.path, "/api/object-card/rename")
        XCTAssertEqual(result, .failed(message: "名称包含敏感词"))
    }
}
