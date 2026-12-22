import CheinDesign
import CheinRoute
import Foundation
#if canImport(CoreLocation) && os(iOS)
import CoreLocation
#endif

// MARK: - Invitation and arrival (club-event · meetup-checkin player states) — round 4, spec r4-phones.html #ev
//
// Server draft: chengyin `docs/api/club-loop-checkin.md` (PR 426), switch `clubMeetupCheckin`, off by default.
// The page shows a stamp only from a yes of the server. Without a registered source the switch counts as off.

/// One position, read once when the person holds the stamp. Never stored, never logged.
public struct ClubArrivalPosition: Equatable, Sendable {
    public let latitude: Double
    public let longitude: Double
    /// Horizontal accuracy in metres; nil when unknown.
    public let accuracy: Double?
    /// `WGS84` from CoreLocation (the server also takes `GCJ02`).
    public let coordSystem: String

    public init(latitude: Double, longitude: Double, accuracy: Double?, coordSystem: String = "WGS84") {
        self.latitude = latitude
        self.longitude = longitude
        self.accuracy = accuracy
        self.coordSystem = coordSystem
    }
}

/// What the server's yes carries: the time and 第 N 次 come only from here. The yes is the stamp; time and count
/// are extras, shown only when they came.
public struct ClubArrivalStamp: Equatable, Sendable {
    public let at: Date?
    /// `inPerson.count`.
    public let visits: Int?
    /// `inPerson.remainingToNext`.
    public let remainingToNext: Int?
    /// `alreadyCheckedIn`: the first stamp is shown again.
    public let already: Bool

    public init(at: Date?, visits: Int?, remainingToNext: Int? = nil, already: Bool = false) {
        self.at = at
        self.visits = visits
        self.remainingToNext = remainingToNext
        self.already = already
    }
}

/// Every answer the arrival form can show.
public enum ClubArrivalAnswer: Equatable, Sendable {
    /// The only yes.
    case stamped(ClubArrivalStamp)
    /// Metres still to go into the 200 m circle; nil when the server sent no distance (never invented).
    case tooFar(metres: Int?)
    case tooEarly(opensAt: Date?)
    /// The fix was not good enough (or the event has no meeting point): the leader's code works.
    case positionUnclear
    /// Location not allowed on this phone (decided on the phone, no request sent).
    case noPermission
    case ended
    case notSignedUp
    case wrongCode
    /// No network: nothing is claimed.
    case offline
    case signedOut
    /// The switch is off or the event can't take arrivals.
    case notOpen
    /// A real refusal (write not recorded, unknown code): try again.
    case failed
    /// Sent, but no answer came back: it may have been stamped. Holding again finds out (the server is idempotent).
    case noAnswer

    public var isYes: Bool { if case .stamped = self { return true } else { return false } }

    /// The server's `data.errorCode` (club-loop-checkin.md) → the answer. `httpCode` 404 without a known code is the switch.
    public static func from(errorCode: String?, httpCode: Int? = nil, distanceM: Int? = nil, radiusM: Int? = nil, opensAt: Date? = nil) -> ClubArrivalAnswer {
        switch errorCode ?? "" {
        case "CHECKIN_TOO_FAR":
            guard let distanceM else { return .tooFar(metres: nil) }
            return .tooFar(metres: max(1, distanceM - (radiusM ?? 200)))
        case "CHECKIN_TOO_EARLY": return .tooEarly(opensAt: opensAt)
        case "CHECKIN_CLOSED": return .ended
        case "CHECKIN_NOT_ELIGIBLE": return .notSignedUp
        case "CHECKIN_LOCATION_INACCURATE", "CHECKIN_LOCATION_INVALID", "CHECKIN_MEETING_POINT_MISSING": return .positionUnclear
        case "CHECKIN_CODE_INVALID": return .wrongCode
        case "CHECKIN_NOT_CLUB_EVENT", "CHECKIN_EVENT_UNAVAILABLE", "CHECKIN_TIME_NOT_CONFIGURED": return .notOpen
        case "": return httpCode == 404 ? .notOpen : .failed
        default: return .failed
        }
    }
}

