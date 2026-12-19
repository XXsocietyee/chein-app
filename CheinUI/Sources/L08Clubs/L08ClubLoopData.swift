import Foundation
import CheinRoute
import CheinDesign

// MARK: - Club loop data (RSVP, club calendar feed, meetup check-in, medals, Local Legend)
//
// The app registers `L08ClubLoopLive` (App/CheinDataL08ClubLoopLive.swift) over Core `ClubLoopClient`. Every read
// and write is behind its server switch from `POST /api/config/features` (default off); while a switch is off the
// provider answers `.failed(L08ClubLoopFail.off)` / `.off` and sends nothing. No page renders this yet: the
// club-event / club-calendar / meetup-checkin / station-legend pages wait for the owner's HTML review.
// `L08ClubLoopSample` is the prototype data (`proto/pages/zz-bets-clubs/event.js`, `legend.js`).

public enum L08ClubLoopFeature: String, Sendable, CaseIterable {
    case rsvp = "clubRsvp"
    case calendarFeed = "clubCalendarFeed"
    case meetupCheckin = "clubMeetupCheckin"
    case localLegend = "localLegend"
}

public enum L08ClubLoopFail {
    /// The server switch is off.
    public static let off = "l08.loop.off"
    public static let signedOut = L08LiveFail.signedOut
    public static let offline = L08LiveFail.offline
    public static let gone = L08LiveFail.gone
    public static let forbidden = L08LiveFail.forbidden
}

public enum L08RsvpChoice: String, Sendable, Equatable, CaseIterable {
    case going, interested, cant
}

public struct L08RsvpFace: Sendable, Equatable {
    public let name: String
    /// Remote URL, empty when none.
    public let avatarURL: String

    public init(name: String, avatarURL: String) {
        self.name = name
        self.avatarURL = avatarURL
    }
}

/// `api/club/event/rsvp/summary` for one club event.
public struct L08EventRsvp: Sendable, Equatable {
    public let activityID: Int
    public let mine: L08RsvpChoice?
    public let going: Int
    public let interested: Int
    /// Nil when the server did not send it.
    public let cant: Int?
    /// Up to 8 members who answered Going, earliest first.
    public let faces: [L08RsvpFace]
    public let canSeeGuests: Bool
    public let host: Bool
    public let checkedIn: Bool
    public let openForReplies: Bool
    public let cancelled: Bool
    public let ended: Bool

    public init(activityID: Int, mine: L08RsvpChoice?, going: Int, interested: Int, cant: Int?, faces: [L08RsvpFace],
                canSeeGuests: Bool, host: Bool, checkedIn: Bool, openForReplies: Bool, cancelled: Bool, ended: Bool) {
        self.activityID = activityID
        self.mine = mine
        self.going = going
        self.interested = interested
        self.cant = cant
        self.faces = faces
        self.canSeeGuests = canSeeGuests
        self.host = host
        self.checkedIn = checkedIn
        self.openForReplies = openForReplies
        self.cancelled = cancelled
        self.ended = ended
    }
}

/// One row of the club calendar (`api/club/calendar/events`).
public struct L08CalendarRow: Sendable, Equatable, Identifiable {
    public let id: Int
    public let title: String
    public let clubName: String
    /// Nil when the server sent no readable start.
    public let start: Date?
    public let end: Date?
    /// The event's IANA zone, `Asia/Shanghai` when the server sent none.
    public let timeZoneID: String
    public let placeName: String
    public let mine: L08RsvpChoice?
    public let cancelled: Bool
    /// Past rows only.
    public let photoCount: Int?

    public init(id: Int, title: String, clubName: String, start: Date?, end: Date?, timeZoneID: String, placeName: String,
                mine: L08RsvpChoice?, cancelled: Bool, photoCount: Int?) {
        self.id = id
        self.title = title
        self.clubName = clubName
        self.start = start
        self.end = end
        self.timeZoneID = timeZoneID
        self.placeName = placeName
        self.mine = mine
        self.cancelled = cancelled
        self.photoCount = photoCount
    }
}

public struct L08CalendarSubscription: Sendable, Equatable {
    public let subscribed: Bool
    public let lastFetched: Date?

    public init(subscribed: Bool, lastFetched: Date?) {
        self.subscribed = subscribed
        self.lastFetched = lastFetched
    }
}

/// Outcome of a club-loop write.
public enum L08LoopWrite<Value: Sendable & Equatable>: Sendable, Equatable {
    case done(Value)
    /// The server switch is off; nothing was sent.
    case off
    case signedOut
    /// The server refused it; `message` is the reason code's zh / en copy.
    case rejected(code: String?, message: CheinCopy)
    /// Nothing was sent (validation, not configured).
    case notSent(message: CheinCopy)
    /// Sent but not confirmed; never resend blindly.
    case unknown(message: CheinCopy)
}

