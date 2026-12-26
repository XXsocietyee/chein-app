import Foundation
import CoreFoundation

/// Source: retained client lib/data/models/im.dart. Unknown kinds stay unknown.
public enum MessagingConversationKind: Equatable, Sendable {
    case direct, system, merchant, group, unknown
    public init(rawValue: Int?) {
        switch rawValue {
        case 1: self = .direct
        case 2: self = .system
        case 3: self = .merchant
        case 4: self = .group
        default: self = .unknown
        }
    }
}

public struct MessagingCounterparty: Decodable, Equatable, Sendable {
    public let id: Int?
    public let nickname: String?
    public let avatar: String?
    public let bizKey: String?
    /// Present only when this object already carries channel, guild kind, and guild id together.
    public let directoryContext: MessagingDirectoryContext?

    private enum CodingKeys: String, CodingKey {
        case id, nickname, avatar, bizKey, channel_id, guild_kind, guild_id
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id)
        nickname = try c.decodeIfPresent(String.self, forKey: .nickname)
        avatar = try c.decodeIfPresent(String.self, forKey: .avatar)
        bizKey = try c.decodeIfPresent(String.self, forKey: .bizKey)
        directoryContext = MessagingDirectoryFacts.context(c, channel: .channel_id, space: .guild_id, kind: .guild_kind)
    }
    public init(id: Int? = 0, nickname: String?, avatar: String? = "", bizKey: String?,
                directoryContext: MessagingDirectoryContext? = nil) {
        self.id = id
        self.nickname = nickname
        self.avatar = avatar
        self.bizKey = bizKey
        self.directoryContext = directoryContext
    }
}

/// Channel and space already present together. A conversation id is not a channel id.
public struct MessagingDirectoryContext: Equatable, Sendable {
    public let channelID: Int
    public let spaceID: Int64
    public let kind: Int
}

enum MessagingDirectoryFacts {
    static func context<K: CodingKey>(_ container: KeyedDecodingContainer<K>, channel: K, space: K, kind: K) -> MessagingDirectoryContext? {
        guard let channelID = positive(container, channel), channelID <= Int64(Int.max),
              let spaceID = positive(container, space),
              let kind = guildKind(container, kind) else { return nil }
        return MessagingDirectoryContext(channelID: Int(channelID), spaceID: spaceID, kind: kind)
    }

    private static func positive<K: CodingKey>(_ container: KeyedDecodingContainer<K>, _ key: K) -> Int64? {
        if let number = try? container.decode(Int64.self, forKey: key) {
            return number > 0 ? number : nil
        }
        guard let text = try? container.decode(String.self, forKey: key),
              text.count <= 19, text.allSatisfy({ $0.isASCII && $0.isNumber }),
              !(text.count > 1 && text.hasPrefix("0")),
              let number = Int64(text), String(number) == text, number > 0 else { return nil }
        return number
    }

    private static func guildKind<K: CodingKey>(_ container: KeyedDecodingContainer<K>, _ key: K) -> Int? {
        guard let number = positive(container, key), number == 1 || number == 3 else { return nil }
        return Int(number)
    }
}

public struct MessagingConversation: Decodable, Equatable, Identifiable, Sendable {
    public let id: Int
    public let type: Int?
    public let counterparty: MessagingCounterparty?
    public let lastMessageType: Int?
    /// Trimmed; empty is nil. The server never puts a removed message here: a picture reads `[图片]`, a recalled
    /// one `[消息已撤回]`. Shown only through `MessagingConversationLine`, never logged.
    public let lastMessageText: String?
    /// Who wrote `lastMessageText`, from `lastMsgSenderId` (server draft chengyin #790, not merged yet: null for a system
    /// message or no message; a recalled message keeps its sender). Optional: `.notSent` on servers without the key.
    public let lastMessageSender: MessagingLastSender
    /// Kept verbatim: the source does not declare the server's timezone.
    public let lastMessageAt: String?
    public let unread: Int?
    /// Only documented 0/1 or "0"/"1" values are accepted; absent/other stays unknown.
    public let muted: Bool?
    /// Own fields, then an existing context object, then the counterparty. Never mixed, never invented.
    public let directoryContext: MessagingDirectoryContext?
    /// 12-19 #46 message request of this one-to-one chat (`ImServiceImpl` row `dmRequest`); nil = none, an accepted
    /// one, a server without the key, or an unreadable shape (only this field is dropped, never the row).
    public let dmRequest: MessagingDMRequest?
    public var kind: MessagingConversationKind { .init(rawValue: type) }