/// The arrival data. The app registers a live one (`CheinData.register(ClubArrivalSource.self, …)`) once the server
/// switch exists; until then `current` answers "off", so the invitation never shows a stamp.
@MainActor
public protocol ClubArrivalSource: AnyObject {
    /// `clubMeetupCheckin`. False when off or unknown.
    func isOpen() async -> Bool
    /// `POST /api/club/lead/checkin` with the one position.
    func checkIn(eventID: String, position: ClubArrivalPosition) async -> ClubArrivalAnswer
    /// `POST /api/club/lead/checkin/code` with the leader's six characters.
    func checkIn(eventID: String, code: String) async -> ClubArrivalAnswer
}

/// The app's club-loop layer (`L08ClubLoopData`, App/CheinDataL08ClubLoopLive.swift): its switch, its check-in writes,
/// and its own single when-in-use fix, so the page never reads a second position. Not a second data layer: an adapter.
@MainActor
final class ClubArrivalLoop: ClubArrivalSource {
    let data: L08ClubLoopData

    init(_ data: L08ClubLoopData) { self.data = data }

    func isOpen() async -> Bool { await data.isOn(.meetupCheckin) }

    /// The loop reads the fix itself; a position from the page is never sent twice.
    func checkIn(eventID: String, position: ClubArrivalPosition) async -> ClubArrivalAnswer { await checkInHere(eventID: eventID) }

    func checkInHere(eventID: String) async -> ClubArrivalAnswer {
        guard let id = Int(eventID) else { return .notOpen }
        return Self.answer(await data.checkIn(activityID: id))
    }

    func checkIn(eventID: String, code: String) async -> ClubArrivalAnswer {
        guard let id = Int(eventID) else { return .notOpen }
        return Self.answer(await data.checkIn(activityID: id, groupCode: code))
    }

    /// The loop's outcome → the page's answer. The server's yes stays a yes; time and 第 N 次 only when they came.
    static func answer(_ outcome: L08CheckinOutcome) -> ClubArrivalAnswer {
        switch outcome {
        case .checkedIn(let stamp):
            return .stamped(ClubArrivalStamp(at: stamp.checkedInAt, visits: stamp.inPersonCount,
                                             remainingToNext: stamp.remainingToNext, already: stamp.alreadyCheckedIn))
        case .tooFar(let distance, _):
            return .tooFar(metres: distance.map { max(1, $0 - 200) })
        case .tooEarly(let opensAt, _): return .tooEarly(opensAt: opensAt)
        // No permission or no fix (nothing was sent), or a fix worse than the server takes: the leader's code works.
        case .noLocation, .inaccurate: return .positionUnclear
        case .off: return .notOpen
        case .signedOut: return .signedOut
        case .rejected(let code, _): return ClubArrivalAnswer.from(errorCode: code)
        // Sent but not confirmed (offline, malformed): claim nothing either way; the server is idempotent, so holding again finds out.
        case .unknown: return .noAnswer
        }
    }
}

/// The live answer today: the switch is off and nothing is sent.
@MainActor
final class ClubArrivalOff: ClubArrivalSource {
    func isOpen() async -> Bool { false }
    func checkIn(eventID: String, position: ClubArrivalPosition) async -> ClubArrivalAnswer { .notOpen }
    func checkIn(eventID: String, code: String) async -> ClubArrivalAnswer { .notOpen }
}

@MainActor
enum ClubArrivalSources {
    /// The registered source, the sample in previews and the review host, otherwise off.
    static func current(hosted: Bool) -> any ClubArrivalSource {
        if let live = CheinData.resolve(ClubArrivalSource.self) { return live }
        if let loop = CheinData.resolve(L08ClubLoopData.self) { return ClubArrivalLoop(loop) }
        #if DEBUG
        if !hosted, CheinData.samplesAllowed { return ClubArrivalSample.shared }
        #endif
        return ClubArrivalOff()
    }
}

#if DEBUG
/// Previews and the review host only: answers after a short wait like the server would.
@MainActor
final class ClubArrivalSample: ClubArrivalSource {
    static let shared = ClubArrivalSample()
    /// The answer the next check-in gets (nil: a yes).
    var next: ClubArrivalAnswer?

    func isOpen() async -> Bool { true }

    func checkIn(eventID: String, position: ClubArrivalPosition) async -> ClubArrivalAnswer { await answer() }

