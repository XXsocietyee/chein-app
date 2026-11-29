import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 13) for the activity
/// routes of MP `subpackageA/pages/myproject/index` (online toggle, delete) and the publish page's
/// `guardPublisherRole` precheck. Drives the real `MyProjectHTTPMutator` (multipart form, as the MP
/// `request.js` form helper) and `PlayerGapService.publishPrecheck` through recording transports. The refunding
/// `api/activity/cancel` route is not touched here; its money switch stays unchanged. Dummy tokens only.
@MainActor final class K60ActivityMyProjectContractTests: XCTestCase {
    private final class ActivityRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data(#"{"code":200,"msg":"操作成功","data":null}"#.utf8)
        var status = 200
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, status) }
    }

    private func activityMutator(_ t: ActivityRecorder) throws -> MyProjectHTTPMutator {
        let config = try APIConfiguration(baseURL: URL(string: "https://activity.example.test/")!)
        return MyProjectHTTPMutator(configuration: { config }, transport: t, tokenProvider: { "k60-activity-test-token" })
    }

    private func gapService(_ t: ActivityRecorder) -> PlayerGapService {
        PlayerGapService(baseURL: URL(string: "https://gap.example.test/")!, accountID: 7, token: { "k60-gap-test-token" }, transport: t)
    }

    /// Field names of a multipart/form-data body built by `AuthRequestBuilder.makeFormRequest`.
    private func multipartNames(_ request: URLRequest) throws -> Set<String> {
        let text = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        let regex = try NSRegularExpression(pattern: "name=\"([A-Za-z0-9_]+)\"")
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return Set(regex.matches(in: text, range: range).compactMap { match in
            Range(match.range(at: 1), in: text).map { String(text[$0]) }
        })
    }

    private func multipartText(_ request: URLRequest) -> String {
        String(decoding: request.httpBody ?? Data(), as: UTF8.self)
    }

    func testUpdatePublishStatusIsPostFormWithIDAndScopeAndDoneOn200() async throws {
        let t = ActivityRecorder()
        let request = MyProjectMutationBuilder.request(for: .toggleOnline(biz: .activity, id: 6601, currentlyOnline: true), scope: "PLAYER")
        XCTAssertEqual(request.path, "/api/activity/update_publish_status")
        let outcome = try await activityMutator(t).perform(request)
        let sent = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(sent.httpMethod, "POST")
        XCTAssertEqual(sent.url?.path, "/api/activity/update_publish_status")
        XCTAssertTrue((sent.value(forHTTPHeaderField: "Content-Type") ?? "").hasPrefix("multipart/form-data; boundary="))
        XCTAssertEqual(sent.value(forHTTPHeaderField: "Authorization"), "k60-activity-test-token")
        XCTAssertEqual(try multipartNames(sent), ["id", "scope"])
        XCTAssertTrue(multipartText(sent).contains("name=\"id\"\r\n\r\n6601\r\n"))
        XCTAssertTrue(multipartText(sent).contains("name=\"scope\"\r\n\r\nPLAYER\r\n"))
        XCTAssertEqual(outcome, .done)
    }

    func testActivityDeleteIsPostFormWithIDAndScopeAndSurfacesServerMessage() async throws {
        let t = ActivityRecorder()
        t.reply = Data(#"{"code":500,"msg":" 已有玩家报名，不能删除 ","data":null}"#.utf8)
        let request = MyProjectMutationBuilder.request(for: .delete(biz: .activity, id: 6602), scope: "MERCHANT")
        XCTAssertEqual(request.path, "/api/activity/delete")
        let outcome = try await activityMutator(t).perform(request)
        let sent = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(sent.httpMethod, "POST")
        XCTAssertEqual(sent.url?.path, "/api/activity/delete")
        XCTAssertEqual(try multipartNames(sent), ["id", "scope"])
        XCTAssertTrue(multipartText(sent).contains("name=\"id\"\r\n\r\n6602\r\n"))
        XCTAssertTrue(multipartText(sent).contains("name=\"scope\"\r\n\r\nMERCHANT\r\n"))
        XCTAssertEqual(outcome, .failed(message: "已有玩家报名，不能删除"))
        XCTAssertTrue(MyProjectMutation.delete(biz: .activity, id: 6602).needsConfirmation)
    }

    func testPublishPrecheckIsPostFormWithMerchantScopeOnlyForMerchantHosts() async throws {
        let t = ActivityRecorder()
        t.reply = Data(#"{"code":200,"msg":"ok","data":{"allowed":true}}"#.utf8)
        let merchant = await gapService(t).publishPrecheck(merchantHost: true)
        let player = await gapService(t).publishPrecheck(merchantHost: false)
        XCTAssertEqual(t.requests.count, 2)
        let first = t.requests[0], second = t.requests[1]
        XCTAssertEqual(first.httpMethod, "POST")
        XCTAssertEqual(first.url?.path, "/api/activity/publish_precheck")
        XCTAssertEqual(first.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded")
        XCTAssertEqual(String(decoding: first.httpBody ?? Data(), as: UTF8.self), "scope=MERCHANT")
        XCTAssertEqual(second.url?.path, "/api/activity/publish_precheck")
        XCTAssertEqual(String(decoding: second.httpBody ?? Data(), as: UTF8.self), "")
        XCTAssertEqual(merchant, .allowed)
        XCTAssertEqual(player, .allowed)
    }

    func testPublishPrecheckBodyCode403IsADenialWithTheServerSentence() async throws {
        let t = ActivityRecorder()
        t.reply = Data(#"{"code":403,"msg":"请先完成实名认证后再发布活动"}"#.utf8)
        let verdict = await gapService(t).publishPrecheck(merchantHost: false)
        XCTAssertEqual(t.requests.first?.url?.path, "/api/activity/publish_precheck")
        XCTAssertEqual(verdict, .denied("请先完成实名认证后再发布活动"))
    }

    func testPublishPrecheckTransport403WithSentenceIsARetryableFailure() async throws {
        let t = ActivityRecorder()
        t.status = 403
        t.reply = Data(#"{"code":403,"msg":"请稍后再试"}"#.utf8)
        let verdict = await gapService(t).publishPrecheck(merchantHost: false)
        XCTAssertEqual(verdict, .failed("请稍后再试"))
    }
}
