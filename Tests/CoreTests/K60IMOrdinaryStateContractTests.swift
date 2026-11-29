import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the ordinary IM read/mute recovery reads and the route-share source
/// (`api/im/read-state`, `read-receipt`, `mute-state`, `mute-receipt`, `route-share-source`;
/// receipt `docs/release/receipts/k60-contracts-c-r3.md`). Drives the real `IMExpandedService`.
final class K60IMOrdinaryStateContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let requestID = "6f1c2a8e-4b7d-4e2a-9c1f-0a1b2c3d4e5f"

    private func service(_ t: Recorder) throws -> IMExpandedService {
        let configuration = try APIConfiguration(baseURL: URL(string: "https://im.test/")!)
        return IMExpandedService(configuration: configuration, transport: t, approvedMediaOrigins: [],
                                 enabledPaths: ["api/im/read-state", "api/im/read-receipt"], routeShareReadEnabled: true,
                                 ordinaryMuteReceiptEnabled: true, ordinaryMuteStateEnabled: true,
                                 ordinaryReadReceiptEnabled: true, ordinaryReadStateEnabled: true)
    }

    private func scope() throws -> IMScope {
        try IMScope(identity: MessagingReadIdentity(accountID: 7, epoch: 1), conversationID: 501)
    }

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func queryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func formNames(_ request: URLRequest) -> Set<String> {
        guard let body = request.httpBody, let text = String(data: body, encoding: .utf8) else { return [] }
        let pattern = try? NSRegularExpression(pattern: "name=\"([A-Za-z0-9_]+)\"")
        let range = NSRange(text.startIndex..., in: text)
        let matches = pattern?.matches(in: text, range: range) ?? []
        return Set(matches.compactMap { Range($0.range(at: 1), in: text).map { String(text[$0]) } })
    }

    func testReadStateIsGetWithConversationIDAndDecodesUnread() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"source":"original-ordinary-im-read-state-v1","owner_member_id":"7","conversation_id":"501","conversation_type":1,"latest_visible_message_id":"9020","last_read_message_id":"9001","unread":4}"#)
        let value = try await service(t).readOrdinaryRead(scope: scope(), token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/read-state")
        XCTAssertEqual(queryNames(request), ["conversation_id"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(value.conversation_type, 1)
        XCTAssertEqual(value.latest_visible_message_id, "9020")
        XCTAssertEqual(value.latestVisibleID, 9020)
        XCTAssertEqual(value.last_read_message_id, "9001")
        XCTAssertEqual(value.unread, 4)
    }

    func testReadReceiptIsGetWithConversationReadToRequestIDAndDecodesOutcome() async throws {
        let t = Recorder()
        t.reply = envelope("{\"source\":\"original-ordinary-im-read-receipt-v1\",\"owner_member_id\":\"7\",\"conversation_id\":\"501\",\"request_id\":\"\(requestID)\",\"requested_read_to\":\"9020\",\"outcome\":\"APPLIED\"}")
        let intent = try OrdinaryIMReadIntent(scope: scope(), original: OrdinaryIMReadRequest(requestID: requestID, readTo: 9020))
        let value = try await service(t).recoverOrdinaryRead(intent, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/read-receipt")
        XCTAssertEqual(queryNames(request), ["conversation_id", "read_to", "request_id"])
        XCTAssertEqual(value, .applied)
    }

    func testMuteStateIsGetWithConversationIDAndDecodesMuted() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"source":"original-ordinary-im-mute-state-v1","owner_member_id":"7","conversation_id":"501","conversation_type":2,"muted":true}"#)
        let value = try await service(t).readOrdinaryMute(scope: scope(), token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/mute-state")
        XCTAssertEqual(queryNames(request), ["conversation_id"])
        XCTAssertEqual(value.owner_member_id, "7")
        XCTAssertEqual(value.conversation_id, "501")
        XCTAssertEqual(value.conversation_type, 2)
        XCTAssertTrue(value.muted)
    }

    func testMuteReceiptIsGetWithConversationMutedRequestIDAndDecodesOutcome() async throws {
        let t = Recorder()
        t.reply = envelope("{\"source\":\"original-ordinary-im-mute-receipt-v1\",\"owner_member_id\":\"7\",\"conversation_id\":\"501\",\"request_id\":\"\(requestID)\",\"requested_muted\":false,\"outcome\":\"PENDING\"}")
        let intent = try OrdinaryIMMuteIntent(scope: scope(), requestID: requestID, muted: false)
        let value = try await service(t).recoverOrdinaryMute(intent, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/mute-receipt")
        XCTAssertEqual(queryNames(request), ["conversation_id", "muted", "request_id"])
        XCTAssertEqual(value, .pending)
    }

    func testRouteShareSourceIsPostFormWithTopicIDAndDecodesShareableRoute() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"source":"original-route-share-v1","topic_id":"12","name":"West Lake Night Walk","publicly_shareable":true}"#)
        let value = try await service(t).routeShareSource(topicID: 12, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/route-share-source")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(formNames(request), ["topic_id"])
        XCTAssertEqual(value.source, "original-route-share-v1")
        XCTAssertEqual(value.topicID, 12)
        XCTAssertEqual(value.name, "West Lake Night Walk")
        XCTAssertTrue(value.publiclyShareable)
    }
}