/// The 亲临现场 stamp of a successful check-in.
public struct L08CheckinStamp: Sendable, Equatable {
    public let activityID: Int
    public let eventName: String
    public let clubName: String
    public let city: String
    /// `SELF_GPS`, `GROUP_CODE`, or empty for an old arrival row.
    public let method: String
    public let distanceM: Int?
    /// The accuracy this check-in reported, whole metres (location check-ins only).
    public let accuracyM: Int?
    public let alreadyCheckedIn: Bool
    public let checkedInAt: Date?
    public let inPersonCount: Int?
    public let remainingToNext: Int?
    /// Codes the server unlocked with this check-in.
    public let newlyUnlocked: [String]

    public init(activityID: Int, eventName: String, clubName: String, city: String, method: String, distanceM: Int?,
                accuracyM: Int?, alreadyCheckedIn: Bool, checkedInAt: Date?, inPersonCount: Int?, remainingToNext: Int?,
                newlyUnlocked: [String]) {
        self.activityID = activityID
        self.eventName = eventName
        self.clubName = clubName
        self.city = city
        self.method = method
        self.distanceM = distanceM
        self.accuracyM = accuracyM
        self.alreadyCheckedIn = alreadyCheckedIn
        self.checkedInAt = checkedInAt
        self.inPersonCount = inPersonCount
        self.remainingToNext = remainingToNext
        self.newlyUnlocked = newlyUnlocked
    }
}

/// The meetup-checkin page states, driven by the server's error codes.
public enum L08CheckinOutcome: Sendable, Equatable {
    case checkedIn(L08CheckinStamp)
    /// `normal`: too far; the distance in metres from the server.
    case tooFar(distanceM: Int?, message: CheinCopy)
    /// `early`: check-in opens at `opensAt`.
    case tooEarly(opensAt: Date?, message: CheinCopy)
    /// `no-location`: no permission or no fix; nothing was sent.
    case noLocation
    /// The fix was less accurate than the server accepts; nothing was sent.
    case inaccurate(accuracyM: Int?)
    case off
    case signedOut
    case rejected(code: String?, message: CheinCopy)
    case unknown(message: CheinCopy)
}

public struct L08StampRow: Sendable, Equatable, Identifiable {
    public let id: Int
    public let eventName: String
    public let clubName: String
    public let city: String
    public let checkedInAt: Date?

    public init(id: Int, eventName: String, clubName: String, city: String, checkedInAt: Date?) {
        self.id = id
        self.eventName = eventName
        self.clubName = clubName
        self.city = city
        self.checkedInAt = checkedInAt
    }
}

/// `api/club/lead/medals/my`.
public struct L08MedalBoard: Sendable, Equatable {
    public let inPersonCount: Int
    public let inPersonRemaining: Int?
    public let inPersonTier: String?
    public let leaderCount: Int
    public let leaderRemaining: Int?
    public let leaderTier: String?
    public let stamps: [L08StampRow]

    public init(inPersonCount: Int, inPersonRemaining: Int?, inPersonTier: String?, leaderCount: Int, leaderRemaining: Int?,
                leaderTier: String?, stamps: [L08StampRow]) {
        self.inPersonCount = inPersonCount
        self.inPersonRemaining = inPersonRemaining
        self.inPersonTier = inPersonTier
        self.leaderCount = leaderCount
        self.leaderRemaining = leaderRemaining
        self.leaderTier = leaderTier
        self.stamps = stamps
    }
}

public enum L08LegendPlaceKind: String, Sendable { case station = "STATION", merchant = "MERCHANT" }

/// The compact 常客 row (`api/legend/row`): 「常客 · 小鹿 / 你：4 次 · 常客：9 次 · 近 90 天」.
public struct L08LegendRow: Sendable, Equatable {
    /// Nil while the place has no legend.
    public let legendName: String?
    public let legendDays: Int
    public let myDays: Int
    public let windowDays: Int
    public let isLegend: Bool
    public let optedOut: Bool

    public init(legendName: String?, legendDays: Int, myDays: Int, windowDays: Int, isLegend: Bool, optedOut: Bool) {
        self.legendName = legendName
        self.legendDays = legendDays
        self.myDays = myDays
        self.windowDays = windowDays
        self.isLegend = isLegend
        self.optedOut = optedOut
    }
}

/// Resolve with `CheinData.resolve(L08ClubLoopData.self)`.
@MainActor
public protocol L08ClubLoopData: AnyObject {
    /// The server switch for `feature` (cached per session; any failed read is off).
    func isOn(_ feature: L08ClubLoopFeature) async -> Bool

    // RSVP
    func rsvp(activityID: Int) async -> CheinLoad<L08EventRsvp>
    /// Idempotent on the server: repeating an answer changes nothing, a different one replaces it.
    func reply(activityID: Int, choice: L08RsvpChoice) async -> L08LoopWrite<L08EventRsvp>

