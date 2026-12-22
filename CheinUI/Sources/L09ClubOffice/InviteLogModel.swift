import CheinDesign
import Foundation

// MARK: - invite-log · rules (`proto/pages/zz-bets-clubs/zz-invite-log.js`, spec r3-phones #ml)
//
// Pure logic, unit-tested in `InviteLogTests`:
// - grouping one session's invitations into stations and attempts (a relay: earlier ones struck, the current one last),
// - the entries of one station, newest first (an invitation that expired by itself is an entry too, 系统),
// - which entry can be withdrawn (only a waiting invitation, only for someone who may direct),
// - 再提醒一次 once a day, the day counted in the event's time zone,
// - the count in the title (stations nobody has taken yet).
// The status words are the mini-program 导演台's: 已邀请 已接受 已拒绝 已撤回 已过期 未邀请.

/// One `coop_invite` row as the page needs it. `status` is the server's code (0 待确认 … 5 已过期).
public struct InviteLogRecord: Sendable, Equatable, Identifiable {
    public enum Status: Int, Sendable, Equatable {
        case pending = 0, accepted = 1, declined = 2, withdrawn = 3, superseded = 4, expired = 5
    }

    public let id: Int
    /// `supplyStationId`; nil for an old invitation that names no station.
    public let stationID: Int?
    public let merchantName: String
    public let status: Status
    /// `createTime`.
    public let sentAt: Date
    /// Who sent it (the host or an admin), when the server says.
    public let sentBy: String?
    /// `handleTime`: when it was accepted, declined or withdrawn. nil when the server does not send it.
    public let handledAt: Date?
    /// Who withdrew it, when the server says (the merchant answers for itself).
    public let handledBy: String?
    /// `handleReason`: the merchant's reason for declining (or the director's note when withdrawing).
    public let reason: String?
    /// `expireTime`.
    public let expiresAt: Date?

    public init(id: Int, stationID: Int?, merchantName: String, status: Status, sentAt: Date, sentBy: String? = nil,
                handledAt: Date? = nil, handledBy: String? = nil, reason: String? = nil, expiresAt: Date? = nil) {
        self.id = id
        self.stationID = stationID
        self.merchantName = merchantName
        self.status = status
        self.sentAt = sentAt
        self.sentBy = sentBy
        self.handledAt = handledAt
        self.handledBy = handledBy
        self.reason = reason
        self.expiresAt = expiresAt
    }

    /// The row as it stands at `now`. The server's expiry task runs every 10 minutes, so a 待确认 row can still say 0
    /// after its `expireTime`: from that instant on it is 已过期 (系统, at `expireTime`), cannot be withdrawn or
    /// reminded, and its station offers 再找一家.
    func projected(at now: Date) -> InviteLogRecord {
        guard status == .pending, let expiresAt, now >= expiresAt else { return self }
        return InviteLogRecord(id: id, stationID: stationID, merchantName: merchantName, status: .expired, sentAt: sentAt,
                               sentBy: sentBy, handledAt: expiresAt, handledBy: nil, reason: nil, expiresAt: expiresAt)
    }

    /// The director desk's invitation model (`L09MerchantInvite`) for the same row.
    var deskStatus: L09MerchantInvite.Status {
        switch status {
        case .pending: .pending
        case .accepted: .accepted
        case .declined: .declined
        case .withdrawn: .revoked
        case .superseded, .expired: .expired
        }
    }
}

/// One station of the session, in route order.
public struct InviteLogStationRef: Sendable, Equatable, Identifiable {
    public let id: Int
    /// 1-based position on the route (第 n 站).
    public let number: Int

    public init(id: Int, number: Int) {
        self.id = id
        self.number = number
    }
}

/// A reminder that was sent (from the server once it records them; never invented on the device).
public struct InviteLogReminder: Sendable, Equatable {
    public let inviteID: Int
    public let at: Date
    public let by: String?

    public init(inviteID: Int, at: Date, by: String?) {
        self.inviteID = inviteID
        self.at = at
        self.by = by
    }
}

