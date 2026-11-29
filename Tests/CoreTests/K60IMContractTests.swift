import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins, slice 2: the `api/im/*` family (receipt `docs/release/receipts/k60-contracts-r3.md`).
/// Each test drives the real Core service through a recording transport and pins the HTTP method,
/// the query/body parameter names and the fields decoded from a realistic fixture.
/// No secrets: hosts are `*.example.test`, tokens are dummy strings.
private final class K60IMRecorder: HTTPTransport {
    var requests: [URLRequest] = []
    var reply = Data()
    var status = 200
    func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, status) }
}

@MainActor private final class K60IMMessageAuthority: NativeChannelMessageAuthorizing {
    var identity: MessagingReadIdentity? = .init(accountID: 2, epoch: 1)
    let value: NativeChannelMessageCredentials
    init() throws {
        let binding = try NativeChannelMessageBinding(channelID: .init(rawValue: "9")!, conversationID: .init(rawValue: "9")!, mappingRevision: "k60")
        value = try .init(identity: .init(accountID: 2, epoch: 1), namespace: "k60-im", baseURL: URL(string: "https://im.example.test")!,
                          binding: binding, authorityRevision: "k60-revision", token: "test-only-k60-message-token")
    }
    func credentials(for capability: NativeChannelMessageCapability, binding: NativeChannelMessageBinding) throws -> NativeChannelMessageCredentials {
        guard identity == value.identity, binding == value.binding else { throw APIError.notConfigured }
        return value
    }
}

@MainActor private final class K60IMMessageWire: NativeChannelMessageDispatching {
    var requests: [URLRequest] = []
    var reply = Data()
    func send(_ request: URLRequest, fence: NativeChannelMessageDispatchFence) async throws -> (Data, Int) {
        requests.append(request); return (reply, 200)
    }
}

@MainActor private final class K60IMNotificationSource: NativeChannelNotificationAuthorizing {
    let context: RuntimeDependencyContext
    let version = UUID()
    let grant = UUID()
    init(context: RuntimeDependencyContext) { self.context = context }
    var currentContext: RuntimeDependencyContext? { context }
    var authorizationVersion: UUID? { version }
    func authorizationRevision(for operation: NativeChannelNotificationOperation, scope: NativeChannelNotificationScope?) -> UUID? { grant }
    func retireAuthorization(context: RuntimeDependencyContext, authorizationVersion: UUID) {}
}

@MainActor private final class K60IMNotificationWire: NativeChannelNotificationDispatching {
    var requests: [URLRequest] = []
    var reply = Data()
    func send(_ request: URLRequest, fence: NativeChannelNotificationDispatchFence) async throws -> (Data, Int) {
        requests.append(request); return (reply, 200)
    }
}

@MainActor final class K60IMContractTests: XCTestCase {
    private let base = URL(string: "https://im.example.test")!
    private var identity: MessagingReadIdentity { .init(accountID: 2, epoch: 1) }
    private func scope() throws -> IMScope { try .init(identity: identity, conversationID: 9) }
    private func requestID() -> String { UUID().uuidString.lowercased() }

    private func context() throws -> RuntimeDependencyContext {
        .init(market: .china, baseURL: base, role: "player",
              session: try .init(accountID: 2, epoch: 1, namespace: "k60-im", token: "test-token", role: "player"))
    }

    private func queryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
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

    // MARK: IMExpandedService (ordinary IM read/mute recovery, route share)

    private func expanded(_ t: K60IMRecorder) throws -> IMExpandedService {
        try IMExpandedService(configuration: APIConfiguration(baseURL: base), transport: t, approvedMediaOrigins: [],
                              writesEnabled: true, enabledPaths: ["api/im/read-receipt", "api/im/read-state"],
                              routeShareReadEnabled: true, ordinaryMuteReceiptEnabled: true, ordinaryMuteStateEnabled: true,
                              ordinaryReadReceiptEnabled: true, ordinaryReadStateEnabled: true)
    }

