import Foundation

// u3b · push notifications (push-ask, push-lock), 12-22. Spec: handoff/u3b/push.md (branch proto/u3-spec-1222),
// drawing handoff/u3b/push.html, prototype proto/pages/zzzzzz-u3/push.js.
// This file is the small model behind the ask sheet and the notifications themselves. It imports Foundation only
// (no QuestifyCore, no SwiftUI, no UserNotifications) so the rules can be unit-tested on their own:
//   - when to ask (once per account, never after a refusal, never when the system already answered, never in a game)
//   - decoding a payload (unknown fields ignored; the payload has no kind field)
//   - where a tap goes (`page`, a mini-program path the existing tap router knows; chats by conversationId)
//   - a message notification never carries the text of the message
//   - sign-out order: revoke the token BEFORE the session is dropped, then clear notifications, badge and token.

// MARK: - Contract names (draft server PR, `docs/api/push-notifications.md` in the server repository)

enum U3PushContract {
    /// Chat pushes: category, thread `im-<conversationId>`, and the extra key.
    static let messageCategory = "im.message.reply"
    static let messageThreadPrefix = "im-"
    static let conversationKey = "conversationId"
    /// The start reminder (long press: meeting-place map, 导航过去, 打开票).
    static let startCategory = "event.start"
    static let startNavigateAction = "event.start.navigate"
    static let startTicketAction = "event.start.ticket"
    /// Every push: where a tap goes.
    static let pageKey = "page"
    /// A theme ticket has no event and no meeting place: only 打开票. Asked of the server; until it sends this category
    /// the reminder arrives as `event.start`, and 导航过去 opens the ticket.
    static let ticketStartCategory = "ticket.start"
    /// On the start reminder: the event, only when the ticket belongs to one. A string of digits.
    static let activityKey = "activityId"
    /// On the start reminder: always, a string of digits.
    static let ticketKey = "ticketId"
    /// Server-side names of the five kinds. They are never in the payload; listed so the app and the server
    /// agree on what exists. The app tells them apart by `page` and `category` only.
    static let serverKinds = ["BEFORE_START", "WAITLIST_OFFER", "SIGNUP_SUCCESS", "REFUND", "IM_MESSAGE"]
    /// `/api/device/push-preferences`: the three switches on the notification settings page (another lead's page).
    static let preferenceKeys = ["eventReminders", "orders", "chat"]
    /// `POST /api/device/push-token/revoke`: exactly these keys; the server refuses any other key.
    static let revokePath = "/api/device/push-token/revoke"
    static let revokeKeys: Set<String> = ["token", "environment", "bundleId"]

    static func messageThread(_ conversationID: String) -> String { messageThreadPrefix + conversationID }
}

// MARK: - Ask once

/// What the system said about notifications, without importing UserNotifications.
enum U3PushSystemStatus: Equatable, Sendable {
    case notDetermined, denied, authorized, provisional, ephemeral
}

/// Why the ask could come up. Only a success counts.
enum U3PushAskMoment: Equatable, Sendable {
    case signedUp, bought
}

/// Where "asked" is kept: per account, on this device.
protocol U3PushAskStore: AnyObject {
    func hasAsked(account: Int) -> Bool
    func markAsked(account: Int)
}

final class U3PushAskDefaultsStore: U3PushAskStore {
    private let defaults: UserDefaults
    init(defaults: UserDefaults = .standard) { self.defaults = defaults }
    static func key(_ account: Int) -> String { "u3.push.asked.\(account)" }
    func hasAsked(account: Int) -> Bool { defaults.bool(forKey: Self.key(account)) }
    func markAsked(account: Int) { defaults.set(true, forKey: Self.key(account)) }
}

final class U3PushAskMemoryStore: U3PushAskStore {
    private(set) var asked: Set<Int> = []
    init(asked: Set<Int> = []) { self.asked = asked }
    func hasAsked(account: Int) -> Bool { asked.contains(account) }
    func markAsked(account: Int) { asked.insert(account) }
}

enum U3PushAskPolicy {
    /// The ask comes up this long after the success page is quiet.
    static let delay: TimeInterval = 0.8
    /// The name the success page posts (a plain string, so a lane without this module can post it).
    static let successNotification = "u3.push.ask.success"

