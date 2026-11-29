import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins, k60-contracts-c: club channel webhooks (`api/im/webhook/...`).
/// Reads and writes are driven through the real `NativeWebhookHTTPService`, authorized by the real
/// `NativeWebhookRuntimeScopeProvider` (raw session token in `Authorization`); the context read is driven
/// through the real `NativeWebhookManagementContextSource`. Plain `/api/im/webhook` is only a route prefix.
/// No secrets: hosts are `*.example.test`, tokens and secrets are dummy strings.
@MainActor private final class K60WebhookWire: HTTPTransport {
    var requests: [URLRequest] = []
    var answer: (URLRequest) throws -> Data = { _ in Data() }
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        return (try answer(request), 200)
    }
}

private struct K60WebhookHarness {
    let service: NativeWebhookHTTPService
    let context: NativeWebhookContext
    let wire: K60WebhookWire
}

@MainActor final class K60IMWebhookContractTests: XCTestCase {
    private static let origin = URL(string: "https://webhook.example.test/")!
    private static let namespace = "k60-webhook"
    private static let token = "test-token"
    private static let scope = NativeWebhookScope(ownerID: NativeWebhookID(rawValue: "4201")!,
        channelID: NativeWebhookID(rawValue: "9012")!)
    private static let endpointID = NativeWebhookID(rawValue: "7001")!
    private static let subscriptionID = NativeWebhookID(rawValue: "7002")!
    private static let deliveryID = NativeWebhookID(rawValue: "8001")!
    private static let events = [NativeWebhookEventOption(id: "channel.message.created", title: "频道新消息"),
                                 NativeWebhookEventOption(id: "channel.member.joined", title: "成员加入")]
    private static var approvedPaths: Set<String> {
        let endpoints = "api/im/webhook/endpoints", subscriptions = "api/im/webhook/subscriptions"
        let endpoint = endpoints + "/7001", subscription = subscriptions + "/7002"
        return ["api/im/webhook/context", endpoints, subscriptions, endpoint, subscription,
                endpoint + "/logs", endpoint + "/rotate-token", subscription + "/deliveries",
                subscription + "/deliveries/8001/retry", subscription + "/rotate-secret", subscription + "/test"]
    }

    // MARK: - Harness

    private func captured() throws -> RuntimeDependencyContext {
        RuntimeDependencyContext(market: .china, baseURL: Self.origin, role: "player",
            session: try PlayExperienceSession(accountID: 17, epoch: 3, namespace: Self.namespace, token: Self.token))
    }

    private func approval() throws -> OperationEndpointApproval {
        try OperationEndpointApproval(baseURL: Self.origin, namespace: Self.namespace, accountID: 17, paths: Self.approvedPaths)
    }

    private func harness() throws -> K60WebhookHarness {
        let runtime = try captured()
        let grant = try approval()
        let binding = try NativeWebhookBinding(accountID: "17", market: "CN", namespace: Self.namespace,
            origin: Self.origin, scope: Self.scope, authorizationVersion: "perm-v3")
        let context = NativeWebhookContext(binding: binding, eventCatalogue: .available(revision: "evt-2", options: Self.events))
        let provider = NativeWebhookRuntimeScopeProvider(captured: runtime, scope: Self.scope, current: { runtime },
            lookup: { context }, endpointApproval: { grant }, onUnauthorized: { _ in })
        let wire = K60WebhookWire()
        let service = NativeWebhookHTTPService(provider: provider, authorizer: provider, transport: wire)
        return K60WebhookHarness(service: service, context: context, wire: wire)
    }

    private func requestID(_ raw: String) throws -> NativeWebhookRequestID {
        try XCTUnwrap(NativeWebhookRequestID(rawValue: raw))
    }

    // MARK: - Fixtures

    private func endpointRow(revision: Int = 4, keyVersion: Int = 2, status: Int = 1, deleted: Bool = false,
                             name: String = "告警机器人", rate: Int = 60) -> [String: Any] {
        ["id": "7001", "channel_id": "9012", "owner_type": "CLUB", "owner_id": "4201", "name": name,
         "status": status, "deleted": deleted, "revision": revision, "key_version": keyVersion,
         "created_at": "2026-11-20 09:30:00.125", "updated_at": "2026-11-28 18:05:00.500",
         "avatar_url": "https://cdn.example.test/bot.png", "token_prefix": "whk_ab12",
         "rate_limit_per_min": rate, "allowed_ips": ["203.0.113.8", "198.51.100.0/24"],
         "last_called_at": "2026-11-28 18:05:00.500"]
    }

    private func subscriptionRow(revision: Int = 4, keyVersion: Int = 2, status: Int = 1, deleted: Bool = false,
                                 name: String = "消息同步",
                                 events: [String] = ["channel.message.created", "channel.member.joined"]) -> [String: Any] {
        ["id": "7002", "channel_id": "9012", "owner_type": "CLUB", "owner_id": "4201", "name": name,
         "status": status, "deleted": deleted, "revision": revision, "key_version": keyVersion,
         "created_at": "2026-11-20 09:30:00.125", "updated_at": NSNull(), "url_host": "hooks.example.test",
         "events": events, "event_count": events.count, "fail_count": 3, "last_error": "HTTP 502 上游超时",
         "last_delivery_at": "2026-11-28 18:00:00.000"]
    }