    func checkIn(eventID: String, code: String) async -> ClubArrivalAnswer {
        guard ClubArrivalCode.isComplete(code) else { return .wrongCode }
        return await answer()
    }

    private func answer() async -> ClubArrivalAnswer {
        try? await Task.sleep(for: .milliseconds(900))
        defer { next = nil }
        return next ?? .stamped(ClubArrivalStamp(at: Date(), visits: 7, remainingToNext: 3))
    }
}
#endif

// MARK: which form of the page, and when

enum ClubArrivalForm: Equatable {
    /// 我去 and the rest.
    case invitation
    /// From 30 minutes before the start until the end: the card and the stamp.
    case arrival
    /// Ended or cancelled: the invitation in black and white, with the word.
    case over
}

enum ClubArrivalClock {
    /// The stamp opens 30 minutes before the start.
    static let lead: TimeInterval = 30 * 60
    /// Without an end time the server closes 4 hours after the start.
    static let fallbackLength: TimeInterval = 4 * 3600
    /// The clock for the time on the stamp and 几点起可以盖章: the event's own zone; without one the phone's,
    /// because the person is standing at the place.
    static func zone(event: TimeZone?) -> TimeZone { event ?? .current }

    static func closes(start: Date, end: Date?) -> Date {
        if let end, end > start { return end }
        return start.addingTimeInterval(fallbackLength)
    }

    /// Instants only, so the device's time zone and midnight never change the form.
    static func form(now: Date, start: Date?, end: Date?, cancelled: Bool = false, ended: Bool = false, switchOn: Bool) -> ClubArrivalForm {
        if cancelled || ended { return .over }
        guard let start else { return .invitation }
        if now >= closes(start: start, end: end) { return .over }
        if switchOn, now >= start.addingTimeInterval(-lead) { return .arrival }
        return .invitation
    }

    /// When the form changes next (the page redraws then); nil when it no longer changes.
    static func nextChange(now: Date, start: Date?, end: Date?) -> Date? {
        guard let start else { return nil }
        let opens = start.addingTimeInterval(-lead)
        if now < opens { return opens }
        let closes = closes(start: start, end: end)
        return now < closes ? closes : nil
    }

    static func time(_ date: Date, zone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = zone
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    /// `12.25` on the metal stamp.
    static func day(_ date: Date, zone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = zone
        formatter.dateFormat = "M.dd"
        return formatter.string(from: date)
    }
}

// MARK: the hold ring

enum ClubArrivalHold {
    /// Where the ring goes when the finger goes down (1, only while holding may start) or up (always 0).
    /// nil: leave it. Guarding the release too would leave a full ring after a lift during the request.
    static func target(pressing: Bool, canHold: Bool) -> Double? {
        if pressing { return canHold ? 1 : nil }
        return 0
    }
}

// MARK: the leader's six characters

enum ClubArrivalCode {
    static let length = 6

    /// Capitals, ASCII letters and digits only; spaces and dashes are dropped; at most six.
    static func clean(_ raw: String) -> String {
        var out = ""
        for scalar in raw.uppercased().unicodeScalars where out.count < length {
            if (65...90).contains(scalar.value) || (48...57).contains(scalar.value) { out.unicodeScalars.append(scalar) }
        }
        return out
    }

    static func isComplete(_ raw: String) -> Bool { clean(raw).count == length }

    /// Only people who signed up see the code entry (the server refuses everyone else as well).
    static func offered(signedUp: Bool, answer: ClubArrivalAnswer?) -> Bool {
        guard signedUp else { return false }
        switch answer {
        case .some(.stamped), .some(.notSignedUp), .some(.ended), .some(.signedOut), .some(.notOpen): return false
        default: return true
        }
    }
}

// MARK: where a reply is given

/// The data layer has no RSVP write yet: with live data 我去, 不去了 and the waitlist all go to the session's topic page
/// (the app's existing registration flow), and this page never pretends it sent anything.
enum ClubArrivalReplyPlace: Equatable {
    case here
    case topicPage

    static func of(live: Bool, rsvpWrite: Bool = false) -> ClubArrivalReplyPlace {
        live && !rsvpWrite ? .topicPage : .here
    }

