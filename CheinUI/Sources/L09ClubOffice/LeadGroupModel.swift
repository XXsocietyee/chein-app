import CheinDesign
import Foundation

// MARK: - lead-group (带队) — values and rules
//
// HTML: proto/pages/zz-bets-clubs/zz-lead-group.js (PR #734), spec handoff/ui2-1222/r3-phones.html #rn.
// Pure values and rules, so the unit tests cover them without a view: three independent counts, self check-ins that
// can be corrected, the outbox that sends every change once and in order, minutes left across midnight, and the
// emergency numbers by region. Nothing here logs or reports anything about a person.

/// One person in the group: a first name or nickname only (never a phone number), and whether they checked
/// themselves in through 到场签到 before the start.
public struct LeadGroupPerson: Sendable, Equatable, Identifiable, Codable {
    public let id: String
    public let name: String
    public let selfCheckedIn: Bool

    public init(id: String, name: String, selfCheckedIn: Bool) {
        self.id = id
        self.name = name
        self.selfCheckedIn = selfCheckedIn
    }

    /// The avatar letter.
    public var initial: String { name.first.map(String.init) ?? "" }
}

/// The three counts of an evening. Each is counted on its own; none changes another.
public enum LeadGroupCount: String, Sendable, CaseIterable, Codable, Hashable {
    /// 集合
    case gather
    /// 第 N 站
    case stop
    /// 散场
    case end
}

/// Why the leader went on with someone missing.
public enum LeadGroupLeaveReason: String, Sendable, Codable, Equatable {
    /// 有人先走了
    case leftEarly
}

/// One line of the evening.
public struct LeadGroupStep: Sendable, Equatable, Identifiable, Codable {
    public let id: String
    /// Event-local `HH:mm`.
    public let at: String
    public let title: String
    public let note: String
    /// The count this step is, if it is one (集合点名 · 第 3 站 · 散场点名).
    public let count: LeadGroupCount?

    public init(id: String, at: String, title: String, note: String, count: LeadGroupCount? = nil) {
        self.id = id
        self.at = at
        self.title = title
        self.note = note
        self.count = count
    }
}

/// What the page reads once.
public struct LeadGroupEvening: Sendable, Equatable {
    public let eventID: Int
    public let people: [LeadGroupPerson]
    public let steps: [LeadGroupStep]
    /// The number shown as 第 N 站 for the middle count.
    public let stopNumber: Int
    /// Who is present per count, as the server last confirmed it.
    public let here: [LeadGroupCount: Set<String>]
    /// How many steps are already checked off, in order.
    public let done: Int
    /// The club's duty phone (attendance config `phone` / `role`), nil when the club left none.
    public let dutyName: String?
    public let dutyPhone: String?
    /// The region of the event (ISO 3166 alpha-2), for the emergency numbers. Never the phone's own region setting:
    /// a phone set to the US in Shanghai must not show 911. Nil shows no number, only a plain line and the duty phone.
    public let region: String?
    /// When 原地等我 went out and 继续走 has not ended it yet, so a stop survives closing the app. Nil: no stop is on.
    public let stoppedAt: Date?

    public init(eventID: Int, people: [LeadGroupPerson], steps: [LeadGroupStep], stopNumber: Int,
                here: [LeadGroupCount: Set<String>], done: Int, dutyName: String?, dutyPhone: String?, region: String?,
                stoppedAt: Date? = nil) {
        self.eventID = eventID
        self.people = people
        self.steps = steps
        self.stopNumber = stopNumber
        self.here = here
        self.done = done
        self.dutyName = dutyName
        self.dutyPhone = dutyPhone
        self.region = region
        self.stoppedAt = stoppedAt
    }
}

// MARK: - Roll call

/// The three counts of one evening. Checked-in people start as present in 集合 only; every tap is the leader's.
public struct LeadGroupRoll: Sendable, Equatable {
    public let people: [LeadGroupPerson]
    private(set) var here: [LeadGroupCount: Set<String>]

    public init(people: [LeadGroupPerson], here: [LeadGroupCount: Set<String>] = [:]) {
        self.people = people
        var start = here
        if start[.gather] == nil {
            start[.gather] = Set(people.filter(\.selfCheckedIn).map(\.id))
        }
        for count in LeadGroupCount.allCases where start[count] == nil { start[count] = [] }
        self.here = start
    }

    public func isHere(_ id: String, in count: LeadGroupCount) -> Bool {
        here[count]?.contains(id) ?? false
    }

    /// A self check-in is marked in 集合 only.
    public func isMarkedSelf(_ person: LeadGroupPerson, in count: LeadGroupCount) -> Bool {
        count == .gather && person.selfCheckedIn
    }

    /// Flips one person in one count; returns whether they are now here.
    @discardableResult
    public mutating func toggle(_ id: String, in count: LeadGroupCount) -> Bool {
        var set = here[count] ?? []
        let now: Bool
        if set.contains(id) { set.remove(id); now = false } else { set.insert(id); now = true }
        here[count] = set
        return now
    }