    func testReadReceiptIsGetWithConversationReadToRequestIDAndDecodesOutcome() async throws {
        let t = K60IMRecorder(), rid = requestID()
        let intent = try OrdinaryIMReadIntent(scope: scope(), original: .init(requestID: rid, readTo: 880))
        t.reply = envelope("{\"source\":\"original-ordinary-im-read-receipt-v1\",\"owner_member_id\":\"2\",\"conversation_id\":\"9\",\"request_id\":\"\(rid)\",\"requested_read_to\":\"880\",\"outcome\":\"APPLIED\"}")
        let receipt = try await expanded(t).recoverOrdinaryRead(intent, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/read-receipt")
        XCTAssertEqual(queryNames(request), ["conversation_id", "read_to", "request_id"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(receipt, .applied)
    }

    func testReadStateIsGetWithConversationAndDecodesCursorAndUnread() async throws {
        let t = K60IMRecorder()
        t.reply = envelope(#"{"source":"original-ordinary-im-read-state-v1","owner_member_id":"2","conversation_id":"9","conversation_type":1,"latest_visible_message_id":"900","last_read_message_id":"880","unread":4}"#)
        let value = try await expanded(t).readOrdinaryRead(scope: scope(), token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/read-state")
        XCTAssertEqual(queryNames(request), ["conversation_id"])
        XCTAssertEqual(value.conversation_type, 1)
        XCTAssertEqual(value.latestVisibleID, 900)
        XCTAssertEqual(value.last_read_message_id, "880")
        XCTAssertEqual(value.unread, 4)
    }

    func testMuteReceiptIsGetWithConversationMutedRequestIDAndDecodesOutcome() async throws {
        let t = K60IMRecorder(), rid = requestID()
        let intent = try OrdinaryIMMuteIntent(scope: scope(), requestID: rid, muted: true)
        t.reply = envelope("{\"source\":\"original-ordinary-im-mute-receipt-v1\",\"owner_member_id\":\"2\",\"conversation_id\":\"9\",\"request_id\":\"\(rid)\",\"outcome\":\"PENDING\",\"requested_muted\":true}")
        let receipt = try await expanded(t).recoverOrdinaryMute(intent, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/mute-receipt")
        XCTAssertEqual(queryNames(request), ["conversation_id", "muted", "request_id"])
        XCTAssertEqual(receipt, .pending)
    }

    func testMuteStateIsGetWithConversationAndDecodesMuted() async throws {
        let t = K60IMRecorder()
        t.reply = envelope(#"{"source":"original-ordinary-im-mute-state-v1","owner_member_id":"2","conversation_id":"9","conversation_type":2,"muted":true}"#)
        let value = try await expanded(t).readOrdinaryMute(scope: scope(), token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/mute-state")
        XCTAssertEqual(queryNames(request), ["conversation_id"])
        XCTAssertEqual(value.conversation_type, 2)
        XCTAssertTrue(value.muted)
    }

    func testRouteShareSourceIsPostFormWithTopicIDAndDecodesShareableName() async throws {
        let t = K60IMRecorder()
        t.reply = envelope(#"{"source":"original-route-share-v1","topic_id":"11","name":"西湖夜跑","publicly_shareable":true}"#)
        let value = try await expanded(t).routeShareSource(topicID: 11, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/route-share-source")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try formNames(request), ["topic_id"])
        XCTAssertEqual(value.topicID, 11)
        XCTAssertEqual(value.name, "西湖夜跑")
        XCTAssertTrue(value.publiclyShareable)
    }

    // MARK: NativeChannelMessageService (channel message supplement)

    private func messageService(_ wire: K60IMMessageWire) throws -> NativeChannelMessageService {
        let authority = try K60IMMessageAuthority()
        return NativeChannelMessageService(credentials: authority.value, authority: authority, transport: wire, onUnauthorized: { _ in })
    }
    private func mid(_ text: String) -> NativeChannelMessageID { NativeChannelMessageID(rawValue: text)! }
    private func row(_ id: String) -> String {
        "{\"id\":\"\(id)\",\"conversationId\":\"9\",\"version\":2,\"status\":0,\"msgType\":1,\"content\":\"集合地点 \(id)\"}"
    }

    func testMessageRecallIsPostWithExactBodyAndDecodesResult() async throws {
        let wire = K60IMMessageWire(), service = try messageService(wire)
        let command = try NativeChannelMessageCommand(operation: .recall, requestID: "k60-recall-request-0001",
                                                      binding: service.binding, messageID: mid("8"), expectedVersion: 2, reason: "发错了")
        wire.reply = envelope(#"{"message_id":"8","conversation_id":"9","version":3,"status":1,"changed":true}"#)
        let result = try await service.mutate(command)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/message/recall")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try jsonKeys(request), ["conversation_id", "request_id", "message_id", "expected_version", "reason"])
        XCTAssertEqual(result.message_id, mid("8"))
        XCTAssertEqual(result.version, 3)
        XCTAssertEqual(result.status, 1)
        XCTAssertEqual(result.changed, true)
    }

    func testMessageRequestReceiptIsGetWithRequestIDAndDecodesAppliedResult() async throws {
        let wire = K60IMMessageWire(), service = try messageService(wire)
        let command = try NativeChannelMessageCommand(operation: .recall, requestID: "k60-recall-request-0002",
                                                      binding: service.binding, messageID: mid("8"), expectedVersion: 2)
        wire.reply = envelope(#"{"request_id":"k60-recall-request-0002","state":"APPLIED","outcome_confirmed":true,"operation":"RECALL","conversation_id":"9","result_redacted":false,"result":{"message_id":"8","conversation_id":"9","version":3,"status":1,"changed":true}}"#)
        let receipt = try await service.receipt(command)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/message/request")
        XCTAssertEqual(queryNames(request), ["request_id"])
        XCTAssertEqual(receipt.state, "APPLIED")
        XCTAssertTrue(receipt.outcome_confirmed)
        XCTAssertEqual(receipt.operation, .recall)
        XCTAssertEqual(receipt.result_redacted, false)
        XCTAssertEqual(receipt.result?.version, 3)
    }

    func testMessageMutationsIsGetWithConversationCursorLimitAndDecodesInvalidation() async throws {
        let wire = K60IMMessageWire(), service = try messageService(wire)
        wire.reply = envelope(#"{"list":[{"mutation_cursor":"101","message_id":"8","version":3,"kind":"RECALL","invalidate":true}],"has_more":false,"next_mutation_cursor":"101","sync_contract":"VISIBLE_ORDER_PLUS_MUTATIONS_V1"}"#)
        let page = try await service.mutations(after: "100")
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/message/mutations")
        XCTAssertEqual(queryNames(request), ["conversation_id", "mutation_cursor", "limit"])
        XCTAssertEqual(page.list.count, 1)
        XCTAssertEqual(page.list.first?.kind, "RECALL")
        XCTAssertEqual(page.list.first?.message_id, mid("8"))
        XCTAssertEqual(page.list.first?.invalidate, true)
        XCTAssertNil(page.list.first?.message)
        XCTAssertFalse(page.has_more)
        XCTAssertEqual(page.next_mutation_cursor, "101")
    }

    func testPinsIsGetWithConversationAndDecodesSummaryAndSort() async throws {
        let wire = K60IMMessageWire(), service = try messageService(wire)
        wire.reply = envelope(#"{"list":[{"id":"31","message_id":"8","conversation_id":"9","summary":"周六 7 点集合","sort_no":200}],"total":1,"limit":20}"#)
        let page = try await service.pins()
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/pins")
        XCTAssertEqual(queryNames(request), ["conversation_id"])
        XCTAssertEqual(page.total, 1)
        XCTAssertEqual(page.limit, 20)
        XCTAssertEqual(page.list.first?.id, mid("31"))
        XCTAssertEqual(page.list.first?.message_id, mid("8"))
        XCTAssertEqual(page.list.first?.summary, "周六 7 点集合")
        XCTAssertEqual(page.list.first?.sort_no, 200)
    }

    func testSearchIsGetWithKeywordAuthorConversationLimitAndDecodesPage() async throws {
        let wire = K60IMMessageWire(), service = try messageService(wire)
        wire.reply = envelope("{\"list\":[\(row("12")),\(row("11"))],\"has_more\":true,\"next_cursor\":\"11\",\"degraded\":false,\"degraded_reason\":null,\"oldest_searchable_at\":\"2026-08-31 00:00:00\"}")
        let page = try await service.search(NativeChannelMessageQuery(keyword: "集合", authorID: mid("3")), cursor: nil)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/search")
        XCTAssertEqual(queryNames(request), ["keyword", "author_id", "conversation_id", "limit"])
        XCTAssertEqual(page.list.map(\.id), [mid("12"), mid("11")])
        XCTAssertEqual(page.list.first?.content, "集合地点 12")
        XCTAssertEqual(page.list.first?.kind, .text)
        XCTAssertTrue(page.has_more)
        XCTAssertEqual(page.next_cursor, "11")
        XCTAssertFalse(page.degraded)
        XCTAssertEqual(page.oldest_searchable_at.display, "2026-08-31 00:00:00")
    }

    func testMessageContextIsGetWithConversationMessageLimitAndDecodesBothSides() async throws {
        let wire = K60IMMessageWire(), service = try messageService(wire)
        wire.reply = envelope("{\"source\":\"original-channel-message-context-v1\",\"conversation_id\":\"9\",\"anchor_id\":\"8\",\"anchor\":\(row("8")),\"older\":{\"list\":[\(row("7"))],\"has_more\":true,\"next_cursor\":\"7\"},\"newer\":{\"list\":[\(row("10"))],\"has_more\":false,\"next_cursor\":null,\"next_after\":null}}")
        let page = try await service.context(messageID: mid("8"))
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/message/context")
        XCTAssertEqual(queryNames(request), ["conversation_id", "message_id", "limit"])
        XCTAssertEqual(page.anchor_id, mid("8"))
        XCTAssertEqual(page.anchor.content, "集合地点 8")
        XCTAssertEqual(page.older.list.map(\.id), [mid("7")])
        XCTAssertTrue(page.older.has_more)
        XCTAssertEqual(page.older.next_cursor, "7")
        XCTAssertEqual(page.newer.list.map(\.id), [mid("10")])
        XCTAssertFalse(page.newer.has_more)
    }

    // MARK: NativeChannelNotificationService

    private func notificationService(_ wire: K60IMNotificationWire) throws -> NativeChannelNotificationService {
        let c = try context()
        let authority = try NativeChannelNotificationAuthority(context: c, source: K60IMNotificationSource(context: c))
        return NativeChannelNotificationService(authority: authority, transport: wire)
    }

    func testUnreadSummaryIsGetWithoutQueryAndDecodesTabsBadgeAndChannelIndex() async throws {
        let wire = K60IMNotificationWire()
        wire.reply = envelope(#"{"total":7,"mention_count":2,"has_mention":1,"by_tab":{"dm":3,"sys":1,"channel":3},"badge_generation":12,"by_channel":[{"channel_id":"42","last_read_msg_id":"880","unread":3,"mention_count":2,"read_state_available":1}],"channel_scope":"CHANNEL_INDEX"}"#)
        let value = try await notificationService(wire).unreadSummary()
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/unread-summary")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(value.total, 7)
        XCTAssertEqual(value.mentionCount, 2)
        XCTAssertEqual(value.hasMention, 1)
        XCTAssertEqual(value.byTab.dm, 3)
        XCTAssertEqual(value.byTab.sys, 1)
        XCTAssertEqual(value.byTab.channel, 3)
        XCTAssertEqual(value.badgeGeneration, 12)
        XCTAssertEqual(value.channelState(channelID: "42")?.unread, 3)
        XCTAssertEqual(value.channelState(channelID: "42")?.lastReadMessageID, "880")
    }

    func testNotifyLogIsGetWithLimitEventCursorAndDecodesApnsRow() async throws {
        let wire = K60IMNotificationWire(), attempt = requestID()
        wire.reply = envelope("{\"source\":\"original-notification-results-v1\",\"member_id\":\"2\",\"list\":[{\"id\":\"apns:\(attempt)\",\"event\":\"MESSAGE_MENTION\",\"channel\":\"apns\",\"ok\":1,\"reason\":null,\"biz_key\":\"\(attempt)\",\"create_time\":\"2026-11-29 10:00:00.123456\",\"provider_state\":\"PROVIDER_ACCEPTED\",\"result_source\":\"original-apns-attempt\",\"source_conflict\":false}],\"next_cursor\":null,\"has_more\":false,\"sources\":{\"wx\":false,\"apns\":true,\"inapp\":false},\"delivery_proven\":false}")
        let query = try NativeNotificationDeliveryLogQuery(limit: 20, event: "MESSAGE_MENTION", cursor: "c1")
        let page = try await notificationService(wire).deliveryLog(query: query)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/notify-log")
        XCTAssertEqual(queryNames(request), ["limit", "event", "cursor"])
        XCTAssertEqual(page.memberID, "2")
        XCTAssertFalse(page.deliveryProven)
        XCTAssertTrue(page.sources.apns)
        XCTAssertEqual(page.list.first?.channel, "apns")
        XCTAssertEqual(page.list.first?.providerState, "PROVIDER_ACCEPTED")
        XCTAssertEqual(page.list.first?.createTime, "2026-11-29 10:00:00.123456")
        XCTAssertEqual(page.list.first?.bizKey, attempt)
        XCTAssertNil(page.nextCursor)
    }

    /// Slice 3: the club default notification level (club settings page) rides the same notification service.
    func testClubNotifyLevelReadIsGetWithClubIDAndDecodesConfiguredDefault() async throws {
        let wire = K60IMNotificationWire()
        wire.reply = envelope(#"{"club_id":"5","level":0,"version":3,"configured":true,"updated_at":"2026-11-29T10:00:00.000Z"}"#)
        let scope = try NativeChannelNotificationScope(type: 2, value: "5")
        let value = try await notificationService(wire).clubDefault(scope: scope)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(wire.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/club/settings/notify-level")
        XCTAssertEqual(queryNames(request), ["clubId"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(value.clubID, "5")
        XCTAssertEqual(value.level, .all)
        XCTAssertEqual(value.version, 3)
        XCTAssertTrue(value.configured)
        XCTAssertEqual(value.updatedAt, "2026-11-29T10:00:00.000Z")
    }

    func testClubNotifyLevelReadRefusesNonClubScopeBeforeTransport() async throws {
        let wire = K60IMNotificationWire()
        let scope = try NativeChannelNotificationScope(type: 1, value: "5")
        do {
            _ = try await notificationService(wire).clubDefault(scope: scope)
            XCTFail("a channel scope must not read the club default")
        } catch {
            XCTAssertEqual(error as? NativeChannelNotificationError, .invalidInput)
        }
        XCTAssertTrue(wire.requests.isEmpty)
    }

    // MARK: IM media upload receipts and policy

    private let videoPolicy = IMVideoPolicy(source: "original-im-video-policy-v1", maximumSourceBytes: 52_428_800,
                                            maximumOutputBytes: 20_971_520, maximumDurationMS: 30_000, outputMIME: "video/mp4")

    private func videoService(_ t: K60IMRecorder) throws -> IMVideoService {
        let session = try IMVideoSession(accountID: 2, epoch: 1, token: "test-token")
        return try IMVideoService(configuration: APIConfiguration(baseURL: base), transport: t, mediaTransport: K60IMRecorder(),
                              approvedMediaOrigins: [], uploadEnabled: true, policyEnabled: true, session: { session })
    }

    func testVideoPolicyIsGetWithConversationAndDecodesLimits() async throws {
        let t = K60IMRecorder()
        t.reply = envelope(#"{"source":"original-im-video-policy-v1","maximumSourceBytes":52428800,"maximumOutputBytes":20971520,"maximumDurationMS":30000,"outputMIME":"video/mp4"}"#)
        let policy = try await videoService(t).policy(scope: scope())
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/video/policy")
        XCTAssertEqual(queryNames(request), ["conversation_id"])
        XCTAssertEqual(policy, videoPolicy)
    }

    func testVideoUploadIsPostMultipartAndDecodesApprovedReference() async throws {
        let t = K60IMRecorder(), rid = requestID()
        let selection = try IMVideoSelection(name: "clip.mov", bytes: Data([1, 2, 3, 4]), policy: videoPolicy)
        let pending = IMVideoJournal.Pending(requestID: rid, clientMessageID: "k60-video-client-0001", selection: selection)
        t.reply = envelope("{\"source\":\"original-im-video-upload-v1\",\"owner_member_id\":\"2\",\"conversation_id\":\"9\",\"upload_request_id\":\"\(rid)\",\"source_sha256\":\"\(selection.sha256)\",\"state\":\"UPLOADED\",\"video_review_state\":\"APPROVED\",\"cover_review_state\":null,\"reference\":{\"uploadRequestID\":\"\(rid)\",\"attachmentID\":\"5501\",\"sha256\":\"\(selection.sha256)\",\"size\":4,\"durationMS\":12000}}")
        let receipt = try await videoService(t).upload(pending, scope: scope())
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/video/upload")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try formNames(request), ["conversation_id", "upload_request_id", "source_sha256", "file"])
        XCTAssertEqual(receipt.state, "UPLOADED")
        XCTAssertEqual(receipt.videoReviewState, "APPROVED")
        XCTAssertNil(receipt.coverReviewState)
        XCTAssertEqual(receipt.reference?.attachmentID, "5501")
        XCTAssertEqual(receipt.reference?.durationMS, 12000)
        XCTAssertNil(receipt.reference?.width)
        XCTAssertTrue(receipt.ready)
    }

    func testFileReceiptIsGetWithConversationRequestHashAndDecodesCleanReference() async throws {
        let t = K60IMRecorder(), rid = requestID()
        let session = try IMFileSession(accountID: 2, epoch: 1, token: "test-token")
        let service = try IMFileService(configuration: APIConfiguration(baseURL: base), transport: t, mediaTransport: K60IMRecorder(),
                                    approvedMediaOrigins: [], receiptEnabled: true, session: { session })
        let selection = try IMFileSelection(name: "route.pdf", bytes: Data("%PDF-1.4".utf8))
        let pending = IMFileJournal.Pending(requestID: rid, clientMessageID: "k60-file-client-0001", selection: selection)
        t.reply = envelope("{\"source\":\"original-im-file-upload-v1\",\"owner_member_id\":\"2\",\"conversation_id\":\"9\",\"upload_request_id\":\"\(rid)\",\"source_sha256\":\"\(selection.sha256)\",\"state\":\"UPLOADED\",\"scan_state\":\"CLEAN\",\"review_state\":\"APPROVED\",\"reference\":{\"uploadRequestID\":\"\(rid)\",\"attachmentID\":\"6601\",\"name\":\"route.pdf\",\"size\":8,\"mime\":\"application/pdf\",\"ext\":\"pdf\",\"sha256\":\"\(selection.sha256)\"}}")
        let receipt = try await service.recover(pending, scope: scope())
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/file/receipt")
        XCTAssertEqual(queryNames(request), ["conversation_id", "upload_request_id", "source_sha256"])
        XCTAssertEqual(receipt.scanState, "CLEAN")
        XCTAssertEqual(receipt.reviewState, "APPROVED")
        XCTAssertEqual(receipt.reference?.name, "route.pdf")
        XCTAssertEqual(receipt.reference?.mime, "application/pdf")
        XCTAssertEqual(receipt.reference?.attachmentID, "6601")
        XCTAssertTrue(receipt.ready)
    }

    func testVoiceReceiptIsGetWithConversationRequestHashAndDecodesAsset() async throws {
        let t = K60IMRecorder(), rid = requestID()
        let session = try IMVoiceSession(accountID: 2, epoch: 1, token: "test-token")
        let service = try IMVoiceService(configuration: APIConfiguration(baseURL: base), transport: t, receiptEnabled: true, session: { session })
        let clip = try IMVoiceClip(bytes: Data([0, 0, 0, 24]), waveform: Data([1, 5, 9]), durationMS: 4200)
        let pending = IMVoiceJournal.Pending(requestID: rid, clientMessageID: "k60-voice-client-0001", clip: clip)
        t.reply = envelope("{\"source\":\"original-im-voice-upload-v1\",\"state\":\"UPLOADED\",\"upload_request_id\":\"\(rid)\",\"source_sha256\":\"\(clip.sha256)\",\"conversation_id\":\"9\",\"owner_member_id\":\"2\",\"asset_id\":\"7301\",\"review_state\":\"APPROVED\",\"duration_ms\":null,\"size\":4,\"waveform\":null,\"asr_state\":\"NOT_AVAILABLE\"}")
        let receipt = try await service.recover(pending, scope: scope())
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/voice/receipt")
        XCTAssertEqual(queryNames(request), ["conversation_id", "upload_request_id", "source_sha256"])
        XCTAssertEqual(receipt.assetID, "7301")
        XCTAssertEqual(receipt.reviewState, "APPROVED")
        XCTAssertEqual(receipt.size, 4)
        XCTAssertNil(receipt.durationMS)
        XCTAssertEqual(receipt.asrState, "NOT_AVAILABLE")
        XCTAssertEqual(receipt.reference(recorded: clip)?.durationMS, 4200)
        XCTAssertTrue(receipt.ready(recorded: clip))
    }

    // MARK: NativePushAttemptReader

    func testDeviceAttemptsIsGetWithInstallationAndBeforeAndDecodesAttempt() async throws {
        let t = K60IMRecorder(), attempt = requestID()
        t.reply = Data("{\"code\":200,\"data\":{\"source\":\"original-im-push-attempts-v1\",\"installation_id\":\"inst-k60\",\"items\":[{\"id\":\"55\",\"attempt_id\":\"\(attempt)\",\"source_kind\":\"CHANNEL_MESSAGE\",\"state\":\"PROVIDER_ACCEPTED\",\"provider_status\":200,\"reason\":null,\"badge_snapshot\":{\"generation\":12,\"count\":3,\"network_fenced\":false}}],\"next_before\":\"0\",\"delivery_proven\":false}}".utf8)
        let reader = try NativePushAttemptReader(configuration: APIConfiguration(baseURL: base), transport: t, credential: "test-token",
                                             installation: "inst-k60", current: { true }, unauthorized: {})
        await reader.load()
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/device/attempts")
        XCTAssertEqual(queryNames(request), ["installation_id", "before"])
        XCTAssertNil(reader.issue)
        XCTAssertEqual(reader.items.count, 1)
        XCTAssertEqual(reader.items.first?.id, "55")
        XCTAssertEqual(reader.items.first?.attempt_id, attempt)
        XCTAssertEqual(reader.items.first?.source_kind, "CHANNEL_MESSAGE")
        XCTAssertEqual(reader.items.first?.provider_status, 200)
        XCTAssertEqual(reader.items.first?.badge_snapshot?.count, 3)
        XCTAssertEqual(reader.next, "0")
    }

    // MARK: NativeChannelChainService (write routes: request shape only)

    /// The chain writer is reached only through `NativeChannelChainFlow` (journal + receipt), which
    /// `NativeChannelChainLaunchTests` drives end to end. Here each literal route is pinned to its
    /// route-permission method and the exact JSON body keys `perform` encodes.
    func testChainWriteRoutesArePostWithExactJSONBodyKeys() throws {
        var asked: [String] = []
        let service = try NativeChannelChainService(context: context(), conversationID: "42", transport: K60IMRecorder(),
                                                    permits: { method, path in asked.append(method + " " + path); return true },
                                                    current: { true }, unauthorized: {})
        let cases: [(NativeChannelChainCommand.Operation, String, Set<String>)] = [
            (.create, "api/im/chain/create", ["requestId", "conversationId", "operation", "title", "maxSlots"]),
            (.join, "api/im/chain/join", ["requestId", "conversationId", "operation", "chainId", "content"]),
            (.withdraw, "api/im/chain/withdraw", ["requestId", "conversationId", "operation", "chainId"]),
            (.close, "api/im/chain/close", ["requestId", "conversationId", "operation", "chainId"])
        ]
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        for (operation, path, keys) in cases {
            let command = NativeChannelChainCommand(requestId: requestID(), conversationId: "42", operation: operation,
                                                    chainId: operation == .create ? nil : "7", title: operation == .create ? "周末接龙" : nil,
                                                    maxSlots: operation == .create ? 20 : nil, deadlineAt: nil,
                                                    content: operation == .join ? "+1 带水" : nil)
            try command.validate()
            XCTAssertEqual(command.path, path)
            asked.removeAll()
            XCTAssertTrue(service.allows(operation))
            XCTAssertEqual(asked, ["POST " + path])
            let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: encoder.encode(command)) as? [String: Any])
            XCTAssertEqual(Set(object.keys), keys, path)
            XCTAssertEqual(object["operation"] as? String, operation.rawValue)
        }
    }

    // MARK: NativeChannelCheckinService

    private func checkinService(_ t: K60IMRecorder) throws -> NativeChannelCheckinService {
        try NativeChannelCheckinService(context: context(), channelID: "42", transport: t,
                                        permits: { _, _ in true }, current: { true }, unauthorized: {})
    }
    // 2026-11-29 10:00 Asia/Shanghai, and the next local midnight.
    private let clock = "\"timezone\":\"Asia/Shanghai\",\"checkinDate\":\"2026-11-29\",\"serverTime\":1795917600000,\"nextDayAt\":1795968000000"

    func testCheckinStatusIsGetWithChannelAndDecodesFactStreakHistoryPolicy() async throws {
        let t = K60IMRecorder()
        t.reply = envelope("{\"source\":\"original-channel-checkin-v1\",\"actorId\":\"2\",\"channelId\":\"42\",\(clock),\"checked\":true,\"canCheckin\":false,\"makeupSelfService\":false,\"rewardPolicyConfigured\":false,\"fact\":{\"id\":\"501\",\"channelId\":\"42\",\"memberId\":\"2\",\"checkinDate\":\"2026-11-29\",\"source\":\"CHANNEL\",\"streak\":3,\"checkedAt\":1795917000000},\"streak\":3,\"streakThrough\":\"2026-11-29\",\"history\":[{\"checkinDate\":\"2026-11-29\",\"kind\":\"CHECKIN\",\"policyVersion\":null},{\"checkinDate\":\"2026-11-27\",\"kind\":\"MAKEUP\",\"policyVersion\":\"4\"}],\"makeupPolicy\":{\"configured\":true,\"enabled\":true,\"version\":\"4\",\"windowDays\":7,\"publishedAt\":1790000000000,\"timezone\":\"Asia/Shanghai\"}}")
        let value = try await checkinService(t).status(source: { true })
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/channel/checkin-status")
        XCTAssertEqual(queryNames(request), ["channel_id"])
        XCTAssertTrue(value.checked)
        XCTAssertFalse(value.canCheckin)
        XCTAssertEqual(value.fact?.streak, 3)
        XCTAssertEqual(value.fact?.source, "CHANNEL")
        XCTAssertEqual(value.streak, 3)
        XCTAssertEqual(value.streakThrough, "2026-11-29")
        XCTAssertEqual(value.history.map(\.kind), ["CHECKIN", "MAKEUP"])
        XCTAssertEqual(value.history.last?.policyVersion, "4")
        XCTAssertEqual(value.makeupPolicy.windowDays, 7)
    }

    func testCheckinRankIsGetWithChannelDaysLimitAndDecodesRowsAndMe() async throws {
        let t = K60IMRecorder()
        let me = #"{"memberId":"2","rank":2,"days":12,"makeupDays":0,"streak":3,"nickname":"我","avatar":null}"#
        t.reply = envelope("{\"source\":\"original-channel-checkin-v1\",\"actorId\":\"2\",\"channelId\":\"42\",\(clock),\"periodDays\":30,\"limit\":10,\"list\":[{\"memberId\":\"7\",\"rank\":1,\"days\":20,\"makeupDays\":1,\"streak\":5,\"nickname\":\"阿青\",\"avatar\":\"https://media.example.test/a/7.jpg\"},\(me)],\"me\":\(me),\"othersVisible\":true,\"hasMore\":false}")
        let value = try await checkinService(t).rank(limit: 10, source: { true })
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/im/channel/checkin-rank")
        XCTAssertEqual(queryNames(request), ["channel_id", "days", "limit"])
        XCTAssertEqual(value.periodDays, 30)
        XCTAssertEqual(value.limit, 10)
        XCTAssertEqual(value.list.map(\.memberId), ["7", "2"])
        XCTAssertEqual(value.list.first?.nickname, "阿青")
        XCTAssertEqual(value.list.first?.avatar, "https://media.example.test/a/7.jpg")
        XCTAssertEqual(value.list.first?.makeupDays, 1)
        XCTAssertEqual(value.me.rank, 2)
        XCTAssertTrue(value.othersVisible)
        XCTAssertFalse(value.hasMore)
    }
}
