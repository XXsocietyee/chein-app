import CheinRoute
import SwiftUI

// MARK: - Live data of official-inbox (官方活动邀约) and official-mine (我发布的)
//
// The app registers `L11OfficialOpsData` (App/CheinDataLiveRegistry.swift, `L11OfficialOpsLive`) over the calls the old
// screens use: `GET api/official/v2/party-inbox`, the inbox replies of `OfficialActionCoordinator`
// (`POST api/official/v2/parties/{id}/{ACCEPT|DECLINE|WITHDRAW}`, `…/organizer-invites/{id}/{accept|decline}`), and
// `GET api/official/my-published`. Mini-program: pages/activity/official-inbox, pages/activity/official-mine.

/// One row of the party inbox, as the server sent it. Server words (titles, summary) stay as sent.
public struct L11OpsInvite: Identifiable, Sendable, Equatable {
    public enum Role: Sendable, Equatable { case organizer, coOrganizer, fulfillmentMerchant, fulfillmentClub, sponsor, promotion, unknown }
    public enum Status: Sendable, Equatable { case invited, accepted, active, unknown }
    public enum Scope: Sendable, Equatable { case event, node, route, chapter, other }

    public let id: Int
    public let eventTitle: String?
    public let city: String?
    public let role: Role
    public let status: Status
    public let scope: Scope
    /// The service window, already in both languages (`未限定服务时段` when the server set none).
    public let window: L11LiveCopy
    public let capacity: Int?
    public let summary: String?
    public let paused: Bool
    /// The replies the server row allows (`OfficialInboxPresentation.actions`): decline + accept, withdraw, or none.
    public let actions: [L11OpsResponse]
    /// An accepted organizer: hand over first (转交主办需先邀请对方接受), never a withdraw.
    public let transferNotice: Bool

    public init(id: Int, eventTitle: String?, city: String?, role: Role, status: Status, scope: Scope, window: L11LiveCopy,
                capacity: Int?, summary: String?, paused: Bool, actions: [L11OpsResponse], transferNotice: Bool) {
        self.id = id
        self.eventTitle = eventTitle
        self.city = city
        self.role = role
        self.status = status
        self.scope = scope
        self.window = window
        self.capacity = capacity
        self.summary = summary
        self.paused = paused
        self.actions = actions
        self.transferNotice = transferNotice
    }
}

public enum L11OpsResponse: Sendable, Equatable { case accept, decline, withdraw }

/// A read of an official-ops page.
public enum L11OpsRead<Value: Sendable>: Sendable {
    case loaded(Value)
    case signedOut
    /// The server says this account may not open the page (`无官方发布权限`, 403).
    case noAccess
    /// No usable answer; the server's sentence when it sent one (shown only by `L11ServerSentence`).
    case failed(String?)
}

/// The four results of a write, plus "nothing was sent" (a read before the send failed, so 重试 is safe).
public enum L11OpsWrite: Sendable, Equatable {
    case done
    case refused(String?)
    case notSent
    /// Sent, and no answer proves what happened (timeout, lost connection, HTTP 5xx, or an earlier reply still open).
    case unconfirmed
    case signedOut
}

/// 我发布的: the events and notices of `GET api/official/my-published`, as the mini-program writes them.
public struct L11OpsPublished: Sendable, Equatable {
    public struct Event: Identifiable, Sendable, Equatable {
        public let id: Int
        public let title: String
        /// City and category (`城市待确认` when the server sent no city).
        public let meta: L11LiveCopy
        /// The owner's status (`activityStatusText(status, 'owner')`).
        public let status: L11LiveCopy
        public init(id: Int, title: String, meta: L11LiveCopy, status: L11LiveCopy) {
            self.id = id
            self.title = title
            self.meta = meta
            self.status = status
        }
    }

    public struct Notice: Identifiable, Sendable, Equatable {
        public let id: Int
        public let title: String
        /// `一起发 · 发给 玩家 / 商家 · 杭州`.
        public let line: L11LiveCopy
        public let status: L11LiveCopy
        public let sent: Bool
        /// `站内触达 N 人` from the list; the full reach is read on a tap.
        public let reach: L11LiveCopy
        public init(id: Int, title: String, line: L11LiveCopy, status: L11LiveCopy, sent: Bool, reach: L11LiveCopy) {
            self.id = id
            self.title = title
            self.line = line
            self.status = status
            self.sent = sent
            self.reach = reach
        }
    }

    public let events: [Event]
    public let notices: [Notice]
    public init(events: [Event], notices: [Notice]) {
        self.events = events
        self.notices = notices
    }
}

@MainActor
public protocol L11OfficialOpsData: AnyObject {
    var isSignedIn: Bool { get }
    func invites() async -> L11OpsRead<[L11OpsInvite]>
    /// One tap, one request: the coordinator keeps a durable lock per party, so a second reply for an unconfirmed one is
    /// never sent (it answers `.unconfirmed`).
    func respond(_ invite: L11OpsInvite, _ action: L11OpsResponse) async -> L11OpsWrite
    func published() async -> L11OpsRead<L11OpsPublished>
    /// `GET api/official/broadcast/{id}/stats`: the notice's reach line (`站内触达 N 人 · 点击 M 人` or the delivery counts).
    func noticeReach(id: Int) async -> L11OpsRead<L11LiveCopy>
}

private struct L11OfficialOpsKey: EnvironmentKey {
    static let defaultValue: (any L11OfficialOpsData)? = nil
}

extension EnvironmentValues {
    /// Set only by the live root of an official-ops page; the pictures (CheinHost, previews) keep their samples.
    var l11OfficialOps: (any L11OfficialOpsData)? {
        get { self[L11OfficialOpsKey.self] }
        set { self[L11OfficialOpsKey.self] = newValue }
    }
}

/// Which official-ops pages read the server in this build; the others keep their unavailable state.
public enum L11OfficialLive {
    public static let pageIDs: Set<String> = ["official-inbox", "official-mine"]
    public static func serves(_ pageID: String) -> Bool { pageIDs.contains(pageID) }
}

/// What the inbox page shows after a reply, per card.
enum L11OpsReplyState: Equatable {
    case failed(L11OpsResponse)
    case refused(String?)
    case unconfirmed
}

/// The reply rules of the live inbox, apart from the view so they can be tested.
enum L11OpsReplyRule {
    /// The card line after a reply; nil when the reply was applied (the list is read again).
    static func state(after write: L11OpsWrite, action: L11OpsResponse) -> L11OpsReplyState? {
        switch write {
        case .done, .signedOut: return nil
        case .refused(let sentence): return .refused(sentence)
        case .notSent: return .failed(action)
        case .unconfirmed: return .unconfirmed
        }
    }

    /// Mini-program `readbackMismatch`: after an accept the row is ACCEPTED or ACTIVE; after decline / withdraw it is gone.
    static func settled(_ rows: [L11OpsInvite], id: Int, action: L11OpsResponse) -> Bool {
        let row = rows.first { $0.id == id }
        if action == .accept { return row?.status == .accepted || row?.status == .active }
        return row == nil
    }
}