    // Club calendar (`clubID` nil = all my clubs)
    func calendar(clubID: Int?, past: Bool) async -> CheinLoad<[L08CalendarRow]>
    func calendarSubscription(clubID: Int?) async -> CheinLoad<L08CalendarSubscription>
    /// Subscribes and hands the `webcal://` URL to the system (Calendar's own subscribe sheet). No in-app screen.
    func subscribeCalendar(clubID: Int?) async -> L08LoopWrite<L08CalendarSubscription>
    func unsubscribeCalendar(clubID: Int?) async -> L08LoopWrite<L08CalendarSubscription>

    // Meetup check-in
    /// One when-in-use fix from the app's location service, sent with its accuracy.
    func checkIn(activityID: Int) async -> L08CheckinOutcome
    func checkIn(activityID: Int, groupCode: String) async -> L08CheckinOutcome
    func medals() async -> CheinLoad<L08MedalBoard>

    // Local Legend
    func legendRow(kind: L08LegendPlaceKind, placeID: Int) async -> CheinLoad<L08LegendRow>
}

/// Prototype data for previews, CheinHost and tests (every switch on).
@MainActor
public final class L08ClubLoopSample: L08ClubLoopData {
    public private(set) var mine: L08RsvpChoice? = .going
    public private(set) var subscribed = false

    public init() {}

    public func isOn(_ feature: L08ClubLoopFeature) async -> Bool { true }

    public func rsvp(activityID: Int) async -> CheinLoad<L08EventRsvp> { .loaded(summary(activityID)) }

    public func reply(activityID: Int, choice: L08RsvpChoice) async -> L08LoopWrite<L08EventRsvp> {
        mine = choice
        return .done(summary(activityID))
    }

    private func summary(_ activityID: Int) -> L08EventRsvp {
        let going = 11 + (mine == .going ? 1 : 0)
        return L08EventRsvp(activityID: activityID, mine: mine, going: going, interested: 5 + (mine == .interested ? 1 : 0),
                            cant: 3, faces: [L08RsvpFace(name: "阿柚", avatarURL: ""), L08RsvpFace(name: "小鹿", avatarURL: "")],
                            canSeeGuests: mine != nil, host: false, checkedIn: false, openForReplies: true,
                            cancelled: false, ended: false)
    }

    public func calendar(clubID: Int?, past: Bool) async -> CheinLoad<[L08CalendarRow]> {
        let start = Date(timeIntervalSince1970: 1_766_230_200)
        let row = L08CalendarRow(id: 501, title: "外滩夜行 · 周五夜游", clubName: "外滩夜行俱乐部", start: start,
                                 end: start.addingTimeInterval(7200), timeZoneID: "Asia/Shanghai", placeName: "外白渡桥北堍",
                                 mine: past ? nil : mine, cancelled: false, photoCount: past ? 28 : nil)
        return .loaded([row])
    }

    public func calendarSubscription(clubID: Int?) async -> CheinLoad<L08CalendarSubscription> {
        .loaded(L08CalendarSubscription(subscribed: subscribed, lastFetched: nil))
    }

    public func subscribeCalendar(clubID: Int?) async -> L08LoopWrite<L08CalendarSubscription> {
        subscribed = true
        return .done(L08CalendarSubscription(subscribed: true, lastFetched: nil))
    }

    public func unsubscribeCalendar(clubID: Int?) async -> L08LoopWrite<L08CalendarSubscription> {
        subscribed = false
        return .done(L08CalendarSubscription(subscribed: false, lastFetched: nil))
    }

    public func checkIn(activityID: Int) async -> L08CheckinOutcome { .checkedIn(stamp(activityID, method: "SELF_GPS")) }

    public func checkIn(activityID: Int, groupCode: String) async -> L08CheckinOutcome { .checkedIn(stamp(activityID, method: "GROUP_CODE")) }

    private func stamp(_ activityID: Int, method: String) -> L08CheckinStamp {
        let gps = method == "SELF_GPS"
        return L08CheckinStamp(activityID: activityID, eventName: "外滩夜行 · 周五夜游", clubName: "外滩夜行俱乐部", city: "上海",
                               method: method, distanceM: gps ? 37 : nil, accuracyM: gps ? 18 : nil, alreadyCheckedIn: false,
                               checkedInAt: Date(timeIntervalSince1970: 1_766_230_262), inPersonCount: 7, remainingToNext: 3,
                               newlyUnlocked: [])
    }

    public func medals() async -> CheinLoad<L08MedalBoard> {
        .loaded(L08MedalBoard(inPersonCount: 7, inPersonRemaining: 3, inPersonTier: "BRONZE", leaderCount: 0, leaderRemaining: 3,
                              leaderTier: nil,
                              stamps: [L08StampRow(id: 100, eventName: "外滩夜行 · 周五夜游", clubName: "外滩夜行俱乐部", city: "上海",
                                                   checkedInAt: Date(timeIntervalSince1970: 1_766_230_262))]))
    }

    public func legendRow(kind: L08LegendPlaceKind, placeID: Int) async -> CheinLoad<L08LegendRow> {
        .loaded(L08LegendRow(legendName: "小鹿", legendDays: 9, myDays: 4, windowDays: 90, isLegend: false, optedOut: false))
    }
}
