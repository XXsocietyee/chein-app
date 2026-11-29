import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pin for `api/native/channels/read-through` (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Drives the real `NativeChannelService.readThrough` through a recording transport. Read-receipt switch opened explicitly.
@MainActor final class K60NativeChannelReadContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private func service(_ t: Recorder, readReceipt: Bool = true) throws -> NativeChannelService {
        NativeChannelService(configuration: try APIConfiguration(baseURL: URL(string: "https://channels.test/")!), transport: t,
                             allowsNewer: false, allowsReadReceipt: readReceipt)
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

    func testReadThroughIsPostFormWithConversationAndReadToAndDecodesReceipt() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"conversationId":501,"readTo":9020,"lastReadMessageId":9020,"unread":0}"#)
        let receipt = try await service(t).readThrough(conversationID: 501, readTo: 9020, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/native/channels/read-through")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(multipartNames(request), ["conversation_id", "read_to"])
        XCTAssertFalse(request.httpShouldHandleCookies)
        XCTAssertEqual(receipt.conversationId, 501)
        XCTAssertEqual(receipt.readTo, 9020)
        XCTAssertEqual(receipt.lastReadMessageId, 9020)
        XCTAssertEqual(receipt.unread, 0)
    }

    func testReadThroughForAnotherConversationIsRefused() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"conversationId":502,"readTo":9020,"lastReadMessageId":9020,"unread":0}"#)
        do {
            _ = try await service(t).readThrough(conversationID: 501, readTo: 9020, token: "test-token")
            XCTFail("a receipt for another conversation must be refused")
        } catch {
            XCTAssertEqual(error as? APIError, .malformedResponse)
        }
    }

    func testReadThroughStaysOffWithoutItsSwitch() async throws {
        let t = Recorder()
        do {
            _ = try await service(t, readReceipt: false).readThrough(conversationID: 501, readTo: 9020, token: "test-token")
            XCTFail("read receipt must not send while its switch is closed")
        } catch {
            XCTAssertEqual(error as? APIError, .notConfigured)
        }
        XCTAssertTrue(t.requests.isEmpty)
    }
}