/// Everything the page shows for one session.
public struct InviteLogSnapshot: Sendable, Equatable {
    /// `12月25日 周五`, the server's text for the session day.
    public let sessionText: String
    /// The event's time zone: 今天 / 昨天 and once a day are counted in it.
    public let timeZone: TimeZone
    public let stations: [InviteLogStationRef]
    public let records: [InviteLogRecord]
    public let reminders: [InviteLogReminder]
    /// The host or an admin with the 导演台 right. Anyone else gets the no-permission state.
    public let canDirect: Bool

    public init(sessionText: String, timeZone: TimeZone, stations: [InviteLogStationRef], records: [InviteLogRecord],
                reminders: [InviteLogReminder] = [], canDirect: Bool) {
        self.sessionText = sessionText
        self.timeZone = timeZone
        self.stations = stations
        self.records = records
        self.reminders = reminders
        self.canDirect = canDirect
    }
}

// MARK: - Grouping

/// One station: earlier attempts (struck through) and the current one.
struct InviteLogStation: Equatable, Identifiable {
    let id: Int
    let number: Int
    /// Every invitation for this station, oldest first.
    let attempts: [InviteLogRecord]

    /// The accepted invitation if there is one, else the last one while it is still waiting.
    var current: InviteLogRecord? {
        if let accepted = attempts.last(where: { $0.status == .accepted }) { return accepted }
        if let last = attempts.last, last.status == .pending { return last }
        return nil
    }

    /// Everyone before (or instead of) the current one, oldest first: grey and struck through.
    var earlier: [InviteLogRecord] {
        guard let current else { return attempts }
        return attempts.filter { $0.id != current.id }
    }

    var isTaken: Bool { current?.status == .accepted }
    var isWaiting: Bool { current?.status == .pending }
    var isUntouched: Bool { attempts.isEmpty }

    /// The word beside the station.
    var word: InviteLogWord {
        if let current { return current.status == .accepted ? .accepted : .invited }
        guard let last = attempts.last else { return .none }
        return InviteLogWord(last.status)
    }
}

enum InviteLogWord: Equatable {
    case invited, accepted, declined, withdrawn, expired, none

    init(_ status: InviteLogRecord.Status) {
        switch status {
        case .pending: self = .invited
        case .accepted: self = .accepted
        case .declined: self = .declined
        case .withdrawn: self = .withdrawn
        case .superseded, .expired: self = .expired
        }
    }

    /// Exactly the mini-program 导演台 words.
    var copy: CheinCopy {
        switch self {
        case .invited: CheinCopy(zh: "已邀请", en: "Invited")
        case .accepted: CheinCopy(zh: "已接受", en: "Accepted")
        case .declined: CheinCopy(zh: "已拒绝", en: "Declined")
        case .withdrawn: CheinCopy(zh: "已撤回", en: "Withdrawn")
        case .expired: CheinCopy(zh: "已过期", en: "Expired")
        case .none: CheinCopy(zh: "未邀请", en: "Not invited")
        }
    }

    /// The row's text: a waiting station adds 等回复.
    var rowCopy: CheinCopy {
        self == .invited ? CheinCopy(zh: "已邀请 · 等回复", en: "Invited · waiting") : copy
    }
}

enum InviteLogGrouping {
    /// Stations in route order, each with its attempts oldest first. Records for a station the session does not list
    /// (or with no station) are left out: they belong to no stop on this route. With `now`, every row is read as it
    /// stands at that instant (`InviteLogRecord.projected(at:)`).
    static func stations(_ snapshot: InviteLogSnapshot, now: Date? = nil) -> [InviteLogStation] {
        let records = now.map { instant in snapshot.records.map { $0.projected(at: instant) } } ?? snapshot.records
        let byStation = Dictionary(grouping: records.filter { $0.stationID != nil }, by: { $0.stationID ?? 0 })
        return snapshot.stations
            .sorted { $0.number < $1.number }
            .map { ref in
                let attempts = (byStation[ref.id] ?? []).sorted { lhs, rhs in
                    lhs.sentAt != rhs.sentAt ? lhs.sentAt < rhs.sentAt : lhs.id < rhs.id
                }
                return InviteLogStation(id: ref.id, number: ref.number, attempts: attempts)
            }
    }

