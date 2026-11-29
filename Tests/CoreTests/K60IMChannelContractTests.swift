import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins, k60-contracts-c slice 9: IM channel chain read / request recovery,
/// in-game channel resolve / summary, channel message edit / unpin / pin sort / revisions,
/// notification preferences + request receipts, and the ordinary IM safety writes
/// (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Each test drives the real Core service through a recording transport and pins the HTTP method,
/// the query / body parameter names and the fields decoded from a realistic fixture.
/// No secrets: hosts are `*.example.test`, tokens are dummy strings. No money route.
private final class K60IMChannelRecorder: HTTPTransport {
    var requests: [URLRequest] = []
    var reply = Data()
    func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
}

@MainActor private final class K60IMChannelStorage: ProjectEditDataStorage {
    var rows: [String: Data] = [:]
    func read(_ key: String) throws -> Data? { rows[key] }
    func write(_ data: Data, key: String) throws { rows[key] = data }
    func remove(_ key: String) throws { rows[key] = nil }
}

/// Chain wire: `chain/info` returns `pageJSON`, a POST times out (outcome unknown), and
/// `interaction/request` answers APPLIED for the last posted command.
@MainActor private final class K60IMChainWire: HTTPTransport {
    var requests: [URLRequest] = []
    var pageJSON = ""
    var posted: NativeChannelChainCommand?
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        let path = request.url?.path ?? ""
        if request.httpMethod == "POST" {
            let body = try XCTUnwrap(request.httpBody)
            posted = try JSONDecoder().decode(NativeChannelChainCommand.self, from: body)
            throw URLError(.timedOut)
        }
        if path.hasSuffix("/interaction/request") {
            let command = try XCTUnwrap(posted)
            let entry = "{\"id\":\"43\",\"chainId\":\"7\",\"memberId\":\"12\",\"position\":\"3\",\"version\":\"1\",\"status\":\"ACTIVE\",\"content\":\"我带水\"}"
            let result = "{\"chainId\":\"7\",\"messageId\":\"8\",\"creatorMemberId\":\"11\",\"chainVersion\":\"4\",\"status\":\"OPEN\",\"activeCount\":2,\"entry\":\(entry)}"
            let receipt = "{\"source\":\"original-channel-chain-request-v1\",\"actorId\":\"12\",\"conversationId\":\"42\",\"requestId\":\"\(command.requestId)\",\"state\":\"APPLIED\",\"operation\":\"JOIN\",\"requestHash\":\"\(command.digest)\",\"resultRedacted\":false,\"result\":\(result)}"
            return (Data(("{\"code\":200,\"data\":" + receipt + "}").utf8), 200)
        }
        return (Data(("{\"code\":200,\"data\":" + pageJSON + "}").utf8), 200)
    }
}

@MainActor private final class K60IMChannelMessageAuthority: NativeChannelMessageAuthorizing {
    var identity: MessagingReadIdentity? = .init(accountID: 2, epoch: 1)
    let value: NativeChannelMessageCredentials
    init() throws {
        let binding = try NativeChannelMessageBinding(channelID: .init(rawValue: "9")!, conversationID: .init(rawValue: "9")!, mappingRevision: "k60c")
        value = try .init(identity: .init(accountID: 2, epoch: 1), namespace: "k60-im-channel", baseURL: URL(string: "https://im.example.test")!,
                          binding: binding, authorityRevision: "k60c-revision", token: "test-only-k60c-message-token")
    }
    func credentials(for capability: NativeChannelMessageCapability, binding: NativeChannelMessageBinding) throws -> NativeChannelMessageCredentials {
        guard identity == value.identity, binding == value.binding else { throw APIError.notConfigured }
        return value
    }
}

@MainActor private final class K60IMChannelMessageWire: NativeChannelMessageDispatching {
    var requests: [URLRequest] = []
    var reply = Data()
    func send(_ request: URLRequest, fence: NativeChannelMessageDispatchFence) async throws -> (Data, Int) {
        requests.append(request); return (reply, 200)
    }
}

