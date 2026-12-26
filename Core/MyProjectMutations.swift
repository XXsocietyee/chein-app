import Foundation
import CoreFoundation

// MARK: - My-project list mutations (injected writer, gated by default)
// Request shapes match subpackageA/pages/myproject/index.js:
//   toggle topic     POST /api/topic/update_user_status      { id, scope, expectedUserStatus }
//   toggle activity  POST /api/activity/update_publish_status { id, scope }
//   cancel activity  POST /api/activity/cancel               { id, reason, scope }
//   delete topic     POST /api/topic/delete                  { id, scope }
//   delete activity  POST /api/activity/delete               { id, scope }
//   delete template  POST /api/template/delete               { template_id, scope }
//   template library POST /api/template/updateLibraryStatus  { template_id, publish_status, scope }
//   cancel preview   POST /api/topic/cancel_preview          { id, scope }
//   cancel topic     POST /api/topic/cancel                  { id, reason, scope, cancellationEpoch }
// Topic cancellation (`cancelTopic` / `onConfirmCancelTopic`, `utils/topic-cancellation-intent.js`) is modelled by
// `TopicCancelRules`, `TopicCancelIntentStore` and the two writer methods below. Destructive actions need an
// explicit confirm step first, and the list may only be refreshed (never edited locally) after the server says done.

public enum MyProjectBiz: String, Equatable, Sendable { case topic, activity }

public enum MyProjectMutation: Equatable, Hashable {
    case toggleOnline(biz: MyProjectBiz, id: Int, currentlyOnline: Bool)
    case cancelActivity(id: Int)
    case delete(biz: MyProjectBiz, id: Int)
    case deleteTemplate(id: Int)
    case setTemplateLibrary(id: Int, published: Bool)

    /// Puts something online. The activity request is a toggle without a status, so the request cannot tell.
    public var publishes: Bool {
        switch self {
        case .toggleOnline(_, _, let currentlyOnline): return !currentlyOnline
        case .setTemplateLibrary(_, let published): return published
        case .cancelActivity, .delete, .deleteTemplate: return false
        }
    }

    /// Destructive actions go through the confirm step; plain toggles run immediately like the mini.
    public var needsConfirmation: Bool {
        switch self {
        case .cancelActivity, .delete, .deleteTemplate: return true
        case .toggleOnline, .setTemplateLibrary: return false
        }
    }

    public var confirmationMessage: String? {
        switch self {
        case .cancelActivity: return W8Text.t("确定取消这场活动吗？此操作不可撤销。", "Cancel this activity? This can't be undone.")
        case .delete: return W8Text.t("确定删除吗？此操作不可撤销，也可以改为下架。", "Delete this item? This can't be undone. You can take it offline instead.")
        case .deleteTemplate: return W8Text.t("确定删除这个模板吗？此操作不可撤销。", "Delete this template? This can't be undone.")
        case .toggleOnline, .setTemplateLibrary: return nil
        }
    }
}

public struct MyProjectMutationRequest: Equatable {
    public let path: String
    public let body: [String: PlayWireValue]
}

public enum MyProjectMutationBuilder {
    public static func request(for mutation: MyProjectMutation, scope: String) -> MyProjectMutationRequest {
        let scopeValue = PlayWireValue.string(scope)
        switch mutation {
        case .toggleOnline(let biz, let id, let online):
            if biz == .activity {
                return .init(path: "/api/activity/update_publish_status", body: ["id": .int(id), "scope": scopeValue])
            }
            return .init(path: "/api/topic/update_user_status",
                         body: ["id": .int(id), "scope": scopeValue, "expectedUserStatus": .int(online ? 1 : 0)])
        case .cancelActivity(let id):
            return .init(path: "/api/activity/cancel", body: ["id": .int(id), "reason": .string("主办方取消活动"), "scope": scopeValue])
        case .delete(let biz, let id):
            return .init(path: biz == .activity ? "/api/activity/delete" : "/api/topic/delete", body: ["id": .int(id), "scope": scopeValue])
        case .deleteTemplate(let id):
            return .init(path: "/api/template/delete", body: ["template_id": .int(id), "scope": scopeValue])
        case .setTemplateLibrary(let id, let published):
            return .init(path: "/api/template/updateLibraryStatus",
                         body: ["template_id": .int(id), "publish_status": .int(published ? 1 : 0), "scope": scopeValue])
        }
    }
}