    /// The title's number: stations nobody has taken yet.
    static func openCount(_ stations: [InviteLogStation]) -> Int {
        stations.filter { !$0.isTaken }.count
    }

    static func title(_ stations: [InviteLogStation]) -> CheinCopy {
        let open = openCount(stations)
        if open == 0 { return CheinCopy(zh: "每站都有人接了", en: "Every stop is taken") }
        return CheinCopy(zh: "\(open) 站还没人接", en: open == 1 ? "1 stop still open" : "\(open) stops still open")
    }
}

// MARK: - Entries of one station

struct InviteLogEntry: Equatable, Identifiable {
    enum Kind: Equatable { case invite, accept, decline, withdraw, supersede, expire, remind }
    enum Actor: Equatable {
        case person(String)
        case merchant
        case system
        /// The server did not say who.
        case unknown
    }

    let kind: Kind
    let record: InviteLogRecord
    let actor: Actor
    /// nil when the server did not send the time (the entry then sits right above its invitation).
    let at: Date?
    let reason: String?
    /// Breaks ties: within one invitation, later steps have a higher order.
    let order: Int

    var id: String { "\(record.id)-\(kind)-\(order)" }
    /// Sort key: the entry's time, or its invitation's time when unknown.
    var sortDate: Date { at ?? record.sentAt }

    var what: CheinCopy {
        let name = record.merchantName
        switch kind {
        case .invite: return CheinCopy(zh: "邀请了\(name)", en: "Invited \(name)")
        case .accept: return CheinCopy(zh: "\(name)接受了", en: "\(name) accepted")
        case .decline: return CheinCopy(zh: "\(name)拒绝了", en: "\(name) declined")
        case .withdraw: return CheinCopy(zh: "撤回了\(name)", en: "Withdrew \(name)")
        case .supersede: return CheinCopy(zh: "\(name)的邀请失效了", en: "\(name)’s invitation lapsed")
        case .expire: return CheinCopy(zh: "\(name)过期了", en: "\(name) expired")
        case .remind: return CheinCopy(zh: "提醒了\(name)", en: "Reminded \(name)")
        }
    }

    var who: CheinCopy {
        switch actor {
        case .person(let name): CheinCopy(zh: name, en: name)
        case .merchant: CheinCopy(zh: "商家", en: "Merchant")
        case .system: CheinCopy(zh: "系统", en: "System")
        case .unknown: CheinCopy(zh: "主办方", en: "Host")
        }
    }
}

enum InviteLogTimeline {
    /// Every entry of one station, newest first. Same instant: the later step of the same invitation first, then the
    /// newer invitation.
    static func entries(_ station: InviteLogStation, reminders: [InviteLogReminder]) -> [InviteLogEntry] {
        var out: [InviteLogEntry] = []
        for record in station.attempts {
            let sender: InviteLogEntry.Actor = record.sentBy.map { InviteLogEntry.Actor.person($0) } ?? .unknown
            out.append(InviteLogEntry(kind: .invite, record: record, actor: sender, at: record.sentAt, reason: nil, order: 0))
            let mine = reminders.filter { $0.inviteID == record.id }.sorted { $0.at < $1.at }
            for (index, reminder) in mine.enumerated() {
                out.append(InviteLogEntry(kind: .remind, record: record, actor: reminder.by.map { InviteLogEntry.Actor.person($0) } ?? .unknown,
                                          at: reminder.at, reason: nil, order: 1 + index))
            }
            let last = 1 + mine.count
            switch record.status {
            case .pending:
                break
            case .accepted:
                out.append(InviteLogEntry(kind: .accept, record: record, actor: .merchant, at: record.handledAt, reason: nil, order: last))
            case .declined:
                out.append(InviteLogEntry(kind: .decline, record: record, actor: .merchant, at: record.handledAt,
                                          reason: trimmed(record.reason), order: last))
            case .withdrawn:
                let by: InviteLogEntry.Actor = record.handledBy.map { InviteLogEntry.Actor.person($0) } ?? sender
                out.append(InviteLogEntry(kind: .withdraw, record: record, actor: by, at: record.handledAt, reason: nil, order: last))
            case .superseded:
                out.append(InviteLogEntry(kind: .supersede, record: record, actor: .system, at: record.handledAt, reason: nil, order: last))
            case .expired:
                out.append(InviteLogEntry(kind: .expire, record: record, actor: .system,
                                          at: record.handledAt ?? record.expiresAt, reason: nil, order: last))
            }
        }
        return out.sorted { lhs, rhs in
            if lhs.sortDate != rhs.sortDate { return lhs.sortDate > rhs.sortDate }
            if lhs.record.id == rhs.record.id { return lhs.order > rhs.order }
            if lhs.record.sentAt != rhs.record.sentAt { return lhs.record.sentAt > rhs.record.sentAt }
            return lhs.record.id > rhs.record.id
        }
    }