    private func deliveryRow(id: String = "8001", state: String = "FAILED", attempt: Int = 2,
                             eventID: String = "evt-555") -> [String: Any] {
        ["id": id, "delivery_id": id, "event_id": eventID, "event_type": "channel.message.created",
         "state": state, "attempt": attempt, "reason": "HTTP_5XX", "response_snippet": "上游超时",
         "http_status": 502, "latency_ms": 1830, "next_retry_at": "2026-11-29 08:05:00.000",
         "created_at": "2026-11-29 08:00:00.000", "payload_json": ["text": "你好，频道"]]
    }

    private func envelope(_ data: Any) throws -> Data {
        let body: [String: Any] = ["code": 200, "msg": "ok", "trace_id": "k60-trace", "data": data]
        return try JSONSerialization.data(withJSONObject: body)
    }

    private func page(_ list: [[String: Any]], hasMore: Bool = false, next: String? = nil) throws -> Data {
        var data: [String: Any] = ["list": list, "has_more": hasMore, "next_cursor": NSNull()]
        if let next { data["next_cursor"] = next }
        return try envelope(data)
    }

    private func resource(_ row: [String: Any]) throws -> NativeWebhookResource {
        try JSONDecoder().decode(NativeWebhookResource.self, from: JSONSerialization.data(withJSONObject: row))
    }

    private func delivery(_ row: [String: Any]) throws -> NativeWebhookDelivery {
        try JSONDecoder().decode(NativeWebhookDelivery.self, from: JSONSerialization.data(withJSONObject: row))
    }

    // MARK: - Request inspection

    private func queryItems(_ request: URLRequest) -> [URLQueryItem]? {
        guard let url = request.url else { return nil }
        return URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
    }