    /// 回复即同意《用户协议》《隐私政策》 is true only when the reply is sent from this page.
    var showsTerms: Bool { self == .here }
}

// MARK: 我去: the count never moves before the answer

struct ClubArrivalRSVP: Equatable {
    enum Reply: Equatable {
        /// The server's own numbers after the change.
        /// `waiting`: how many people are on the waitlist.
        case accepted(going: Int?, mine: Bool, queued: Bool, waiting: Int = 0)
        case refused
    }

    private(set) var going: Int?
    private(set) var mine: Bool
    private(set) var queued: Bool
    private(set) var waiting = false
    /// The last reply was refused: the page says 没成，再试一次 until the next tap.
    private(set) var refused = false
    /// People on the waitlist, as the server said.
    private(set) var queue: Int

    init(going: Int?, mine: Bool, queued: Bool = false, queue: Int = 0) {
        self.going = going
        self.mine = mine
        self.queued = queued
        self.queue = queue
    }

    /// 不去了 asks first when it can't be taken back: the money goes back, or the place goes to the first one waiting.
    func undoNeedsAsking(paid: Bool) -> Bool {
        mine && (paid || queue > 0)
    }

    /// A tap: marks the request as open and changes nothing that is shown. False while one is open.
    mutating func ask() -> Bool {
        guard !waiting else { return false }
        waiting = true
        refused = false
        return true
    }

    mutating func apply(_ reply: Reply) {
        waiting = false
        guard case .accepted(let going, let mine, let queued, let queue) = reply else {
            refused = true
            return
        }
        self.going = going
        self.mine = mine
        self.queued = queued
        self.queue = queue
    }

    func free(cap: Int?) -> Int? {
        guard let cap, let going else { return nil }
        return max(0, cap - going)
    }
}

// MARK: words for every answer

struct ClubArrivalWords: Equatable {
    enum Action: Equatable { case meetingPoint, code, nextEvent, invitation, retry, login, settings }

    let title: CheinCopy
    let detail: CheinCopy
    let action: Action?