    private enum CodingKeys: String, CodingKey {
        case conversationId, type, counterparty, lastMsgType, lastMsgText, lastMsgSenderId, lastMsgAt, unread, muted
        case channel_id, guild_kind, guild_id, context, dmRequest
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .conversationId)
        guard id > 0 else { throw APIError.malformedResponse }
        type = try c.decodeIfPresent(Int.self, forKey: .type)
        counterparty = try c.decodeIfPresent(MessagingCounterparty.self, forKey: .counterparty)
        let own = MessagingDirectoryFacts.context(c, channel: .channel_id, space: .guild_id, kind: .guild_kind)
        var nested: MessagingDirectoryContext?
        if let box = try? c.decodeIfPresent(MessagingDirectoryContextBox.self, forKey: .context) {
            nested = box.value
        }
        directoryContext = own ?? nested ?? counterparty?.directoryContext
        // The server never keeps a removed message in `lastMsgText` and marks a recalled one `[消息已撤回]`,
        // so the text is kept. Who may read it (blocked people) is decided by `MessagingConversationLine`.
        // An unreadable shape only drops that field, never the row.
        lastMessageType = try? c.decodeIfPresent(Int.self, forKey: .lastMsgType)
        let text = (try? c.decodeIfPresent(String.self, forKey: .lastMsgText))?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        lastMessageText = (text?.isEmpty ?? true) ? nil : text
        lastMessageSender = Self.sender(c)
        lastMessageAt = try c.decodeIfPresent(MessagingWireText.self, forKey: .lastMsgAt)?.value
        unread = try c.decodeIfPresent(Int.self, forKey: .unread)
        guard unread.map({ $0 >= 0 }) ?? true else { throw APIError.malformedResponse }
        if let value = try? c.decode(Int.self, forKey: .muted), value == 0 || value == 1 {
            muted = value == 1
        } else if let value = try? c.decode(String.self, forKey: .muted), value == "0" || value == "1" {
            muted = value == "1"
        } else { muted = nil }
        dmRequest = MessagingDMRequest.decode(c, forKey: .dmRequest)
    }
    public init(id: Int, type: Int? = 4, counterparty: MessagingCounterparty?,
                lastMessageAt: String? = nil, unread: Int? = nil, muted: Bool? = nil,
                lastMessageType: Int? = nil, lastMessageText: String? = nil,
                lastMessageSender: MessagingLastSender = .notSent, dmRequest: MessagingDMRequest? = nil) {
        self.dmRequest = dmRequest
        self.id = id
        self.type = type
        self.counterparty = counterparty
        self.directoryContext = counterparty?.directoryContext
        self.lastMessageType = lastMessageType
        let text = lastMessageText?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.lastMessageText = (text?.isEmpty ?? true) ? nil : text
        self.lastMessageSender = lastMessageSender
        self.lastMessageAt = lastMessageAt
        self.unread = unread
        self.muted = muted
    }

    /// Key missing → `.notSent`; JSON null → `.nobody`; a positive member id → `.member`. Anything else is unreadable
    /// and treated as not sent (the stricter case), never as `.nobody`.
    private static func sender(_ c: KeyedDecodingContainer<CodingKeys>) -> MessagingLastSender {
        guard c.contains(.lastMsgSenderId) else { return .notSent }
        if (try? c.decodeNil(forKey: .lastMsgSenderId)) == true { return .nobody }
        if let id = try? c.decode(Int.self, forKey: .lastMsgSenderId), id > 0 { return .member(id) }
        if let text = try? c.decode(String.self, forKey: .lastMsgSenderId), text.allSatisfy({ $0.isASCII && $0.isNumber }),
           let id = Int(text), id > 0 { return .member(id) }
        return .notSent
    }
}