public enum MyProjectMutationOutcome: Equatable {
    case done
    case failed(message: String)
    case unavailable
}

@MainActor public protocol MyProjectMutating {
    func perform(_ request: MyProjectMutationRequest) async -> MyProjectMutationOutcome
    /// POST `api/activity/cancel_preview` `{id, scope}`. Nil means the confirm must not open.
    func previewActivityCancel(id: Int, scope: String) async -> Int?
    /// POST `api/topic/cancel_preview` `{id, scope}`: the paid players and the cancellation epoch.
    func previewTopicCancel(id: Int, scope: String) async -> TopicCancelPreviewOutcome
    /// POST `api/topic/cancel` `{id, reason, scope, cancellationEpoch}` for the stored epoch. One request at a time per theme.
    func cancelTopic(id: Int, scope: String, epoch: String) async -> TopicCancelAnswer
}

public extension MyProjectMutating {
    func previewActivityCancel(id: Int, scope: String) async -> Int? { nil }
    func previewTopicCancel(id: Int, scope: String) async -> TopicCancelPreviewOutcome { .unavailable }
    func cancelTopic(id: Int, scope: String, epoch: String) async -> TopicCancelAnswer { .unavailable }
}

// MARK: - Theme cancellation with full refunds

/// What `api/topic/cancel_preview` answered.
public enum TopicCancelPreviewOutcome: Equatable, Sendable {
    /// A whole paid-player count and a usable cancellation epoch: the confirmation may open.
    case ready(paidPlayers: Int, epoch: String)
    /// The server refused; its own sentence when it sent one.
    case refused(message: String?)
    /// Code 200 without a count or without an epoch: no confirmation.
    case incomplete
    /// No answer.
    case network
    /// Not sent (signed out, switch off, other host).
    case unavailable
}

/// The counts `api/topic/cancel` confirms with `cancellationState` DONE.
public struct TopicCancelReceipt: Equatable, Sendable {
    public let refundedOrders: Int
    /// Orders the server could not refund automatically; the page says so.
    public let manualOrders: Int
    public let closedPendingOrders: Int

    public init(refundedOrders: Int, manualOrders: Int, closedPendingOrders: Int) {
        self.refundedOrders = refundedOrders
        self.manualOrders = manualOrders
        self.closedPendingOrders = closedPendingOrders
    }
}

/// What `api/topic/cancel` answered.
public enum TopicCancelAnswer: Equatable, Sendable {
    case done(TopicCancelReceipt)
    /// Code other than 200; its own sentence when it sent one. The intent stays.
    case refused(message: String?)
    /// Lost, unreadable, or 200 without DONE, the same epoch and whole counts. The intent stays.
    case unconfirmed
    /// A cancel for this theme is still on its way: nothing was sent.
    case busy
    /// Not sent.
    case unavailable
}

/// The mini-program's rules for theme cancellation (`myproject` cancelTopic / onConfirmCancelTopic and
/// `topic-cancellation-intent.js`).
public enum TopicCancelRules {
    public static let previewPath: String = "api/topic/cancel_preview"
    public static let cancelPath: String = "api/topic/cancel"
    /// The reason the mini-program sends.
    public static let reason: String = "主办方取消主题"
    public static let doneState: String = "DONE"
    /// `Number.MAX_SAFE_INTEGER`.
    static let maxSafeInteger: Double = 9_007_199_254_740_991

    /// `cancellationIntent.epoch`: a safe non-negative integer number, or a decimal text up to the Java long range.
    public static func epoch(_ value: Any?) -> String? {
        if let number = value as? NSNumber {
            guard CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
            let double: Double = number.doubleValue
            guard double.isFinite, double >= 0, double == double.rounded(), double <= maxSafeInteger else { return nil }
            return String(number.int64Value)
        }
        if let text = value as? String, isEpochText(text) { return text }
        return nil
    }

