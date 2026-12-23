import CheinDesign
import Foundation

// MARK: - O10 (12-24) · the club loop as one flow
//
// Shared activity card → registration → on-site arrival check-in → stamp earned → buddy team. These are the rules
// the pages ask, kept free of SwiftUI so each step's states (full, closed, already registered, wrong place,
// duplicate check-in) are unit-tested once and every page reads the same answer. The 常客 / Local Legend mechanic is
// cut (owner 12-19, proto whats-new 1218) and has no step here. Buddy-team join / leave lives in L10Teams
// (`L10BuddyTeam`), which owns the pickup-teams page.

/// One step of the loop, in order. `team` is optional and never blocks the stamp.
enum L08LoopStep: Int, CaseIterable, Comparable {
    case card, registered, arrived, stamped, team

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

// MARK: registration

/// What the shared activity card (`club-event`) may offer right now.
enum L08SignUp: Equatable {
    /// Open with `left` spots (nil when the server sends no cap).
    case open(left: Int?)
    /// Every spot taken.
    case full
    /// The sign-up window has closed (deadline passed) while the event itself has not ended.
    case closed
    /// This account already holds a registration: never a second one.
    case registered
    case ended
    case cancelled

    /// Order matters: a cancelled or ended event wins over everything; a registration wins over full / closed (the
    /// registered player must still reach check-in and the team step even when the event later fills up).
    static func evaluate(now: Date, deadline: Date?, startsAt: Date, endsAt: Date, capacity: Int?, taken: Int,
                         registered: Bool, cancelled: Bool) -> L08SignUp {
        if cancelled { return .cancelled }
        if now >= endsAt { return .ended }
        if registered { return .registered }
        if let deadline, now >= deadline { return .closed }
        if now >= startsAt { return .closed }
        if let capacity {
            let left = capacity - taken
            return left > 0 ? .open(left: left) : .full
        }
        return .open(left: nil)
    }

    var canRegister: Bool { if case .open = self { true } else { false } }

    /// The card's one primary label (labels, not sentences).
    var label: CheinCopy {
        switch self {
        case .open: CheinCopy(zh: "报名", en: "Sign up")
        case .full: CheinCopy(zh: "已满员", en: "Full")
        case .closed: CheinCopy(zh: "报名已截止", en: "Sign-up closed")
        case .registered: CheinCopy(zh: "已报名", en: "Signed up")
        case .ended: CheinCopy(zh: "已结束", en: "Ended")
        case .cancelled: CheinCopy(zh: "已取消", en: "Cancelled")
        }
    }

    /// The `club-event` page state for this answer (`closed` is the O10 review state, proto/pages/review).
    var pageState: String {
        switch self {
        case .open: "normal"
        case .full: "full"
        case .closed: "closed"
        case .registered: "going"
        case .ended: "ended"
        case .cancelled: "cancelled"
        }
    }
}

/// The result of tapping 报名 — the second tap of a double tap must not create a second registration.
enum L08RegisterResult: Equatable {
    case registered
    case alreadyRegistered
    case refused(L08SignUp)
}

struct L08Registration: Equatable {
    private(set) var registered = false

    mutating func register(_ status: L08SignUp) -> L08RegisterResult {
        if registered { return .alreadyRegistered }
        if case .registered = status {
            registered = true
            return .alreadyRegistered
        }
        guard status.canRegister else { return .refused(status) }
        registered = true
        return .registered
    }
}

// MARK: arrival check-in

/// Inputs for one check-in attempt. `distance` is metres from the meeting point (nil = no location permission).
struct L08ArrivalAttempt: Equatable {
    var now: Date
    var opensAt: Date
    var endsAt: Date
    var registered: Bool
    var distance: Double?
    var radius: Double = 200
    /// The scanned on-site code (nil when the host checks the player in or there is no scanner).
    var scannedCode: String?
    /// The code issued for this session; nil when the session uses location only.
    var sessionCode: String?
    /// The device clock and the location are not trusted beyond this accuracy (metres).
    var accuracy: Double = 0
}

enum L08ArrivalOutcome: Equatable {
    case checkedIn
    /// A second check-in for the same session: no second stamp, the first time stays.
    case duplicate
    case notRegistered
    case tooEarly
    case ended
    case noLocation
    /// Outside the radius, with the metres still to go (rounded up).
    case wrongPlace(metres: Int)
    /// The code belongs to another session or another place.
    case wrongCode
}

/// Check-in rules (`meetup-checkin`). One check-in per player per session; location is read once, at check-in.
struct L08ArrivalLedger: Equatable {
    /// Session ids this player already checked in to, with the first check-in time.
    private(set) var checked: [String: Date] = [:]

    func hasCheckedIn(_ session: String) -> Bool { checked[session] != nil }

    mutating func checkIn(session: String, _ attempt: L08ArrivalAttempt) -> L08ArrivalOutcome {
        let outcome = Self.evaluate(attempt, already: hasCheckedIn(session))
        if outcome == .checkedIn { checked[session] = attempt.now }
        return outcome
    }