/// Descriptions, dumps and crash data never carry the text of a message.
extension MessagingConversation: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public var description: String {
        "MessagingConversation(id: \(id), kind: \(kind), text: \(lastMessageText == nil ? "nil" : "<redacted>"))"
    }
    public var debugDescription: String { description }
    public var customMirror: Mirror {
        Mirror(self, children: ["id": id, "type": type as Any, "lastMessageType": lastMessageType as Any,
                                "lastMessageText": lastMessageText == nil ? "nil" : "<redacted>",
                                "lastMessageAt": lastMessageAt as Any, "unread": unread as Any, "muted": muted as Any],
               displayStyle: .struct)
    }
}

/// Exact server statuses; absent/malformed/future values never imply visibility.
public enum MessagingMessageStatus: Equatable, Sendable {
    case normal, recalled, blocked, unknown
    public init(wireValue: Int?) {
        switch wireValue {
        case 0: self = .normal
        case 1: self = .recalled
        case 2: self = .blocked
        default: self = .unknown
        }
    }
}

public struct MessagingMessage: Decodable, Equatable, Identifiable, Sendable {
    public let status: MessagingMessageStatus
    public var isPayloadVisible: Bool { status == .normal }
    public let id: Int
    public let conversationID: Int
    public let senderID: Int?
    public let type: Int?
    public let content: String?
    public let extraJSON: String?
    public let createdAt: String?
    public let senderName: String?
    public let senderAvatar: String?
    public var card: MessagingCard? { isPayloadVisible && type == 3 ? MessagingCard.parse(extraJSON, fallbackTitle: content) : nil }

    private enum CodingKeys: String, CodingKey {
        case id, conversationId, senderId, msgType, content, extraJson, createTime, senderName, senderAvatar, status
    }
    /// A withheld placeholder (payload discarded, as for an unknown server status). Total: it cannot fail.
    init(withheldID id: Int, conversationID: Int) {
        self.id = max(1, id); self.conversationID = max(1, conversationID)
        status = .unknown; createdAt = nil
        senderID = nil; type = nil; content = nil; extraJSON = nil; senderName = nil; senderAvatar = nil
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        conversationID = try c.decode(Int.self, forKey: .conversationId)
        guard id > 0, conversationID > 0 else { throw APIError.malformedResponse }
        status = .init(wireValue: try? c.decode(Int.self, forKey: .status))
        createdAt = try c.decodeIfPresent(MessagingWireText.self, forKey: .createTime)?.value
        // Discard withheld payload at the trust boundary, not merely in Text views.
        // This also prevents card parsing, media URLs, poll references, search and
        // accessibility values from retaining content hidden by the server status.
        guard status == .normal else {
            senderID = nil; type = nil; content = nil; extraJSON = nil
            senderName = nil; senderAvatar = nil
            return
        }
        senderID = try c.decodeIfPresent(Int.self, forKey: .senderId)
        guard senderID.map({ $0 >= 0 }) ?? true else { throw APIError.malformedResponse }
        type = try c.decodeIfPresent(Int.self, forKey: .msgType)
        content = try c.decodeIfPresent(String.self, forKey: .content)
        extraJSON = try c.decodeIfPresent(String.self, forKey: .extraJson)
        senderName = try c.decodeIfPresent(String.self, forKey: .senderName)
        senderAvatar = try c.decodeIfPresent(String.self, forKey: .senderAvatar)
    }
}