@MainActor private final class K60IMChannelNotificationSource: NativeChannelNotificationAuthorizing {
    let context: RuntimeDependencyContext
    let version = UUID()
    let grant = UUID()
    init(context: RuntimeDependencyContext) { self.context = context }
    var currentContext: RuntimeDependencyContext? { context }
    var authorizationVersion: UUID? { version }
    func authorizationRevision(for operation: NativeChannelNotificationOperation, scope: NativeChannelNotificationScope?) -> UUID? { grant }
    func retireAuthorization(context: RuntimeDependencyContext, authorizationVersion: UUID) {}
}

@MainActor private final class K60IMChannelNotificationWire: NativeChannelNotificationDispatching {
    var requests: [URLRequest] = []
    var reply = Data()
    func send(_ request: URLRequest, fence: NativeChannelNotificationDispatchFence) async throws -> (Data, Int) {
        requests.append(request); return (reply, 200)
    }
}

@MainActor final class K60IMChannelContractTests: XCTestCase {
    private let base = URL(string: "https://im.example.test")!

    private func queryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func queryValue(_ request: URLRequest, _ key: String) -> String? {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        return parts.queryItems?.first(where: { $0.name == key })?.value
    }

    private func jsonKeys(_ request: URLRequest) throws -> Set<String> {
        let body = try XCTUnwrap(request.httpBody)
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        return Set(object.keys)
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

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    // MARK: NativeChannelChainFlow (chain card detail: info read + request recovery)

    private func chainContext() throws -> RuntimeDependencyContext {
        .init(market: .china, baseURL: base, role: "player",
              session: try .init(accountID: 12, epoch: 1, namespace: "CN:k60-chain", token: "test-token"))
    }

    private let chainPage = "{\"source\":\"original-channel-chain-v1\",\"chain\":{\"id\":\"7\",\"conversationId\":\"42\",\"messageId\":\"8\",\"creatorMemberId\":\"11\",\"title\":\"周六徒步带什么\",\"status\":\"OPEN\",\"version\":\"3\",\"maxSlots\":10,\"activeCount\":1,\"deadlineAt\":1796000000000,\"accepting\":true,\"canParticipate\":true,\"canClose\":false},\"list\":[{\"id\":\"41\",\"chainId\":\"7\",\"memberId\":\"13\",\"position\":\"1\",\"version\":\"1\",\"status\":\"ACTIVE\",\"content\":\"我带头灯\"},{\"id\":\"42\",\"chainId\":\"7\",\"memberId\":\"14\",\"position\":\"2\",\"version\":\"2\",\"status\":\"WITHDRAWN\",\"content\":null}],\"mine\":null,\"hasMore\":true,\"nextCursor\":\"2\"}"

    private func chainFlow(_ wire: K60IMChainWire, _ storage: K60IMChannelStorage) throws -> NativeChannelChainFlow {
        let context = try chainContext()
        let service = try NativeChannelChainService(context: context, conversationID: "42", transport: wire,
                                                    permits: { _, _ in true }, current: { true }, unauthorized: {})
        let reference = try NativeChannelChainReference(chainID: "7", conversationID: "42", messageID: "8", creatorID: "11")
        return try NativeChannelChainFlow(service: service, context: context, storage: storage, reference: reference)
    }

    func testChainInfoIsGetWithConversationChainCursorLimitAndDecodesCardRowsAndCursor() async throws {
        let wire = K60IMChainWire(), storage = K60IMChannelStorage()
        wire.pageJSON = chainPage
        let flow = try chainFlow(wire, storage)
        await flow.activate(current: { true })
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(wire.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/chain/info")
        XCTAssertEqual(queryNames(request), ["conversation_id", "chain_id", "cursor", "limit"])
        XCTAssertEqual(queryValue(request, "cursor"), "0")
        XCTAssertEqual(queryValue(request, "limit"), "50")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(flow.phase, .idle)
        let page = try XCTUnwrap(flow.page)
        XCTAssertEqual(page.chain.title, "周六徒步带什么")
        XCTAssertEqual(page.chain.status, "OPEN")
        XCTAssertEqual(page.chain.maxSlots, 10)
        XCTAssertEqual(page.chain.activeCount, 1)
        XCTAssertEqual(page.chain.deadlineAt, 1796000000000)
        XCTAssertTrue(page.chain.accepting)
        XCTAssertTrue(page.chain.canParticipate)
        XCTAssertFalse(page.chain.canClose)
        XCTAssertNil(page.mine)
        XCTAssertTrue(page.hasMore)
        XCTAssertEqual(page.nextCursor, "2")
        XCTAssertEqual(flow.entries.map(\.memberId), ["13", "14"])
        XCTAssertEqual(flow.entries.first?.content, "我带头灯")
        XCTAssertEqual(flow.entries.last?.status, "WITHDRAWN")
        XCTAssertNil(flow.entries.last?.content)
        XCTAssertTrue(flow.canJoin)
    }

    func testInteractionRequestIsGetWithConversationAndRequestIDAndRecoversAppliedJoin() async throws {
        let wire = K60IMChainWire(), storage = K60IMChannelStorage()
        wire.pageJSON = chainPage
        let flow = try chainFlow(wire, storage)
        await flow.activate(current: { true })
        flow.prepareJoin(content: "我带水")
        let command = try XCTUnwrap(flow.review)
        await flow.confirm()
        XCTAssertEqual(flow.phase, .unknown)
        let post = try XCTUnwrap(wire.requests.last)
        XCTAssertEqual(post.httpMethod, "POST")
        XCTAssertEqual(post.url?.path, "/api/im/chain/join")
        XCTAssertEqual(try jsonKeys(post), ["requestId", "conversationId", "operation", "chainId", "content"])
        let before = wire.requests.count
        await flow.recover()
        XCTAssertEqual(wire.requests.count, before + 1)
        let request = try XCTUnwrap(wire.requests.last)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/interaction/request")
        XCTAssertEqual(queryNames(request), ["conversation_id", "request_id"])
        XCTAssertEqual(queryValue(request, "conversation_id"), "42")
        XCTAssertEqual(queryValue(request, "request_id"), command.requestId)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(flow.phase, .applied)
        XCTAssertNil(flow.pending)
        XCTAssertEqual(flow.lastConfirmedRequest?.requestID, command.requestId)
        XCTAssertEqual(flow.lastConfirmedRequest?.operation, .join)
        XCTAssertEqual(flow.lastConfirmedRequest?.resultRedacted, false)
        XCTAssertTrue(storage.rows.isEmpty)
    }

    // MARK: InGameChannelService (activity / team / city-team in-game channel entry)

    private func inGame(_ t: K60IMChannelRecorder) -> InGameChannelService {
        InGameChannelService(configuration: try! APIConfiguration(baseURL: base), transport: t,
                             enabledPaths: [InGameChannelService.resolvePath, InGameChannelService.summaryPath])
    }

    func testInGameResolveIsPostFormWithScopeAndActivityIDAndDecodesChannel() async throws {
        let t = K60IMChannelRecorder()
        t.reply = envelope(#"{"conversationId":880,"type":4,"scope":"activity","bizKey":"activity:301","title":"西湖夜跑 · 活动群","unread":3,"muted":0,"memberCount":26,"lastMsgText":"7 点断桥集合","teamId":null,"cityTeamId":null}"#)
        let channel = try await inGame(t).resolve(token: "test-token", target: .activity(id: 301))
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/ingame/resolve")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try formNames(request), ["scope", "activity_id"])
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertFalse(request.httpShouldHandleCookies)
        XCTAssertEqual(channel.conversationId, 880)
        XCTAssertEqual(channel.type, 4)
        XCTAssertEqual(channel.scope, "activity")
        XCTAssertEqual(channel.bizKey, "activity:301")
        XCTAssertEqual(channel.title, "西湖夜跑 · 活动群")
        XCTAssertEqual(channel.unread, 3)
        XCTAssertFalse(channel.isMuted)
        XCTAssertEqual(channel.memberCount, 26)
        XCTAssertEqual(channel.lastMsgText, "7 点断桥集合")
        XCTAssertNil(channel.teamId)
        XCTAssertEqual(channel.asConversation.id, 880)
    }

    func testInGameSummaryIsGetWithScopeCityTeamAndBoardAndDecodesBadge() async throws {
        let t = K60IMChannelRecorder()
        t.reply = envelope(#"{"exists":true,"conversationId":881,"scope":"city_team","bizKey":"city_team:ct-88","title":"城市队 · 杭州","unread":5,"muted":1,"lastMsgText":"今晚复盘"}"#)
        let summary = try await inGame(t).summary(token: "test-token", target: .cityTeam(teamID: "ct-88", boardID: "b-2"))
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/ingame/summary")
        XCTAssertEqual(queryNames(request), ["scope", "city_team_id", "board_id"])
        XCTAssertEqual(queryValue(request, "scope"), "city_team")
        XCTAssertNil(request.httpBody)
        XCTAssertTrue(summary.exists)
        XCTAssertEqual(summary.conversationId, 881)
        XCTAssertEqual(summary.scope, "city_team")
        XCTAssertEqual(summary.bizKey, "city_team:ct-88")
        XCTAssertEqual(summary.title, "城市队 · 杭州")
        XCTAssertEqual(summary.unread, 5)
        XCTAssertEqual(summary.muted, 1)
        XCTAssertEqual(summary.lastMsgText, "今晚复盘")
    }

    func testInGameSendsNothingWhileItsPathsAreNotEnabled() async throws {
        let t = K60IMChannelRecorder()
        let closed = InGameChannelService(configuration: try! APIConfiguration(baseURL: base), transport: t, enabledPaths: [])
        do { _ = try await closed.resolve(token: "test-token", target: .team(id: 5)); XCTFail("resolve path is closed") } catch {
            XCTAssertEqual(error as? APIError, .notConfigured)
        }
        do { _ = try await closed.summary(token: "test-token", target: .team(id: 5)); XCTFail("summary path is closed") } catch {
            XCTAssertEqual(error as? APIError, .notConfigured)
        }
        XCTAssertTrue(t.requests.isEmpty)
    }

    // MARK: NativeChannelMessageService (edit, unpin, pin sort, revisions)

    private func messageService(_ wire: K60IMChannelMessageWire) throws -> NativeChannelMessageService {
        let authority = try K60IMChannelMessageAuthority()
        return NativeChannelMessageService(credentials: authority.value, authority: authority, transport: wire, onUnauthorized: { _ in })
    }
    private func mid(_ text: String) -> NativeChannelMessageID { NativeChannelMessageID(rawValue: text)! }

    func testMessageEditIsPostWithExactBodyAndDecodesNextVersion() async throws {
        let wire = K60IMChannelMessageWire(), service = try messageService(wire)
        let command = try NativeChannelMessageCommand(operation: .edit, requestID: "k60c-edit-request-0001", binding: service.binding,
                                                      messageID: mid("8"), expectedVersion: 2, content: "改到 7 点半集合")
        wire.reply = envelope(#"{"message_id":"8","conversation_id":"9","version":3,"revision":3,"changed":true}"#)
        let result = try await service.mutate(command)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/message/edit")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try jsonKeys(request), ["conversation_id", "request_id", "message_id", "expected_version", "content",
                                               "mention_member_ids", "mention_role_ids", "mention_everyone"])
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-only-k60c-message-token")
        XCTAssertEqual(result.message_id, mid("8"))
        XCTAssertEqual(result.version, 3)
        XCTAssertEqual(result.revision, 3)
        XCTAssertEqual(result.changed, true)
    }

    func testUnpinIsPostWithConversationRequestMessageAndDecodesUnpinned() async throws {
        let wire = K60IMChannelMessageWire(), service = try messageService(wire)
        let command = try NativeChannelMessageCommand(operation: .unpin, requestID: "k60c-unpin-request-0001", binding: service.binding, messageID: mid("8"))
        wire.reply = envelope(#"{"message_id":"8","conversation_id":"9","pinned":false,"unpinned":true}"#)
        let result = try await service.mutate(command)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/unpin")
        XCTAssertEqual(try jsonKeys(request), ["conversation_id", "request_id", "message_id"])
        XCTAssertEqual(result.pinned, false)
        XCTAssertEqual(result.unpinned, true)
        XCTAssertEqual(result.message_id, mid("8"))
    }

    func testPinSortIsPostWithOrderedPinIDsAndDecodesSortNumbers() async throws {
        let wire = K60IMChannelMessageWire(), service = try messageService(wire)
        let command = try NativeChannelMessageCommand(operation: .sort, requestID: "k60c-sort-request-0001", binding: service.binding,
                                                      orderedPinIDs: [mid("32"), mid("31")])
        wire.reply = envelope(#"{"conversation_id":"9","updated":2,"sort_nos":{"32":200,"31":100}}"#)
        let result = try await service.mutate(command)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/pins/sort")
        XCTAssertEqual(try jsonKeys(request), ["conversation_id", "request_id", "ordered_pin_ids"])
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
        XCTAssertEqual(body["ordered_pin_ids"] as? [String], ["32", "31"])
        XCTAssertEqual(result.updated, 2)
        XCTAssertEqual(result.sort_nos, ["32": 200, "31": 100])
    }

    func testRevisionsIsGetByMessageIDWithLimitAndHidesUnapprovedContent() async throws {
        let wire = K60IMChannelMessageWire(), service = try messageService(wire)
        wire.reply = envelope(#"{"list":[{"message_id":"8","revision_no":3,"check_status":1,"content":"改到 7 点半集合"},{"message_id":"8","revision_no":2,"check_status":0,"content":"待审核文本"}],"has_more":true,"next_cursor":"2"}"#)
        let page = try await service.revisions(messageID: mid("8"), cursor: nil)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/message/8/revisions")
        XCTAssertEqual(queryNames(request), ["limit"])
        XCTAssertEqual(queryValue(request, "limit"), "20")
        XCTAssertEqual(page.list.map(\.revision_no), [3, 2])
        XCTAssertEqual(page.list.first?.content, "改到 7 点半集合")
        XCTAssertEqual(page.list.last?.check_status, 0)
        XCTAssertNil(page.list.last?.content)
        XCTAssertTrue(page.has_more)
        XCTAssertEqual(page.next_cursor, "2")
    }

    func testRevisionsNextPageSendsCursor() async throws {
        let wire = K60IMChannelMessageWire(), service = try messageService(wire)
        wire.reply = envelope(#"{"list":[{"message_id":"8","revision_no":1,"check_status":1,"content":"7 点集合"}],"has_more":false,"next_cursor":null}"#)
        let page = try await service.revisions(messageID: mid("8"), cursor: 2)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(queryNames(request), ["limit", "cursor"])
        XCTAssertEqual(queryValue(request, "cursor"), "2")
        XCTAssertEqual(page.list.map(\.revision_no), [1])
        XCTAssertFalse(page.has_more)
        XCTAssertNil(page.next_cursor)
    }

    // MARK: NativeChannelNotificationService (notify-pref, notification-requests)

    private func notificationContext() throws -> RuntimeDependencyContext {
        .init(market: .china, baseURL: base, role: "player",
              session: try .init(accountID: 2, epoch: 1, namespace: "k60-im-channel", token: "test-token", role: "player"))
    }

    private func notificationService(_ wire: K60IMChannelNotificationWire) throws -> NativeChannelNotificationService {
        let c = try notificationContext()
        let authority = try NativeChannelNotificationAuthority(context: c, source: K60IMChannelNotificationSource(context: c))
        return NativeChannelNotificationService(authority: authority, transport: wire)
    }

    private let preferenceRow = #"{"scope_type":1,"scope_id":"42","level":1,"effective_level":1,"effective":{"level":1,"muted":false,"permanent_muted":false,"quiet":false,"suppress_broadcast":false,"suppress_team_status":true,"show_preview":true},"permanent_muted":false,"muted_until":null,"quiet_start":"22:00","quiet_end":"07:00","quiet_tz":"Asia/Shanghai","suppress_broadcast":false,"suppress_team_status":true,"show_preview":null,"version":3}"#

    private func directoryJSON() -> String {
        "{\"list\":[\(preferenceRow)],\"defaults\":{\"level\":0,\"effective_level\":0},\"server_time\":\"2026-11-29T05:00:00Z\"}"
    }

    func testNotifyPrefDirectoryIsGetWithoutQueryAndDecodesRowsAndDefaults() async throws {
        let wire = K60IMChannelNotificationWire()
        wire.reply = envelope(directoryJSON())
        let directory = try await notificationService(wire).preferences(scope: nil)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/notify-pref")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(directory.list.count, 1)
        XCTAssertEqual(directory.defaults.level, .all)
        XCTAssertEqual(directory.defaults.effectiveLevel, .all)
        XCTAssertNil(directory.defaults.preference)
        XCTAssertEqual(directory.serverTime, "2026-11-29T05:00:00Z")
        let row = try XCTUnwrap(directory.list.first)
        XCTAssertEqual(row.scope.type, 1)
        XCTAssertEqual(row.scope.value, "42")
        XCTAssertEqual(row.level, .mentions)
        XCTAssertEqual(row.effective.level, .mentions)
        XCTAssertEqual(row.effective.showPreview, true)
        XCTAssertFalse(row.permanentMuted)
        XCTAssertNil(row.mutedUntil)
        XCTAssertEqual(row.quietHours?.start, "22:00")
        XCTAssertEqual(row.quietHours?.end, "07:00")
        XCTAssertEqual(row.quietHours?.timeZone, "Asia/Shanghai")
        XCTAssertFalse(row.suppressBroadcast)
        XCTAssertTrue(row.suppressTeamStatus)
        XCTAssertNil(row.showPreview)
        XCTAssertEqual(row.version, 3)
    }

    func testNotifyPrefScopedReadIsGetWithScopeTypeAndScopeID() async throws {
        let wire = K60IMChannelNotificationWire()
        wire.reply = envelope(directoryJSON())
        let scope = try NativeChannelNotificationScope(type: 1, value: "42")
        let directory = try await notificationService(wire).preferences(scope: scope)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/notify-pref")
        XCTAssertEqual(queryNames(request), ["scope_type", "scope_id"])
        XCTAssertEqual(queryValue(request, "scope_type"), "1")
        XCTAssertEqual(queryValue(request, "scope_id"), "42")
        XCTAssertEqual(directory.list.first?.scope, scope)
    }

    func testNotifyPrefSaveIsPostWithExactBodyAndDecodesAppliedReceipt() async throws {
        let row = try JSONDecoder().decode(NativeChannelNotificationPreference.self, from: Data(preferenceRow.utf8))
        var draft = NativeChannelNotificationDraft(row)
        draft.level = .all
        let command = try NativeChannelNotificationCommand(preference: row, draft: draft, requestID: "k60c-notify-pref-0001")
        let wire = K60IMChannelNotificationWire()
        wire.reply = envelope(#"{"request_id":"k60c-notify-pref-0001","status":"APPLIED","operation":"PREFERENCE","scope_type":1,"scope_id":"42","result_redacted":false,"must_refresh_state":true,"outcome":"APPLIED","result":{"version":4}}"#)
        let receipt = try await notificationService(wire).submit(command)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/notify-pref")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try jsonKeys(request), ["request_id", "scope_type", "scope_id", "level", "version", "muted_until", "quiet_start",
                                               "quiet_end", "quiet_tz", "suppress_broadcast", "suppress_team_status", "show_preview"])
        XCTAssertEqual(receipt.requestID, "k60c-notify-pref-0001")
        XCTAssertEqual(receipt.status, "APPLIED")
        XCTAssertEqual(receipt.operation, .preference)
        XCTAssertEqual(receipt.scopeType, 1)
        XCTAssertEqual(receipt.scopeID, "42")
        XCTAssertEqual(receipt.mustRefreshState, true)
        XCTAssertEqual(receipt.result?.version, 4)
    }

    func testNotificationRequestReceiptIsGetByRequestIDWithoutQueryAndDecodesAppliedMute() async throws {
        let scope = try NativeChannelNotificationScope(type: 1, value: "42")
        let command = try NativeChannelNotificationCommand(scope: scope, minutes: 60, requestID: "k60c-mute-request-0001")
        let wire = K60IMChannelNotificationWire()
        wire.reply = envelope(#"{"request_id":"k60c-mute-request-0001","status":"APPLIED","operation":"MUTE","scope_type":1,"scope_id":"42","result_redacted":false,"must_refresh_state":true,"outcome":"APPLIED","result":{"permanent_muted":false,"muted_until":"2026-11-29T06:00:00Z"}}"#)
        let receipt = try await notificationService(wire).receipt(command, recovery: nil)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/notification-requests/k60c-mute-request-0001")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(receipt.status, "APPLIED")
        XCTAssertEqual(receipt.operation, .mute)
        XCTAssertEqual(receipt.result?.permanentMuted, false)
        XCTAssertEqual(receipt.result?.mutedUntil, "2026-11-29T06:00:00Z")
    }

    func testNotificationRequestNotFoundIsUnknownWithoutResult() async throws {
        let scope = try NativeChannelNotificationScope(type: 1, value: "42")
        let command = try NativeChannelNotificationCommand(scope: scope, minutes: -1, requestID: "k60c-mute-request-0002")
        let wire = K60IMChannelNotificationWire()
        wire.reply = envelope(#"{"request_id":"k60c-mute-request-0002","status":"NOT_FOUND","outcome":"UNKNOWN"}"#)
        let receipt = try await notificationService(wire).receipt(command, recovery: nil)
        XCTAssertEqual(wire.requests.first?.url?.path, "/api/im/notification-requests/k60c-mute-request-0002")
        XCTAssertEqual(receipt.status, "NOT_FOUND")
        XCTAssertEqual(receipt.outcome, "UNKNOWN")
        XCTAssertNil(receipt.operation)
        XCTAssertNil(receipt.result)
    }

    // MARK: IMSafetyService (MP im/list onRowDelete, im/chat 举报 / 拉黑 / 解除拉黑)

    private func safety(_ t: K60IMChannelRecorder) -> IMSafetyService {
        IMSafetyService(configuration: try! APIConfiguration(baseURL: base), transport: t,
                        enabledPaths: ["api/im/delete", "api/im/report", "api/im/block", "api/im/unblock"])
    }

    func testIMDeleteIsPostFormWithConversationIDOnly() async throws {
        let t = K60IMChannelRecorder()
        t.reply = envelope("null")
        try await safety(t).perform(.hide(conversationID: 9), token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/delete")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try formNames(request), ["conversation_id"])
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertFalse(request.httpShouldHandleCookies)
    }

    func testIMReportIsPostFormWithMessageIDAndReason() async throws {
        let t = K60IMChannelRecorder()
        t.reply = envelope("null")
        try await safety(t).perform(.report(conversationID: 9, messageID: 77), token: "test-token")
        try await safety(t).perform(.reportWithReason(conversationID: 9, messageID: 78, reason: "骚扰"), token: "test-token")
        XCTAssertEqual(t.requests.count, 2)
        for request in t.requests {
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.url?.path, "/api/im/report")
            XCTAssertEqual(try formNames(request), ["message_id", "reason"])
        }
        let first = String(decoding: try XCTUnwrap(t.requests.first?.httpBody), as: UTF8.self)
        XCTAssertTrue(first.contains(IMSafetyAction.reportReason))
        let second = String(decoding: try XCTUnwrap(t.requests.last?.httpBody), as: UTF8.self)
        XCTAssertTrue(second.contains("骚扰"))
    }

    func testIMBlockAndUnblockArePostFormWithTargetMemberID() async throws {
        let t = K60IMChannelRecorder()
        t.reply = envelope("null")
        try await safety(t).perform(.block(conversationID: 9, targetMemberID: 5), token: "test-token")
        try await safety(t).perform(.unblock(conversationID: 9, targetMemberID: 5), token: "test-token")
        XCTAssertEqual(t.requests.map { $0.url?.path ?? "" }, ["/api/im/block", "/api/im/unblock"])
        for request in t.requests {
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(try formNames(request), ["target_member_id"])
        }
    }

    func testIMSafetyRefusesServerErrorAndSendsNothingWhenPathIsClosed() async throws {
        let t = K60IMChannelRecorder()
        t.reply = Data(#"{"code":403,"msg":"已拉黑","errorCode":"IM_BLOCKED"}"#.utf8)
        do { try await safety(t).perform(.block(conversationID: 9, targetMemberID: 5), token: "test-token"); XCTFail("403 envelope must throw") } catch {
            let failure = error as? MessagingReadFailure
            XCTAssertNotNil(failure)
        }
        let closed = K60IMChannelRecorder()
        let service = IMSafetyService(configuration: try! APIConfiguration(baseURL: base), transport: closed, enabledPaths: [])
        XCTAssertFalse(service.permits(.hide(conversationID: 9)))
        do { try await service.perform(.hide(conversationID: 9), token: "test-token"); XCTFail("delete path is closed") } catch {
            XCTAssertEqual(error as? APIError, .notConfigured)
        }
        XCTAssertTrue(closed.requests.isEmpty)
    }
}