    static func evaluate(_ attempt: L08ArrivalAttempt, already: Bool) -> L08ArrivalOutcome {
        if already { return .duplicate }
        guard attempt.registered else { return .notRegistered }
        if attempt.now >= attempt.endsAt { return .ended }
        if attempt.now < attempt.opensAt { return .tooEarly }
        if let expected = attempt.sessionCode, let scanned = attempt.scannedCode,
           scanned.trimmingCharacters(in: .whitespacesAndNewlines) != expected {
            return .wrongCode
        }
        guard let distance = attempt.distance else { return .noLocation }
        // A fix worse than the radius can't prove arrival either way: the player is asked to move closer.
        let effective = distance + max(0, attempt.accuracy - attempt.radius)
        if effective > attempt.radius {
            return .wrongPlace(metres: Int((effective - attempt.radius).rounded(.up)))
        }
        return .checkedIn
    }
}

extension L08ArrivalOutcome {
    /// The inline status after a scan (status lives next to its item; no alert for information).
    var copy: CheinCopy {
        switch self {
        case .checkedIn: CheinCopy(zh: "签到成功", en: "Checked in")
        case .duplicate: CheinCopy(zh: "今天已签到", en: "Checked in today")
        case .notRegistered: CheinCopy(zh: "先报名再签到", en: "Sign up to check in")
        case .tooEarly: CheinCopy(zh: "还没开放签到", en: "Check-in isn't open yet")
        case .ended: CheinCopy(zh: "活动已结束", en: "Event has ended")
        case .noLocation: CheinCopy(zh: "没有位置权限", en: "No location access")
        case .wrongPlace(let metres):
            CheinCopy(zh: "还差 \(L08ArrivalOutcome.distance(metres, zh: true))", en: "\(L08ArrivalOutcome.distance(metres, zh: false)) to go")
        case .wrongCode: CheinCopy(zh: "不是这一场的签到码", en: "Not this session's code")
        }
    }

    static func distance(_ metres: Int, zh: Bool) -> String {
        if metres >= 1000 {
            let km = (Double(metres) / 100).rounded(.up) / 10
            return zh ? "\(km) 公里" : "\(km) km"
        }
        return zh ? "\(metres) 米" : "\(metres) m"
    }

    /// The `meetup-checkin` page state the result lands on.
    var pageState: String? {
        switch self {
        case .checkedIn, .duplicate: "checked"
        case .tooEarly: "early"
        case .noLocation: "no-location"
        case .wrongPlace: "normal"
        case .notRegistered, .ended, .wrongCode: nil
        }
    }
}

// MARK: stamp

/// 亲临现场 stamps: earned once per session, only by a successful check-in.
struct L08StampBook: Equatable {
    private(set) var sessions: [String] = []

    var count: Int { sessions.count }

    /// True only when this call added the stamp (the stamp cover shows once).
    mutating func earn(session: String, from outcome: L08ArrivalOutcome) -> Bool {
        guard outcome == .checkedIn, !sessions.contains(session) else { return false }
        sessions.append(session)
        return true
    }

    /// Medal levels (`visitLevels` in meetup-checkin): the next threshold and how many visits to go.
    static func next(after count: Int, levels: [Int] = [1, 10, 25, 50]) -> (level: Int, toGo: Int)? {
        guard let level = levels.first(where: { $0 > count }) else { return nil }
        return (level, level - count)
    }
}

// MARK: share link

/// A shared activity card link. Accepts `chein://club-event?club=12&event=34` and the universal link
/// `https://<host>/e/<event>?club=<club>`; anything else is not a club event card.
struct L08EventLink: Equatable {
    let eventID: String
    let clubID: String?

    init?(_ url: URL) {
        guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        let query = Dictionary((parts.queryItems ?? []).compactMap { item in item.value.map { (item.name, $0) } },
                               uniquingKeysWith: { first, _ in first })
        let path = parts.path.split(separator: "/").map(String.init)
        var event: String?
        if parts.scheme == "chein", parts.host == "club-event" {
            event = query["event"]
        } else if parts.scheme == "https", path.count == 2, path[0] == "e" {
            event = path[1]
        }
        guard let event, !event.isEmpty, event.allSatisfy(\.isNumber) else { return nil }
        let club = query["club"].flatMap { $0.allSatisfy(\.isNumber) && !$0.isEmpty ? $0 : nil }
        self.eventID = event
        self.clubID = club
    }

    /// Opens the card (`club-event`), never a page past it: registration, check-in and team are reached from there.
    var page: (id: String, params: [String: String]) {
        // club-event reads `activityId` (the shared link's event is an activity).
        var params = ["activityId": eventID]
        if let clubID { params["clubId"] = clubID }
        return ("club-event", params)
    }
}

// MARK: club publishing vs personal author

/// Club publishing (themes / templates under the club) and personal author qualification are separate grants:
/// neither implies the other, and a guide certificate grants neither.
enum L08PublishTarget: Equatable { case club, personal }

struct L08PublishRights: Equatable {
    /// The club role's 发布 permission (owner, or an admin preset that includes publishing).
    var clubPublish: Bool
    /// The account's own author qualification (creator review passed).
    var authorQualified: Bool
    /// 持导游 / 旅游资质 from the host application — informational only.
    var guideCertified: Bool = false

    init(perms: L08Perms, authorQualified: Bool, guideCertified: Bool = false) {
        self.clubPublish = perms.publish
        self.authorQualified = authorQualified
        self.guideCertified = guideCertified
    }

    func can(_ target: L08PublishTarget) -> Bool {
        switch target {
        case .club: clubPublish
        case .personal: authorQualified
        }
    }
}
