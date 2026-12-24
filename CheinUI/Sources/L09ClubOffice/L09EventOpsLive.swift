import CheinRoute
import Foundation

// MARK: - Live data seam for `club-event-ops` (活动运营, wave 2)
//
// The app's `L09ClubOfficeLive` conforms in App/CheinDataL09ClubOfficeEventOpsLive.swift, ordering the same governance
// reads the old `ClubOpsEventView` hub made: `access/me` (who may manage / check in), `event-ops/topics`,
// `event-ops/series/list`, the club's members (leaders), and for one session `occurrence/status` and `event-ops/roster`.
// Writes (`series/create`, `series/update-future`, `cancel`, `attendance/correct`) go through the same governance
// prepare + confirm the old page used; `L09EventOpsWrites` says which of them this build may send.
// When nothing is registered the page keeps the prototype sample data.

/// One topic a session can be opened for (`event-ops/topics`).
public struct L09EventTopic: Sendable, Equatable, Identifiable {
    public let id: Int
    /// nil when the server sent no name (未命名主题).
    public let name: String?
    /// 「M月d日–M月d日」 in Chinese and English; nil for 日期未定.
    public let rangeZh: String?
    public let rangeEn: String?
    /// 自有 (this club's own topic) or 合作.
    public let ownClub: Bool
    /// The checkout price without the currency sign (`128`); nil when the read sent none.
    public let priceText: String?
    /// True for a price at or below zero (免费).
    public let free: Bool
    public let meetingPoint: String?
    public let sessionTicketCount: Int
    /// The no-online-payment warning, empty when payment works.
    public let paymentNotice: String

    public init(id: Int, name: String?, rangeZh: String?, rangeEn: String?, ownClub: Bool, priceText: String?, free: Bool,
                meetingPoint: String?, sessionTicketCount: Int, paymentNotice: String) {
        self.id = id
        self.name = name
        self.rangeZh = rangeZh
        self.rangeEn = rangeEn
        self.ownClub = ownClub
        self.priceText = priceText
        self.free = free
        self.meetingPoint = meetingPoint
        self.sessionTicketCount = sessionTicketCount
        self.paymentNotice = paymentNotice
    }
}

/// One series row (`event-ops/series/list`).
public struct L09EventSeries: Sendable, Equatable, Identifiable {
    public let id: Int
    public let topicID: Int
    public let topicName: String?
    /// `ONCE`, `WEEKLY` or `CUSTOM_DATES`.
    public let recurrence: String
    public let waitlistEnabled: Bool?
    /// The series' `version`, sent back as `expectedVersion` by `series/update-future`.
    public let version: Int?
    /// What `series/update-future` resends unchanged (read only while editing).
    public let leadMemberID: Int?
    public let capacity: Int?
    public let offerMinutes: Int?

    public init(id: Int, topicID: Int, topicName: String?, recurrence: String, waitlistEnabled: Bool?,
                version: Int? = nil, leadMemberID: Int? = nil, capacity: Int? = nil, offerMinutes: Int? = nil) {
        self.id = id
        self.topicID = topicID
        self.topicName = topicName
        self.recurrence = recurrence
        self.waitlistEnabled = waitlistEnabled
        self.version = version
        self.leadMemberID = leadMemberID
        self.capacity = capacity
        self.offerMinutes = offerMinutes
    }
}

/// One club member who can lead a session (`club/governance/members`).
public struct L09EventLead: Sendable, Equatable, Identifiable {
    public let id: Int
    /// nil when the member has no nickname.
    public let name: String?

    public init(id: Int, name: String?) {
        self.id = id
        self.name = name
    }
}

/// One dated session of a series (`event-ops/series/occurrences`).
public struct L09EventOccurrence: Sendable, Equatable, Identifiable {
    public let id: Int
    public let activityID: Int?
    /// The session's moment; nil when the server's value did not parse.
    public let at: Date?
    /// The server's own text when `at` is nil.
    public let rawText: String?
    /// The IANA zone the server names for this session, if any.
    public let timeZoneID: String?
    public let cancelled: Bool
    public let editable: Bool?
    public let signupCount: Int?
    public let refundedCount: Int?

    public init(id: Int, activityID: Int?, at: Date?, rawText: String?, timeZoneID: String?, cancelled: Bool,
                editable: Bool?, signupCount: Int?, refundedCount: Int?) {
        self.id = id
        self.activityID = activityID
        self.at = at
        self.rawText = rawText
        self.timeZoneID = timeZoneID
        self.cancelled = cancelled
        self.editable = editable
        self.signupCount = signupCount
        self.refundedCount = refundedCount
    }
}

/// One session opened from 日期清单: the same page with `activityId` (本场管理, 本场名册, 到场).
enum L09EventOpsSession {
    /// The session a row opens: none for a date without an activity, or for the session that is already open.
    static func target(activityID: Int?, open: Int?) -> Int? {
        guard let activityID, activityID > 0, activityID != open else { return nil }
        return activityID
    }