    /// Starts one count again: 集合 goes back to the self check-ins, the others to nobody.
    public mutating func reset(_ count: LeadGroupCount) {
        here[count] = count == .gather ? Set(people.filter(\.selfCheckedIn).map(\.id)) : []
    }

    /// 重新点这一次 clears a whole count: ask first when somebody is already counted.
    public func resetNeedsConfirm(_ count: LeadGroupCount) -> Bool {
        present(count) > 0
    }

    /// Re-applies a change the server has not taken yet, after a reload.
    public mutating func apply(_ change: LeadGroupChange) {
        switch change {
        case .mark(let count, let id, let isHere):
            var set = here[count] ?? []
            if isHere { set.insert(id) } else { set.remove(id) }
            here[count] = set
        case .reset(let count):
            reset(count)
        default:
            break
        }
    }

    public func present(_ count: LeadGroupCount) -> Int {
        people.filter { isHere($0.id, in: count) }.count
    }

    public func missing(_ count: LeadGroupCount) -> [LeadGroupPerson] {
        people.filter { !isHere($0.id, in: count) }
    }

    public func allHere(_ count: LeadGroupCount) -> Bool {
        !people.isEmpty && missing(count).isEmpty
    }

    /// The one line under the number: 一个个点 · 没到：a、b、c 等 N 人 · 人齐了.
    public func missingLine(_ count: LeadGroupCount, lang: CheinLang) -> String {
        let gone = missing(count)
        if gone.count == people.count, !people.isEmpty {
            return CheinCopy(zh: "一个个点", en: "Tap each person").text(lang)
        }
        if gone.isEmpty { return CheinCopy(zh: "人齐了", en: "Everyone is here").text(lang) }
        let names = gone.prefix(3).map(\.name)
        if lang == .en {
            let list = names.joined(separator: ", ")
            return gone.count > 3 ? "Missing: \(list) and \(gone.count - 3) more" : "Missing: \(list)"
        }
        let list = names.joined(separator: "、")
        return gone.count > 3 ? "没到：\(list) 等 \(gone.count) 人" : "没到：\(list)"
    }
}

// MARK: - The evening

public enum LeadGroupClock {
    /// `HH:mm` → minutes after midnight; nil when it is not a clock time.
    public static func minutes(_ text: String) -> Int? {
        let parts = text.split(separator: ":")
        guard parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]), (0..<24).contains(h), (0..<60).contains(m) else { return nil }
        return h * 60 + m
    }

    /// Minutes from `now` until `at` (both minutes after midnight). A time up to 12 hours behind counts as now (0),
    /// so 23:50 → 00:10 is 20 minutes and 19:35 → 19:30 is 0.
    public static func minutesLeft(now: Int, at: Int) -> Int {
        let d = ((at - now) % 1440 + 1440) % 1440
        return d > 720 ? 0 : d
    }

    /// Minutes after midnight of `date` in `zone`.
    public static func minutes(of date: Date, in zone: TimeZone = .current) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let c = calendar.dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    /// Tapping a line: a done line (and everything after it) goes back to not done; any other line is checked off
    /// together with everything before it. Returns the new number of done steps.
    public static func tap(_ index: Int, done: Int) -> Int {
        index < done ? index : index + 1
    }
}

// MARK: - Emergency numbers

/// One small table, never guessed. A region that is not in it gets 112 only where 112 is valid, otherwise nothing
/// (the page then shows only the club's duty phone).
public enum LeadGroupEmergency {
    public struct Number: Sendable, Equatable {
        public let digits: String
        public let label: CheinCopy
    }

    static let ambulance = CheinCopy(zh: "急救", en: "Ambulance")
    static let police = CheinCopy(zh: "报警", en: "Police")
    static let both = CheinCopy(zh: "急救 · 报警", en: "Emergency")

    static let table: [String: [Number]] = [
        "CN": [Number(digits: "120", label: ambulance), Number(digits: "110", label: police)],
        "US": [Number(digits: "911", label: both)],
        "CA": [Number(digits: "911", label: both)],
        "HK": [Number(digits: "999", label: both)],
        "MO": [Number(digits: "999", label: both)],
        "TW": [Number(digits: "119", label: ambulance), Number(digits: "110", label: police)],
        "JP": [Number(digits: "119", label: ambulance), Number(digits: "110", label: police)],
        "KR": [Number(digits: "119", label: ambulance), Number(digits: "112", label: police)],
        "GB": [Number(digits: "999", label: both)],
        "AU": [Number(digits: "000", label: both)],
        "SG": [Number(digits: "995", label: ambulance), Number(digits: "999", label: police)],
    ]