    private static func trimmed(_ text: String?) -> String? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }
}

// MARK: - Withdraw and remind

enum InviteLogRules {
    /// Only a waiting invitation can be withdrawn, and only by someone who may direct.
    static func canWithdraw(_ record: InviteLogRecord, canDirect: Bool) -> Bool {
        canDirect && record.status == .pending
    }

    /// The entry that carries the 撤回 button: the newest entry, while it belongs to the waiting invitation.
    static func withdrawEntryID(_ entries: [InviteLogEntry], station: InviteLogStation, canDirect: Bool) -> String? {
        guard let first = entries.first, let current = station.current,
              first.record.id == current.id, canWithdraw(current, canDirect: canDirect) else { return nil }
        return first.id
    }

    /// 再提醒一次 works once a day: not again on the same calendar day of the event's time zone.
    static func canRemind(_ record: InviteLogRecord, reminders: [InviteLogReminder], now: Date, timeZone: TimeZone,
                          canDirect: Bool) -> Bool {
        guard canWithdraw(record, canDirect: canDirect) else { return false }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return !reminders.contains { $0.inviteID == record.id && calendar.isDate($0.at, inSameDayAs: now) }
    }

    /// What a shown log belongs to: one session, read by one account (nil account = signed out). A different key
    /// means the page must drop what it shows and read again.
    static func readKey(topicID: Int?, account: String?) -> String {
        "\(topicID ?? 0)|\(account.map { "a:" + $0 } ?? "signed-out")"
    }

    /// The director's merchant picker for one station of one session. Without a session (CheinHost samples) the
    /// link carries only the station.
    static func pickerLink(topicID: Int?, stationID: Int) -> String {
        var query = ["state=merchant-invite"]
        if let topicID, topicID > 0 { query.append("topicId=\(topicID)") }
        query.append("stationId=\(stationID)")
        return "club-director?" + query.joined(separator: "&")
    }

    /// The 确定撤回 state falls back after this long (kept while VoiceOver is on: no timed controls for it).
    static let armedSeconds: Double = 3
}

// MARK: - Time text

enum InviteLogTime {
    /// 刚刚 / 今天 10:12 / 昨天 10:30 / 12月19日 10:00, counted in the event's time zone.
    static func text(_ date: Date?, now: Date, timeZone: TimeZone) -> CheinCopy? {
        guard let date else { return nil }
        if abs(now.timeIntervalSince(date)) < 60 { return CheinCopy(zh: "刚刚", en: "Just now") }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.month, .day, .hour, .minute], from: date)
        let clock = String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
        if calendar.isDate(date, inSameDayAs: now) { return CheinCopy(zh: "今天 \(clock)", en: "Today \(clock)") }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) {
            return CheinCopy(zh: "昨天 \(clock)", en: "Yesterday \(clock)")
        }
        let month = parts.month ?? 1
        let day = parts.day ?? 1
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return CheinCopy(zh: "\(month)月\(day)日 \(clock)", en: "\(months[max(0, min(11, month - 1))]) \(day) \(clock)")
    }
}