    /// `place` and `startLine` come from the event; the time on a yes comes from the answer.
    static func of(_ answer: ClubArrivalAnswer?, place: CheinCopy, startLine: CheinCopy, zone: TimeZone) -> ClubArrivalWords {
        switch answer {
        case .none:
            return ClubArrivalWords(title: CheinCopy(zh: "到了就按住", en: "Hold when you're here"),
                                    detail: CheinCopy(zh: "只在按下时看一次位置，不保存", en: "Location is read once, while you hold. Not saved."), action: nil)
        case .some(.stamped(let stamp)):
            // Only what the server sent: the time, 第 N 次, both, or nothing.
            let time = stamp.at.map { ClubArrivalClock.time($0, zone: zone) }
            let zh = [time, stamp.visits.map { "第 \($0) 次亲临现场" }].compactMap { $0 }.joined(separator: " · ")
            let en = [time, stamp.visits.map { "in person, time \($0)" }].compactMap { $0 }.joined(separator: " · ")
            return ClubArrivalWords(title: CheinCopy(zh: "你到了", en: "You're here"), detail: CheinCopy(zh: zh, en: en), action: nil)
        case .some(.tooFar(let metres)):
            let title = metres.map { CheinCopy(zh: "还差 \(L08ArrivalOutcome.distance($0, zh: true))", en: "\(L08ArrivalOutcome.distance($0, zh: false)) to go") }
                ?? CheinCopy(zh: "还没到集合点", en: "Not at the meeting point yet")
            return ClubArrivalWords(title: title,
                                    detail: CheinCopy(zh: "集合点在\(place.zh)", en: "Meeting point: \(place.en)"), action: .meetingPoint)
        case .some(.tooEarly(let opensAt)):
            let title = opensAt.map { CheinCopy(zh: "\(ClubArrivalClock.time($0, zone: zone)) 起可以盖章", en: "Stamping opens at \(ClubArrivalClock.time($0, zone: zone))") }
                ?? CheinCopy(zh: "还没开始", en: "Not started yet")
            return ClubArrivalWords(title: title, detail: CheinCopy(zh: "\(startLine.zh) 开始", en: "Starts \(startLine.en)"), action: nil)
        case .some(.positionUnclear):
            return ClubArrivalWords(title: CheinCopy(zh: "位置不准", en: "Location unclear"),
                                    detail: CheinCopy(zh: "用领队手机上的码也能盖章", en: "The leader's code works too"), action: .code)
        case .some(.noPermission):
            return ClubArrivalWords(title: CheinCopy(zh: "没有位置权限", en: "No location access"),
                                    detail: CheinCopy(zh: "用领队手机上的码也能盖章", en: "The leader's code works too"), action: .code)
        case .some(.ended):
            return ClubArrivalWords(title: CheinCopy(zh: "活动已经结束", en: "This event has ended"),
                                    detail: CheinCopy(zh: "不能再盖章了", en: "Stamping is closed"), action: .nextEvent)
        case .some(.notSignedUp):
            return ClubArrivalWords(title: CheinCopy(zh: "你还没报名", en: "You haven't signed up"),
                                    detail: CheinCopy(zh: "报了名的人才能盖章", en: "Only people who signed up can stamp"), action: .invitation)
        case .some(.wrongCode):
            return ClubArrivalWords(title: CheinCopy(zh: "码不对", en: "Wrong code"),
                                    detail: CheinCopy(zh: "再看一眼领队的手机", en: "Check the leader's phone again"), action: nil)
        case .some(.offline):
            return ClubArrivalWords(title: CheinCopy(zh: "没连上网", en: "No connection"),
                                    detail: CheinCopy(zh: "还没盖章，有网了再按一次", en: "Not stamped yet. Hold again when you're online."), action: .retry)
        case .some(.signedOut):
            return ClubArrivalWords(title: CheinCopy(zh: "登录后盖章", en: "Log in to stamp"),
                                    detail: CheinCopy(zh: "盖章要知道是你", en: "The stamp needs to know it's you"), action: .login)
        case .some(.notOpen):
            return ClubArrivalWords(title: CheinCopy(zh: "这一场还不能盖章", en: "Stamping isn't open for this event"),
                                    detail: CheinCopy(zh: "", en: ""), action: .invitation)
        case .some(.failed):
            return ClubArrivalWords(title: CheinCopy(zh: "没盖上", en: "Not stamped"),
                                    detail: CheinCopy(zh: "再按一次", en: "Hold again"), action: .retry)
        case .some(.noAnswer):
            return ClubArrivalWords(title: CheinCopy(zh: "没收到回答", en: "No answer yet"),
                                    detail: CheinCopy(zh: "再按一次就知道", en: "Hold again to find out"), action: .retry)
        }
    }
}

// MARK: one position, once

#if canImport(CoreLocation) && os(iOS)
/// Reads a single fix for one hold, with the app's existing purpose text, after the user agreement allows it.
/// No background use, nothing kept after the answer.
@MainActor
final class ClubArrivalLocator: NSObject, CLLocationManagerDelegate {
    enum Result: Equatable {
        case fix(ClubArrivalPosition)
        case denied
        case unavailable
    }

    /// Without a fix by then the answer is `.unavailable`, which leads to the leader's code.
    static let limit: Duration = .seconds(12)

    private let manager = CLLocationManager()
    private var waiting: CheckedContinuation<Result, Never>?
    private var timer: Task<Void, Never>?
    /// One read at a time: a second call never replaces the waiting one (which would then never be answered).
    private var busy = false

    func readOnce() async -> Result {
        guard !busy else { return .unavailable }
        busy = true
        defer { busy = false }
        if let account = CheinData.resolve(Studio2Account.self) {
            guard await account.askForLocation() else { return .denied }
        }
        return await withCheckedContinuation { (continuation: CheckedContinuation<Result, Never>) in
            waiting = continuation
            manager.delegate = self
            manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
            switch manager.authorizationStatus {
            case .notDetermined: manager.requestWhenInUseAuthorization()
            case .authorizedWhenInUse, .authorizedAlways: request()
            default: finish(.denied)
            }
        }
    }

    /// Asks for the one fix and starts the 12 s only now: the time a person spends reading the permission question
    /// never counts. A second call while the timer runs does not restart it.
    private func request() {
        manager.requestLocation()
        guard timer == nil else { return }
        timer = Task { @MainActor [weak self] in
            try? await Task.sleep(for: ClubArrivalLocator.limit)
            guard !Task.isCancelled else { return }
            self?.finish(.unavailable)
        }
    }