/// Server list order is already oldest → newest; a cursor is opaque, never an ID calculation.
public struct MessagingPage: Decodable, Equatable {
    public let messages: [MessagingMessage]
    public let nextCursor: Int?
    public let hasMore: Bool
    /// Source listMessages: either side blocked / this account blocked the peer.
    /// Only literal JSON booleans count; absent or other values stay unknown (nil).
    public let blocked: Bool?
    public let blockedByMe: Bool?
    /// 12-19 #46: the chat's message request for this reader (`ImServiceImpl.listMessages` `dmRequest`).
    public let dmRequest: MessagingDMRequest?
    /// True only when the answer has the `dmRequest` key at all (null included): a server with message requests on.
    /// Without it the page stays as before (MP `_applyDmRequest`).
    public let carriesDMRequest: Bool
    private enum CodingKeys: String, CodingKey { case list, nextCursor, hasMore, blocked, blockedByMe, dmRequest }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        carriesDMRequest = c.contains(.dmRequest)
        dmRequest = MessagingDMRequest.decode(c, forKey: .dmRequest)
        messages = try c.decode([MessagingMessage].self, forKey: .list)
        nextCursor = try c.decodeIfPresent(Int.self, forKey: .nextCursor)
        hasMore = try c.decodeFlag(forKey: .hasMore)
        blocked = try? c.decode(Bool.self, forKey: .blocked)
        blockedByMe = try? c.decode(Bool.self, forKey: .blockedByMe)
        guard nextCursor.map({ $0 >= 0 }) ?? true, !hasMore || (nextCursor ?? 0) > 0 else {
            throw APIError.malformedResponse
        }
    }
}

/// Only a display projection. Never dispatch card actions, links, business IDs or buttons.
public struct MessagingCard: Equatable {
    public enum Kind: Equatable { case location, route, signup, generic }
    public let kind: Kind
    public let title: String?
    public let subtitle: String?
    public let meta: String?
    public let topicID: Int?
    public let address: String?
    public let latitude: Double?
    public let longitude: Double?
    public let buttonLabels: [String]
    public let result: MessagingCardResult?
    /// Official in-app notice id (`bcId`). Present only when the card can report a click.
    public let broadcastID: Int?

    public static func parse(_ raw: String?, fallbackTitle: String?) -> Self? {
        guard let raw, let data = raw.data(using: .utf8),
              let j = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
        func text(_ value: Any?) -> String? {
            guard let value else { return nil }
            let string: String
            if let s = value as? String { string = s }
            else if let n = value as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() { string = n.stringValue }
            else { return nil }
            let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        func number(_ value: Any?) -> Double? { text(value).flatMap(Double.init) }
        let type = text(j["cardType"]) ?? "generic"
        let broadcastID = Self.broadcastID(j["bcId"])
        if type == "location" {
            let lat = number(j["lat"]), lng = number(j["lng"])
            let valid = lat.map { $0.isFinite && (-90...90).contains($0) } == true
                && lng.map { $0.isFinite && (-180...180).contains($0) } == true
            guard text(j["name"]) != nil || valid else { return nil }
            return Self(kind: .location, title: text(j["name"]), subtitle: nil, meta: nil,
                        topicID: nil, address: text(j["address"]), latitude: valid ? lat : nil,
                        longitude: valid ? lng : nil, buttonLabels: [], result: nil, broadcastID: broadcastID)
        }
        if type == "route" || type == "signup" {
            let id = text(j["topicId"]).flatMap(Int.init).flatMap { $0 > 0 ? $0 : nil }
            // Some source cards have only an action. Preserve a static placeholder,
            // without interpreting that action as a native route or a network request.
            guard id != nil || text(j["action"]) != nil else { return nil }
            return Self(kind: type == "route" ? .route : .signup, title: nil, subtitle: nil,
                        meta: nil, topicID: id, address: nil, latitude: nil, longitude: nil,
                        buttonLabels: [], result: nil, broadcastID: broadcastID)
        }
        let labels = (j["buttons"] as? [[String: Any]] ?? []).compactMap { text($0["text"]) }
        let result = (j["result"] as? [String: Any]).flatMap { row -> MessagingCardResult? in
            let result = MessagingCardResult(taskID: text(row["taskId"]), businessID: text(row["bizId"]),
                outcome: text(row["outcome"]), reason: text(row["reason"]), followUp: text(row["followUp"]))
            return result.isEmpty ? nil : result
        }
        let title = text(j["title"]) ?? text(fallbackTitle)
        // Row 3 of server-notices-1226: a team status card (InAppNotifyChannel `teamStatus`) carries the team's name only
        // as `teamTitle` and no team id, so it names the team and opens nothing.
        let subtitle = text(j["sub"]) ?? (type == "teamStatus" ? text(j["teamTitle"]) : nil), meta = text(j["meta"])
        guard title != nil || subtitle != nil || meta != nil || !labels.isEmpty
                || result != nil || text(j["action"]) != nil || broadcastID != nil else { return nil }
        return Self(kind: .generic, title: title, subtitle: subtitle, meta: meta, topicID: nil,
                    address: nil, latitude: nil, longitude: nil, buttonLabels: labels, result: result, broadcastID: broadcastID)
    }

    /// `bcId` is a positive integer. Anything else is not a click target.
    static func broadcastID(_ value: Any?) -> Int? {
        // No `as? Int` first: on Darwin a JSON `true` bridges to Int 1. The NSNumber branch rejects CFBoolean.
        if let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() {
            let int = number.intValue
            guard int > 0, number.stringValue == String(int) else { return nil }
            return int
        }
        if let string = value as? String {
            let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let int = Int(trimmed), int > 0, String(int) == trimmed else { return nil }
            return int
        }
        return nil
    }
}

/// Best-effort official notice click from an in-app card (`bcId`). The mini-program posts
/// `{channel:"inapp"}` and ignores failure. The host adds the session token; this does not pick a host.
/// 12-19 #46 message request (chengyin `ImSendPolicyServiceImpl.project`): `role` RECIPIENT or REQUESTER, `status`
/// PENDING, DECLINED or ACCEPTED (a requester always reads PENDING; an accepted request is not sent at all).
public struct MessagingDMRequest: Equatable, Sendable {
    public enum State: Equatable, Sendable {
        /// Nothing to decide: the chat is as before.
        case none
        /// The reader received it and has not accepted it (pending or declined earlier): 拒绝 / 接受.
        case incoming
        /// The reader sent it and waits for the other person (等待对方接受).
        case waiting
    }

