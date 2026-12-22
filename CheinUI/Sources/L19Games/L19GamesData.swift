import Foundation
import CheinRoute
import SwiftUI

// Live data for the L19Games pages (12-17 data wave 2).
//
// - play-session (L11): the server-authoritative runtime the old `PlayExperienceView` used,
//   `AppSession.playExperience(for:)` (nodes + route state, journaled arrive / answer / checkin, original receipt
//   readback). Progress, points and completion come only from the server's receipt and readback. Without the
//   reviewed write grant the play is read-only. The app maps `PlaySnapshot` into these lane types
//   (`App/CheinDataL19GamesLive.swift`).
// - xmas-hunt (book / flip / hunting / finale) opens the native `journey-xmas` page (L05, live) instead of
//   the old xmas screen; that needs no L19 data.
//
// When nothing is registered (previews, CheinHost, tests) the pages keep their prototype sample data.

/// Which play a play-session link is about. Only explicit `activityId` / `topicId` params select one:
/// ticket or record ids from other lanes never select a real play.
public enum L19PlayScope: Sendable, Equatable, Hashable {
    case activity(Int)
    case topic(Int)

    public var id: Int {
        switch self {
        case .activity(let id): return id
        case .topic(let id): return id
        }
    }

    /// `activityId` wins over `topicId`; anything else (or a non-positive id) is no scope.
    public static func from(params: [String: String]) -> L19PlayScope? {
        if let raw = params["activityId"], let id = Int(raw), id > 0 { return .activity(id) }
        if let raw = params["topicId"], let id = Int(raw), id > 0 { return .topic(id) }
        return nil
    }
}

/// `PlaySnapshot.availability`, as the page needs it.
public enum L19PlayAvailability: Sendable, Equatable {
    case active
    case completed
    /// Not signed up for the activity (and not a lead spectator).
    case registrationRequired
    /// Paused, ended or not playable right now.
    case unavailable
    /// No stations configured yet.
    case empty
    /// A route mode this build does not know.
    case unknown
}

/// `PlayNodesResult.mode`: 1 city story, 2 free exploration, anything else unknown.
public enum L19PlayMode: Sendable, Equatable {
    case story
    case free
    case unknown
}

/// What the server asks for at a station (`PlayNodeTask` for city story). Anything this page cannot submit is `.other`.
public enum L19StationTask: Sendable, Equatable {
    case arrive
    case answer
    case scan
    case other
}

/// One answer option in server order; `id` is what the answer command sends.
public struct L19PlayOption: Sendable, Equatable {
    public let id: String
    public let text: String

    public init(id: String, text: String) {
        self.id = id
        self.text = text
    }
}

/// One visible station (`PlaySnapshot.visibleNodes`), in server order.
public struct L19PlayStation: Sendable, Equatable {
    public let id: Int
    public let name: String
    public let address: String
    /// `storyText`, else `description`, else empty.
    public let story: String
    /// `passText`, else empty.
    public let passed: String
    public let done: Bool
    public let locked: Bool
    public let lockReason: String?
    public let task: L19StationTask
    /// The question for `.answer`; empty otherwise.
    public let question: String
    /// Choice options for `.answer`; empty means a typed answer.
    public let options: [L19PlayOption]
    /// The station must be reached (located arrive or its code) before the answer is accepted.
    public let needsArrival: Bool
    public let arrived: Bool
    /// The station runs a playkit (qa pick, dice, hint ladder, photo check…) or a task this page does not draw:
    /// it opens the app's full station page (`L19GamesData.l19StationPage`), as MP pages/play opens advanced-game.
    public let kit: Bool
    /// O5: the place is closed (已打烊 / weather lock) or unsafe right now; the page offers a safe way on, never "go there".
    public let closed: Bool
    /// The server's words for `closed` (营业状态, weather), else empty.
    public let closedReason: String
    /// The server lets this closed station be skipped (archived, 0 points) instead of played.
    public let skippable: Bool
    /// r17 L06: the run has not started and begins here (go there first).
    public let start: Bool
    /// The station has coordinates, so the app can tell how far it is.
    public let located: Bool