    private func finish(_ result: Result) {
        guard let continuation = waiting else { return }
        waiting = nil
        timer?.cancel()
        timer = nil
        manager.delegate = nil
        continuation.resume(returning: result)
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        MainActor.assumeIsolated {
            guard self.waiting != nil else { return }
            switch manager.authorizationStatus {
            case .authorizedWhenInUse, .authorizedAlways: self.request()
            case .notDetermined: break
            default: self.finish(.denied)
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last else { return }
        let position = ClubArrivalPosition(latitude: last.coordinate.latitude, longitude: last.coordinate.longitude,
                                           accuracy: last.horizontalAccuracy >= 0 ? last.horizontalAccuracy : nil)
        MainActor.assumeIsolated { self.finish(.fix(position)) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        MainActor.assumeIsolated { self.finish(.unavailable) }
    }
}
#endif

/// One hold: position (or not) → answer. No request is sent without a fix.
@MainActor
enum ClubArrivalCheck {
    static func run(source: any ClubArrivalSource, eventID: String) async -> ClubArrivalAnswer {
        if source is ClubArrivalOff { return .notOpen }
        if let loop = source as? ClubArrivalLoop { return await loop.checkInHere(eventID: eventID) }
        #if DEBUG
        if source is ClubArrivalSample { return await source.checkIn(eventID: eventID, position: ClubArrivalPosition(latitude: 0, longitude: 0, accuracy: nil)) }
        #endif
        #if canImport(CoreLocation) && os(iOS)
        let locator = ClubArrivalLocator()
        switch await locator.readOnce() {
        case .fix(let position): return await source.checkIn(eventID: eventID, position: position)
        case .denied: return .noPermission
        case .unavailable: return .positionUnclear
        }
        #else
        return .positionUnclear
        #endif
    }
}

// MARK: prototype states (review host and previews)

/// The page states of the prototype (`zzz-club-event.js`). The answers behind them exist only in Debug builds:
/// a Release build never reaches the sample source.
enum ClubArrivalStates {
    /// club-event states that show the arrival form.
    static let arrival: Set<String> = ["arrive", "stamped", "too-far", "code", "wrong-code", "not-signed-up", "offline"]

    /// The sample event is in Shanghai; live events carry no zone yet (nil: the phone's).
    static var sampleZone: TimeZone? {
        #if DEBUG
        return TimeZone(identifier: "Asia/Shanghai")
        #else
        return nil
        #endif
    }

    static func seed(_ state: String) -> ClubArrivalAnswer? {
        #if DEBUG
        switch state {
        case "stamped", "checked":
            return .stamped(ClubArrivalStamp(at: Date(timeIntervalSince1970: 1_798_197_120), visits: 7, remainingToNext: 3))
        case "too-far": return .tooFar(metres: 1200)
        case "early": return .tooEarly(opensAt: Date(timeIntervalSince1970: 1_798_196_400))
        case "no-location": return .noPermission
        case "not-signed-up": return .notSignedUp
        case "offline": return .offline
        case "ended": return .ended
        case "signed-out": return .signedOut
        default: return nil
        }
        #else
        return nil
        #endif
    }
}

#if DEBUG
/// The sample answer to 我去, 不去了 and the waitlist: the server's numbers after the change.
@MainActor
enum ClubArrivalSampleRSVP {
    static func answer(_ kind: ClubArrivalInviteAction, to rsvp: ClubArrivalRSVP) async -> ClubArrivalRSVP.Reply {
        try? await Task.sleep(for: .milliseconds(700))
        let going = rsvp.going ?? 0
        let queue = rsvp.queue
        switch kind {
        case .going, .pay: return .accepted(going: going + 1, mine: true, queued: false, waiting: queue)
        // With people waiting the place goes to the first of them: the count stays, the waitlist shrinks.
        case .undo where queue > 0: return .accepted(going: going, mine: false, queued: false, waiting: queue - 1)
        case .undo: return .accepted(going: max(0, going - 1), mine: false, queued: false, waiting: 0)
        case .queue: return .accepted(going: going, mine: false, queued: true, waiting: queue)
        case .unqueue: return .accepted(going: going, mine: false, queued: false, waiting: queue)
        default: return .refused
        }
    }
}
#endif