    public let role: String
    public let status: String

    public init(role: String, status: String) {
        self.role = role
        self.status = status
    }

    /// MP `dmState`: the recipient decides a pending or declined request; the requester waits until it is accepted.
    public var state: State {
        if role == "RECIPIENT" && (status == "PENDING" || status == "DECLINED") { return .incoming }
        if role == "REQUESTER" && status != "ACCEPTED" { return .waiting }
        return .none
    }

    /// MP `isIncomingRequest`: only RECIPIENT + PENDING rows go under 消息请求 in the list.
    public var isIncomingPending: Bool { role == "RECIPIENT" && status == "PENDING" }

    private struct Wire: Decodable {
        let role: String?
        let status: String?
    }

    /// JSON null, a missing key, another shape or an empty role or status: nil.
    static func decode<Key: CodingKey>(_ c: KeyedDecodingContainer<Key>, forKey key: Key) -> MessagingDMRequest? {
        guard let box = (try? c.decodeIfPresent(Wire.self, forKey: key)) ?? nil else { return nil }
        let role: String = (box.role ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let status: String = (box.status ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !role.isEmpty, !status.isEmpty else { return nil }
        return MessagingDMRequest(role: role, status: status)
    }
}

/// The four results of 接受 / 拒绝 a message request.
public enum MessagingDMRequestAnswer: Equatable, Sendable {
    /// The server answered code 200.
    case done
    /// The server answered with a refusal (`IM_DM_REQUEST_NOT_FOUND`, `_FORBIDDEN`, a bad id), or the app's own gate
    /// sent nothing. `message` is the server's sentence, unfiltered: the page decides whether to show it.
    case refused(errorCode: String?, message: String?)
    /// No answer, an unreadable one, HTTP 5xx or the server's own failure (code 500, INTERNAL_ERROR, retryable): the
    /// server may have applied it. Both writes are idempotent on the server, so asking again is safe.
    case notConfirmed
    case signedOut
}

/// `POST api/im/dm/request/accept` and `…/decline` (ApiImController `dmAccept` / `dmDecline`, form `conversation_id`),
/// the same multipart form every other messaging call sends. `ReleaseReviewedRouteAdmission` admits exactly this form.
public enum IMDMRequestDecision {
    public static let acceptPath = "api/im/dm/request/accept"
    public static let declinePath = "api/im/dm/request/decline"
    public static let field = "conversation_id"

    public static func request(baseURL: URL, conversationID: Int, accept: Bool, token: String,
                               boundary: String = UUID().uuidString) -> URLRequest? {
        guard conversationID > 0 else { return nil }
        let url: URL = baseURL.appendingPathComponent(accept ? acceptPath : declinePath)
        return try? AuthRequestBuilder.makeFormRequest(url: url, fields: [field: String(conversationID)], token: token, boundary: boundary)
    }

    private struct Reply: Decodable {
        let code: Int?
        let msg: String?
        let errorCode: String?
        let retryable: Bool?
    }

    /// The server's answer as one of the four results (`AjaxResult`: HTTP 200 with its own `code`).
    public static func answer(data: Data, status: Int) -> MessagingDMRequestAnswer {
        if status == 401 { return .signedOut }
        if status >= 500 || status < 200 { return .notConfirmed }
        let reply: Reply? = try? JSONDecoder().decode(Reply.self, from: data)
        if !(200..<300).contains(status) {
            return .refused(errorCode: reply?.errorCode, message: reply?.msg)
        }
        guard let reply, let code = reply.code else { return .notConfirmed }
        if code == 200 { return .done }
        if code == 401 { return .signedOut }
        let errorCode: String? = reply.errorCode?.trimmingCharacters(in: .whitespacesAndNewlines)
        if code >= 500 || reply.retryable == true || errorCode == "INTERNAL_ERROR" || errorCode == "UPSTREAM_UNAVAILABLE" {
            return .notConfirmed
        }
        return .refused(errorCode: errorCode, message: reply.msg)
    }
}

public extension MessagingSessionReader {
    /// 接受 (`accept`) or 拒绝 a message request of `conversationID`, once, with the signed-in member's own token.
    func decideDMRequest(conversationID: Int, accept: Bool) async -> MessagingDMRequestAnswer {
        guard let hold = directoryTransportHold() else { return .signedOut }
        guard let request = IMDMRequestDecision.request(baseURL: hold.configuration.baseURL, conversationID: conversationID,
                                                        accept: accept, token: hold.token) else {
            return .refused(errorCode: nil, message: nil)
        }
        do {
            let (data, status) = try await hold.transport.send(request)
            return IMDMRequestDecision.answer(data: data, status: status)
        } catch let error as APIError where error == .notConfigured {
            // A gate refused it before it left the phone: nothing was sent.
            return .refused(errorCode: nil, message: nil)
        } catch let error as APIError where error == .unauthorized {
            return .signedOut
        } catch {
            return .notConfirmed
        }
    }
}

public enum IMBroadcastClick {
    /// The one body the click sends; `ReleaseReviewedRouteAdmission.exactJSONBodies` admits exactly these bytes.
    public static let body = Data(#"{"channel":"inapp"}"#.utf8)
    public static func request(baseURL: URL, id: Int) -> URLRequest? {
        guard id > 0 else { return nil }
        var request = URLRequest(url: baseURL.appendingPathComponent("api/official/broadcast/\(id)/click"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = body
        return request
    }
}

public struct MessagingCardResult: Equatable {
    public let taskID: String?
    public let businessID: String?
    public let outcome: String?
    public let reason: String?
    public let followUp: String?
    public var isEmpty: Bool { [taskID, businessID, outcome, reason, followUp].allSatisfy { $0 == nil } }
}

private struct MessagingDirectoryContextBox: Decodable {
    let value: MessagingDirectoryContext?
    private enum CodingKeys: String, CodingKey { case channel_id, guild_kind, guild_id }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        value = MessagingDirectoryFacts.context(c, channel: .channel_id, space: .guild_id, kind: .guild_kind)
    }
}

private struct MessagingWireText: Decodable {
    let value: String
    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let text = try? c.decode(String.self) { value = text }
        else if let number = try? c.decode(Int.self) { value = String(number) }
        else { throw APIError.malformedResponse }
    }
}


/// Who wrote the text in `lastMsgText`, as the conversation list says it.
/// Three cases on purpose: an older server never sends the key, so "not said" is not "nobody".
public enum MessagingLastSender: Equatable, Sendable {
    /// The key is missing (or unreadable): this server does not say who wrote the text.
    case notSent
    /// JSON null: no message, or a system message.
    case nobody
    /// The member id of the author.
    case member(Int)
}

public enum MessagingLineLanguage: Equatable, Sendable {
    case zh, en
}

/// The second line of a chat row in 消息, the channel page and notifications. Pure: no I/O, no logging.
/// nil means the row has no second line; it never stands in a kind of chat (私信 / 群聊) or an invented text.
public enum MessagingConversationLine {
    /// Server markers that stand alone or start the text, as the approved HTML shows them (`CH.preview`): Chinese keeps
    /// the marker as sent, English says the same in brackets. Longer markers first (`[系统卡片]` before `[卡片]`).
    static let markers: [(marker: String, en: String)] = [
        ("[系统卡片]", "[Card]"),
        ("[报名卡]", "[Sign-up card]"),
        ("[图片]", "[Photo]"),
        ("[语音]", "[Voice]"),
        ("[位置]", "[Location]"),
        ("[路线]", "[Route]"),
        ("[投票]", "[Poll]"),
        ("[卡片]", "[Card]"),
    ]
    static let recalledMarker = "[消息已撤回]"

    /// `viewerMemberID`: the account the list was read for. When the server names that member as the author, the line
    /// starts with 你： / You: (not for a recalled message, not when the server does not say who wrote it).
    public static func line(for conversation: MessagingConversation,
                            blockedMemberIDs: Set<Int>,
                            language: MessagingLineLanguage,
                            viewerMemberID: Int? = nil) -> String? {
        guard let raw = conversation.lastMessageText else { return nil }
        guard visible(conversation, blockedMemberIDs: blockedMemberIDs) else { return nil }
        let flat = oneLine(raw)
        guard !flat.isEmpty else { return nil }
        if flat.hasPrefix(recalledMarker) {
            // A recalled message: the old text never shows, whatever follows the marker.
            return language == .zh ? "消息已撤回" : "Message recalled"
        }
        var text = flat
        if language == .en, let entry = markers.first(where: { flat.hasPrefix($0.marker) }) {
            let rest = flat.dropFirst(entry.marker.count).trimmingCharacters(in: .whitespaces)
            text = rest.isEmpty ? entry.en : entry.en + " " + rest
        }
        if let viewer = viewerMemberID, viewer > 0, case .member(let author) = conversation.lastMessageSender, author == viewer {
            text = (language == .zh ? "你：" : "You: ") + text
        }
        return text
    }

    /// Whether the reader may see the last text at all.
    static func visible(_ conversation: MessagingConversation, blockedMemberIDs: Set<Int>) -> Bool {
        switch conversation.kind {
        case .direct:
            if let peer = conversation.counterparty?.id, peer > 0, blockedMemberIDs.contains(peer) { return false }
            if case .member(let author) = conversation.lastMessageSender, blockedMemberIDs.contains(author) { return false }
            return true
        case .system, .merchant:
            // Written by the platform or a merchant account, never by a member the reader can block.
            if case .member(let author) = conversation.lastMessageSender, blockedMemberIDs.contains(author) { return false }
            return true
        case .group, .unknown:
            switch conversation.lastMessageSender {
            case .member(let author): return !blockedMemberIDs.contains(author)
            case .nobody: return true
            case .notSent: return blockedMemberIDs.isEmpty
            }
        }
    }

    /// Line breaks (and runs of white space around them) become one space; the result is trimmed.
    static func oneLine(_ text: String) -> String {
        let parts = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return parts.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