    /// Shows the sheet only when every rule allows it.
    static func shouldAsk(account: Int?, moment: U3PushAskMoment?, system: U3PushSystemStatus,
                          inGame: Bool, store: U3PushAskStore) -> Bool {
        guard let account, moment != nil, !inGame else { return false }
        // The system already said yes or no (or "quietly"): never show it.
        guard system == .notDetermined else { return false }
        // Asked before, whatever the answer (以后再说, swipe down, 不允许, 允许): never again by ourselves.
        return !store.hasAsked(account: account)
    }

    /// Called the moment the sheet is shown, so a crash or a swipe-down still counts as asked.
    static func recordShown(account: Int, store: U3PushAskStore) { store.markAsked(account: account) }
}

// MARK: - Payload

/// A push as the server sends it. Every field is optional and unknown fields are ignored.
/// Public for the app's tap router (UI-3 notification taps): it decodes `userInfo` and asks `U3PushTap` where a tap goes.
public struct U3PushPayload: Decodable, Equatable, Sendable {
    struct Alert: Decodable, Equatable, Sendable {
        var title: String?
        var body: String?
    }
    struct APS: Decodable, Equatable, Sendable {
        var alert: Alert?
        var category: String?
        var threadID: String?
        var badge: Int?
        enum CodingKeys: String, CodingKey { case alert, category, badge, threadID = "thread-id" }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            // `alert` may be a plain string.
            if let text = try? c.decodeIfPresent(String.self, forKey: .alert) {
                alert = Alert(title: nil, body: text)
            } else {
                alert = try? c.decodeIfPresent(Alert.self, forKey: .alert)
            }
            category = try? c.decodeIfPresent(String.self, forKey: .category)
            threadID = try? c.decodeIfPresent(String.self, forKey: .threadID)
            badge = try? c.decodeIfPresent(Int.self, forKey: .badge)
        }
        init(alert: Alert? = nil, category: String? = nil, threadID: String? = nil, badge: Int? = nil) {
            self.alert = alert; self.category = category; self.threadID = threadID; self.badge = badge
        }
    }

    var aps: APS?
    var page: String?
    var conversationID: String?
    var activityID: String?
    var ticketID: String?

    enum CodingKeys: String, CodingKey {
        case aps, page, conversationID = "conversationId", activityID = "activityId", ticketID = "ticketId"
    }

    init(aps: APS? = nil, page: String? = nil, conversationID: String? = nil, activityID: String? = nil, ticketID: String? = nil) {
        self.aps = aps; self.page = page; self.conversationID = conversationID
        self.activityID = activityID; self.ticketID = ticketID
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        aps = try? c.decodeIfPresent(APS.self, forKey: .aps)
        page = try? c.decodeIfPresent(String.self, forKey: .page)
        conversationID = Self.id(c, .conversationID)
        activityID = Self.id(c, .activityID)
        ticketID = Self.id(c, .ticketID)
    }

    /// An id may arrive as a number or a string.
    private static func id(_ c: KeyedDecodingContainer<CodingKeys>, _ key: CodingKeys) -> String? {
        if let text = try? c.decodeIfPresent(String.self, forKey: key) { return text }
        if let number = try? c.decodeIfPresent(Int64.self, forKey: key) { return String(number) }
        return nil
    }

    /// `UNNotificationContent.userInfo` / `didReceiveRemoteNotification` hand over `[AnyHashable: Any]`.
    public static func decode(userInfo: [AnyHashable: Any]) -> U3PushPayload? {
        var plain: [String: Any] = [:]
        for (key, value) in userInfo { if let key = key as? String { plain[key] = value } }
        guard JSONSerialization.isValidJSONObject(plain),
              let data = try? JSONSerialization.data(withJSONObject: plain) else { return nil }
        return decode(data)
    }

    static func decode(_ data: Data) -> U3PushPayload? { try? JSONDecoder().decode(U3PushPayload.self, from: data) }

    var category: String? { aps?.category }
    var isMessage: Bool {
        category == U3PushContract.messageCategory || (conversationID?.isEmpty == false)
    }
    var isStartReminder: Bool { category == U3PushContract.startCategory || category == U3PushContract.ticketStartCategory }
}

// MARK: - Where a tap goes

public enum U3PushDestination: Equatable, Sendable {
    /// The chat itself (by conversationId).
    case chat(conversationID: String)
    /// The event the start reminder is about; only when the push says which one.
    case event(activityID: String)
    /// 导航过去: the way to the event's meeting place, which the event page knows (the push carries no coordinates).
    case directions(activityID: String)
    /// 打开票, and a tap on a reminder for a theme ticket.
    case ticket(ticketID: String)
    /// Any other page the existing mini-program tap router knows (orders, the event's sign-up page).
    case page(String)
    /// Nothing usable: the app just opens where it was.
    case none
}

