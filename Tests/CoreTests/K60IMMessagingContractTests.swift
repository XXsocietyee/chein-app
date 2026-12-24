import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins, k60-contracts-c slice 11: the ordinary IM inbox and chat paths
/// (`api/im/conversations`, `messages`, `start`, `send`, `send-receipt`, `read`, `mute`)
/// as MP `subpackageB/pages/im/list` and `subpackageB/pages/im/chat` call them
/// (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Each test drives the real Core service through a recording transport and pins the HTTP method,
/// the multipart field names and values, and the fields decoded from a realistic fixture.
/// No secrets: hosts are `*.example.test`, tokens are dummy strings.
private final class K60IMMessagingQueue: HTTPTransport {
    var requests: [URLRequest] = []
    var replies: [Data] = []
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        let reply = replies.isEmpty ? Data() : replies.removeFirst()
        return (reply, 200)
    }
}

@MainActor final class K60IMMessagingContractTests: XCTestCase {
    private let base = URL(string: "https://im-chat.example.test")!
    private let mediaOrigin = "https://media.example.test"
    private let token = "test-token"
    private let clientID = "0123456789abcdef0123456789abcdef"
    private var identity: MessagingReadIdentity { .init(accountID: 2, epoch: 1) }
    private func scope() throws -> IMScope { try .init(identity: identity, conversationID: 31) }

    /// name → value of a multipart/form-data body.
    private func form(_ request: URLRequest) throws -> [String: String] {
        let text = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        let regex = try NSRegularExpression(pattern: "name=\"([A-Za-z0-9_]+)\"\r\n\r\n([^\r]*)\r\n")
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        var result: [String: String] = [:]
        for match in regex.matches(in: text, range: range) {
            if let key = Range(match.range(at: 1), in: text), let value = Range(match.range(at: 2), in: text) {
                result[String(text[key])] = String(text[value])
            }
        }
        return result
    }

    private func json(_ object: Any) throws -> Data {
        try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
    }

    private func envelope(_ data: Any) throws -> Data {
        try json(["code": 200, "msg": "ok", "data": data])
    }

    private func row(id: Int, type: Int, content: String, extra: String? = nil, sender: Int = 2, client: String? = nil) -> [String: Any] {
        var value: [String: Any] = ["id": id, "conversationId": 31, "senderId": sender, "msgType": type, "content": content,
                                    "status": 0, "senderName": "阿青", "senderAvatar": "https://media.example.test/u/2.png",
                                    "createTime": "2026-11-29 09:12:00"]
        if let extra { value["extraJson"] = extra }
        if let client { value["clientMessageId"] = client }
        return value
    }

    private func expanded(_ t: K60IMMessagingQueue, writes: Bool = true) throws -> IMExpandedService {
        IMExpandedService(configuration: try APIConfiguration(baseURL: base), transport: t,
                          approvedMediaOrigins: [mediaOrigin], writesEnabled: writes)
    }

    // MARK: MessagingService (inbox + history)

