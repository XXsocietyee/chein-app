import Foundation
import CheinRoute

// Live data for the L19Games pages (12-17 data wave 2).
//
// - play-session: the old `PlaySessionView` read path, `AppSession.playReader(for:)` →
//   `PlaySessionReader.playSession()` (`GET` play nodes + branch route state). Read only: the app builds the
//   reader with `answersEnabled: false`, so nothing here writes. The app maps `PlaySnapshot` into these
//   lane types (`App/CheinDataL19GamesLive.swift`).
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

    public init(id: Int, name: String, address: String, story: String, passed: String, done: Bool, locked: Bool, lockReason: String?) {
        self.id = id
        self.name = name
        self.address = address
        self.story = story
        self.passed = passed
        self.done = done
        self.locked = locked
        self.lockReason = lockReason
    }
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

    public init(
        scope: L19PlayScope,
        title: String,
        summary: String,
        mode: L19PlayMode,
        availability: L19PlayAvailability,
        stations: [L19PlayStation],
        doneCount: Int,
        activityID: Int?
    ) {
        self.scope = scope
        self.title = title
        self.summary = summary
        self.mode = mode
        self.availability = availability
        self.stations = stations
        self.doneCount = doneCount
        self.activityID = activityID
    }
}

@MainActor
public protocol L19GamesData: AnyObject {
    /// True when a player account is signed in.
    var l19SignedIn: Bool { get }
    /// `.loaded` — the play; `.empty` — the play cannot be opened for this account or build (a retry would
    /// not change it); `.failed` — network or server trouble, retryable.
    func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead>
}