    /// EU and EEA countries and Switzerland, where 112 reaches the emergency services.
    static let euro112: Set<String> = [
        "AT", "BE", "BG", "CH", "CY", "CZ", "DE", "DK", "EE", "ES", "FI", "FR", "GR", "HR", "HU", "IE", "IS", "IT",
        "LI", "LT", "LU", "LV", "MT", "NL", "NO", "PL", "PT", "RO", "SE", "SI", "SK",
    ]

    public static func numbers(region: String?) -> [Number] {
        guard let code = region?.uppercased(), !code.isEmpty else { return [] }
        if let known = table[code] { return known }
        if euro112.contains(code) { return [Number(digits: "112", label: both)] }
        return []
    }

    /// No number for the event's region: the page says 拨当地的急救电话 without digits.
    public static func needsLocalLine(region: String?) -> Bool {
        numbers(region: region).isEmpty
    }

    static let localLine = CheinCopy(zh: "拨当地的急救电话", en: "Call the local emergency number")

    /// `tel:` with the digits (and a leading +) only; nil when nothing callable is left.
    public static func telURL(_ phone: String) -> URL? {
        let digits = phone.filter { $0.isNumber || $0 == "+" }
        guard !digits.isEmpty else { return nil }
        return URL(string: "tel:\(digits)")
    }
}

// MARK: - Changes and the outbox

/// One change the leader made. Only ids and counts, never a name.
public enum LeadGroupChange: Sendable, Equatable, Codable {
    case mark(count: LeadGroupCount, personID: String, here: Bool)
    case reset(count: LeadGroupCount)
    case countDone(count: LeadGroupCount, present: Int, total: Int, reason: LeadGroupLeaveReason?)
    case step(stepID: String, done: Bool)
    /// 原地等我 to the whole group.
    case stop
    /// 继续走: ends the stop.
    case resume
}

/// A change with the id the server uses to accept it once, and its place in the order.
public struct LeadGroupEnvelope: Sendable, Equatable, Codable, Identifiable {
    public let id: String
    public let seq: Int
    public let change: LeadGroupChange

    public init(id: String, seq: Int, change: LeadGroupChange) {
        self.id = id
        self.seq = seq
        self.change = change
    }
}

/// Changes waiting for the network. They leave in the order they were made, each once: a change is dropped only
/// after the server took it, a failure stops the flush so nothing overtakes it, and a resend carries the same id.
public struct LeadGroupOutbox: Sendable, Equatable, Codable {
    public private(set) var pending: [LeadGroupEnvelope] = []
    private var nextSeq = 1

    public init() {}

    public var isEmpty: Bool { pending.isEmpty }
    public var count: Int { pending.count }

    @discardableResult
    public mutating func add(_ change: LeadGroupChange, id: String = UUID().uuidString) -> LeadGroupEnvelope {
        let item = LeadGroupEnvelope(id: id, seq: nextSeq, change: change)
        nextSeq += 1
        pending.append(item)
        return item
    }

    /// The next change to send, the oldest one.
    public var head: LeadGroupEnvelope? { pending.first }

    /// The server took `id`: drop it (only if it is still the head, so an old reply cannot drop a newer change).
    public mutating func delivered(_ id: String) {
        if pending.first?.id == id { pending.removeFirst() }
    }
}

/// What a send came back with.
public enum LeadGroupSendResult: Sendable, Equatable {
    /// Taken. For 原地等我, how many people it went to, when the server says so.
    case sent(recipients: Int?)
    /// No network: keep it and try again later.
    case offline
    /// The server refused it (no longer the leader, event ended); the change is dropped and the page reloads.
    case refused
}

/// Sends a snapshot of the outbox in order until it is empty or a send does not go through. Returns the ids the
/// server took (oldest first) and the last result; the caller drops exactly those from its outbox, so changes made
/// while the flush ran stay queued behind them.
public enum LeadGroupFlush {
    @MainActor
    public static func run(_ box: LeadGroupOutbox,
                           send: (LeadGroupEnvelope) async -> LeadGroupSendResult) async -> (delivered: [String], last: LeadGroupSendResult?) {
        var delivered: [String] = []
        var last: LeadGroupSendResult?
        for item in box.pending {
            let result = await send(item)
            last = result
            switch result {
            case .sent:
                delivered.append(item.id)
            case .refused:
                // Refused changes are not retried; the page reloads what the server has.
                delivered.append(item.id)
                return (delivered, result)
            case .offline:
                return (delivered, result)
            }
        }
        return (delivered, last)
    }
}

// MARK: - Stop first

public enum LeadGroupStopPhase: Sendable, Equatable {
    case ready
    case sending
    /// Sent at `at` (HH:mm) to `recipients` people when the server said how many.
    case stopped(at: String, recipients: Int?)
    /// Not sent: say so, offer to retry, and tell the leader to call out.
    case failed
}

/// Seconds the circle must be held.
public enum LeadGroupHold {
    public static let duration: Double = 0.8
}