    private func jsonBody(_ request: URLRequest) throws -> [String: Any] {
        let data = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func assertRead(_ request: URLRequest, path: String, query: [URLQueryItem]?) {
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.host, "webhook.example.test")
        XCTAssertEqual(request.url?.path, path)
        XCTAssertEqual(queryItems(request), query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), Self.token)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/json")
        XCTAssertNil(request.value(forHTTPHeaderField: "Content-Type"))
        XCTAssertFalse(request.httpShouldHandleCookies)
    }

    private func assertWrite(_ request: URLRequest, method: String, path: String) {
        XCTAssertEqual(request.httpMethod, method)
        XCTAssertEqual(request.url?.host, "webhook.example.test")
        XCTAssertEqual(request.url?.path, path)
        XCTAssertNil(request.url?.query)
        XCTAssertNotNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), Self.token)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertFalse(request.httpShouldHandleCookies)
    }

    private var scopeQuery: [URLQueryItem] {
        [URLQueryItem(name: "owner_type", value: "CLUB"), URLQueryItem(name: "owner_id", value: "4201"),
         URLQueryItem(name: "channel_id", value: "9012")]
    }

    // MARK: - /api/im/webhook (prefix only)

    func testPlainWebhookPrefixIsOnlyARouteTemplateAndCannotBeSent() throws {
        let h = try harness()
        XCTAssertEqual(NativeWebhookRuntimeRoute.prefix, "/api/im/webhook")
        XCTAssertEqual(NativeWebhookRuntimeRoute.collection(.endpoint), "/api/im/webhook/endpoints")
        XCTAssertEqual(NativeWebhookRuntimeRoute.collection(.subscription), "/api/im/webhook/subscriptions")
        XCTAssertEqual(NativeWebhookRuntimeRoute.resource(.endpoint, id: Self.endpointID), "/api/im/webhook/endpoints/7001")
        XCTAssertEqual(NativeWebhookRuntimeRoute.resource(.subscription, id: Self.subscriptionID), "/api/im/webhook/subscriptions/7002")
        XCTAssertEqual(NativeWebhookRuntimeRoute.inboundLogs(Self.endpointID), "/api/im/webhook/endpoints/7001/logs")
        XCTAssertEqual(NativeWebhookRuntimeRoute.rotate(.endpoint, id: Self.endpointID), "/api/im/webhook/endpoints/7001/rotate-token")
        XCTAssertEqual(NativeWebhookRuntimeRoute.rotate(.subscription, id: Self.subscriptionID), "/api/im/webhook/subscriptions/7002/rotate-secret")
        XCTAssertEqual(NativeWebhookRuntimeRoute.deliveries(Self.subscriptionID), "/api/im/webhook/subscriptions/7002/deliveries")
        XCTAssertEqual(NativeWebhookRuntimeRoute.test(Self.subscriptionID), "/api/im/webhook/subscriptions/7002/test")
        XCTAssertEqual(NativeWebhookRuntimeRoute.retry(Self.subscriptionID, deliveryID: Self.deliveryID),
                       "/api/im/webhook/subscriptions/7002/deliveries/8001/retry")
        XCTAssertThrowsError(try NativeWebhookRuntimeRoute.url(binding: h.context.binding, path: NativeWebhookRuntimeRoute.prefix))
        XCTAssertTrue(h.wire.requests.isEmpty)
    }

    // MARK: - GET /api/im/webhook/context

    func testContextIsGetWithOwnerAndChannelAndDecodesCatalogue() async throws {
        let runtime = try captured()
        let grant = try approval()
        let wire = K60WebhookWire()
        let catalogue: [[String: String]] = [["id": "channel.message.created", "title": "频道新消息"],
                                             ["id": "channel.member.joined", "title": "成员加入"]]
        let body: [String: Any] = ["actor_id": "17", "owner_type": "CLUB", "owner_id": "4201", "channel_id": "9012",
            "authorization_version": "perm-v3", "management_permission": "im:webhook:manage",
            "event_revision": "evt-2", "events": catalogue]
        wire.answer = { [unowned self] _ in try self.envelope(body) }
        let source = NativeWebhookManagementContextSource(transport: wire, current: { runtime },
            approval: { _, _ in grant }, onUnauthorized: { _ in XCTFail("unexpected unauthorized") })
        let context = try await source.context(runtime, scope: Self.scope)
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.host, "webhook.example.test")
        XCTAssertEqual(request.url?.path, "/api/im/webhook/context")
        XCTAssertEqual(queryItems(request), [URLQueryItem(name: "owner_id", value: "4201"),
                                             URLQueryItem(name: "channel_id", value: "9012")])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), Self.token)
        XCTAssertFalse(request.httpShouldHandleCookies)
        XCTAssertEqual(context.binding.accountID, "17")
        XCTAssertEqual(context.binding.market, "CN")
        XCTAssertEqual(context.binding.namespace, Self.namespace)
        XCTAssertEqual(context.binding.authorizationVersion, "perm-v3")
        XCTAssertEqual(context.binding.scope, Self.scope)
        XCTAssertEqual(context.binding.scope.ownerType, "CLUB")
        XCTAssertEqual(context.eventCatalogue, .available(revision: "evt-2", options: Self.events))
        XCTAssertEqual(context.eventCatalogue.options?.map(\.title), ["频道新消息", "成员加入"])
    }

    // MARK: - GET /api/im/webhook/endpoints

    func testEndpointListIsGetWithLimitCursorAndClubScopeAndDecodesSettings() async throws {
        let h = try harness()
        h.wire.answer = { [unowned self] _ in try self.page([self.endpointRow()], hasMore: true, next: "cursor-2") }
        let first = try await h.service.resources(.endpoint, context: h.context)
        XCTAssertEqual(h.wire.requests.count, 1)
        assertRead(h.wire.requests[0], path: "/api/im/webhook/endpoints",
                   query: [URLQueryItem(name: "limit", value: "20")] + scopeQuery)
        XCTAssertTrue(first.hasMore)
        XCTAssertEqual(first.nextCursor, "cursor-2")
        XCTAssertEqual(first.list.count, 1)
        let row = try XCTUnwrap(first.list.first)
        XCTAssertEqual(row.id.rawValue, "7001")
        XCTAssertEqual(row.channelID.rawValue, "9012")
        XCTAssertEqual(row.ownerID.rawValue, "4201")
        XCTAssertEqual(row.ownerType, "CLUB")
        XCTAssertEqual(row.name, "告警机器人")
        XCTAssertEqual(row.status, .active)
        XCTAssertFalse(row.deleted)
        XCTAssertEqual(row.revision, 4)
        XCTAssertEqual(row.keyVersion, 2)
        XCTAssertEqual(row.createdAt?.rawValue, "2026-11-20 09:30:00.125")
        XCTAssertEqual(row.updatedAt?.rawValue, "2026-11-28 18:05:00.500")
        XCTAssertEqual(row.avatarURL, "https://cdn.example.test/bot.png")
        XCTAssertEqual(row.tokenPrefix, "whk_ab12")
        XCTAssertEqual(row.rateLimitPerMinute, 60)
        XCTAssertEqual(row.allowedIPs, ["203.0.113.8", "198.51.100.0/24"])
        XCTAssertEqual(row.lastCalledAt?.rawValue, "2026-11-28 18:05:00.500")
        XCTAssertNil(row.events)
        XCTAssertNil(row.urlHost)

        h.wire.answer = { [unowned self] _ in try self.page([]) }
        let second = try await h.service.resources(.endpoint, context: h.context, cursor: "cursor-2", limit: 10)
        XCTAssertEqual(h.wire.requests.count, 2)
        assertRead(h.wire.requests[1], path: "/api/im/webhook/endpoints",
                   query: [URLQueryItem(name: "limit", value: "10"), URLQueryItem(name: "cursor", value: "cursor-2")] + scopeQuery)
        XCTAssertFalse(second.hasMore)
        XCTAssertNil(second.nextCursor)
        XCTAssertTrue(second.list.isEmpty)
    }

    // MARK: - GET /api/im/webhook/subscriptions

    func testSubscriptionListIsGetWithLimitAndClubScopeAndDecodesDeliveryHealth() async throws {
        let h = try harness()
        h.wire.answer = { [unowned self] _ in try self.page([self.subscriptionRow()]) }
        let result = try await h.service.resources(.subscription, context: h.context)
        XCTAssertEqual(h.wire.requests.count, 1)
        assertRead(h.wire.requests[0], path: "/api/im/webhook/subscriptions",
                   query: [URLQueryItem(name: "limit", value: "20")] + scopeQuery)
        XCTAssertFalse(result.hasMore)
        XCTAssertNil(result.nextCursor)
        let row = try XCTUnwrap(result.list.first)
        XCTAssertEqual(row.id.rawValue, "7002")
        XCTAssertEqual(row.name, "消息同步")
        XCTAssertEqual(row.status, .active)
        XCTAssertEqual(row.urlHost, "hooks.example.test")
        XCTAssertEqual(row.events, ["channel.message.created", "channel.member.joined"])
        XCTAssertEqual(row.eventCount, 2)
        XCTAssertEqual(row.failCount, 3)
        XCTAssertEqual(row.lastError, "HTTP 502 上游超时")
        XCTAssertEqual(row.lastDeliveryAt?.rawValue, "2026-11-28 18:00:00.000")
        XCTAssertNil(row.updatedAt)
        XCTAssertNil(row.tokenPrefix)
        XCTAssertNil(row.allowedIPs)
    }

    // MARK: - GET /api/im/webhook/endpoints/{} and /subscriptions/{}

    func testResourceDetailsAreGetWithoutQueryAndDecodeRows() async throws {
        let h = try harness()
        h.wire.answer = { [unowned self] _ in try self.envelope(self.endpointRow(status: 0)) }
        let endpoint = try await h.service.resource(.endpoint, id: Self.endpointID, context: h.context)
        assertRead(h.wire.requests[0], path: "/api/im/webhook/endpoints/7001", query: nil)
        XCTAssertEqual(endpoint.id, Self.endpointID)
        XCTAssertEqual(endpoint.status, .paused)
        XCTAssertEqual(endpoint.rateLimitPerMinute, 60)
        XCTAssertEqual(endpoint.tokenPrefix, "whk_ab12")

        h.wire.answer = { [unowned self] _ in try self.envelope(self.subscriptionRow()) }
        let subscription = try await h.service.resource(.subscription, id: Self.subscriptionID, context: h.context)
        XCTAssertEqual(h.wire.requests.count, 2)
        assertRead(h.wire.requests[1], path: "/api/im/webhook/subscriptions/7002", query: nil)
        XCTAssertEqual(subscription.id, Self.subscriptionID)
        XCTAssertEqual(subscription.urlHost, "hooks.example.test")
        XCTAssertEqual(subscription.events, ["channel.message.created", "channel.member.joined"])
    }

    // MARK: - GET /api/im/webhook/endpoints/{}/logs

    func testEndpointLogsIsGetWithLimitAndResultAndDecodesAcceptedRow() async throws {
        let h = try harness()
        let row: [String: Any] = ["id": "6001", "result": "ACCEPTED", "state": "ACCEPTED", "reason": NSNull(),
            "message_id": "9901", "created_at": "2026-11-28 18:05:00.500", "create_time": "2026-11-28 18:05:00.400",
            "request_hash": "sha256-dummy-k60", "nonce": "nonce-k60-1", "endpoint_id": "7001", "sender_type": 4,
            "webhook_id": "7001", "original_message_stored": true]
        h.wire.answer = { [unowned self] _ in try self.page([row]) }
        let result = try await h.service.inboundLogs(Self.endpointID, context: h.context, result: .accepted)
        XCTAssertEqual(h.wire.requests.count, 1)
        assertRead(h.wire.requests[0], path: "/api/im/webhook/endpoints/7001/logs",
                   query: [URLQueryItem(name: "limit", value: "20"), URLQueryItem(name: "result", value: "ACCEPTED")])
        let log = try XCTUnwrap(result.list.first)
        XCTAssertEqual(log.id.rawValue, "6001")
        XCTAssertEqual(log.result, .accepted)
        XCTAssertEqual(log.state, .accepted)
        XCTAssertNil(log.reason)
        XCTAssertEqual(log.messageID?.rawValue, "9901")
        XCTAssertEqual(log.createdAt?.rawValue, "2026-11-28 18:05:00.500")
        XCTAssertEqual(log.createTime?.rawValue, "2026-11-28 18:05:00.400")
        XCTAssertEqual(log.requestHash, "sha256-dummy-k60")
        XCTAssertEqual(log.nonce, "nonce-k60-1")
        XCTAssertEqual(log.endpointID, Self.endpointID)
        XCTAssertEqual(log.senderType, 4)
        XCTAssertEqual(log.webhookID, Self.endpointID)
        XCTAssertEqual(log.originalMessageStored, true)
    }

    // MARK: - GET /api/im/webhook/subscriptions/{}/deliveries

    func testDeliveriesIsGetWithLimitPayloadFlagAndStateAndDecodesAttempt() async throws {
        let h = try harness()
        h.wire.answer = { [unowned self] _ in try self.page([self.deliveryRow()]) }
        let filtered = try await h.service.deliveries(Self.subscriptionID, context: h.context, state: .failed, includePayload: true)
        assertRead(h.wire.requests[0], path: "/api/im/webhook/subscriptions/7002/deliveries",
                   query: [URLQueryItem(name: "limit", value: "20"), URLQueryItem(name: "include_payload", value: "1"),
                           URLQueryItem(name: "state", value: "FAILED")])
        let row = try XCTUnwrap(filtered.list.first)
        XCTAssertEqual(row.id, Self.deliveryID)
        XCTAssertEqual(row.deliveryID, Self.deliveryID)
        XCTAssertEqual(row.eventID, "evt-555")
        XCTAssertEqual(row.eventType, "channel.message.created")
        XCTAssertEqual(row.state, .failed)
        XCTAssertEqual(row.attempt, 2)
        XCTAssertEqual(row.reason, "HTTP_5XX")
        XCTAssertEqual(row.responseSnippet, "上游超时")
        XCTAssertEqual(row.httpStatus, 502)
        XCTAssertEqual(row.latencyMilliseconds, 1830)
        XCTAssertEqual(row.nextRetryAt?.rawValue, "2026-11-29 08:05:00.000")
        XCTAssertEqual(row.createdAt?.rawValue, "2026-11-29 08:00:00.000")
        XCTAssertEqual(row.payload, .object(["text": .string("你好，频道")]))
        XCTAssertTrue(row.offersExplicitRetry)

        h.wire.answer = { [unowned self] _ in try self.page([]) }
        _ = try await h.service.deliveries(Self.subscriptionID, context: h.context)
        XCTAssertEqual(h.wire.requests.count, 2)
        assertRead(h.wire.requests[1], path: "/api/im/webhook/subscriptions/7002/deliveries",
                   query: [URLQueryItem(name: "limit", value: "20"), URLQueryItem(name: "include_payload", value: "0")])
    }

    // MARK: - POST /api/im/webhook/endpoints

    func testEndpointCreateIsPostWithClubScopeSettingsAndReturnsOneTimeURL() async throws {
        let h = try harness()
        let change = NativeWebhookChange(requestID: try requestID("k60-endpoint-create"), ownerType: "CLUB",
            ownerID: 4201, channelID: 9012, name: "告警机器人", avatarURL: "https://cdn.example.test/bot.png",
            allowedIPs: ["203.0.113.8", "198.51.100.0/24"], rateLimitPerMinute: 60)
        let operation = try h.service.changeRequest(.endpoint, change: change, original: nil, context: h.context)
        h.wire.answer = { [unowned self] _ in
            var row = self.endpointRow(revision: 1, keyVersion: 1)
            row["replayed"] = false; row["secret_shown_once"] = true; row["url_shown_once"] = true
            row["signing_secret"] = "whsig-dummy-k60"
            row["url"] = "https://webhook.example.test/api/im/webhook/in/7001/dummy-token"
            return try self.envelope(row)
        }
        let receipt = try await h.service.perform(operation)
        XCTAssertEqual(h.wire.requests.count, 1)
        let request = try XCTUnwrap(h.wire.requests.first)
        assertWrite(request, method: "POST", path: "/api/im/webhook/endpoints")
        let sent = try jsonBody(request)
        XCTAssertEqual(Set(sent.keys), ["request_id", "owner_type", "owner_id", "channel_id", "name", "avatar_url",
                                        "allowed_ips", "rate_limit_per_min"])
        XCTAssertEqual(sent["request_id"] as? String, "k60-endpoint-create")
        XCTAssertEqual(sent["owner_type"] as? String, "CLUB")
        XCTAssertEqual((sent["owner_id"] as? NSNumber)?.int64Value, 4201)
        XCTAssertEqual((sent["channel_id"] as? NSNumber)?.int64Value, 9012)
        XCTAssertEqual(sent["name"] as? String, "告警机器人")
        XCTAssertEqual(sent["avatar_url"] as? String, "https://cdn.example.test/bot.png")
        XCTAssertEqual(sent["allowed_ips"] as? [String], ["203.0.113.8", "198.51.100.0/24"])
        XCTAssertEqual((sent["rate_limit_per_min"] as? NSNumber)?.intValue, 60)
        guard case .resource(let value) = receipt else { return XCTFail("expected a resource receipt") }
        XCTAssertEqual(value.resource.id, Self.endpointID)
        XCTAssertEqual(value.resource.revision, 1)
        XCTAssertEqual(value.resource.keyVersion, 1)
        XCTAssertFalse(value.replayed)
        XCTAssertFalse(value.credentialWasNotRecovered)
        let credential = try XCTUnwrap(value.credential)
        XCTAssertEqual(credential.secret, "whsig-dummy-k60")
        XCTAssertEqual(credential.endpointURL, "https://webhook.example.test/api/im/webhook/in/7001/dummy-token")
        XCTAssertEqual(credential.requestID.rawValue, "k60-endpoint-create")
        XCTAssertNil(credential.oldTokenInvalidAfter)
    }

    // MARK: - PUT /api/im/webhook/endpoints/{}

    func testEndpointUpdateIsPutWithRevisionAndDecodesNextRevision() async throws {
        let h = try harness()
        let original = try resource(endpointRow())
        let change = NativeWebhookChange(requestID: try requestID("k60-endpoint-update"), ownerType: "CLUB",
            ownerID: 4201, channelID: 9012, name: "告警机器人（夜间）", avatarURL: "https://cdn.example.test/bot.png",
            allowedIPs: ["203.0.113.8", "198.51.100.0/24"], rateLimitPerMinute: 30, revision: 4)
        let operation = try h.service.changeRequest(.endpoint, change: change, original: original, context: h.context)
        h.wire.answer = { [unowned self] _ in
            try self.envelope(self.endpointRow(revision: 5, keyVersion: 2, name: "告警机器人（夜间）", rate: 30))
        }
        let receipt = try await h.service.perform(operation)
        let request = try XCTUnwrap(h.wire.requests.first)
        assertWrite(request, method: "PUT", path: "/api/im/webhook/endpoints/7001")
        let sent = try jsonBody(request)
        XCTAssertEqual(Set(sent.keys), ["request_id", "owner_type", "owner_id", "channel_id", "name", "avatar_url",
                                        "allowed_ips", "rate_limit_per_min", "revision"])
        XCTAssertEqual((sent["revision"] as? NSNumber)?.intValue, 4)
        XCTAssertEqual((sent["rate_limit_per_min"] as? NSNumber)?.intValue, 30)
        XCTAssertEqual(sent["name"] as? String, "告警机器人（夜间）")
        guard case .resource(let value) = receipt else { return XCTFail("expected a resource receipt") }
        XCTAssertEqual(value.resource.revision, 5)
        XCTAssertEqual(value.resource.name, "告警机器人（夜间）")
        XCTAssertEqual(value.resource.rateLimitPerMinute, 30)
        XCTAssertNil(value.credential)
        XCTAssertFalse(value.credentialWasNotRecovered)
    }

    // MARK: - DELETE /api/im/webhook/endpoints/{}

    func testEndpointDeleteIsDeleteWithRequestIDAndRevision() async throws {
        let h = try harness()
        let original = try resource(endpointRow())
        let operation = try h.service.actionRequest(.delete, family: .endpoint, resource: original, context: h.context,
            requestID: try requestID("k60-endpoint-delete"))
        h.wire.answer = { [unowned self] _ in try self.envelope(self.endpointRow(revision: 5, status: 0, deleted: true)) }
        let receipt = try await h.service.perform(operation)
        let request = try XCTUnwrap(h.wire.requests.first)
        assertWrite(request, method: "DELETE", path: "/api/im/webhook/endpoints/7001")
        let sent = try jsonBody(request)
        XCTAssertEqual(Set(sent.keys), ["request_id", "revision"])
        XCTAssertEqual(sent["request_id"] as? String, "k60-endpoint-delete")
        XCTAssertEqual((sent["revision"] as? NSNumber)?.intValue, 4)
        guard case .resource(let value) = receipt else { return XCTFail("expected a resource receipt") }
        XCTAssertTrue(value.resource.deleted)
        XCTAssertEqual(value.resource.status, .paused)
        XCTAssertEqual(value.resource.revision, 5)
        XCTAssertNil(value.credential)
    }

    // MARK: - POST /api/im/webhook/endpoints/{}/rotate-token

    func testEndpointRotateTokenIsPostAndReturnsNewOneTimeURL() async throws {
        let h = try harness()
        let original = try resource(endpointRow())
        let operation = try h.service.actionRequest(.rotate, family: .endpoint, resource: original, context: h.context,
            requestID: try requestID("k60-endpoint-rotate"))
        h.wire.answer = { [unowned self] _ in
            var row = self.endpointRow(revision: 5, keyVersion: 3)
            row["secret_shown_once"] = true; row["url_shown_once"] = true
            row["signing_secret"] = "whsig-dummy-rotated"
            row["url"] = "https://webhook.example.test/api/im/webhook/in/7001/dummy-rotated"
            row["old_token_invalid_after"] = "2026-11-29 12:00:00.000"
            return try self.envelope(row)
        }
        let receipt = try await h.service.perform(operation)
        let request = try XCTUnwrap(h.wire.requests.first)
        assertWrite(request, method: "POST", path: "/api/im/webhook/endpoints/7001/rotate-token")
        let sent = try jsonBody(request)
        XCTAssertEqual(Set(sent.keys), ["request_id", "revision"])
        XCTAssertEqual((sent["revision"] as? NSNumber)?.intValue, 4)
        guard case .resource(let value) = receipt else { return XCTFail("expected a resource receipt") }
        XCTAssertEqual(value.resource.keyVersion, 3)
        let credential = try XCTUnwrap(value.credential)
        XCTAssertEqual(credential.secret, "whsig-dummy-rotated")
        XCTAssertEqual(credential.endpointURL, "https://webhook.example.test/api/im/webhook/in/7001/dummy-rotated")
        XCTAssertEqual(credential.oldTokenInvalidAfter?.rawValue, "2026-11-29 12:00:00.000")
    }

    // MARK: - POST /api/im/webhook/subscriptions

    func testSubscriptionCreateIsPostWithURLAndEventsAndReturnsOneTimeSecret() async throws {
        let h = try harness()
        let change = NativeWebhookChange(requestID: try requestID("k60-subscription-create"), ownerType: "CLUB",
            ownerID: 4201, channelID: 9012, name: "消息同步", url: "https://hooks.example.test/club/9012",
            events: ["channel.message.created", "channel.member.joined"])
        let operation = try h.service.changeRequest(.subscription, change: change, original: nil, context: h.context)
        h.wire.answer = { [unowned self] _ in
            var row = self.subscriptionRow(revision: 1, keyVersion: 1)
            row["replayed"] = false; row["secret_shown_once"] = true; row["secret"] = "whsec-dummy-k60"
            return try self.envelope(row)
        }
        let receipt = try await h.service.perform(operation)
        XCTAssertEqual(h.wire.requests.count, 1)
        let request = try XCTUnwrap(h.wire.requests.first)
        assertWrite(request, method: "POST", path: "/api/im/webhook/subscriptions")
        let sent = try jsonBody(request)
        XCTAssertEqual(Set(sent.keys), ["request_id", "owner_type", "owner_id", "channel_id", "name", "url", "events"])
        XCTAssertEqual(sent["url"] as? String, "https://hooks.example.test/club/9012")
        XCTAssertEqual(sent["events"] as? [String], ["channel.message.created", "channel.member.joined"])
        XCTAssertEqual((sent["owner_id"] as? NSNumber)?.int64Value, 4201)
        XCTAssertEqual((sent["channel_id"] as? NSNumber)?.int64Value, 9012)
        guard case .resource(let value) = receipt else { return XCTFail("expected a resource receipt") }
        XCTAssertEqual(value.resource.id, Self.subscriptionID)
        XCTAssertEqual(value.resource.revision, 1)
        XCTAssertEqual(value.resource.urlHost, "hooks.example.test")
        let credential = try XCTUnwrap(value.credential)
        XCTAssertEqual(credential.secret, "whsec-dummy-k60")
        XCTAssertNil(credential.endpointURL)
    }

    // MARK: - PUT /api/im/webhook/subscriptions/{}

    func testSubscriptionUpdateIsPutWithEventsAndRevision() async throws {
        let h = try harness()
        let original = try resource(subscriptionRow())
        let change = NativeWebhookChange(requestID: try requestID("k60-subscription-update"), ownerType: "CLUB",
            ownerID: 4201, channelID: 9012, name: "消息同步（精简）", events: ["channel.message.created"], revision: 4)
        let operation = try h.service.changeRequest(.subscription, change: change, original: original, context: h.context)
        h.wire.answer = { [unowned self] _ in
            try self.envelope(self.subscriptionRow(revision: 5, name: "消息同步（精简）", events: ["channel.message.created"]))
        }
        let receipt = try await h.service.perform(operation)
        let request = try XCTUnwrap(h.wire.requests.first)
        assertWrite(request, method: "PUT", path: "/api/im/webhook/subscriptions/7002")
        let sent = try jsonBody(request)
        XCTAssertEqual(Set(sent.keys), ["request_id", "owner_type", "owner_id", "channel_id", "name", "events", "revision"])
        XCTAssertEqual(sent["events"] as? [String], ["channel.message.created"])
        XCTAssertEqual((sent["revision"] as? NSNumber)?.intValue, 4)
        guard case .resource(let value) = receipt else { return XCTFail("expected a resource receipt") }
        XCTAssertEqual(value.resource.revision, 5)
        XCTAssertEqual(value.resource.events, ["channel.message.created"])
        XCTAssertNil(value.credential)
    }

    // MARK: - DELETE /api/im/webhook/subscriptions/{}

    func testSubscriptionDeleteIsDeleteWithRequestIDAndRevision() async throws {
        let h = try harness()
        let original = try resource(subscriptionRow())
        let operation = try h.service.actionRequest(.delete, family: .subscription, resource: original, context: h.context,
            requestID: try requestID("k60-subscription-delete"))
        h.wire.answer = { [unowned self] _ in try self.envelope(self.subscriptionRow(revision: 5, status: 0, deleted: true)) }
        let receipt = try await h.service.perform(operation)
        let request = try XCTUnwrap(h.wire.requests.first)
        assertWrite(request, method: "DELETE", path: "/api/im/webhook/subscriptions/7002")
        let sent = try jsonBody(request)
        XCTAssertEqual(Set(sent.keys), ["request_id", "revision"])
        XCTAssertEqual(sent["request_id"] as? String, "k60-subscription-delete")
        XCTAssertEqual((sent["revision"] as? NSNumber)?.intValue, 4)
        guard case .resource(let value) = receipt else { return XCTFail("expected a resource receipt") }
        XCTAssertTrue(value.resource.deleted)
        XCTAssertEqual(value.resource.status, .paused)
    }

    // MARK: - POST /api/im/webhook/subscriptions/{}/rotate-secret

    func testSubscriptionRotateSecretIsPostAndReturnsNewSecret() async throws {
        let h = try harness()
        let original = try resource(subscriptionRow())
        let operation = try h.service.actionRequest(.rotate, family: .subscription, resource: original, context: h.context,
            requestID: try requestID("k60-subscription-rotate"))
        h.wire.answer = { [unowned self] _ in
            var row = self.subscriptionRow(revision: 5, keyVersion: 3)
            row["secret_shown_once"] = true; row["secret"] = "whsec-dummy-rotated"
            return try self.envelope(row)
        }
        let receipt = try await h.service.perform(operation)
        let request = try XCTUnwrap(h.wire.requests.first)
        assertWrite(request, method: "POST", path: "/api/im/webhook/subscriptions/7002/rotate-secret")
        let sent = try jsonBody(request)
        XCTAssertEqual(Set(sent.keys), ["request_id", "revision"])
        XCTAssertEqual((sent["revision"] as? NSNumber)?.intValue, 4)
        guard case .resource(let value) = receipt else { return XCTFail("expected a resource receipt") }
        XCTAssertEqual(value.resource.keyVersion, 3)
        let credential = try XCTUnwrap(value.credential)
        XCTAssertEqual(credential.secret, "whsec-dummy-rotated")
        XCTAssertNil(credential.endpointURL)
    }

    // MARK: - POST /api/im/webhook/subscriptions/{}/test

    func testSubscriptionTestIsPostWithEventTypeAndDecodesDelivery() async throws {
        let h = try harness()
        let original = try resource(subscriptionRow())
        let operation = try h.service.actionRequest(.test(eventType: "channel.message.created"), family: .subscription,
            resource: original, context: h.context, requestID: try requestID("k60-subscription-test"))
        h.wire.answer = { [unowned self] _ in
            try self.envelope(self.deliveryRow(id: "8002", state: "PENDING", attempt: 0, eventID: "test-evt-1"))
        }
        let receipt = try await h.service.perform(operation)
        let request = try XCTUnwrap(h.wire.requests.first)
        assertWrite(request, method: "POST", path: "/api/im/webhook/subscriptions/7002/test")
        let sent = try jsonBody(request)
        XCTAssertEqual(Set(sent.keys), ["request_id", "revision", "event_type"])
        XCTAssertEqual(sent["event_type"] as? String, "channel.message.created")
        XCTAssertEqual((sent["revision"] as? NSNumber)?.intValue, 4)
        guard case .delivery(let row) = receipt else { return XCTFail("expected a delivery receipt") }
        XCTAssertEqual(row.deliveryID.rawValue, "8002")
        XCTAssertEqual(row.eventID, "test-evt-1")
        XCTAssertEqual(row.eventType, "channel.message.created")
        XCTAssertEqual(row.state, .pending)
        XCTAssertEqual(row.attempt, 0)
    }

    // MARK: - POST /api/im/webhook/subscriptions/{}/deliveries/{}/retry

    func testDeliveryRetryIsPostWithRevisionAndDecodesSameDelivery() async throws {
        let h = try harness()
        let original = try resource(subscriptionRow())
        let failed = try delivery(deliveryRow())
        let operation = try h.service.actionRequest(.retry(deliveryID: failed.deliveryID), family: .subscription,
            resource: original, context: h.context, requestID: try requestID("k60-delivery-retry"), delivery: failed)
        h.wire.answer = { [unowned self] _ in try self.envelope(self.deliveryRow(state: "PENDING", attempt: 3)) }
        let receipt = try await h.service.perform(operation)
        let request = try XCTUnwrap(h.wire.requests.first)
        assertWrite(request, method: "POST", path: "/api/im/webhook/subscriptions/7002/deliveries/8001/retry")
        let sent = try jsonBody(request)
        XCTAssertEqual(Set(sent.keys), ["request_id", "revision"])
        XCTAssertEqual(sent["request_id"] as? String, "k60-delivery-retry")
        XCTAssertEqual((sent["revision"] as? NSNumber)?.intValue, 4)
        guard case .delivery(let row) = receipt else { return XCTFail("expected a delivery receipt") }
        XCTAssertEqual(row.deliveryID, Self.deliveryID)
        XCTAssertEqual(row.eventID, "evt-555")
        XCTAssertEqual(row.state, .pending)
        XCTAssertEqual(row.attempt, 3)
    }
}