    /// The page's query; `when` is the row's own date, shown over the session.
    static func query(clubID: Int, activityID: Int, when: String) -> String {
        let text: String = when.replacingOccurrences(of: "&", with: " ").replacingOccurrences(of: "=", with: " ")
        return "?clubId=\(clubID)&activityId=\(activityID)&when=\(text)"
    }
}

/// Which writes this build may send for this club (the coordinator's `canDispatch`). A closed write is said before
/// the form is filled in, never after.
public struct L09EventOpsWrites: Sendable, Equatable {
    public let create: Bool
    public let update: Bool
    /// 取消本场: the build may send it and the user's market is not the US (refunds for US events aren't decided).
    public let canCancel: Bool
    public let mark: Bool
    /// A cancel of this session was sent before and has no answer yet (its lock is held, also after a restart):
    /// the page opens in 结果待确认 with 刷新 and offers no 取消本场.
    public let cancelPending: Bool

    public init(create: Bool, update: Bool, canCancel: Bool, mark: Bool, cancelPending: Bool = false) {
        self.create = create
        self.update = update
        self.canCancel = canCancel
        self.mark = mark
        self.cancelPending = cancelPending
    }

    public static let closed = L09EventOpsWrites(create: false, update: false, canCancel: false, mark: false)
}

/// The series fields the form sends, already in the server's wire form (date and time as the server must read them).
public struct L09EventSeriesBody: Sendable, Equatable {
    public let topicID: Int
    /// `ONCE`, `WEEKLY` or `CUSTOM_DATES`.
    public let recurrence: String
    /// `yyyy-MM-dd`.
    public let startDate: String
    /// `HH:mm`.
    public let startTime: String
    public let occurrenceCount: Int
    /// Only for `CUSTOM_DATES`.
    public let customDates: [String]?
    public let capacity: Int?
    /// nil: the club's owner.
    public let leadMemberID: Int?
    public let waitlistEnabled: Bool
    public let offerMinutes: Int
    /// IANA name; only while the server's `clubEventTimezone` switch is on (update-future: the series' own zone).
    public let timeZoneID: String?

    public init(topicID: Int, recurrence: String, startDate: String, startTime: String, occurrenceCount: Int,
                customDates: [String]?, capacity: Int?, leadMemberID: Int?, waitlistEnabled: Bool, offerMinutes: Int,
                timeZoneID: String?) {
        self.topicID = topicID
        self.recurrence = recurrence
        self.startDate = startDate
        self.startTime = startTime
        self.occurrenceCount = occurrenceCount
        self.customDates = customDates
        self.capacity = capacity
        self.leadMemberID = leadMemberID
        self.waitlistEnabled = waitlistEnabled
        self.offerMinutes = offerMinutes
        self.timeZoneID = timeZoneID
    }
}

public enum L09EventOpsWrite: Sendable, Equatable {
    case create(L09EventSeriesBody)
    case update(seriesID: Int, expectedVersion: Int, body: L09EventSeriesBody)
    case cancel(activityID: Int, reason: String)
    /// `arrived` true for 到场, false for 未到场; `expectedVersion` is the roster row's `correctionVersion`.
    case mark(activityID: Int, memberID: Int, arrived: Bool, expectedVersion: Int)
}

public enum L09EventOpsWriteResult: Sendable, Equatable {
    /// The server applied it; `id` is the new series when the answer names it.
    case done(id: Int?)
    /// The server said no, with its own text (empty when it sent none).
    case refused(message: String)
    /// `series/update-future`: the series changed elsewhere.
    case conflict
    /// Sent, but no answer that says whether it was applied.
    case notConfirmed
    /// Sent and held (a cancel): the server's text when it refused, empty otherwise. Nothing may be sent again.
    case pending(message: String)
    /// Not sent: no connection.
    case network
    case signedOut
    /// This build may not send it.
    case unavailable
}

/// 查看结果 after a write that was not confirmed.
public enum L09EventOpsCheck: Sendable, Equatable {
    /// Create: the original was applied.
    case created(id: Int?)
    /// Create: the server holds no such request; the form may send again with the same `requestId`.
    case absent
    /// Create: the first request arrived (its `requestId` is taken); the list shows its series, no second create.
    case exists
    /// Create: an older stored request for this theme (not this form's) was created; this form was never sent and
    /// may be sent now.
    case earlierCreated
    /// Create: an old request was refused again and the lock is gone. The page shows the list and says nothing about
    /// the old request; the next create gets a new `requestId`.
    case listOnly
    /// Edit or mark: read again; `changed` when the version moved on (内容已更新，请重新确认).
    case current(changed: Bool)
    /// Still no answer: nothing may be sent again.
    case unknown
}