    /// r17 #9: what answering scores and costs, the server's own sentence; empty when this run has no answer costs.
    public let answerCost: String
    /// r17 #9: the server's cooldown after a wrong answer ends then; nil when the station may be answered now.
    public let answerAfter: Date?
    /// r17 #9: every try is used; only the hint page's 看答案 goes on.
    public let outOfTries: Bool
    /// The station has a hint page (`L19GamesData.l19HintPage`).
    public let hints: Bool
    /// r17 L13: what a character said about the last wrong answer here; nil when the server sent no line.
    public let said: L19SpokenLine?

    public init(id: Int, name: String, address: String, story: String, passed: String, done: Bool, locked: Bool, lockReason: String?,
                task: L19StationTask = .other, question: String = "", options: [L19PlayOption] = [], needsArrival: Bool = false, arrived: Bool = false, kit: Bool = false,
                closed: Bool = false, closedReason: String = "", skippable: Bool = false, start: Bool = false, located: Bool = false,
                answerCost: String = "", answerAfter: Date? = nil, outOfTries: Bool = false, hints: Bool = false, said: L19SpokenLine? = nil) {
        self.id = id
        self.name = name
        self.address = address
        self.story = story
        self.passed = passed
        self.done = done
        self.locked = locked
        self.lockReason = lockReason
        self.task = task
        self.question = question
        self.options = options
        self.needsArrival = needsArrival
        self.arrived = arrived
        self.kit = kit
        self.closed = closed
        self.closedReason = closedReason
        self.skippable = skippable
        self.start = start
        self.located = located
        self.answerCost = answerCost
        self.answerAfter = answerAfter
        self.outOfTries = outOfTries
        self.hints = hints
        self.said = said
    }
}

/// One line a character says, picked by the server from its own facts. It never judges, scores or unlocks.
public struct L19SpokenLine: Sendable, Equatable {
    /// Empty when the line has no speaker.
    public let speaker: String
    public let text: String

    public init(speaker: String, text: String) {
        self.speaker = speaker
        self.text = text
    }
}

/// The last command of this run that the server has not settled for the page yet (journal + original receipt).
public enum L19Submission: Sendable, Equatable {
    /// Reading the original receipt after a restart or a lost reply.
    case checking(stationID: Int)
    /// Sent, no settled receipt yet. Not a failure; the same command is never sent twice.
    case pending(stationID: Int)
    /// The server's receipt confirms it.
    case confirmed(stationID: Int)
    /// The server settled it as not applied; `message` is the server's words.
    case failed(stationID: Int, message: String)

    public var stationID: Int {
        switch self {
        case .checking(let id), .pending(let id), .confirmed(let id), .failed(let id, _): return id
        }
    }
}

/// Why a command did not pass or was not sent. `server` carries the server's words verbatim.
public enum L19Refusal: Sendable, Equatable {
    case server(String)
    case tooFar(meters: Int?)
    case accuracyLow
    case locationOff
    case scanRequired
    /// The station cannot take this command now (locked, done, needs arrival first, not this build).
    case notOpen
    /// O5: the camera was refused (the scan falls back to the typed code).
    case cameraOff
    /// O5: the recognition model this station needs is unavailable.
    case modelUnavailable
    /// O5: the place is closed or unsafe now.
    case placeClosed
}

/// Result of one play command. Progress on the page only changes from `read`, never locally.
public enum L19CommandOutcome: Sendable, Equatable {
    /// Receipt and readback agree: the station is done (or arrived).
    case confirmed(L19PlayRead)
    /// A settled refusal (wrong answer, too far, wrong code): stay and say why.
    case rejected(L19Refusal, read: L19PlayRead?)
    /// Outcome unknown: the command is journaled and will be settled from its receipt.
    case pending(L19PlayRead?)
    /// Nothing was sent.
    case unavailable(L19Refusal)
}