    /// `^(0|[1-9][0-9]{0,18})$`, at most 9223372036854775807.
    public static func isEpochText(_ text: String) -> Bool {
        let digits: [UInt8] = Array(text.utf8)
        guard !digits.isEmpty, digits.count <= 19, digits.allSatisfy({ (byte: UInt8) -> Bool in (48...57).contains(byte) }) else { return false }
        if digits.count > 1, digits[0] == 48 { return false }
        if digits.count == 19 { return text <= "9223372036854775807" }
        return true
    }

    /// The scopes the intent accepts: none, MERCHANT or `CLUB:<id>`.
    public static func isScope(_ scope: String) -> Bool {
        if scope.isEmpty || scope == ActivityHostCancelScope.merchant.rawValue { return true }
        guard scope.hasPrefix("CLUB:") else { return false }
        let id: String = String(scope.dropFirst("CLUB:".count))
        guard let value = Int(id), value > 0 else { return false }
        return String(value) == id
    }

    /// `Number.isSafeInteger(n) && n >= 0`: a JSON number only, never a text or a boolean.
    public static func wholeCount(_ value: Any?) -> Int? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
        let double: Double = number.doubleValue
        guard double.isFinite, double >= 0, double == double.rounded(), double <= maxSafeInteger else { return nil }
        return Int(number.int64Value)
    }

    /// The preview's answer (`paidPlayersOrToast` plus the epoch).
    public static func preview(code: Int?, message: String?, data: Any?) -> TopicCancelPreviewOutcome {
        guard code == 200 else { return .refused(message: clean(message)) }
        let payload: [String: Any]? = data as? [String: Any]
        guard let count = MoneyHostCancelParity.paidPlayers(payload?["paidPlayers"]), count >= 0,
              let selected = Self.epoch(payload?["cancellationEpoch"]) else { return .incomplete }
        return .ready(paidPlayers: count, epoch: selected)
    }

    /// The cancel's answer: done only with code 200, DONE, the same epoch and three whole counts.
    public static func answer(code: Int?, message: String?, data: Any?, epoch sent: String) -> TopicCancelAnswer {
        guard let code else { return .unconfirmed }
        guard code == 200 else { return .refused(message: clean(message)) }
        guard let payload = data as? [String: Any],
              (payload["cancellationState"] as? String) == doneState,
              Self.epoch(payload["cancellationEpoch"]) == sent,
              let refunded = wholeCount(payload["refundedOrders"]),
              let manual = wholeCount(payload["manualOrders"]),
              let closed = wholeCount(payload["closedPendingOrders"]) else { return .unconfirmed }
        return .done(TopicCancelReceipt(refundedOrders: refunded, manualOrders: manual, closedPendingOrders: closed))
    }

    static func clean(_ message: String?) -> String? {
        let text: String = (message ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
}

/// The epoch and count a confirmed theme cancellation was sent with, kept until the server confirms DONE.
public struct TopicCancelIntent: Codable, Equatable, Sendable {
    public let version: Int
    public let actor: String
    public let scope: String
    public let id: String
    public let epoch: String
    public let count: Int
}

/// What the store holds for one account, scope and theme.
public enum TopicCancelIntentPeek: Equatable, Sendable {
    case none
    case intent(TopicCancelIntent)
    /// Something is stored but it is not a valid intent for this key: never start a new round.
    case unreadable
}

/// Durable intent per account + scope + theme (`topic-cancel:v1:<actor>:<scope>:<id>`), read back after every write.
public final class TopicCancelIntentStore {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    public static func key(actor: Int, scope: String, id: Int) -> String? {
        guard actor > 0, id > 0, TopicCancelRules.isScope(scope) else { return nil }
        return "topic-cancel:v1:\(actor):\(scope):\(id)"
    }

    public func peek(actor: Int, scope: String, id: Int) -> TopicCancelIntentPeek {
        guard let key = Self.key(actor: actor, scope: scope, id: id) else { return .unreadable }
        guard let stored = defaults.object(forKey: key) else { return .none }
        guard let data = stored as? Data,
              let intent = try? JSONDecoder().decode(TopicCancelIntent.self, from: data),
              intent.version == 1, intent.actor == String(actor), intent.scope == scope, intent.id == String(id),
              TopicCancelRules.isEpochText(intent.epoch), intent.count >= 0 else { return .unreadable }
        return .intent(intent)
    }

    /// `remember`: the stored intent when it has the same epoch and count; a new one when none is stored and the read
    /// back matches. Nil when another intent is stored, the store is unreadable, or the write did not read back.
    public func remember(actor: Int, scope: String, id: Int, epoch: String, count: Int) -> TopicCancelIntent? {
        guard TopicCancelRules.isEpochText(epoch), count >= 0, let key = Self.key(actor: actor, scope: scope, id: id) else { return nil }
        switch peek(actor: actor, scope: scope, id: id) {
        case .intent(let previous):
            return previous.epoch == epoch && previous.count == count ? previous : nil
        case .unreadable:
            return nil
        case .none:
            break
        }
        let value = TopicCancelIntent(version: 1, actor: String(actor), scope: scope, id: String(id), epoch: epoch, count: count)
        guard let data = try? JSONEncoder().encode(value) else { return nil }
        defaults.set(data, forKey: key)
        guard case .intent(let readback) = peek(actor: actor, scope: scope, id: id), readback == value else { return nil }
        return readback
    }

    /// `acknowledge`: removes the intent of `epoch` after a confirmed DONE. False when it was not that intent or stayed.
    @discardableResult
    public func acknowledge(actor: Int, scope: String, id: Int, epoch: String) -> Bool {
        guard let key = Self.key(actor: actor, scope: scope, id: id),
              case .intent(let original) = peek(actor: actor, scope: scope, id: id), original.epoch == epoch else { return false }
        defaults.removeObject(forKey: key)
        return peek(actor: actor, scope: scope, id: id) == .none
    }
}

public struct GatedMyProjectMutator: MyProjectMutating {
    public init() {}
    public func perform(_ request: MyProjectMutationRequest) async -> MyProjectMutationOutcome { .unavailable }
}

/// Live HTTP mutator for my-project list actions (`subpackageA/pages/myproject/index.js`).
/// Canceling an activity triggers automatic refunds on the backend and is gated behind `allowsCancelActivity`.
public struct MyProjectHTTPMutator: MyProjectMutating {
    private let configuration: @Sendable () async -> APIConfiguration?
    private let transport: any HTTPTransport
    private let tokenProvider: @Sendable () async -> String?
    private let allowsCancelActivity: @Sendable () async -> Bool

    public init(
        configuration: @escaping @Sendable () async -> APIConfiguration?,
        transport: any HTTPTransport,
        tokenProvider: @escaping @Sendable () async -> String?,
        allowsCancelActivity: @escaping @Sendable () async -> Bool = { true }
    ) {
        self.configuration = configuration
        self.transport = transport
        self.tokenProvider = tokenProvider
        self.allowsCancelActivity = allowsCancelActivity
    }

    public func perform(_ request: MyProjectMutationRequest) async -> MyProjectMutationOutcome {
        let relativePath = request.path.hasPrefix("/") ? String(request.path.dropFirst()) : request.path
        if relativePath == "api/activity/cancel" {
            guard await allowsCancelActivity(), ReleaseMoneyWriteSwitch.isEnabled(.hostCancelRefund) else {
                return .unavailable
            }
        }
        guard let config = await configuration(), let rawToken = await tokenProvider() else {
            return .unavailable
        }
        let token = rawToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else { return .unavailable }

        var fields: [String: String] = [:]
        for (key, value) in request.body {
            // Backend ApiTemplateController#updateLibraryStatus expects `status` (`1` = publish, `3` = unpublish).
            if relativePath == "api/template/updateLibraryStatus", key == "publish_status",
               let statusInt = value.tolerantInteger {
                fields["status"] = statusInt == 1 ? "1" : "3"
                continue
            }
            if let text = value.text {
                fields[key] = text
            } else if let integer = value.tolerantInteger {
                fields[key] = String(integer)
            } else if let bool = value.bool {
                fields[key] = bool ? "true" : "false"
            }
        }

        let urlRequest: URLRequest
        do {
            urlRequest = try AuthRequestBuilder.makeFormRequest(
                url: config.baseURL.appendingPathComponent(relativePath),
                fields: fields,
                token: token
            )
        } catch {
            return .unavailable
        }

        do {
            let (data, httpStatus) = try await transport.send(urlRequest)
            guard let root = try? JSONDecoder().decode(PlayWireValue.self, from: data) else {
                return .failed(message: W8Text.t("操作失败，请稍后重试", "Action failed. Please try again."))
            }
            let code = root["code"].tolerantInteger
            let msg = root["msg"].text?.trimmingCharacters(in: .whitespacesAndNewlines)
            if (200...299).contains(httpStatus), code == 200 {
                return .done
            }
            let cleanMsg = msg?.isEmpty == false ? msg! : nil
            return .failed(message: cleanMsg ?? W8Text.t("操作失败，请稍后重试", "Action failed. Please try again."))
        } catch {
            return .failed(message: W8Text.t("网络异常，请重试", "Network error. Please retry."))
        }
    }

    /// Form body, matching myproject `paidPlayersOrToast`. A non-200 or a non-integer count returns nil.
    public func previewActivityCancel(id: Int, scope: String) async -> Int? {
        guard id > 0, let config = await configuration(), let rawToken = await tokenProvider() else { return nil }
        let token = rawToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else { return nil }
        let request: URLRequest
        do {
            request = try AuthRequestBuilder.makeFormRequest(
                url: config.baseURL.appendingPathComponent("api/activity/cancel_preview"),
                fields: ["id": String(id), "scope": scope],
                token: token
            )
        } catch { return nil }
        do {
            let (data, httpStatus) = try await transport.send(request)
            guard (200...299).contains(httpStatus),
                  let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  (root["code"] as? Int) == 200,
                  let payload = root["data"] as? [String: Any] else { return nil }
            if let count = payload["paidPlayers"] as? Int, count >= 0 { return count }
            if let count = payload["paidPlayers"] as? String, let value = Int(count), value >= 0 { return value }
            return nil
        } catch { return nil }
    }

    // MARK: theme cancellation

    /// Theme cancels on their way, by scope and theme. Shared by every writer (the page makes a new one per action).
    @MainActor private static var topicCancelsInFlight: Set<String> = []

    private enum FormReply {
        case notSent
        case lost
        case answered(code: Int?, message: String?, data: Any?)
    }

    /// The same gate as 取消活动 (signed in, China, reviewed host) plus the Core host-cancel refund switch.
    private func topicCancelOpen() async -> Bool {
        guard await allowsCancelActivity() else { return false }
        return ReleaseMoneyWriteSwitch.isEnabled(.hostCancelRefund)
    }

    private func postForm(_ path: String, _ fields: [String: String]) async -> FormReply {
        guard let config = await configuration(), let rawToken = await tokenProvider() else { return .notSent }
        let token: String = rawToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else { return .notSent }
        let request: URLRequest
        do {
            request = try AuthRequestBuilder.makeFormRequest(url: config.baseURL.appendingPathComponent(path), fields: fields, token: token)
        } catch { return .notSent }
        do {
            let (data, httpStatus) = try await transport.send(request)
            guard (200...299).contains(httpStatus),
                  let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return .lost }
            return .answered(code: MoneyHostCancelParity.responseCode(root["code"]), message: root["msg"] as? String, data: root["data"])
        } catch { return .lost }
    }

    /// Form body `{id, scope}`, as myproject `cancelTopic` sends it.
    public func previewTopicCancel(id: Int, scope: String) async -> TopicCancelPreviewOutcome {
        guard id > 0, TopicCancelRules.isScope(scope), await topicCancelOpen() else { return .unavailable }
        switch await postForm(TopicCancelRules.previewPath, ["id": String(id), "scope": scope]) {
        case .notSent: return .unavailable
        case .lost: return .network
        case .answered(let code, let message, let data): return TopicCancelRules.preview(code: code, message: message, data: data)
        }
    }

    /// Form body `{id, reason, scope, cancellationEpoch}`, as myproject `onConfirmCancelTopic` sends it.
    public func cancelTopic(id: Int, scope: String, epoch: String) async -> TopicCancelAnswer {
        guard id > 0, TopicCancelRules.isScope(scope), TopicCancelRules.isEpochText(epoch), await topicCancelOpen() else { return .unavailable }
        let key: String = "\(scope):\(id)"
        guard !Self.topicCancelsInFlight.contains(key) else { return .busy }
        Self.topicCancelsInFlight.insert(key)
        defer { Self.topicCancelsInFlight.remove(key) }
        let fields: [String: String] = ["id": String(id), "reason": TopicCancelRules.reason, "scope": scope, "cancellationEpoch": epoch]
        switch await postForm(TopicCancelRules.cancelPath, fields) {
        case .notSent: return .unavailable
        case .lost: return .unconfirmed
        case .answered(let code, let message, let data): return TopicCancelRules.answer(code: code, message: message, data: data, epoch: epoch)
        }
    }
}