/// One roster member (`event-ops/roster`).
public struct L09RosterPerson: Sendable, Equatable, Identifiable {
    public let id: Int
    public let name: String?
    /// A callable mainland mobile when the server included phones; nil otherwise.
    public let phone: String?
    /// The waitlist row's server state (waitlist bucket only).
    public let waitState: String?
    /// The row's `correctionVersion` (`attendance/correct` sends it back); nil when the server sent none.
    public let correctionVersion: Int?

    public init(id: Int, name: String?, phone: String?, waitState: String?, correctionVersion: Int? = nil) {
        self.id = id
        self.name = name
        self.phone = phone
        self.waitState = waitState
        self.correctionVersion = correctionVersion
    }
}

/// The roster buckets `registered`, `waitlist`, `arrived`, `noShow`, and the correction window the server sent.
public struct L09EventRoster: Sendable, Equatable {
    public let buckets: [String: [L09RosterPerson]]
    public let correctionStart: String?
    public let correctionEnd: String?
    /// The window's `operable` as the server sent it; nil when it sent none.
    public let correctionOpen: Bool?

    public init(buckets: [String: [L09RosterPerson]], correctionStart: String?, correctionEnd: String?, correctionOpen: Bool? = nil) {
        self.buckets = buckets
        self.correctionStart = correctionStart
        self.correctionEnd = correctionEnd
        self.correctionOpen = correctionOpen
    }
}

/// The hub in one read pass. A nil list is a failed read of that part (the page's inline error); the hub itself
/// fails only when `access/me` fails.
public struct L09EventOpsHub: Sendable, Equatable {
    public let canManage: Bool
    public let canCheckin: Bool
    public let topics: [L09EventTopic]?
    public let series: [L09EventSeries]?
    /// nil when no session is open or the roster read failed (`rosterFailed`).
    public let roster: L09EventRoster?
    public let rosterFailed: Bool
    /// The session's cancellation (`occurrence/status`): nil while active or unknown.
    public let cancelled: Bool
    public let cancelReason: String?
    /// Who can lead a session (the club's members); empty when the read failed (the owner default stays).
    public let leads: [L09EventLead]
    /// The writes this build may send.
    public let writes: L09EventOpsWrites
    /// The server's `clubEventTimezone` switch; false when missing.
    public let zoneSwitch: Bool

    public init(canManage: Bool, canCheckin: Bool, topics: [L09EventTopic]?, series: [L09EventSeries]?, roster: L09EventRoster?,
                rosterFailed: Bool, cancelled: Bool, cancelReason: String?, leads: [L09EventLead] = [],
                writes: L09EventOpsWrites = .closed, zoneSwitch: Bool = false) {
        self.canManage = canManage
        self.canCheckin = canCheckin
        self.topics = topics
        self.series = series
        self.roster = roster
        self.rosterFailed = rosterFailed
        self.cancelled = cancelled
        self.cancelReason = cancelReason
        self.leads = leads
        self.writes = writes
        self.zoneSwitch = zoneSwitch
    }
}

@MainActor public protocol L09EventOpsData: AnyObject {
    /// `activityID` is the one session the link names (`activityId`), nil for the club hub.
    func l09EventOpsHub(clubID: Int, activityID: Int?) async -> CheinLoad<L09EventOpsHub>
    /// One write. `requestID` is kept by the page until the server has answered.
    func l09EventOpsSend(_ write: L09EventOpsWrite, clubID: Int, requestID: String) async -> L09EventOpsWriteResult
    /// 查看结果 for a write that was not confirmed; never sends it again.
    func l09EventOpsCheck(_ write: L09EventOpsWrite, clubID: Int, requestID: String) async -> L09EventOpsCheck
    /// The dated sessions of one series.
    func l09EventOpsOccurrences(clubID: Int, topicID: Int, seriesID: Int) async -> CheinLoad<[L09EventOccurrence]>
    /// The series' own zone (`series/detail` `timezone`); `.empty` when the series has none.
    func l09EventOpsSeriesZone(clubID: Int, topicID: Int, seriesID: Int) async -> CheinLoad<String>
}

public extension L09EventOpsData {
    func l09EventOpsSend(_ write: L09EventOpsWrite, clubID: Int, requestID: String) async -> L09EventOpsWriteResult { .unavailable }
    func l09EventOpsCheck(_ write: L09EventOpsWrite, clubID: Int, requestID: String) async -> L09EventOpsCheck { .unknown }
    func l09EventOpsOccurrences(clubID: Int, topicID: Int, seriesID: Int) async -> CheinLoad<[L09EventOccurrence]> { .empty }
    func l09EventOpsSeriesZone(clubID: Int, topicID: Int, seriesID: Int) async -> CheinLoad<String> { .empty }
}

enum L09EventOpsLive {
    @MainActor static var data: L09EventOpsData? { CheinData.resolve(L09EventOpsData.self) }
}