public enum U3PushTap {
    /// A mini-program path: letters, digits, `_`, `-`, `/`, optional query. Never a web address.
    public static func isMiniProgramPath(_ value: String) -> Bool {
        let path = value.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? ""
        guard !path.isEmpty, !value.contains("://"), !value.hasPrefix("//") else { return false }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_-/"))
        return path.unicodeScalars.allSatisfy { allowed.contains($0) } && path.contains(where: { $0.isLetter })
    }

    /// `action`: the button that was pressed (`UNNotificationResponse.actionIdentifier`); nil for a plain tap.
    public static func destination(for payload: U3PushPayload, action: String? = nil) -> U3PushDestination {
        if payload.isMessage, let id = payload.conversationID, !id.isEmpty { return .chat(conversationID: id) }
        if payload.isStartReminder {
            let activity = payload.activityID.flatMap { $0.isEmpty ? nil : $0 }
            let ticket = payload.ticketID.flatMap { $0.isEmpty ? nil : $0 }
            if action == U3PushContract.startNavigateAction, let activity { return .directions(activityID: activity) }
            if let ticket, action == U3PushContract.startTicketAction || activity == nil { return .ticket(ticketID: ticket) }
            if let activity, action != U3PushContract.startTicketAction { return .event(activityID: activity) }
        }
        guard let page = payload.page?.trimmingCharacters(in: .whitespacesAndNewlines), isMiniProgramPath(page) else { return .none }
        return .page(page)
    }

    /// The app is open on this same chat: no banner (the chat shows it already).
    static func showsBannerInForeground(_ payload: U3PushPayload, openConversationID: String?) -> Bool {
        guard payload.isMessage, let id = payload.conversationID, let open = openConversationID else { return true }
        return id != open
    }

    /// Grouping on the lock screen: by chat and by event.
    static func threadIdentifier(for payload: U3PushPayload) -> String? {
        if payload.isMessage, let id = payload.conversationID, !id.isEmpty { return U3PushContract.messageThread(id) }
        return payload.aps?.threadID
    }
}

// MARK: - What is shown

enum U3PushDisplay {
    /// The server's own ending of a chat push: `<name>发来一条消息`, body only, no title.
    static let messageBodyZh = "发来一条消息"
    static let messageBodyEn = "sent you a message"

    /// The body of a start reminder on the day, as the server writes it: `今天 19:30 开始 · 外滩观景台`. `when` is any text with
    /// the start time in it; without a time there is no such line.
    static func startBody(when: String, place: String?) -> (zh: String, en: String)? {
        guard let range = when.range(of: #"\b\d{1,2}:\d{2}\b"#, options: .regularExpression) else { return nil }
        let time = String(when[range])
        let spot = (place ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let end = spot.isEmpty ? "" : " · " + spot
        return ("今天 \(time) 开始" + end, "Starts today at \(time)" + end)
    }

    /// Title and body as shown. A message shows who sent it and the fixed line, never the text of the message,
    /// whatever the payload carries.
    static func text(for payload: U3PushPayload, english: Bool) -> (title: String, body: String) {
        let title = payload.aps?.alert?.title ?? ""
        let body = payload.aps?.alert?.body ?? ""
        if payload.isMessage {
            // The name comes from the title, or from the server's fixed sentence. Any other body is dropped.
            let name = title.isEmpty && body.hasSuffix(messageBodyZh) ? String(body.dropLast(messageBodyZh.count)) : title
            return (name, english ? messageBodyEn : messageBodyZh)
        }
        return (title, body)
    }
}

// MARK: - Sign-out / account switch

enum U3PushSignOutStep: Hashable {
    case revokeToken, clearDelivered, clearBadge, forgetToken, dropSession
}

enum U3PushSignOut {
    /// The order the host runs. The revoke goes out while the session is still valid.
    static let steps: [U3PushSignOutStep] = [.revokeToken, .clearDelivered, .clearBadge, .forgetToken, .dropSession]

    /// Body of `POST /api/device/push-token/revoke`. Nothing else: the server refuses any other key.
    /// Never used for a Live Activity push-to-start token.
    static func revokeBody(token: String, environment: String, bundleID: String) -> [String: String] {
        ["token": token, "environment": environment, "bundleId": bundleID]
    }
}