public enum MyProjectMutationState: Equatable {
    case idle
    case awaitingConfirmation(MyProjectMutation)
    case working(MyProjectMutation)
    case done(MyProjectMutation)
    case failed(MyProjectMutation, String)
    case unavailable(MyProjectMutation)
}

@MainActor public final class MyProjectMutationModel: ObservableObject {
    @Published public private(set) var state: MyProjectMutationState = .idle
    /// Refund count copy from `cancel_preview`. The generic `confirmationMessage` stays for other actions.
    @Published public private(set) var confirmationText: String?
    /// Bumps after every server-confirmed mutation; the host re-reads the list when it changes.
    @Published public private(set) var reloadToken = 0
    private let writer: MyProjectMutating
    private let scope: String

    public init(writer: MyProjectMutating, scope: String) {
        self.writer = writer
        self.scope = scope
    }

    /// Starts an action: destructive ones wait for `confirm()`, plain toggles are sent now.
    public func begin(_ mutation: MyProjectMutation) async {
        if case .working = state { return }
        confirmationText = nil
        if mutation.needsConfirmation {
            state = .awaitingConfirmation(mutation)
        } else {
            await send(mutation)
        }
    }

    /// myproject cancel: preview paid players first. A missing count does not open confirm and does not cancel.
    public func beginActivityCancel(id: Int, title: String) async {
        if case .working = state { return }
        let mutation = MyProjectMutation.cancelActivity(id: id)
        guard let count = await writer.previewActivityCancel(id: id, scope: scope), count >= 0 else {
            confirmationText = nil
            state = .failed(mutation, W8Text.t("暂时算不出退款人数，请稍后重试", "The refund count isn't available yet. Try again."))
            return
        }
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let label = name.isEmpty ? "这场活动" : name
        confirmationText = W8Text.t(
            "确定取消「\(label)」吗？将给 \(count) 位已付款玩家全额退款。此操作不可撤销。",
            "Cancel “\(label)”? \(count) paid players will be refunded in full. This can't be undone."
        )
        state = .awaitingConfirmation(mutation)
    }

    public func confirm() async {
        guard case .awaitingConfirmation(let mutation) = state else { return }
        await send(mutation)
    }

    public func dismiss() {
        if case .working = state { return }
        confirmationText = nil
        state = .idle
    }

    private func send(_ mutation: MyProjectMutation) async {
        if mutation.publishes { guard AgeSessionGate.shared.enter(.studioPublishing) else { return } }
        state = .working(mutation)
        switch await writer.perform(MyProjectMutationBuilder.request(for: mutation, scope: scope)) {
        case .done:
            state = .done(mutation)
            reloadToken += 1
        case .failed(let message):
            state = .failed(mutation, message.isEmpty ? W8Text.t("操作失败", "The action failed") : message)
        case .unavailable:
            state = .unavailable(mutation)
        }
    }
}