/// What play-session shows for one play.
public struct L19PlayRead: Sendable, Equatable {
    public let scope: L19PlayScope
    public let title: String
    public let summary: String
    public let mode: L19PlayMode
    public let availability: L19PlayAvailability
    public let stations: [L19PlayStation]
    public let doneCount: Int
    /// The activity to sign up for when `availability == .registrationRequired`.
    public let activityID: Int?
    /// This build holds the reviewed write grant for this play; false shows the stations read-only.
    public let canSubmit: Bool
    public let submission: L19Submission?
    /// The run's dice seed from the server, when the server sends one: online D20 checks roll on it
    /// (`L19StoryRun.online`), so a roll is the same on every device and after a reinstall.
    public let rollSeed: String?
    /// O5: the unsettled command may be sent again with its journaled request id (the runtime verified the readback).
    public let retryAllowed: Bool
    /// O5: the play's content version; a change mid-play asks the player before the run goes on.
    public let contentVersion: String?
    /// r17-L33: the last good read of this play, kept because the server could not be reached (underpass, metro).
    /// Read-only (`canSubmit` is false); the page says so and offers a retry.
    public let offline: Bool
    /// r17 D8: when the server stops taking this activity run; nil for self-play and older servers.
    public let playUntil: Date?
    /// The activity has ended and this run, begun before that, is inside its grace period.
    public let inGrace: Bool
    /// r17-L17: straight line from the last finished stop through the stops left, in metres; nil when unknown or short.
    public let remainingMeters: Double?
    /// r17-L17: the route has codes on site. A street route has none, so the page never offers to scan one.
    public let hasStationCodes: Bool

    public init(
        scope: L19PlayScope,
        title: String,
        summary: String,
        mode: L19PlayMode,
        availability: L19PlayAvailability,
        stations: [L19PlayStation],
        doneCount: Int,
        activityID: Int?,
        canSubmit: Bool = false,
        submission: L19Submission? = nil,
        rollSeed: String? = nil,
        retryAllowed: Bool = false,
        contentVersion: String? = nil,
        offline: Bool = false,
        playUntil: Date? = nil,
        inGrace: Bool = false,
        remainingMeters: Double? = nil,
        hasStationCodes: Bool = true
    ) {
        self.scope = scope
        self.title = title
        self.summary = summary
        self.mode = mode
        self.availability = availability
        self.stations = stations
        self.doneCount = doneCount
        self.activityID = activityID
        self.canSubmit = canSubmit
        self.submission = submission
        self.rollSeed = rollSeed
        self.retryAllowed = retryAllowed
        self.contentVersion = contentVersion
        self.offline = offline
        self.playUntil = playUntil
        self.inGrace = inGrace
        self.remainingMeters = remainingMeters
        self.hasStationCodes = hasStationCodes
    }
}