    func testConversationsIsPostFormWithoutFieldsAndDecodesCounterpartyUnreadMutedAndChannelContext() async throws {
        let t = K60IMMessagingQueue()
        let direct: [String: Any] = ["conversationId": 31, "type": 1, "lastMsgType": 1, "lastMsgText": "到了吗",
                                     "lastMsgAt": "2026-11-29 09:12:00", "unread": 3, "muted": 0,
                                     "counterparty": ["id": 5, "nickname": "阿青", "avatar": "https://media.example.test/u/5.png"]]
        let group: [String: Any] = ["conversationId": 32, "type": 4, "lastMsgAt": 1764400000, "unread": 0, "muted": "1",
                                    "channel_id": "9012", "guild_kind": 1, "guild_id": "42",
                                    "counterparty": ["id": 0, "nickname": "周末骑行群"]]
        t.replies = [try envelope([direct, group])]
        let service = MessagingService(configuration: try APIConfiguration(baseURL: base), transport: t)
        let rows = try await service.conversations(token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/conversations")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try form(request), [:])
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), token)
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows[0].id, 31)
        XCTAssertEqual(rows[0].kind, .direct)
        XCTAssertEqual(rows[0].counterparty?.id, 5)
        XCTAssertEqual(rows[0].counterparty?.nickname, "阿青")
        XCTAssertEqual(rows[0].counterparty?.avatar, "https://media.example.test/u/5.png")
        XCTAssertEqual(rows[0].lastMessageAt, "2026-11-29 09:12:00")
        XCTAssertEqual(rows[0].unread, 3)
        XCTAssertEqual(rows[0].muted, false)
        // The server's list line never holds a removed message (recalled reads `[消息已撤回]`), so Core keeps it.
        XCTAssertEqual(rows[0].lastMessageText, "到了吗")
        XCTAssertEqual(rows[0].lastMessageType, 1)
        XCTAssertEqual(rows[1].kind, .group)
        XCTAssertEqual(rows[1].lastMessageAt, "1764400000")
        XCTAssertEqual(rows[1].muted, true)
        XCTAssertEqual(rows[1].unread, 0)
        XCTAssertEqual(rows[1].directoryContext?.channelID, 9012)
        XCTAssertEqual(rows[1].directoryContext?.spaceID, 42)
        XCTAssertEqual(rows[1].directoryContext?.kind, 1)
    }

    func testMessagesIsPostFormWithConversationCursorSizeAndDecodesPageAndBlockFlags() async throws {
        let t = K60IMMessagingQueue()
        let text = row(id: 120, type: 1, content: "到了吗", sender: 5)
        var recalled = row(id: 121, type: 1, content: "撤回前的原文", sender: 5)
        recalled["status"] = 1
        t.replies = [try envelope(["list": [text, recalled], "nextCursor": 120, "hasMore": true,
                                   "blocked": false, "blockedByMe": false])]
        let service = MessagingService(configuration: try APIConfiguration(baseURL: base), transport: t)
        let page = try await service.messages(conversationID: 31, cursor: 0, size: 30, token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/messages")
        XCTAssertEqual(try form(request), ["conversation_id": "31", "cursor_id": "0", "size": "30"])
        XCTAssertEqual(page.messages.count, 2)
        XCTAssertEqual(page.messages[0].id, 120)
        XCTAssertEqual(page.messages[0].senderID, 5)
        XCTAssertEqual(page.messages[0].type, 1)
        XCTAssertEqual(page.messages[0].content, "到了吗")
        XCTAssertEqual(page.messages[0].senderName, "阿青")
        XCTAssertEqual(page.messages[0].senderAvatar, "https://media.example.test/u/2.png")
        XCTAssertEqual(page.messages[0].createdAt, "2026-11-29 09:12:00")
        XCTAssertEqual(page.messages[1].status, .recalled)
        XCTAssertNil(page.messages[1].content)
        XCTAssertEqual(page.nextCursor, 120)
        XCTAssertTrue(page.hasMore)
        XCTAssertEqual(page.blocked, false)
        XCTAssertEqual(page.blockedByMe, false)
    }

    func testMessagesOlderPageSendsTheCursorAndRefusesRowsFromAnotherConversation() async throws {
        let t = K60IMMessagingQueue()
        var foreign = row(id: 90, type: 1, content: "别的会话", sender: 5)
        foreign["conversationId"] = 77
        t.replies = [try envelope(["list": [foreign], "hasMore": false])]
        let service = MessagingService(configuration: try APIConfiguration(baseURL: base), transport: t)
        do { _ = try await service.messages(conversationID: 31, cursor: 120, size: 30, token: token); XCTFail("foreign row") } catch {
            XCTAssertEqual(error as? APIError, .malformedResponse)
        }
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(try form(request)["cursor_id"], "120")
    }

    // MARK: MessageActionService (text send + receipt)

    func testTextSendIsPostFormWithConversationTypeContentClientIDAndDecodesSentRow() async throws {
        let t = K60IMMessagingQueue()
        let intent = try MessageTextIntent(conversationID: 31, content: "我到集合点了", clientMessageID: clientID)
        t.replies = [try envelope(row(id: 122, type: 1, content: "我到集合点了", client: clientID))]
        let message = try await MessageActionService(configuration: try APIConfiguration(baseURL: base), transport: t).send(intent, token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/send")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try form(request), ["conversation_id": "31", "msg_type": "1", "content": "我到集合点了",
                                           "client_message_id": clientID])
        XCTAssertFalse(request.httpShouldHandleCookies)
        XCTAssertEqual(message.id, 122)
        XCTAssertEqual(message.conversationID, 31)
        XCTAssertEqual(message.senderID, 2)
        XCTAssertEqual(message.content, "我到集合点了")
        XCTAssertEqual(message.createdAt, "2026-11-29 09:12:00")
    }

    func testTextSendReceiptIsPostFormWithConversationAndClientIDAndDecodesFoundOrNil() async throws {
        let t = K60IMMessagingQueue()
        let intent = try MessageTextIntent(conversationID: 31, content: "我到集合点了", clientMessageID: clientID)
        t.replies = [try envelope(["found": true, "message": row(id: 122, type: 1, content: "我到集合点了", client: clientID)]),
                     try envelope(["found": false])]
        let service = MessageActionService(configuration: try APIConfiguration(baseURL: base), transport: t)
        let found = try await service.readSent(intent, token: token)
        let missing = try await service.readSent(intent, token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/send-receipt")
        XCTAssertEqual(try form(request), ["conversation_id": "31", "client_message_id": clientID])
        XCTAssertEqual(found?.id, 122)
        XCTAssertEqual(found?.content, "我到集合点了")
        XCTAssertNil(missing)
        XCTAssertEqual(t.requests.count, 2)
    }

    // MARK: IMExpandedService (start, image/card send, receipt, read, mute)

    func testStartIsPostFormWithTargetMemberIDAndDecodesConversationID() async throws {
        let t = K60IMMessagingQueue()
        t.replies = [try envelope(["conversationId": 31])]
        let receipt = try await expanded(t).perform(.start(targetMemberID: 5), token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/start")
        XCTAssertEqual(try form(request), ["target_member_id": "5"])
        XCTAssertEqual(receipt, .started(conversationID: 31))
    }

    func testWritesSendNothingWhileTheWriteSwitchIsClosed() async throws {
        let t = K60IMMessagingQueue()
        let service = try expanded(t, writes: false)
        do { _ = try await service.perform(.start(targetMemberID: 5), token: token); XCTFail("writes closed") } catch {
            XCTAssertEqual(error as? APIError, .notConfigured)
        }
        do { _ = try await service.perform(.mute(conversationID: 31, muted: true), token: token); XCTFail("writes closed") } catch {
            XCTAssertEqual(error as? APIError, .notConfigured)
        }
        XCTAssertTrue(t.requests.isEmpty)
    }

    func testImageSendIsPostFormWithMsgTypeTwoAndApprovedURLAndDecodesEchoedRow() async throws {
        let t = K60IMMessagingQueue()
        let url = URL(string: "https://media.example.test/im/2026/11/29/k60.jpg")!
        let intent = try IMOutgoingIntent(scope: scope(), payload: .image(url), clientMessageID: clientID)
        t.replies = [try envelope(row(id: 123, type: 2, content: url.absoluteString, client: clientID))]
        let receipt = try await expanded(t).perform(.send(intent), token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/send")
        XCTAssertEqual(try form(request), ["conversation_id": "31", "client_message_id": clientID, "msg_type": "2",
                                           "content": url.absoluteString])
        guard case .sent(let message) = receipt else { return XCTFail("expected sent") }
        XCTAssertEqual(message.id, 123)
        XCTAssertEqual(message.type, 2)
        XCTAssertEqual(message.content, url.absoluteString)
    }

    func testLocationCardSendIsPostFormWithExtraJSONAndDecodesLocationCard() async throws {
        let t = K60IMMessagingQueue()
        let payload = IMOutgoingPayload.location(name: "西湖断桥", address: "杭州市西湖区北山街", latitude: 30.2587, longitude: 120.1512)
        let fields = try payload.wireFields(approvedOrigins: [])
        let extra = try XCTUnwrap(fields["extra_json"])
        let intent = try IMOutgoingIntent(scope: scope(), payload: payload, clientMessageID: clientID)
        t.replies = [try envelope(row(id: 124, type: 3, content: "[位置]", extra: extra, client: clientID))]
        let receipt = try await expanded(t).perform(.send(intent), token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.url?.path, "/api/im/send")
        XCTAssertEqual(Set(try form(request).keys), ["conversation_id", "client_message_id", "msg_type", "content", "extra_json"])
        XCTAssertEqual(try form(request)["msg_type"], "3")
        XCTAssertEqual(try form(request)["content"], "[位置]")
        guard case .sent(let message) = receipt else { return XCTFail("expected sent") }
        XCTAssertEqual(message.card?.kind, .location)
        XCTAssertEqual(message.card?.title, "西湖断桥")
        XCTAssertEqual(message.card?.address, "杭州市西湖区北山街")
        XCTAssertEqual(message.card?.latitude, 30.2587)
        XCTAssertEqual(message.card?.longitude, 120.1512)
    }

    func testSendReceiptForAnImageIsPostFormAndAForeignClientIDIsMalformed() async throws {
        let t = K60IMMessagingQueue()
        let url = URL(string: "https://media.example.test/im/2026/11/29/k60.jpg")!
        let intent = try IMOutgoingIntent(scope: scope(), payload: .image(url), clientMessageID: clientID)
        t.replies = [try envelope(["found": true, "message": row(id: 123, type: 2, content: url.absoluteString, client: clientID)]),
                     try envelope(["found": true, "message": row(id: 123, type: 2, content: url.absoluteString,
                                                                 client: "ffffffffffffffffffffffffffffffff")])]
        let service = try expanded(t)
        let found = try await service.readSent(intent, token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/send-receipt")
        XCTAssertEqual(try form(request), ["conversation_id": "31", "client_message_id": clientID])
        XCTAssertEqual(found?.id, 123)
        XCTAssertEqual(found?.type, 2)
        do { _ = try await service.readSent(intent, token: token); XCTFail("foreign client id") } catch {
            XCTAssertEqual(error as? APIError, .malformedResponse)
        }
    }

    func testReadIsPostFormWithConversationIDOnly() async throws {
        let t = K60IMMessagingQueue()
        t.replies = [try json(["code": 200, "msg": "ok"])]
        let receipt = try await expanded(t).perform(.read(conversationID: 31), token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/read")
        XCTAssertEqual(try form(request), ["conversation_id": "31"])
        XCTAssertEqual(receipt, .read)
    }

    func testMuteIsPostFormWithConversationAndMutedFlag() async throws {
        let t = K60IMMessagingQueue()
        t.replies = [try json(["code": 200, "msg": "ok"]), try json(["code": 200, "msg": "ok"])]
        let service = try expanded(t)
        let on = try await service.perform(.mute(conversationID: 31, muted: true), token: token)
        let off = try await service.perform(.mute(conversationID: 31, muted: false), token: token)
        XCTAssertEqual(t.requests.count, 2)
        let first = t.requests[0], second = t.requests[1]
        XCTAssertEqual(first.httpMethod, "POST")
        XCTAssertEqual(first.url?.path, "/api/im/mute")
        XCTAssertEqual(try form(first), ["conversation_id": "31", "muted": "1"])
        XCTAssertEqual(try form(second), ["conversation_id": "31", "muted": "0"])
        XCTAssertEqual(on, .muted(true))
        XCTAssertEqual(off, .muted(false))
    }
}