@MainActor
public protocol L19GamesData: AnyObject {
    /// True when a player account is signed in.
    var l19SignedIn: Bool { get }
    /// `.loaded` — the play; `.empty` — the play cannot be opened for this account or build (a retry would
    /// not change it); `.failed` — network or server trouble, retryable. A journaled command from an earlier
    /// launch is settled from its original receipt here before progress is shown.
    func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead>
    /// `/api/play/arrive` with a one-shot fix (accuracy, sampling time, simulated flag, coordinate system).
    func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome
    /// `/api/play/answer`; the server judges it.
    func l19Answer(scope: L19PlayScope, stationID: Int, answer: String) async -> L19CommandOutcome
    /// `/api/play/checkin` with a scanned or typed station code.
    func l19Scan(scope: L19PlayScope, stationID: Int, code: String) async -> L19CommandOutcome
    /// The camera scanner scan-entry uses; nil when the camera is not available in this build.
    func l19Scanner(onCode: @escaping (String) -> Void) -> AnyView?
    /// The full station page for a `kit` station (playkit first, then its base task), on the same run as `l19Play`.
    func l19StationPage(scope: L19PlayScope, stationID: Int) -> AnyView?
    /// The station's hint levels and 看答案 for a plain question, on the same run; every price is confirmed there first.
    func l19HintPage(scope: L19PlayScope, stationID: Int) -> AnyView?
    /// r17 L10: walking lines over the run page while it is in front; nil when this build has none.
    func l19WalkLines(scope: L19PlayScope) -> AnyView?
    /// r17 L13: a character's line on arriving at a station; nil stays quiet.
    func l19ArrivalLine(scope: L19PlayScope, stationID: Int) async -> L19SpokenLine?
    /// r17 L13: the closing line of a finished run; nil stays quiet.
    func l19FinaleLine(scope: L19PlayScope) async -> L19SpokenLine?
    /// O5: an opaque key of the signed-in account (memory only, never logged or sent). A change drops the open run.
    var l19AccountKey: String? { get }
    /// O5: send the unsettled command again with its journaled request id, only when `L19PlayRead.retryAllowed`.
    /// Never called automatically.
    func l19RetryPending(scope: L19PlayScope) async -> L19CommandOutcome
    /// O5: pause the run's clock and keep its journal before leaving. False when the save could not be confirmed.
    func l19SaveAndExit(scope: L19PlayScope) async -> Bool
    /// O5: skip a closed / unsafe station where the server allows it (`L19PlayStation.skippable`).
    func l19SkipClosed(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome
    /// r17 L15: the 队伍 button for a team run (it opens the teammates' read-only progress). Nil outside a team run.
    func l19TeamEntry(scope: L19PlayScope) -> AnyView?
    /// r17 L06: metres to a station while the page is in front. Read only, never asks for permission, never arrives;
    /// it yields nothing without a granted location.
    func l19Distance(scope: L19PlayScope, stationID: Int) -> AsyncStream<Double>
    /// r17 L06: the app's maps chooser for a station; nil when the station has no coordinates.
    func l19Directions(scope: L19PlayScope, stationID: Int) -> AnyView?
    /// r17-L16: progress clocks and festival lines; nil when they could not be read (keep what is shown).
    func l19Extras(scope: L19PlayScope) async -> L19PlayExtras?
    /// r17-L16: device speed in m/s while a run is on screen; nil without location access. Never asks for it.
    func l19Speeds() -> AsyncStream<Double>?
    /// r17-L22: 遇到问题 can be sent for this play.
    func l19CanReportIssue(scope: L19PlayScope) -> Bool
    func l19ReportIssue(scope: L19PlayScope, stationID: Int?, choice: L19IssueChoice) async -> L19IssueOutcome
    func l19Note(_ note: L19PlayNote, scope: L19PlayScope)
}

extension L19GamesData {
    public func l19StationPage(scope: L19PlayScope, stationID: Int) -> AnyView? { nil }
    public func l19HintPage(scope: L19PlayScope, stationID: Int) -> AnyView? { nil }
    public func l19WalkLines(scope: L19PlayScope) -> AnyView? { nil }
    public func l19ArrivalLine(scope: L19PlayScope, stationID: Int) async -> L19SpokenLine? { nil }
    public func l19FinaleLine(scope: L19PlayScope) async -> L19SpokenLine? { nil }
    public var l19AccountKey: String? { nil }
    public func l19RetryPending(scope: L19PlayScope) async -> L19CommandOutcome { .unavailable(.notOpen) }
    public func l19SaveAndExit(scope: L19PlayScope) async -> Bool { true }
    public func l19SkipClosed(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome { .unavailable(.notOpen) }
    public func l19TeamEntry(scope: L19PlayScope) -> AnyView? { nil }
    public func l19Distance(scope: L19PlayScope, stationID: Int) -> AsyncStream<Double> { AsyncStream { $0.finish() } }
    public func l19Directions(scope: L19PlayScope, stationID: Int) -> AnyView? { nil }
    public func l19Extras(scope: L19PlayScope) async -> L19PlayExtras? { nil }
    public func l19Speeds() -> AsyncStream<Double>? { nil }
    public func l19CanReportIssue(scope: L19PlayScope) -> Bool { false }
    public func l19ReportIssue(scope: L19PlayScope, stationID: Int?, choice: L19IssueChoice) async -> L19IssueOutcome { .failed("") }
    public func l19Note(_ note: L19PlayNote, scope: L19PlayScope) {}
}
