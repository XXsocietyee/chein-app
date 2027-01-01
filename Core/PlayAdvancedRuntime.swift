import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Observation

public struct PlayAdvancedState: Equatable {
    public let sessionID: Int; public let activityID: Int; public let topicID: Int; public let nodeID: Int
    public let status: String; public let version: Int; public let score: Int?
    public let ownerType: Int?
    public let readyForBase: Bool; public let deadlineAt: Int64?; public let inline: Bool
    /// r17 L23 / c7-P2-12: server clock at the moment the view was produced (additive backend field).
    public let serverNow: Int64?
    /// Device clock when this view was decoded. Not part of equality: two decodes of one view are the same state.
    let receivedAt: PlayAdvancedReceivedAt
    public let config: PlayWireValue; public let draws: [PlayWireValue]; public let branch: PlayWireValue
    public let playKit: PlayWireValue; public let multiplayer: PlayWireValue
    public let storyVariables: [String: PlayWireValue]
    public let objectCard: ObjectCard?
    public let modInstallationRuntime: PlayWireValue
    /// UG-03/04 accusation config and the clues this run has earned. `.null` and empty hide the accusation screen.
    public let accusation: PlayWireValue
    public let clues: [PlayWireValue]
    /// MP terminal result (`playkit-view.js` terminal fields): server retry permission, challenge marker,
    /// outcome reply/images, completed units and, after a challenge RETRY, the session it replaced.
    public let canRetry: Bool
    public let challenge: PlayWireValue
    public let outcomeFeedback: PlayWireValue
    public let completedUnits: Int?
    public let plainOutcome: Bool
    public let retrySourceSessionID: Int?
    let modInstallationReceipt: PlayWireValue
    public var isMultiplayer: Bool { config["multiplayer"]["enabled"].bool == true }
    public var needsUnverifiedSteps: Bool { playKit["steps"].object != nil && playKit["steps"]["reached"].bool != true }
    public init(_ raw: PlayWireValue) throws { try self.init(raw, receivedAtMilliseconds: nil) }
    public init(_ raw: PlayWireValue, receivedAtMilliseconds: Int64?) throws {
        guard let session = raw["sessionId"].integer, session > 0, let node = raw["nodeId"].integer, node > 0,
              let version = raw["version"].integer, version >= 0,
              let activity = raw["activityId"].integer, activity >= 0,
              let topic = raw["topicId"].integer, topic > 0,
              let status = raw["status"].text, !status.isEmpty else { throw PlayExperienceError.malformed }
        sessionID = session; activityID = activity; topicID = topic; nodeID = node; self.version = version; self.status = status
        ownerType = raw["ownerType"].integer
        score = raw["score"].integer; readyForBase = raw["readyForBase"].bool == true
        deadlineAt = raw["deadlineAt"].integer.flatMap { $0 > 0 ? Int64($0) : nil }
        serverNow = raw["serverNow"].integer.flatMap { $0 > 0 ? Int64($0) : nil }
        receivedAt = PlayAdvancedReceivedAt(milliseconds: receivedAtMilliseconds ?? Int64(Date().timeIntervalSince1970 * 1000))
        inline = raw["present"].text == "inline"; config = raw["config"]; draws = raw["draws"].array ?? []
        branch = raw["branch"]; playKit = raw["playKit"]; multiplayer = raw["multiplayer"]
        storyVariables = raw["vars"].object ?? [:]
        objectCard = PlayObjectCardReceiptDecoder.decode(raw["objectCard"])
        modInstallationRuntime = raw["modInstallationRuntime"]
        accusation = raw["accusation"]; clues = raw["clues"].array ?? []
        canRetry = raw["canRetry"].bool == true; challenge = raw["challenge"]; outcomeFeedback = raw["outcomeFeedback"]
        completedUnits = raw["completedUnits"].integer.flatMap { $0 >= 0 ? $0 : nil }
        plainOutcome = raw["plainOutcome"].bool == true
        retrySourceSessionID = raw["retrySourceSessionId"].integer
        modInstallationReceipt = modInstallationRuntime == .null ? .null : raw
    }
    /// `deadlineAt` is a server deadline. r17 L23 / c7-P2-12: when the view carries `serverNow`, remaining time is
    /// measured on the server clock (serverNow + device time elapsed since decode), so a fast or slow phone clock does
    /// not change it. Without `serverNow` (older backend) remaining time stays unknown; the device clock never fills it in.
    public func remainingSeconds(nowMilliseconds: Int64) -> Int? {
        guard let deadlineAt, let serverNow else { return nil }
        let elapsed = max(0, nowMilliseconds - receivedAt.milliseconds)
        let left = deadlineAt - (serverNow + elapsed)
        return left <= 0 ? 0 : Int((left + 999) / 1000)
    }
}

/// r17 L23 self-check P1: the server keeps a 5 s receipt grace after a timed station's deadline, so one read at
/// zero can still say RUNNING. The client reads once at the deadline, then again every 2 s (at most 3 more) while the
/// same deadline is still RUNNING; it stops as soon as the server returns the end state. Mirrors the mini program.
public enum PlayAdvancedDeadlineCheck {
    public static let retryIntervalMilliseconds: Int64 = 2_000
    public static let maxRetries = 3
    /// Milliseconds until the deadline (server clock when the view carries `serverNow`), 0 when already past;
    /// nil when there is nothing to watch.
    public static func firstDelayMilliseconds(_ state: PlayAdvancedState, nowMilliseconds: Int64) -> Int64? {
        guard state.status.uppercased() == "RUNNING", let deadlineAt = state.deadlineAt else { return nil }
        let serverNow = state.serverNow.map { $0 + max(0, nowMilliseconds - state.receivedAt.milliseconds) } ?? nowMilliseconds
        return max(0, deadlineAt - serverNow)
    }
    /// True while the latest view is still the same session and deadline, and still RUNNING.
    public static func needsRead(watched: PlayAdvancedState, latest: PlayAdvancedState?) -> Bool {
        guard let latest else { return false }
        return latest.sessionID == watched.sessionID && latest.deadlineAt == watched.deadlineAt && latest.status.uppercased() == "RUNNING"
    }
}

/// Decode-time device clock; always equal so it never affects state comparisons.
struct PlayAdvancedReceivedAt: Equatable {
    let milliseconds: Int64
    static func == (lhs: Self, rhs: Self) -> Bool { true }
}
public enum PlayKitActionCatalog {
    /// Source: Flutter playkit_host.dart plus the newer mini-program playkit-view action catalog.
    /// Bingo is server progress without an action. Walk cannot manufacture encrypted step proof.
    public static let actions: [String: Set<String>] = [
        "sort": ["SUBMIT_SORT"], "match": ["SUBMIT_MATCH"], "classify": ["SUBMIT_CLASSIFY"],
        "compare": ["SUBMIT_COMPARE"], // Current backend-only family, absent from historical client hosts.
        // MP 以物换物 / 调音台 (playkit-view.js `barter:submit` / `mixer:submit`).
        "barter": ["SUBMIT_BARTER"], "mixer": ["SUBMIT_MIXER"],
        "compass": ["START_CHALLENGE", "SUBMIT_COMPASS", PlayKitSensorStation.reportAction, PlayKitSensorStation.skipAction],
        "shout": ["START_CHALLENGE", "SUBMIT_SHOUT", PlayKitSensorStation.reportAction, PlayKitSensorStation.skipAction],
        // r17 #12: multi-slot accusation (SUBMIT_ACCUSATION) is judged on the qa segment.
        "qa": ["SUBMIT_QA", "SUBMIT_ACCUSATION"], "branch": ["CHOOSE"], "estimate": ["SUBMIT_ESTIMATE"],
        "pricePair": ["SUBMIT_PRICE_PAIR"], "hiddenObject": ["SUBMIT_HIDDEN_OBJECT"],
        "countdown": ["START_CHALLENGE", "SUBMIT_COUNTDOWN"], "stopwatch": ["START_CHALLENGE", "SUBMIT_STOPWATCH"],
        "blindTaste": ["SUBMIT_BLIND_TASTE"], "diyName": ["SUBMIT_DIY_NAME"], "steps": ["SUBMIT_STEPS", PlayKitSensorStation.reportAction, PlayKitSensorStation.skipAction],
        "dailySign": ["CLAIM_DAILY_SIGN"], "slowTask": ["START_SLOW_TASK", "CLAIM_SLOW_TASK"], "silentOrder": [],
        "coinFlip": ["FLIP_COIN"], "diceRoll": ["ROLL_DICE"], "predict": ["SUBMIT_PREDICT", "SKIP_CLOSED_PREDICT"],
        "reaction": ["START_CHALLENGE", "SUBMIT_REACTION"],
        "ballShake": ["START_CHALLENGE", "SUBMIT_BALL_SHAKE", PlayKitSensorStation.reportAction, PlayKitSensorStation.skipAction],
        "quietHold": ["START_CHALLENGE", "SUBMIT_QUIET_HOLD", PlayKitSensorStation.reportAction, PlayKitSensorStation.skipAction],
        "random": ["DRAW"], "scan": ["SUBMIT_SCAN"],
        "profile": ["SUBMIT_PROFILE"], "photoCheck": ["SUBMIT_PHOTO_CHECK", PlayKitInputContract.recordAction], "note": ["SUBMIT_NOTE"],
        "typeIn": ["START_CHALLENGE", "SUBMIT_TYPE_IN"], "timeWindow": [], "musicCorner": [], "walk": [], "gameTimer": [], "stickerBook": [], "bingo": [],
        // UG-01 and the album completion are play actions. Album carries image URLs, not a price or payment.
        "hangman": ["SUBMIT_HANGMAN"], "album": ["SUBMIT_ALBUM"],
        "trueFalse": ["SUBMIT_TRUE_FALSE"], "imageGuess": ["SUBMIT_IMAGE_GUESS"],
        "jigsaw": ["SUBMIT_JIGSAW"], "scratchCard": ["SUBMIT_SCRATCH_CARD"],
        // r17 #18 deduction kits (DeductionKits.swift): the server judges; answers never reach the device.
        "casebook": ["SUBMIT_CASEBOOK"], "testimony": ["PRESS_TESTIMONY", "SUBMIT_TESTIMONY"], "streetSeq": ["SUBMIT_STREET_SEQ"]
    ]
    public static func payload(kind: String, action: String, detail: [String: PlayWireValue]) throws -> [String: PlayWireValue] {
        guard actions[kind]?.contains(action) == true else { throw PlayExperienceError.unsupported }
        switch action {
        case "FLIP_COIN", "ROLL_DICE": return [:] // Never invent a random outcome client-side.
        case "SKIP_CLOSED_PREDICT": return [:] // MP `predict:skip`: the server re-checks that the round is closed.
        case PlayKitSensorStation.reportAction, PlayKitSensorStation.skipAction:
            return PlayKitSensorStation.payload(kind: kind, action: action, denied: detail["denied"]?.bool == true)
        case "START_CHALLENGE":
            if ["reaction", "ballShake", "quietHold", "typeIn", "countdown", "stopwatch", "shout", "compass"].contains(kind) { return ["game": .string(kind)] }
            return detail
        case "SUBMIT_REACTION":
            guard let times = detail["times"]?.array, !times.isEmpty, times.allSatisfy({ ($0.integer ?? -1) >= 0 }) else { throw PlayExperienceError.invalidAction }
            return PlayKitChallengeAttempt.attach(["roundsMs": .array(times)], detail: detail)
        case "SUBMIT_QUIET_HOLD":
            guard let seconds = detail["heldSeconds"]?.double, seconds.isFinite, seconds >= 0, seconds <= 3600 else { throw PlayExperienceError.invalidAction }
            return PlayKitChallengeAttempt.attach(["heldMs": .int(Int((seconds * 1000).rounded()))], detail: detail)
        case "SUBMIT_BALL_SHAKE":
            guard let hits = detail["hits"]?.integer, hits >= 0 else { throw PlayExperienceError.invalidAction }
            // MP `withAttempt`: carry a fresh server attemptId when the kit has one.
            if let attempt = detail["attemptId"]?.integer, attempt > 0 { return ["hits": .int(hits), "attemptId": .int(attempt)] }
            return ["hits": .int(hits)]
        default: return detail
        }
    }
}

/// MP P-23 / round 11 i1 (`playkit-view.js` `compass|ballshake|quiethold|shout:readfail|micdenied|skip`):
/// a sensor station never traps the player. The client only reports a failed read (or a denied
/// permission, which the server counts to the threshold at once) and only asks to skip; the server
/// counts the failures, applies the author switch / leader release and sends `canSkip`. A skipped
/// station is finished with 0 points.
public enum PlayKitSensorStation {
    public static let reportAction = "REPORT_SENSOR_FAILURE"
    public static let skipAction = "SKIP_SENSOR_STATION"
    public static let kinds: Set<String> = ["compass", "ballShake", "quietHold", "shout", "steps"]
    public static func payload(kind: String, action: String, denied: Bool) -> [String: PlayWireValue] {
        if action == reportAction, denied { return ["game": .string(kind), "denied": .bool(true)] }
        return ["game": .string(kind)]
    }
    /// The skip control follows the server only: `canSkip`, not yet skipped, not already done.
    public static func offersSkip(_ segment: PlayWireValue) -> Bool {
        segment["canSkip"].bool == true && segment["skipped"].bool != true && segment["done"].bool != true
            && segment["submitted"].bool != true && segment["reached"].bool != true
    }
}

/// reaction, ballShake and quietHold may submit only after START_CHALLENGE was sent.
public enum PlayKitChallengeStartGate {
    public static let kinds: Set<String> = ["reaction", "ballShake", "quietHold"]
    public static let submitActions: Set<String> = ["SUBMIT_REACTION", "SUBMIT_BALL_SHAKE", "SUBMIT_QUIET_HOLD"]
    public static func allowsSubmit(kind: String, action: String, started: Bool) -> Bool {
        guard kinds.contains(kind), submitActions.contains(action) else { return true }
        return started
    }
}

/// Closing the advanced panel also closes a playkit sheet opened from it.
public struct AdvancedPlayKitPresentation: Equatable {
    public var advancedOpen: Bool
    public var playKitOpen: Bool
    public init(advancedOpen: Bool, playKitOpen: Bool) {
        self.advancedOpen = advancedOpen
        self.playKitOpen = playKitOpen
    }
    public func closingAdvancedPanel() -> Self {
        Self(advancedOpen: false, playKitOpen: false)
    }
    /// One sheet at a time: dismissing the playkit sheet leaves the advanced panel as it was.
    public func closingPlayKitSheet() -> Self {
        Self(advancedOpen: advancedOpen, playKitOpen: false)
    }
}

/// A failed leaderboard fetch is an error. An empty successful board is not.
public enum LeaderboardFetchPresentation: Equatable {
    case error, empty, ready, other
    public static func resolve(phase: String, rowCount: Int) -> Self {
        if phase == "failed" { return .error }
        if phase == "ready" { return rowCount == 0 ? .empty : .ready }
        return .other
    }
}

/// A disabled primary action still explains itself when tapped (a game step: no talk of payment).
public enum DisabledCallToAction {
    public static func reason(enabled: Bool) -> String? {
        guard !enabled else { return nil }
        return W8Text.t(
            "暂时无法继续，请稍后重试",
            "Can't continue right now. Try again later.")
    }
}

/// Silent-order give-up stops the local clock. It is not a completion or subscription.
public struct PlayKitSilentOrderGiveUp: Equatable {
    public var running: Bool
    public var gaveUp: Bool
    public init(running: Bool, gaveUp: Bool = false) {
        self.running = running
        self.gaveUp = gaveUp
    }
    public mutating func giveUp() {
        running = false
        gaveUp = true
    }
}
/// QA-097: on return, the plain question after a special game opens only when the server recorded the game
/// COMPLETED and the state read back says the base task is ready (the same `readyForBase` that 继续 needs today).
public enum PlayAdvancedRecordedRestore {
    public static func opensBaseTask(told: PlayAdvancedGameState?, restored: PlayAdvancedState?) -> Bool {
        guard told == .completed, let restored else { return false }
        return restored.readyForBase
    }
}
public struct PlayAdvancedPending: Codable, Equatable {
    public let sessionID: Int; public let version: Int; public let key: String
    public let action: String; public let payload: [String: PlayWireValue]
}
/// `GET api/play/advanced/receipt` answered 404 with `data.intentNotExecuted`: the server never ran this action.
/// It counts only after the action itself was answered; after a timeout the request may still be running.
struct PlayAdvancedNotExecuted: Error, Equatable {}
extension PlayExperienceService {
    public func startAdvanced(activityID: Int, topicID: Int, nodeID: Int, token: String) async throws -> PlayAdvancedState {
        guard activityID >= 0, topicID > 0, nodeID > 0 else { throw APIError.invalidRequest }
        var body: [String: PlayWireValue] = ["activityId": .int(activityID), "topicId": .int(topicID), "nodeId": .int(nodeID)]
        body.merge(PlayClientCapabilities.startFields()) { current, _ in current }
        let state = try PlayAdvancedState(await request("api/play/advanced/start", json: body, capability: .advanced, token: token))
        guard state.activityID == activityID, state.topicID == topicID, state.nodeID == nodeID else { throw PlayExperienceError.malformed }
        return state
    }
    public func advancedState(sessionID: Int, token: String) async throws -> PlayAdvancedState {
        guard sessionID > 0 else { throw APIError.invalidRequest }
        let state = try PlayAdvancedState(await request("api/play/advanced/state", query: ["sessionId": String(sessionID)], capability: .reads, token: token))
        guard state.sessionID == sessionID else { throw PlayExperienceError.malformed }; return state
    }
    public func advancedAction(_ pending: PlayAdvancedPending, token: String) async throws -> PlayAdvancedState {
        guard pending.sessionID > 0, pending.version >= 0, !pending.key.isEmpty else { throw APIError.invalidRequest }
        let state = try PlayAdvancedState(await request("api/play/advanced/action", json: [
            "sessionId": .int(pending.sessionID), "version": .int(pending.version), "idempotencyKey": .string(pending.key),
            "action": .string(pending.action), "payload": .object(pending.payload)
        ], capability: .advanced, token: token))
        guard state.sessionID == pending.sessionID, state.version > pending.version else { throw PlayExperienceError.malformed }; return state
    }
    /// `advanced-game resolveUnknown`: `GET api/play/advanced/receipt {sessionId, idempotencyKey}`. Proof for this one
    /// request only: the same session and key, and a view the action produced (version past the one it was sent at).
    public func advancedReceipt(_ pending: PlayAdvancedPending, token: String) async throws -> PlayAdvancedState {
        guard pending.sessionID > 0, !pending.key.isEmpty else { throw APIError.invalidRequest }
        let raw = try await request("api/play/advanced/receipt", query: ["sessionId": String(pending.sessionID), "idempotencyKey": pending.key],
                                    capability: .reads, token: token)
        guard raw["sessionId"].tolerantInteger == pending.sessionID, raw["idempotencyKey"].text == pending.key else { throw PlayExperienceError.malformed }
        let state = try PlayAdvancedState(raw["view"])
        guard state.sessionID == pending.sessionID, state.version > pending.version else { throw PlayExperienceError.malformed }
        return state
    }
    public func advancedLeaderboard(activityID: Int, topicID: Int, nodeID: Int, token: String) async throws -> [PlayWireValue] {
        guard activityID >= 0, topicID > 0, nodeID > 0 else { throw APIError.invalidRequest }
        let value = try await request("api/play/advanced/leaderboard", query: ["activityId": String(activityID), "topicId": String(topicID), "nodeId": String(nodeID)], capability: .reads, token: token)
        guard let rows = value.array, rows.count <= 100, rows.allSatisfy({ ($0["rank"].integer ?? 0) > 0 && ($0["ownerId"].integer ?? 0) > 0 && $0["score"].integer != nil && ($0["elapsedSeconds"].integer ?? -1) >= 0 && ($0["completedUnits"].integer ?? -1) >= 0 && $0["displayName"].text?.isEmpty == false }) else { throw PlayExperienceError.malformed }
        return rows
    }
}
@available(macOS 14.0, *)
@MainActor @Observable public final class PlayAdvancedCoordinator {
    public private(set) var state: PlayAdvancedState?
    public private(set) var pending: PlayAdvancedPending?
    public private(set) var phase = "idle"
    public private(set) var issue: PlayExperienceError?
    /// r17 #8: entitlement lost / run ended on this station. The screen shows a full-screen state, no retry.
    public private(set) var refusal: PlayBusinessRefusal?
    public private(set) var leaderboard: [PlayWireValue] = []
    public private(set) var leaderboardPhase = "idle"
    public private(set) var playKitPresentation = AdvancedPlayKitPresentation(advancedOpen: true, playKitOpen: false)
    private var acknowledgedChallengeStarts = Set<String>()
    private var leaderboardGeneration: UInt64 = 0
    private var teamSurfaceRevision: UInt64 = 0
    private var teamSurfaceActive = false
    private let defaultTeamSurfaceID = UUID()
    private var teamSurfaceOwner: UUID?
    public var canTeamInteract: Bool {
        canInteract && (state.map { state in
            let now = Int64(Date().timeIntervalSince1970 * 1000)
            // r17 L23 / c7-P2-12: server clock when the view carries one; the old device-clock check otherwise.
            if let left = state.remainingSeconds(nowMilliseconds: now) { return left > 0 }
            return state.deadlineAt.map { $0 > now } ?? true
        } ?? true)
    }
    public var teamProjection: PlayAdvancedTeamProjection? {
        guard isCurrent, !["stale", "disabled"].contains(phase), let state, let owner else { return nil }
        return .init(state: state, actorID: owner.accountID)
    }
    public var leaderboardMetric: PlayAdvancedLeaderboardMetric? {
        guard isCurrent, !["stale", "disabled"].contains(phase), let state, state.config["leaderboard"]["enabled"].bool == true else { return nil }
        return state.config["leaderboard"]["metric"].text.flatMap(PlayAdvancedLeaderboardMetric.init(rawValue:))
    }
    public func beginTeamSurface(id: UUID? = nil) {
        let identity = id ?? defaultTeamSurfaceID
        guard teamSurfaceOwner != identity else { return }
        teamSurfaceOwner = identity; teamSurfaceActive = true; teamSurfaceRevision &+= 1
        clearAdvancedLeaderboard()
    }
    public func endTeamSurface(id: UUID? = nil) {
        guard teamSurfaceOwner == (id ?? defaultTeamSurfaceID) else { return }
        teamSurfaceOwner = nil; teamSurfaceActive = false; teamSurfaceRevision &+= 1
        clearAdvancedLeaderboard()
    }
    private func clearAdvancedLeaderboard() {
        leaderboardGeneration &+= 1; leaderboard = []; leaderboardPhase = "idle"
    }
    public func loadAdvancedLeaderboard(surfaceID: UUID? = nil) async {
        guard teamSurfaceOwner == (surfaceID ?? defaultTeamSurfaceID), teamSurfaceActive, isCurrent, let session = owner, let state, let metric = leaderboardMetric,
              leaderboardPhase != "loading" else { return }
        leaderboardGeneration &+= 1; let request = leaderboardGeneration
        let surface = teamSurfaceRevision; let runtimeGeneration = generation; leaderboardPhase = "loading"; leaderboard = []
        do {
            let rows = try await service.advancedLeaderboard(activityID: activityID, topicID: topicID, nodeID: nodeID, token: session.token)
            guard request == leaderboardGeneration else { return }
            guard teamSurfaceActive, surface == teamSurfaceRevision, currentSession() == session,
                  self.state?.sessionID == state.sessionID, self.state?.version == state.version,
                  leaderboardMetric == metric else { leaderboardPhase = "idle"; return }
            leaderboard = rows; leaderboardPhase = "ready"
        } catch {
            guard request == leaderboardGeneration else { return }
            guard teamSurfaceActive, surface == teamSurfaceRevision, currentSession() == session else { leaderboardPhase = "idle"; return }
            if case PlayExperienceError.unauthorized = error {
                failure(error, session: session, generation: runtimeGeneration)
            } else if case APIError.unauthorized = error {
                failure(error, session: session, generation: runtimeGeneration)
            } else { leaderboard = []; leaderboardPhase = "failed" }
        }
    }
    public func reviewTeamAction(_ action: PlayAdvancedTeamReview.Action, surfaceID: UUID? = nil) throws -> PlayAdvancedTeamReview {
        guard let surfaceOwner = teamSurfaceOwner, surfaceOwner == (surfaceID ?? defaultTeamSurfaceID), teamSurfaceActive, canTeamInteract, let state, let owner, let team = teamProjection else { throw PlayExperienceError.staleSession }
        switch action {
        case .assign(let memberID, let roleID):
            guard team.canAssign(memberID: memberID, roleID: roleID) else { throw PlayExperienceError.invalidAction }
            return .init(action: action, sessionID: state.sessionID, nodeID: state.nodeID, version: state.version,
                         memberName: team.members.first { $0.id == memberID }?.name, roleLabel: team.roleLabel(roleID), owner: owner, surfaceRevision: teamSurfaceRevision, surfaceID: surfaceOwner)
        case .completeUnit:
            guard team.canRequestUnit else { throw PlayExperienceError.invalidAction }
            return .init(action: action, sessionID: state.sessionID, nodeID: state.nodeID, version: state.version,
                         memberName: nil, roleLabel: team.myRole.map(team.roleLabel), owner: owner, surfaceRevision: teamSurfaceRevision, surfaceID: surfaceOwner)
        }
    }
    public func submitTeamReview(_ review: PlayAdvancedTeamReview) async {
        guard teamSurfaceActive, review.surfaceRevision == teamSurfaceRevision,
              review.surfaceID == teamSurfaceOwner, review.owner == currentSession() else { return }
        guard state?.sessionID == review.sessionID, state?.nodeID == review.nodeID, state?.version == review.version,
              (try? reviewTeamAction(review.action, surfaceID: review.surfaceID)) != nil else { issue = .staleSession; return }
        switch review.action {
        case .assign(let memberID, let roleID): await assignRole(memberID: memberID, roleID: roleID)
        case .completeUnit: await completeUnit()
        }
    }
    private var cardReceipts = PlayObjectCardReceiptCache()
    private var cardLifetime: UInt64 = 0
    private var pendingRequestedCard = false
    public var objectCardReceipt: PlayObjectCardReceipt? { isCurrent ? cardReceipts.receipt : nil }
    public func clearObjectCardReceipt() { cardLifetime &+= 1; cardReceipts.clear() }
    let activityID: Int; let topicID: Int; let nodeID: Int
    let service: PlayExperienceService
    let currentSession: () -> PlayExperienceSession?
    private var owner: PlayExperienceSession?
    private var generation: UInt64 = 0
    private let modGameplayMode: PlayGameplayMode?
    private let modJournal: ModInstallationNativeRuntimeJournal?
    private var modRecord: ModInstallationNativeRuntimeRecord?
    private var modJournalReadFailed = false
    private var modProofRequired = false
    private var modActionReceipt: PlayAdvancedState?
    public var modInstallationActionReceipt: PlayAdvancedState? { isCurrent && phase != "stale" && phase != "disabled" ? modActionReceipt : nil }
    public var modInstallationActionKey: String? { modInstallationActionReceipt == nil ? nil : modRecord?.command.key }
    public var modInstallationRecoveryRequired: Bool { modRecord?.settled == false || modJournalReadFailed }
    private let recovery: (any PlayAdvancedRecovery)?
    private var recoverySnapshot: PlayAdvancedRecoverySnapshot?
    public private(set) var startOutcomeUnknown = false
    public init(activityID: Int, topicID: Int, nodeID: Int, service: PlayExperienceService, modJournal: ModInstallationNativeRuntimeJournal? = nil, modGameplayMode: PlayGameplayMode? = nil, recovery: (any PlayAdvancedRecovery)? = nil, currentSession: @escaping () -> PlayExperienceSession?) {
        self.modJournal = modJournal; self.modGameplayMode = modGameplayMode
        if let recovery { self.recovery = recovery }
        else if service.transport is PlayRecoveryRecordingTransport { self.recovery = nil }
        else { self.recovery = PlayUnavailableAdvancedRecovery() }
        self.activityID = activityID; self.topicID = topicID; self.nodeID = nodeID; self.service = service; self.currentSession = { service.hasCurrentReadLifetime ? currentSession() : nil }
    }
    public var readLifetimeID: String? { service.readLifetimeID }
    public var hasCurrentReadLifetime: Bool { service.hasCurrentReadLifetime }
    public var blocksReadRebinding: Bool { modInstallationRecoveryRequired || recoverySnapshot != nil || startOutcomeUnknown || pending != nil || ["loading", "submitting", "unknown", "retryable"].contains(phase) }
    public func start() async {
        if recovery != nil { await startDurably(); return }
        guard !startOutcomeUnknown, state == nil, ["idle", "rejected", "disabled"].contains(phase), let session = currentSession() else { return }
        generation &+= 1; let generation = generation; owner = session; phase = "loading"
        startOutcomeUnknown = true
        do {
            if try restoreModCommand(session: session) {
                startOutcomeUnknown = false; phase = "unknown"; await recover(); return
            }
            try accept(await service.startAdvanced(activityID: activityID, topicID: topicID, nodeID: nodeID, token: session.token), session: session, generation: generation)
            startOutcomeUnknown = false
        } catch {
            // Only a definite non-dispatch/rejection clears the start lock. A
            // retired lease, lost response or stale401 is not an idempotency proof.
            if case PlayExperienceError.disabled = error { startOutcomeUnknown = false }
            if case PlayExperienceError.rejected = error { startOutcomeUnknown = false }
            failure(error, session: session, generation: generation)
        }
    }
    /// QA-097: a stop page opened again shows what the server recorded for this stop's special game.
    /// Only the existing state read (GET /api/play/advanced/state) for the session play/nodes named; never start.
    /// Any doubt leaves today's screen (尚未开始 and 开始本次玩法): no session named, a durable record of a start
    /// or action whose outcome is unknown (that recovery keeps precedence), an unreadable store, a mod-installation
    /// game, or a failed or mismatched read. Returns the state it shows, or nil when it shows nothing new.
    @discardableResult
    public func restoreRecorded(sessionID: Int?) async -> PlayAdvancedState? {
        guard let sessionID, sessionID > 0 else { return nil }
        guard canRestoreRecorded, service.enabled.contains(.reads), let session = currentSession() else { return nil }
        if let recovery {
            let stored: PlayAdvancedRecoverySnapshot?
            do { stored = try await recovery.read() } catch { return nil }
            if stored != nil { return nil }
        }
        if let modJournal {
            let record: ModInstallationNativeRuntimeRecord?
            do {
                record = try modJournal.load(owner: session, realm: service.configuration.baseURL.absoluteString,
                                             activity: activityID, topic: topicID, node: nodeID, gameplayMode: modGameplayMode)
            } catch { return nil }
            if record != nil { return nil }
        }
        // The awaits above may have let the player tap start, or the account change.
        guard canRestoreRecorded, currentSession() == session, !Task.isCancelled else { return nil }
        generation &+= 1
        let generation = generation
        let previousOwner = owner
        owner = session
        phase = "loading"
        do {
            let result = try await service.advancedState(sessionID: sessionID, token: session.token)
            guard result.modInstallationRuntime == .null else { throw PlayExperienceError.unsupported }
            try accept(result, session: session, generation: generation)
            return result
        } catch {
            // Not an error page: back to today's start screen, unless something newer owns the coordinator.
            if self.generation == generation, state == nil, pending == nil, !startOutcomeUnknown {
                owner = previousOwner
                issue = nil
                phase = "idle"
            }
            return nil
        }
    }
    private var canRestoreRecorded: Bool {
        state == nil && phase == "idle" && pending == nil && !startOutcomeUnknown
            && recoverySnapshot == nil && !modInstallationRecoveryRequired
    }
    public var isCurrent: Bool { owner != nil && owner == currentSession() }
    /// MP `story-resume.js#draftKey` account part: drafts are kept per signed-in account and namespace.
    public var draftScope: String? {
        guard isCurrent, let owner, let state else { return nil }
        return "\(owner.namespace):\(owner.accountID):s\(state.sessionID):n\(state.nodeID)"
    }
    public var canInteract: Bool {
        isCurrent && phase == "ready" && pending == nil && !modInstallationRecoveryRequired && state?.status == "RUNNING" &&
        (!modProofRequired || (modJournal != nil && state.flatMap { try? ModInstallationNativeRuntimeProof(state: $0) } != nil))
    }
    /// R5 may open a follow-up choice after the main task. Every other write still needs RUNNING.
    public func canPlayKitAction(kind: String, action: String) -> Bool {
        guard let state, kind == "branch", action == "CHOOSE", state.config["outcomeRulesVersion"].integer == 1
        else { return canInteract }
        guard PlayAdvancedPackRules.canChooseFeedback(state) else { return false }
        return canInteract || (state.status == "COMPLETED" && isCurrent && phase == "ready" && pending == nil &&
            !modInstallationRecoveryRequired && (!modProofRequired ||
                (modJournal != nil && (try? ModInstallationNativeRuntimeProof(state: state)) != nil)))
    }

    /// A fresh same-mode host may read the original journal; this never rebinds the retired host.
    public func canRestoreModAfterRetiredRead(gameplayMode: PlayGameplayMode) -> Bool {
        !hasCurrentReadLifetime && modJournal != nil && modInstallationRecoveryRequired && modGameplayMode == gameplayMode
    }
    public func review(kind: String, action: String, detail: [String: PlayWireValue] = [:]) throws -> PlayKitActionReview {
        guard canPlayKitAction(kind: kind, action: action), let state, let owner else { throw PlayExperienceError.staleSession }
        guard state.playKit[kind].object != nil || state.config[kind]["enabled"].bool == true else { throw PlayExperienceError.unsupported }
        let started = acknowledgedChallengeStarts.contains("\(state.sessionID)|\(kind)") || state.playKit[kind]["started"].bool == true
        guard PlayKitChallengeStartGate.allowsSubmit(kind: kind, action: action, started: started) else { throw PlayExperienceError.invalidAction }
        let payload = try PlayKitActionCatalog.payload(kind: kind, action: action, detail: detail)
        // Existing mechanical branch/random projections live outside playKit.
        let segment: PlayWireValue
        if kind == "branch", PlayAdvancedPackRules.feedbackOpen(state) { segment = state.branch }
        else if state.playKit[kind].object != nil { segment = state.playKit[kind] }
        else if kind == "branch" { segment = state.branch }
        else if kind == "random" { segment = .object(["drawn": .array(state.draws), "drawCount": state.config["random"]["drawCount"]]) }
        else { segment = state.config[kind] }
        try PlayKitInputContract.validate(kind: kind, action: action, payload: payload, segment: segment)
        return PlayKitActionReview(state: state, owner: owner, kind: kind, action: action, payload: payload)
    }
    /// Read model for the timed-challenge page. It does not send, and a missing advanced grant or route stays hidden.
    public func timedChallengePage(kind: PlayKitScreenKind, configuration: RegionalConfiguration) -> PlayKitTimedChallengePage {
        PlayKitTimedChallengePage.project(kind: kind, playKit: state?.playKit, coordinatorPhase: phase,
            advancedEnabled: service.enabled.contains(.advanced), configuration: configuration)
    }
    @discardableResult public func submit(_ review: PlayKitActionReview) async -> Bool {
        guard canPlayKitAction(kind: review.kind, action: review.action), let state, owner == review.owner, currentSession() == review.owner,
              state.sessionID == review.sessionID, state.version == review.version else {
            issue = .staleSession; return false
        }
        pendingRequestedCard = review.kind == "photoCheck" && state.playKit["photoCheck"]["mode"].text == "CARD"
        let command = PlayAdvancedPending(sessionID: review.sessionID, version: review.version,
            key: review.id.uuidString, action: review.action, payload: review.payload)
        do { try prepareModCommand(command, state: state, session: review.owner) }
        catch { failure(error, session: review.owner, generation: generation, preservePending: true); return false }
        pending = command
        await sendPending()
        let sent = pending == nil && phase == "ready" && !wasRefused && self.state?.sessionID == review.sessionID && (self.state?.version ?? -1) > review.version
        if sent, review.action == "START_CHALLENGE", PlayKitChallengeStartGate.kinds.contains(review.kind) {
            acknowledgedChallengeStarts.insert("\(review.sessionID)|\(review.kind)")
        }
        return sent
    }
    public func closeAdvancedPanel() {
        playKitPresentation = playKitPresentation.closingAdvancedPanel()
    }
    public func openPlayKitSheet() {
        playKitPresentation.playKitOpen = true
        playKitPresentation.advancedOpen = true
    }
    /// The playkit sheet over the pack was dismissed. The advanced panel stays open.
    public func closePlayKitSheet() {
        playKitPresentation = playKitPresentation.closingPlayKitSheet()
    }
    public func submit(kind: String, action: String, detail: [String: PlayWireValue] = [:]) async {
        do { _ = await submit(try review(kind: kind, action: action, detail: detail)) }
        catch { issue = error as? PlayExperienceError ?? .invalidAction }
    }
    /// QA-412: the server answered PHOTO_MODEL_CONSENT_REQUIRED for this photo. Nil until then; a resubmit clears it.
    public private(set) var photoModelConsentRefusal: PlayPhotoModelConsentRefused?
    /// After a new 单独同意 only: the same photo once more. The durable path still holds the refused request, so it is
    /// settled and replayed exactly (same key); otherwise the same image address is sent as a new review.
    /// Returns false when nothing was sent.
    @discardableResult public func resubmitPhotoAfterConsent(_ refused: PlayPhotoModelConsentRefused) async -> Bool {
        guard photoModelConsentRefusal == refused, let session = owner, currentSession() == session else { return false }
        photoModelConsentRefusal = nil
        if let held = pending {
            guard held.key == refused.key, held.action == PhotoCheckPolicy.checkAction else { return false }
            if phase == "unknown" { await recover() }
            guard phase == "retryable", self.pending?.key == refused.key else { return false }
            await retryExact()
            return true
        }
        // A plain rejection leaves the kit read-only until the state is read again (no write, same version expected).
        if phase == "rejected" { await refreshAuthoritative() }
        guard let url = refused.imageURL, phase == "ready", let state, state.sessionID == refused.sessionID,
              state.version == refused.version else { return false }
        await submit(kind: "photoCheck", action: PhotoCheckPolicy.checkAction, detail: ["imageUrl": .string(url)])
        return true
    }
    /// QA-412 C after a server refusal: the player answered 拒绝 to the new question. Only when the server proved the
    /// refused photo intent never ran (`intentNotExecuted`) is that request retired (durable record included), so the
    /// stop is not left read-only; then the state is read again, which lets 不拍照继续 be sent. Returns true when the
    /// kit can be used again. Without that proof nothing is released and the existing reconcile path stays.
    @discardableResult public func releaseRefusedPhoto(_ refused: PlayPhotoModelConsentRefused) async -> Bool {
        guard refused.notExecuted, photoModelConsentRefusal == refused, let session = owner, currentSession() == session else { return false }
        photoModelConsentRefusal = nil
        if let held = pending {
            guard held.key == refused.key, held.action == PhotoCheckPolicy.checkAction, phase != "submitting" else { return false }
            if let recovery, let stored = recoverySnapshot {
                do { try await retireDurably(stored, recovery: recovery, session: session, generation: generation) }
                catch { return false }
                recoverySnapshot = nil
            }
            pending = nil; pendingRequestedCard = false
        }
        await refreshAuthoritative()
        return canInteract
    }
    /// MP terminal panel retry gate (`advanced-game` `retry()` + page `retry` case).
    public var canRetryTerminal: Bool {
        guard isCurrent, phase == "ready", pending == nil, !modInstallationRecoveryRequired, !modProofRequired,
              let state, let terminal = PlayKitTerminalProjection(state: state) else { return false }
        return terminal.canRetry
    }
    /// Sends `RETRY {}` for the current session and version; the server opens the new attempt.
    public func retryTerminal() async {
        guard canRetryTerminal, let state, owner == currentSession() else { return }
        pending = .init(sessionID: state.sessionID, version: state.version, key: UUID().uuidString,
                        action: PlayKitTerminalProjection.retryAction, payload: [:])
        await sendPending()
    }
    public func assignRole(memberID: Int, roleID: String) async {
        guard canTeamInteract, let state, let team = teamProjection, team.canAssign(memberID: memberID, roleID: roleID), owner == currentSession(),
              state.multiplayer["members"].array?.contains(where: { $0["memberId"].integer == memberID }) == true,
              state.config["multiplayer"]["roles"].array?.contains(where: { $0["id"].text == roleID }) == true else { return }
        pending = .init(sessionID: state.sessionID, version: state.version, key: UUID().uuidString, action: "ASSIGN_ROLE", payload: ["memberId": .int(memberID), "roleId": .string(roleID)])
        await sendPending()
    }
    public func completeUnit() async {
        guard canTeamInteract, let state, teamProjection?.canRequestUnit == true, owner == currentSession() else { return }
        // Source builds one unit per session/version. This is a local idempotency identity, not outcome proof.
        let unitID = "unit-\(state.sessionID)-v\(state.version)"
        pending = .init(sessionID: state.sessionID, version: state.version, key: UUID().uuidString, action: "COMPLETE_UNIT", payload: ["unitId": .string(unitID)])
        await sendPending()
    }
    private func sendPending() async {
        if recovery != nil { await sendPendingDurably(); return }
        guard let pending, let session = owner, session == currentSession() else { return }
        // A rejection of a replay is not proof that the earlier request did not
        // commit. Keep its immutable idempotency key until its own result returns.
        let preservesUnknown = phase == "retryable" || phase == "unknown"
        let generation = generation; let cardLifetime = cardLifetime; phase = "submitting"
        do {
            if modRecord?.receipt != nil { try await finishModReadback(session: session, generation: generation); return }
            let result = try await service.advancedAction(pending, token: session.token)
            try validate(result, session: session, generation: generation)
            if var record = modRecord, !record.settled {
                try record.validateResult(result)
                record.receipt = result.modInstallationReceipt
                try persistMod(record, session: session)
                modActionReceipt = result
                try await finishModReadback(session: session, generation: generation); return
            }
            try accept(result, session: session, generation: generation)
            if self.cardLifetime == cardLifetime { cardReceipts.accept(result, owner: session, pending: pending, requestedCard: pendingRequestedCard) }
            self.pending = nil; pendingRequestedCard = false
        } catch {
            // Without a store a first refusal is final; only a replay needs the server's proof.
            if preservesUnknown, await settleAnswered(error, pending: pending, session: session, generation: generation) { return }
            failure(error, session: session, generation: generation, preservePending: preservesUnknown)
        }
    }
    /// The server refused the last action and did not run it; the player may act again.
    public var wasRefused: Bool { if case .rejected? = issue { return true }; return false }
    /// The server ANSWERED this action with a refusal. A refusal alone proves nothing, so its receipt is asked with the
    /// same key: a stored action settles from it, a proven "not executed" frees the player, anything else (false) keeps
    /// the command. A checked photo and a MOD command have their own proof.
    private func settleAnswered(_ error: Error, pending: PlayAdvancedPending, session: PlayExperienceSession, generation: UInt64) async -> Bool {
        guard case PlayExperienceError.rejected(let code, _) = error, [400, 403, 404, 409].contains(code),
              modRecord == nil, !modProofRequired, pending.action != PhotoCheckPolicy.checkAction else { return false }
        var receipt: PlayAdvancedState?
        do { receipt = try await service.advancedReceipt(pending, token: session.token) }
        catch is PlayAdvancedNotExecuted {}
        catch { return false }
        do {
            try checkDurableOwner(session, generation)
            if let receipt { try validate(receipt, session: session, generation: generation) }
            if let recovery {
                guard let stored = recoverySnapshot else { return false }
                try await retireDurably(stored, recovery: recovery, session: session, generation: generation)
                recoverySnapshot = nil
            }
        } catch { return false }
        if let receipt {
            settleFromReceipt(receipt, pending: pending, session: session)
            let latest = state.flatMap { $0.sessionID == receipt.sessionID && $0.version > receipt.version ? $0 : nil } ?? receipt
            do { try accept(latest, session: session, generation: generation) }
            catch { failure(error, session: session, generation: generation) }
            return true
        }
        self.pending = nil; pendingRequestedCard = false
        do {
            try accept(await service.advancedState(sessionID: pending.sessionID, token: session.token), session: session, generation: generation)
            clearObjectCardReceipt()
            issue = error as? PlayExperienceError // The server's sentence stays on screen until the next action.
        } catch let unread {
            // Freed, but the game could not be read again: the refusal is shown, 刷新 reads it.
            let shown: Error = (unread as? PlayExperienceError) == .unauthorized || (unread as? PlayExperienceError) == .staleSession ? unread : error
            failure(shown, session: session, generation: generation)
        }
        return true
    }
    public func recover() async {
        if recovery != nil { await recoverDurably(); return }
        guard let session = owner, session == currentSession(), phase == "unknown",
              pending != nil || modJournalReadFailed || modRecord?.receipt != nil else { return }
        let generation = generation; phase = "loading"
        do {
            if modJournalReadFailed {
                guard try restoreModCommand(session: session) else {
                    startOutcomeUnknown = false; issue = nil; phase = state == nil ? "idle" : "ready"; return
                }
            }
            guard let pending else { throw PlayExperienceError.persistenceUnavailable }
            if modRecord?.receipt != nil { try await finishModReadback(session: session, generation: generation); return }
            // The original request's own receipt settles it; anything else leaves only the exact replay.
            if modRecord == nil, let receipt = try? await service.advancedReceipt(pending, token: session.token) {
                try validate(receipt, session: session, generation: generation)
                settleFromReceipt(receipt, pending: pending, session: session)
                try accept(state.flatMap { $0.sessionID == receipt.sessionID && $0.version > receipt.version ? $0 : nil } ?? receipt,
                           session: session, generation: generation)
                return
            }
            let result = try await service.advancedState(sessionID: pending.sessionID, token: session.token)
            try validate(result, session: session, generation: generation)
            guard result.version >= pending.version else { throw PlayExperienceError.malformed }
            if let record = modRecord, !record.settled {
                guard try ModInstallationNativeRuntimeProof(state: result) == record.proof else { throw PlayExperienceError.malformed }
            }
            state = result
            cardReceipts.reconcile(result, owner: session)
            // Version advancement alone is NOT proof, including on a single-user run.
            // Expose only replay of the frozen idempotent request after explicit review.
            phase = "retryable"
        } catch { failure(error, session: session, generation: generation, preservePending: true) }
    }
    public func retryExact() async { guard phase == "retryable" else { return }; await sendPending() }
    /// Test seam for `settleDeadline`; production sleeps for real and stops when the task is cancelled.
    var deadlineSleep: (Int64) async throws -> Void = { try await Task.sleep(nanoseconds: UInt64(max(0, $0)) * 1_000_000) }
    /// r17 L23 self-check P1: when a timed station's deadline passes, read the server until it reports the end
    /// state (see `PlayAdvancedDeadlineCheck`). Without this the view stayed RUNNING until the player tapped refresh.
    public func settleDeadline() async {
        guard let watched = state,
              var delay = PlayAdvancedDeadlineCheck.firstDelayMilliseconds(watched, nowMilliseconds: Int64(Date().timeIntervalSince1970 * 1000)) else { return }
        for _ in 0...PlayAdvancedDeadlineCheck.maxRetries {
            if delay > 0 { do { try await deadlineSleep(delay) } catch { return } }
            guard !Task.isCancelled, PlayAdvancedDeadlineCheck.needsRead(watched: watched, latest: state) else { return }
            await refreshAuthoritative()
            // The end state is here: no further wait.
            guard PlayAdvancedDeadlineCheck.needsRead(watched: watched, latest: state) else { return }
            delay = PlayAdvancedDeadlineCheck.retryIntervalMilliseconds
        }
    }
    public func refreshAuthoritative() async {
        if pending != nil || modInstallationRecoveryRequired { if phase == "unknown" { await recover() }; return }
        guard phase != "submitting", let state, let session = owner, session == currentSession() else { return }
        let generation = generation; phase = "loading"
        do { try accept(await service.advancedState(sessionID: state.sessionID, token: session.token), session: session, generation: generation) }
        catch { failure(error, session: session, generation: generation) }
    }
    private func durableScope() throws -> PlayAdvancedRecoveryScope {
        try .init(activityID: activityID, topicID: topicID, nodeID: nodeID)
    }
    private func checkDurableOwner(_ session: PlayExperienceSession, _ generation: UInt64) throws {
        guard self.generation == generation, currentSession() == session, !Task.isCancelled else { throw PlayExperienceError.staleSession }
        try service.checkReadLifetime()
    }
    private func durableFailure(_ error: Error, session: PlayExperienceSession, generation: UInt64) {
        failure(error, session: session, generation: generation, preservePending: true)
        if self.generation == generation, currentSession() == session, phase != "stale", phase != "refused",
           recoverySnapshot != nil || startOutcomeUnknown { phase = "unknown" }
    }
    private func startDurably() async {
        guard let recovery, !startOutcomeUnknown, state == nil,
              ["idle", "rejected", "disabled"].contains(phase), let session = currentSession() else { return }
        generation &+= 1; let generation = generation; owner = session; phase = "loading"
        do {
            _ = try restoreModCommand(session: session)
            let scope = try durableScope()
            let stored = try await recovery.read()
            try checkDurableOwner(session, generation)
            if let stored {
                guard stored.value.sharedPlanR5 == nil, stored.value.sharedPlanStart == nil else { throw PlayExperienceError.persistenceUnavailable }
                try stored.value.validate(session: session, scope: scope)
                recoverySnapshot = stored
                if stored.value.phase == .starting {
                    // No HTTP lookup identifies a lost start response. Keep its durable
                    // marker; /start may select a newer server instance and is not a read.
                    startOutcomeUnknown = true; phase = "unknown"; issue = .unknownResult; return
                }
                if stored.value.phase == .started { startOutcomeUnknown = true }
                else {
                    guard let original = stored.value.pending else { throw PlayExperienceError.persistenceUnavailable }
                    pending = original; pendingRequestedCard = stored.value.requestedCard
                }
                phase = "unknown"; await recoverDurably(); return
            }
            guard !modInstallationRecoveryRequired else { throw PlayExperienceError.persistenceUnavailable }
            guard service.enabled.contains(.advanced) else { throw PlayExperienceError.disabled }
            let marker = try PlayAdvancedRecoveryRecord(session: session, scope: scope, process: recovery.processID)
            recoverySnapshot = try await recovery.prepare(marker)
            startOutcomeUnknown = true
            try checkDurableOwner(session, generation)
            let result = try await service.startAdvanced(activityID: activityID, topicID: topicID, nodeID: nodeID, token: session.token)
            try validate(result, session: session, generation: generation)
            guard let prepared = recoverySnapshot else { throw PlayExperienceError.persistenceUnavailable }
            recoverySnapshot = try await recovery.transition(prepared, to: .started, startedSessionID: result.sessionID)
            try checkDurableOwner(session, generation)
            guard let acknowledged = recoverySnapshot else { throw PlayExperienceError.persistenceUnavailable }
            try await recovery.clear(acknowledged)
            try checkDurableOwner(session, generation)
            try accept(result, session: session, generation: generation)
            recoverySnapshot = nil; startOutcomeUnknown = false
        } catch { durableFailure(error, session: session, generation: generation) }
    }
    private func sendPendingDurably() async {
        guard let recovery, let pending, let session = owner, session == currentSession() else { return }
        let generation = generation; let cardLifetime = cardLifetime; phase = "submitting"
        do {
            try checkDurableOwner(session, generation)
            if modProofRequired {
                guard let record = modRecord,
                      try PlayAdvancedFrozenAction.requestBytes(record.command) == PlayAdvancedFrozenAction.requestBytes(pending) else {
                    throw PlayExperienceError.persistenceUnavailable
                }
            }
            if modRecord?.receipt != nil { try await finishModEncryptedReadback(session: session, generation: generation); return }
            guard service.enabled.contains(.advanced) else { throw PlayExperienceError.disabled }
            if recoverySnapshot == nil {
                let record = try PlayAdvancedRecoveryRecord(session: session, scope: durableScope(), pending: pending, requestedCard: pendingRequestedCard)
                recoverySnapshot = try await recovery.prepare(record)
                try checkDurableOwner(session, generation)
            }
            guard let prepared = recoverySnapshot, let original = prepared.value.pending,
                  try PlayAdvancedFrozenAction.requestBytes(original) == PlayAdvancedFrozenAction.requestBytes(pending) else { throw PlayExperienceError.persistenceUnavailable }
            recoverySnapshot = try await recovery.transition(prepared, to: .dispatching, startedSessionID: nil)
            try checkDurableOwner(session, generation)
            let result = try await service.advancedAction(pending, token: session.token)
            try validate(result, session: session, generation: generation)
            if var record = modRecord, !record.settled {
                try record.validateResult(result)
                record.receipt = result.modInstallationReceipt
                try persistMod(record, session: session)
                modActionReceipt = result
            }
            guard let dispatched = recoverySnapshot else { throw PlayExperienceError.persistenceUnavailable }
            recoverySnapshot = try await recovery.transition(dispatched, to: .acknowledged, startedSessionID: nil)
            try checkDurableOwner(session, generation)
            if modRecord?.receipt != nil { try await finishModEncryptedReadback(session: session, generation: generation); return }
            guard let acknowledged = recoverySnapshot else { throw PlayExperienceError.persistenceUnavailable }
            try await recovery.clear(acknowledged)
            try checkDurableOwner(session, generation)
            // An exact replay can return its older original receipt. Retire that
            // request without replacing a newer authoritative projection with it.
            let display = state.flatMap { $0.sessionID == result.sessionID && $0.version > result.version ? $0 : nil } ?? result
            try accept(display, session: session, generation: generation)
            if self.cardLifetime == cardLifetime { cardReceipts.accept(result, owner: session, pending: pending, requestedCard: pendingRequestedCard) }
            cardReceipts.reconcile(display, owner: session)
            self.pending = nil; pendingRequestedCard = false; recoverySnapshot = nil
        } catch {
            if let stored = recoverySnapshot, stored.value.phase == .dispatching,
               let unknown = try? await recovery.transition(stored, to: .unknown, startedSessionID: nil) { recoverySnapshot = unknown }
            if await settleAnswered(error, pending: pending, session: session, generation: generation) { return }
            // Even a business error may follow committed server work. The original
            // stays durable; no error response is manufactured into a non-commit receipt.
            durableFailure(error, session: session, generation: generation)
        }
    }
    private func recoverDurably() async {
        guard let recovery, let session = owner, session == currentSession(), phase == "unknown" else { return }
        let generation = generation; phase = "loading"
        do {
            _ = try restoreModCommand(session: session)
            var observed = try await recovery.read()
            try checkDurableOwner(session, generation)
            if observed == nil, recoverySnapshot == nil, modInstallationRecoveryRequired {
                throw PlayExperienceError.persistenceUnavailable // Never invent the missing encrypted companion.
            }
            if observed == nil, recoverySnapshot == nil, let pending {
                // prepare never returned, so this coordinator never dispatched.
                // Retry persistence of that same original, not a new review/key.
                let record = try PlayAdvancedRecoveryRecord(session: session, scope: durableScope(), pending: pending, requestedCard: pendingRequestedCard)
                observed = try await recovery.prepare(record); recoverySnapshot = observed
                try checkDurableOwner(session, generation)
            }
            if observed == nil, recoverySnapshot == nil, pending == nil, !startOutcomeUnknown {
                // No original was ever dispatched after a failed initial store read.
                // Reopening the start control is safe; this does not send a request.
                phase = "idle"; issue = nil; return
            }
            // An acknowledged clear may have committed before its storage error.
            // Only this already-acknowledged local snapshot can explain an empty slot.
            guard let stored = observed ?? (recoverySnapshot?.value.canClear == true ? recoverySnapshot : nil) else { throw PlayExperienceError.persistenceUnavailable }
            try stored.value.validate(session: session, scope: durableScope())
            recoverySnapshot = stored
            if stored.value.phase == .starting {
                startOutcomeUnknown = true; phase = "unknown"; issue = .unknownResult; return
            }
            if let original = stored.value.pending {
                if let pending {
                    guard try PlayAdvancedFrozenAction.requestBytes(original) == PlayAdvancedFrozenAction.requestBytes(pending) else { throw PlayExperienceError.persistenceUnavailable }
                }
                pending = original; pendingRequestedCard = stored.value.requestedCard
            }
            if modProofRequired {
                guard let record = modRecord, let pending,
                      try PlayAdvancedFrozenAction.requestBytes(record.command) == PlayAdvancedFrozenAction.requestBytes(pending) else {
                    throw PlayExperienceError.persistenceUnavailable
                }
                if record.receipt != nil { try await finishModEncryptedReadback(session: session, generation: generation); return }
                guard !stored.value.canClear else { throw PlayExperienceError.persistenceUnavailable }
            }
            // A second viewer must not replay an action still in flight in this process.
            if stored.value.phase == .dispatching, stored.value.dispatchProcess == recovery.processID {
                phase = "unknown"; issue = .unknownResult; return
            }
            guard let sessionID = stored.value.sessionID else { throw PlayExperienceError.persistenceUnavailable }
            if !stored.value.canClear, !modProofRequired, let pending,
               let receipt = try? await service.advancedReceipt(pending, token: session.token) {
                try validate(receipt, session: session, generation: generation)
                try await retireDurably(stored, recovery: recovery, session: session, generation: generation)
                settleFromReceipt(receipt, pending: pending, session: session)
                recoverySnapshot = nil; startOutcomeUnknown = false
                try accept(state.flatMap { $0.sessionID == receipt.sessionID && $0.version > receipt.version ? $0 : nil } ?? receipt,
                           session: session, generation: generation)
                return
            }
            let result = try await service.advancedState(sessionID: sessionID, token: session.token)
            try validate(result, session: session, generation: generation)
            if let pending { guard result.version >= pending.version else { throw PlayExperienceError.malformed } }
            if let record = modRecord, !record.settled {
                guard try ModInstallationNativeRuntimeProof(state: result) == record.proof else { throw PlayExperienceError.malformed }
            }
            if stored.value.canClear {
                if stored.value.phase == .acknowledged, let pending {
                    guard result.version > pending.version else { throw PlayExperienceError.malformed }
                }
                if observed != nil { try await recovery.clear(stored); try checkDurableOwner(session, generation) }
                try accept(result, session: session, generation: generation)
                recoverySnapshot = nil; pending = nil; pendingRequestedCard = false; startOutcomeUnknown = false
            } else {
                guard pending != nil else { throw PlayExperienceError.persistenceUnavailable }
                state = result; cardReceipts.reconcile(result, owner: session)
                // This read authorizes no new action and proves no outcome. Only
                // the original immutable request may be explicitly replayed next.
                phase = "retryable"; issue = nil
            }
        } catch { durableFailure(error, session: session, generation: generation) }
    }
    private func restoreModCommand(session: PlayExperienceSession) throws -> Bool {
        guard let modJournal else { return false }
        do {
            let loaded = try modJournal.load(owner: session, realm: service.configuration.baseURL.absoluteString, activity: activityID, topic: topicID, node: nodeID, gameplayMode: modGameplayMode)
            // No app path deletes an unresolved record. Missing storage cannot release an in-memory dispatched command.
            if modRecord?.settled == false {
                guard loaded?.command == modRecord?.command else { throw PlayExperienceError.persistenceUnavailable }
            }
            modRecord = loaded; modJournalReadFailed = false
            if modRecord != nil { modProofRequired = true }
            guard let record = modRecord, !record.settled || pending?.key == record.command.key else { return false }
            pending = record.command
            modActionReceipt = try record.receipt.map(PlayAdvancedState.init)
            return true
        } catch { modJournalReadFailed = true; throw PlayExperienceError.persistenceUnavailable }
    }

    private func prepareModCommand(_ command: PlayAdvancedPending, state: PlayAdvancedState, session: PlayExperienceSession) throws {
        guard state.modInstallationRuntime != .null else { return }
        guard let modJournal, modRecord?.settled != false else { throw PlayExperienceError.persistenceUnavailable }
        let record = try ModInstallationNativeRuntimeRecord(owner: session, realm: service.configuration.baseURL.absoluteString, gameplayMode: modGameplayMode,
            proof: ModInstallationNativeRuntimeProof(state: state), command: command)
        do {
            try modJournal.save(record, replacing: modRecord, owner: session)
            modRecord = record; modActionReceipt = nil
        } catch {
            // A failed read-back may follow a successful write. Reload that exact slot before any new command.
            modJournalReadFailed = true; throw error
        }
    }

    private func persistMod(_ record: ModInstallationNativeRuntimeRecord, session: PlayExperienceSession) throws {
        guard let modJournal, currentSession() == session else { throw PlayExperienceError.staleSession }
        do { try modJournal.save(record, replacing: modRecord, owner: session); modRecord = record }
        catch { modJournalReadFailed = true; throw PlayExperienceError.persistenceUnavailable }
    }

    private func finishModReadback(session: PlayExperienceSession, generation: UInt64) async throws {
        guard var record = modRecord, let receipt = record.receipt else { throw PlayExperienceError.malformed }
        let original = try PlayAdvancedState(receipt)
        let latest = try await service.advancedState(sessionID: record.command.sessionID, token: session.token)
        try validate(latest, session: session, generation: generation)
        guard try ModInstallationNativeRuntimeProof(state: latest) == record.proof,
              latest.version >= max(original.version, state?.version ?? original.version) else { throw PlayExperienceError.malformed }
        record.settled = true
        try persistMod(record, session: session)
        modActionReceipt = original; pending = nil; pendingRequestedCard = false
        try accept(latest, session: session, generation: generation)
    }

    /// A MOD receipt never advances an encrypted UNKNOWN or foreign in-flight marker.
    private func finishModEncryptedReadback(session: PlayExperienceSession, generation: UInt64) async throws {
        guard let recovery, let record = modRecord, let receipt = record.receipt else { throw PlayExperienceError.persistenceUnavailable }
        if recoverySnapshot == nil { recoverySnapshot = try await recovery.read(); try checkDurableOwner(session, generation) }
        guard let stored = recoverySnapshot, let command = stored.value.pending,
              try PlayAdvancedFrozenAction.requestBytes(command) == PlayAdvancedFrozenAction.requestBytes(record.command) else {
            throw PlayExperienceError.persistenceUnavailable
        }
        try stored.value.validate(session: session, scope: durableScope())
        let original = try PlayAdvancedState(receipt)
        try record.validateResult(original)
        if stored.value.phase != .acknowledged {
            guard stored.value.phase == .dispatching, stored.value.dispatchProcess == recovery.processID else {
                // Preserve the exact original evidence and permit only its current-state GET.
                let latest = try await service.advancedState(sessionID: command.sessionID, token: session.token)
                try validate(latest, session: session, generation: generation)
                guard try ModInstallationNativeRuntimeProof(state: latest) == record.proof,
                      latest.version >= max(original.version, state?.version ?? original.version) else { throw PlayExperienceError.malformed }
                modActionReceipt = original; state = latest; cardReceipts.reconcile(latest, owner: session)
                throw PlayExperienceError.persistenceUnavailable
            }
            recoverySnapshot = try await recovery.transition(stored, to: .acknowledged, startedSessionID: nil)
            try checkDurableOwner(session, generation)
        }
        try await finishModReadback(session: session, generation: generation)
        guard let acknowledged = recoverySnapshot, acknowledged.value.phase == .acknowledged else { throw PlayExperienceError.persistenceUnavailable }
        try await recovery.clear(acknowledged)
        try checkDurableOwner(session, generation)
        recoverySnapshot = nil; pending = nil; pendingRequestedCard = false; startOutcomeUnknown = false
    }

    /// A matching receipt proves the original request committed: retire it like an acknowledged action.
    private func settleFromReceipt(_ receipt: PlayAdvancedState, pending: PlayAdvancedPending, session: PlayExperienceSession) {
        cardReceipts.accept(receipt, owner: session, pending: pending, requestedCard: pendingRequestedCard)
        self.pending = nil; pendingRequestedCard = false
    }
    /// unknown/prepared/other-process dispatching → dispatching (this process) → acknowledged → cleared.
    /// If a step fails, a record this process left dispatching goes back to unknown so it is not stuck "in flight".
    private func retireDurably(_ stored: PlayAdvancedRecoverySnapshot, recovery: any PlayAdvancedRecovery,
                               session: PlayExperienceSession, generation: UInt64) async throws {
        var snapshot = try await recovery.transition(stored, to: .dispatching, startedSessionID: nil)
        do {
            try checkDurableOwner(session, generation)
            snapshot = try await recovery.transition(snapshot, to: .acknowledged, startedSessionID: nil)
            try checkDurableOwner(session, generation)
            try await recovery.clear(snapshot)
            try checkDurableOwner(session, generation)
        } catch {
            if snapshot.value.phase == .dispatching,
               let unknown = try? await recovery.transition(snapshot, to: .unknown, startedSessionID: nil) { recoverySnapshot = unknown }
            else { recoverySnapshot = snapshot }
            throw error
        }
    }
    private func validate(_ state: PlayAdvancedState, session: PlayExperienceSession, generation: UInt64) throws {
        guard self.generation == generation, currentSession() == session, !Task.isCancelled else { throw PlayExperienceError.staleSession }
        // MP `responseMatchesSession`: a challenge RETRY answers with a new session that names the old one.
        let retried = pending?.action == PlayKitTerminalProjection.retryAction && self.state?.challenge.object != nil
            && state.retrySourceSessionID != nil && state.retrySourceSessionID == self.state?.sessionID
            && state.ownerType == self.state?.ownerType
        guard state.activityID == activityID, state.topicID == topicID, state.nodeID == nodeID,
              self.state == nil || self.state?.sessionID == state.sessionID || retried else { throw PlayExperienceError.malformed }
    }
    private func accept(_ state: PlayAdvancedState, session: PlayExperienceSession, generation: UInt64) throws {
        try validate(state, session: session, generation: generation)
        if modProofRequired || state.modInstallationRuntime != .null {
            guard state.version >= (self.state?.version ?? state.version) else { throw PlayExperienceError.malformed }
        }
        if self.state?.version != state.version { clearAdvancedLeaderboard() }
        self.state = state; issue = nil; refusal = nil
        if state.modInstallationRuntime != .null { modProofRequired = true }
        if modProofRequired && (modJournal == nil || (try? ModInstallationNativeRuntimeProof(state: state)) == nil) { issue = .persistenceUnavailable }
        if let record = modRecord, record.settled, (try? ModInstallationNativeRuntimeProof(state: state)) == record.proof {
            modActionReceipt = try record.receipt.map(PlayAdvancedState.init)
        } else if modRecord?.settled != false { modActionReceipt = nil }
        cardReceipts.reconcile(state, owner: session)
        // An unresolved steps proof must not disable unrelated server-present kits.
        // Step submission itself is separately unsupported until its proof contract is approved.
        phase = "ready"
    }
    private func failure(_ received: Error, session: PlayExperienceSession, generation: UInt64, preservePending: Bool = false) {
        // QA-412: the photo-agreement refusal is the ordinary rejection; only the note below is extra.
        let consentRefusal = received as? PlayPhotoModelConsentRefusal
        let error: Error = consentRefusal.map { PlayExperienceError.rejected($0.code, $0.message) as Error } ?? received
        guard self.generation == generation else { return }
        guard currentSession() == session else { clearAdvancedLeaderboard(); self.state = nil; clearObjectCardReceipt(); phase = "stale"; return }
        if consentRefusal != nil, let refused = pending, refused.action == PhotoCheckPolicy.checkAction {
            photoModelConsentRefusal = PlayPhotoModelConsentRefused(sessionID: refused.sessionID, version: refused.version,
                key: refused.key, imageURL: refused.payload["imageUrl"]?.text, notExecuted: consentRefusal?.notExecuted == true)
        }
        // r17 #8: the server rolled the whole action back (4xx inside its transaction) and retrying cannot pass.
        if let refused = error as? PlayCommandRefusal,
           let shown = PlayBusinessRefusal.state(errorCode: refused.errorCode, message: refused.message, selfPlay: (state?.activityID ?? 0) == 0) {
            refusal = shown; issue = .rejected(refused.code, refused.message)
            pending = nil; clearObjectCardReceipt(); clearAdvancedLeaderboard(); phase = "refused"
            return
        }
        issue = error as? PlayExperienceError ?? .unknownResult
        if modInstallationRecoveryRequired {
            clearAdvancedLeaderboard()
            if case PlayExperienceError.unauthorized = error { clearObjectCardReceipt(); phase = "stale" }
            else if case APIError.unauthorized = error { clearObjectCardReceipt(); phase = "stale" }
            else { phase = "unknown" }
            return
        }
        if preservePending, pending != nil {
            // A current-state read has no original action identity. Missing data,
            // an expired grant or a business error must not release that action.
            clearAdvancedLeaderboard()
            if case PlayExperienceError.unauthorized = error { clearObjectCardReceipt(); phase = "stale" }
            else if case APIError.unauthorized = error { clearObjectCardReceipt(); phase = "stale" }
            else {
                if case PlayExperienceError.rejected = error { clearObjectCardReceipt() }
                if case PlayExperienceError.disabled = error { clearObjectCardReceipt() }
                phase = "unknown"
            }
            return
        }
        if case PlayExperienceError.rejected = error { pending = nil; clearObjectCardReceipt(); phase = "rejected"; clearAdvancedLeaderboard() }
        else if case PlayExperienceError.disabled = error { clearAdvancedLeaderboard(); pending = nil; clearObjectCardReceipt(); phase = "disabled" }
        else if case PlayExperienceError.unauthorized = error { clearAdvancedLeaderboard(); clearObjectCardReceipt(); phase = "stale" }
        else if case APIError.unauthorized = error { clearAdvancedLeaderboard(); clearObjectCardReceipt(); phase = "stale" }
        else { phase = "unknown" }
    }
}

// MARK: - 七种题（选择、选图、选字、排序、连线、分类、剧情选择）

/// 站上的特殊玩法里，轮到的是不是七种题之一。只认配置和服务器给的状态，不判对错。
public enum PlayQuestionKit {
    /// 段名 → 交整份的现有动作名。
    public static let actions: [String: String] = [
        "qa": "SUBMIT_QA", "hangman": "SUBMIT_HANGMAN", "sort": "SUBMIT_SORT",
        "match": "SUBMIT_MATCH", "classify": "SUBMIT_CLASSIFY", "branch": "CHOOSE"
    ]
    /// 现有先后：`PlayKitScreenKind.priority`，逐字猜词照小程序 `KIT_PRIORITY` 排在问答后面。
    static let order: [String] = PlayKitScreenKind.priority.flatMap { $0 == .qa ? ["qa", "hangman"] : [$0.rawValue] }
    /// 开着也不是要玩的一段。
    private static let notPlayed: Set<String> = ["leaderboard"]

    /// 只看站点配置，不开局。不认得的段、限时、组队一律当作画不下。
    public static func name(config: PlayJSONValue?) -> String? {
        guard let config else { return nil }
        var root = wire(config)
        if let text = root.text { root = (try? JSONDecoder().decode(PlayWireValue.self, from: Data(text.utf8))) ?? .null }
        guard let fields = root.object else { return nil }
        let on = Set(fields.filter { $0.value["enabled"].bool == true }.keys).subtracting(notPlayed)
        guard !on.contains("timer"), !on.contains("multiplayer"), on.isSubset(of: Set(order)),
              let first = order.first(where: on.contains), actions[first] != nil,
              drawable(first, root[first]), first != "qa" || root["accusation"].object == nil else { return nil }
        return first
    }

    /// 开局以后轮到的那一段。前面还有别的没做完、限时、组队、恢复挑战：nil，走站点页。
    public static func current(_ state: PlayAdvancedState) -> (kit: String, segment: PlayWireValue)? {
        guard ["RUNNING", "COMPLETED"].contains(state.status.uppercased()), !state.isMultiplayer, state.ownerType != 2,
              state.deadlineAt == nil, state.config["timer"]["enabled"].bool != true, state.challenge.object == nil else { return nil }
        let sent = Set((state.playKit.object ?? [:]).filter { $0.value.object != nil }.keys).subtracting(notPlayed)
        guard sent.isSubset(of: Set(order)) else { return nil }
        let present = order.filter { sent.contains($0) || (["branch", "random"].contains($0) && state.config[$0]["enabled"].bool == true) }
        guard let name = present.first(where: { !complete($0, state) }) ?? present.first, actions[name] != nil else { return nil }
        let part = segment(name, state)
        guard part.object != nil, drawable(name, part), name != "qa" || state.accusation.object == nil else { return nil }
        return (name, part)
    }

    static func segment(_ name: String, _ state: PlayAdvancedState) -> PlayWireValue {
        if let kind = PlayKitScreenKind(rawValue: name) { return ChapterInlineKitSelection.segment(kind, in: state) }
        return state.playKit[name]
    }

    static func complete(_ name: String, _ state: PlayAdvancedState) -> Bool {
        if name == "hangman" { return state.playKit[name]["solved"].bool == true }
        return PlayKitScreenKind(rawValue: name).map { ChapterInlineKitSelection.complete($0, in: state) } ?? false
    }

    /// 会逐项判的四种：选字、排序、连线、分类。
    public static func isStepwise(_ name: String, _ segment: PlayWireValue) -> Bool {
        switch name {
        case "hangman", "sort", "match", "classify": return true
        case "qa": return (segment["mode"].text ?? "").uppercased() == "TYPE"
        default: return false
        }
    }

    /// 明摆着画不下的先挡掉；条数、编号这些由题面自己再认一遍。
    private static func drawable(_ name: String, _ c: PlayWireValue) -> Bool {
        switch name {
        case "qa":
            switch (c["mode"].text ?? "").uppercased() {
            case "PICK":
                guard !["audioUrl", "imageUrl"].contains(where: { filled(c[$0]) }) else { return false }
                if c["multi"].bool == true || filled(c["table"]) {
                    let options = PlayKitOption.read(c["options"])
                    return options.count >= 2 && options.count == c["options"].array?.count
                }
                return true
            case "TYPE": return filled(c["letterPool"]) && !["audioUrl", "imageUrl"].contains { filled(c[$0]) }
            default: return false // 拍照
            }
        case "hangman": return c["inputMode"].text == "pool"
        case "sort": return !(c["items"].array ?? []).contains { filled($0["img"]) }
        default: return true
        }
    }

    private static func filled(_ value: PlayWireValue) -> Bool {
        switch value {
        case .null: return false
        case .string(let v): return !v.isEmpty
        case .array(let v): return !v.isEmpty
        case .object(let v): return !v.isEmpty
        case .bool(let v): return v
        case .integer, .number: return true
        }
    }

    private static func wire(_ value: PlayJSONValue) -> PlayWireValue {
        switch value {
        case .object(let v): return .object(v.mapValues(wire))
        case .array(let v): return .array(v.map(wire))
        case .string(let v): return .string(v)
        case .bool(let v): return .bool(v)
        case .number(let v): return .number(v)
        case .null: return .null
        }
    }

    /// 交之前对一遍题面。连线右边可以比左边多几条（合同第 9 节），现有的检查要求两边一样多，所以单独写。
    static func validate(_ name: String, payload: [String: PlayWireValue], segment: PlayWireValue) throws {
        guard let action = actions[name] else { throw PlayExperienceError.unsupported }
        guard name == "match" else {
            try PlayKitInputContract.validate(kind: name, action: action, payload: payload, segment: segment)
            return
        }
        let left = Set(PlayKitOption.read(segment["left"]).map(\.id)), right = Set(PlayKitOption.read(segment["right"]).map(\.id))
        let rows = (payload["pairs"]?.array ?? []).map { ($0.array ?? []).compactMap(\.text) }
        guard Set(payload.keys) == ["pairs"], !left.isEmpty, rows.count == left.count, rows.allSatisfy({ $0.count == 2 }),
              Set(rows.map { $0[0] }) == left, Set(rows.map { $0[1] }).count == rows.count,
              Set(rows.map { $0[1] }).isSubset(of: right) else { throw PlayExperienceError.invalidAction }
    }
}

/// 逐项判一步的回话（`POST /api/play/check/run/check`，合同第 5、9 节）。
public enum PlayQuestionCheck: Equatable {
    /// `judges[nodeId]` 那一份，原样。
    case judge(PlayWireValue)
    case wait(seconds: Double)
    case refused(String)
    case over(String)
    /// 不知道收没收到：同一个 `seq` 再发一次不多算。
    case unknown
    /// 没有这个接口、没开、这种题不能逐项判、没登录：改交整份。
    case unavailable

    static func read(_ data: Data, status: Int, nodeID: Int) -> PlayQuestionCheck {
        let envelope = (try? JSONDecoder().decode(PlayWireValue.self, from: data)) ?? .null
        let code = envelope["code"].tolerantInteger, message = envelope["msg"].text ?? ""
        switch envelope["errorCode"].text ?? "" {
        case "DR_OFF", "DR_BAD_REQUEST", "DR_LOGIN": return .unavailable
        case "DR_WAIT": return .wait(seconds: max(0, seconds(envelope["data"]["wait"]) ?? 0))
        case "DR_ENDED": return .over(message)
        case let name where name.hasPrefix("DR_"): return .refused(message)
        default: break
        }
        if status == 401 || code == 401 || status == 404 || code == 404 { return .unavailable }
        // 限流不是答错：等一下再发。合同写的是每 10 秒 60 次。
        if status == 429 || code == 429 { return .wait(seconds: max(0, seconds(envelope["retryAfterSec"]) ?? 10)) }
        guard (200..<300).contains(status), let code else { return .unknown }
        if code == 200 {
            let judge = envelope["data"]["judges"][String(nodeID)]
            return judge.object == nil ? .unknown : .judge(withWord(judge, envelope["data"], nodeID: nodeID))
        }
        return (400..<500).contains(code) ? .refused(message) : .unknown
    }

    private static func seconds(_ value: PlayWireValue) -> Double? { value.double ?? value.text.flatMap(Double.init) }

    /// 排序排对以后的大词在外面的 `words` 里（合同第 9 节），放进这一份的 `word` 一起带走；没有就没有。
    static func withWord(_ judge: PlayWireValue, _ data: PlayWireValue, nodeID: Int) -> PlayWireValue {
        guard var fields = judge.object,
              let word = (data["words"].array ?? []).first(where: { $0["nodeId"].text == String(nodeID) || $0["nodeId"].tolerantInteger == nodeID })?["text"].text else { return judge }
        fields["word"] = .string(word)
        return .object(fields)
    }
}

/// 逐项判能不能用、判到哪了：读一次 `GET state` 就知道，不拿玩家的答案去试。
public struct PlayQuestionCheckState: Equatable {
    public let available: Bool
    public let judge: PlayWireValue?
    static let off = PlayQuestionCheckState(available: false, judge: nil)

    static func read(_ data: Data, status: Int, nodeID: Int) -> PlayQuestionCheckState {
        guard (200..<300).contains(status), let envelope = try? JSONDecoder().decode(PlayWireValue.self, from: data),
              envelope["code"].tolerantInteger == 200,
              // 有掷骰的局按站号判，不走这里。
              envelope["data"]["enabled"].bool == false else { return .off }
        let judge = envelope["data"]["judges"][String(nodeID)]
        return .init(available: true, judge: judge.object == nil ? nil : PlayQuestionCheck.withWord(judge, envelope["data"], nodeID: nodeID))
    }
}

/// 按编号查一次提交的回执。
enum PlayQuestionReceipt: Equatable {
    case found(PlayAdvancedState)
    /// 服务器写明那一份没有执行（`intentNotExecuted`）。
    case notExecuted
    /// 查不到，也没有证明。
    case missing
    case unknown
}

/// 整份交上去以后。
public enum PlayQuestionWhole: Equatable {
    case settled(PlayAdvancedState)
    case refused(String)
    case over(String)
    case unknown
    case unavailable
}

extension PlayExperienceService {
    private func questionFields(activityID: Int, topicID: Int, nodeID: Int) -> [String: String] {
        var fields = ["topicId": String(topicID), "nodeId": String(nodeID)]
        if activityID > 0 { fields["activityId"] = String(activityID) }
        return fields
    }

    private func questionRead(_ path: String, query: [String: String], token: String) throws -> URLRequest {
        guard AuthRequestBuilder.isValidToken(token),
              var parts = URLComponents(url: configuration.baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false) else { throw APIError.invalidRequest }
        parts.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let url = parts.url else { throw APIError.invalidRequest }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"; request.timeoutInterval = 20; request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue(token, forHTTPHeaderField: "Authorization"); request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    /// 只发一次，不自动重发。
    @MainActor public func checkQuestion(activityID: Int, topicID: Int, nodeID: Int, seq: Int, payload: Data, token: String) async -> PlayQuestionCheck {
        guard topicID > 0, nodeID > 0, seq >= 0, enabled.contains(.advanced), (try? checkReadLifetime()) != nil else { return .unavailable }
        var fields = questionFields(activityID: activityID, topicID: topicID, nodeID: nodeID)
        fields["seq"] = String(seq); fields["payload"] = String(decoding: payload, as: UTF8.self)
        guard let request = try? AuthRequestBuilder.makeFormRequest(
            url: configuration.baseURL.appendingPathComponent("api/play/check/run/check"), fields: fields, token: token) else { return .unavailable }
        guard let (data, status) = try? await transport.send(request), (try? checkReadLifetime()) != nil else { return .unknown }
        return PlayQuestionCheck.read(data, status: status, nodeID: nodeID)
    }

    @MainActor public func questionCheckState(activityID: Int, topicID: Int, nodeID: Int, token: String) async -> PlayQuestionCheckState {
        guard topicID > 0, nodeID > 0, enabled.isSuperset(of: [.reads, .advanced]), (try? checkReadLifetime()) != nil,
              let request = try? questionRead("api/play/check/run/state", query: questionFields(activityID: activityID, topicID: topicID, nodeID: nodeID), token: token),
              let (data, status) = try? await transport.send(request), (try? checkReadLifetime()) != nil else { return .off }
        return PlayQuestionCheckState.read(data, status: status, nodeID: nodeID)
    }

    /// 和 `advancedReceipt` 同一个接口，多留下「没有执行」这个证明。
    @MainActor func questionReceipt(sessionID: Int, key: String, token: String) async -> PlayQuestionReceipt {
        guard sessionID > 0, !key.isEmpty, enabled.contains(.reads), (try? checkReadLifetime()) != nil,
              let request = try? questionRead("api/play/advanced/receipt", query: ["sessionId": String(sessionID), "idempotencyKey": key], token: token),
              let (data, status) = try? await transport.send(request), (try? checkReadLifetime()) != nil else { return .unknown }
        if status == 404 { return .missing }
        guard (200..<300).contains(status), let envelope = try? JSONDecoder().decode(PlayWireValue.self, from: data) else { return .unknown }
        switch envelope["code"].tolerantInteger {
        case 404?: return envelope["data"]["intentNotExecuted"].bool == true ? .notExecuted : .missing
        case 200?:
            let row = envelope["data"]
            guard row["sessionId"].tolerantInteger == sessionID, row["idempotencyKey"].text == key,
                  let state = try? PlayAdvancedState(row["view"]), state.sessionID == sessionID else { return .unknown }
            return .found(state)
        default: return .unknown
        }
    }
}

@available(macOS 14.0, *)
extension PlayAdvancedCoordinator {
    /// 打开一道题：没开过局就开局，上一次没结果的先结清。
    /// 回这次结清的那一份的编号；没有要结清的回 nil。
    public func openQuestion() async -> String? {
        var before = pending?.key
        if before == nil, state == nil, let recovery, let stored = try? await recovery.read() { before = stored.value.pending?.key }
        if state == nil { await start() }
        if phase == "unknown" { await recover() }
        if phase == "rejected" { await rereadQuestion() }
        guard pending == nil, phase == "ready", !wasRefused, state != nil else { return nil }
        return before
    }

    /// 再读一次这一局。读不到就保持原样，不把题锁住（`refreshAuthoritative` 读不到会停在「不知道」）。
    @discardableResult private func rereadQuestion() async -> Bool {
        guard pending == nil, ["ready", "rejected", "unknown"].contains(phase), let old = state, let session = owner, session == currentSession() else { return false }
        phase = "ready"
        let started = generation
        guard let now = try? await service.advancedState(sessionID: old.sessionID, token: session.token),
              pending == nil, phase == "ready", now.version >= (state?.version ?? 0) else { return false }
        return (try? accept(now, session: session, generation: started)) != nil
    }

    /// 整份交一次，走现有提交。`key` 就是幂等键。
    /// 同一个 `key` 还没结果：只查回执、原样重放那一份，这次传来的内容不看。
    /// `mayBeSent`：这个编号可能是以前交过的（杀掉重进），先查回执，查到就用那个结果。
    /// `stepped`：逐项判过，服务器那边的版本号可能变了，先再读一次。
    public func submitQuestion(kind: String, action: String, payload: [String: PlayWireValue], key: String, mayBeSent: Bool = false, stepped: Bool = false) async -> PlayQuestionWhole {
        guard PlayQuestionKit.actions[kind] == action, !key.isEmpty, key.utf8.count <= 64 else { return .unavailable }
        if state == nil, await openQuestion() == key, let state { return .settled(state) }
        if let held = pending {
            guard held.key == key else { return .unavailable } // 别的一份还没结果，原来的页面能处理。
            if phase == "unknown" { await recover() }
            if pending?.key == key, phase == "retryable" { await retryExact() }
            return await questionResult()
        }
        if phase == "refused" { return await questionResult() }
        if phase == "rejected" { await rereadQuestion() }
        if stepped, phase == "ready" { guard await rereadQuestion() else { return .unknown } }
        guard isCurrent, let state, let owner else { return .unavailable }
        if mayBeSent {
            switch await service.questionReceipt(sessionID: state.sessionID, key: key, token: owner.token) {
            case .found(let old): return .settled(old)
            case .unknown: return .unknown
            case .notExecuted, .missing: break
            }
        }
        guard state.status.uppercased() == "RUNNING", !PlayQuestionKit.complete(kind, state) else { return .over("") }
        // 上面等过一次网络：状态变了就不交。
        guard canInteract, currentSession() == owner, self.state == state else { return .unavailable }
        do { try PlayQuestionKit.validate(kind, payload: payload, segment: PlayQuestionKit.segment(kind, state)) } catch { return .unavailable }
        let command = PlayAdvancedPending(sessionID: state.sessionID, version: state.version, key: key, action: action, payload: payload)
        do { try prepareModCommand(command, state: state, session: owner) }
        catch { failure(error, session: owner, generation: generation, preservePending: true); return .unavailable }
        pendingRequestedCard = false
        pending = command
        await sendPending()
        return await questionResult()
    }

    // 最新主机拿到未执行证明后会重读并恢复 ready，同时保留拒绝原因。能再答不代表上次成功。
    private func questionResult() async -> PlayQuestionWhole {
        if pending == nil, phase == "ready", !wasRefused, let state { return .settled(state) }
        if refusal != nil {
            if case .rejected(_, let message)? = issue { return .over(message ?? "") }
            return .over("")
        }
        switch issue {
        case .rejected(_, let message)?:
            guard let held = pending else { return .refused(message ?? "") }
            // 被拒了，可那一份还留着。服务器写明没执行，才放掉它让玩家改了再交。
            guard let owner else { return .unavailable }
            switch await service.questionReceipt(sessionID: held.sessionID, key: held.key, token: owner.token) {
            case .notExecuted: return await releaseQuestion(held) ? .refused(message ?? "") : .unknown
            case .found:
                if phase == "unknown" { await recover() }
                if pending == nil, phase == "ready", !wasRefused, let state { return .settled(state) }
                return .unknown
            case .missing, .unknown: return .unknown
            }
        case .disabled?, .unauthorized?, .unsupported?: return .unavailable
        default: return .unknown
        }
    }

    /// 和 `releaseRefusedPhoto` 同一个办法：凭「没有执行」的证明收掉本机存着的那一份，再读一次服务器。
    private func releaseQuestion(_ held: PlayAdvancedPending) async -> Bool {
        guard pending == held, phase != "submitting", !modInstallationRecoveryRequired,
              let session = owner, currentSession() == session else { return false }
        if let recovery {
            guard let stored = recoverySnapshot else { return false }
            do { try await retireDurably(stored, recovery: recovery, session: session, generation: generation) } catch { return false }
            recoverySnapshot = nil
        }
        pending = nil; pendingRequestedCard = false
        await rereadQuestion()
        return true
    }

    /// 逐项判一步。`seq` 就是这一步的编号，同一个 `seq` 再发不多算。
    public func checkQuestion(seq: Int, payload: Data) async -> PlayQuestionCheck {
        if state == nil { _ = await openQuestion() }
        guard isCurrent, pending == nil, state != nil, let owner else { return .unavailable }
        return await service.checkQuestion(activityID: activityID, topicID: topicID, nodeID: nodeID, seq: seq, payload: payload, token: owner.token)
    }

    public func questionCheckState() async -> PlayQuestionCheckState {
        guard isCurrent, state != nil, let owner else { return .off }
        return await service.questionCheckState(activityID: activityID, topicID: topicID, nodeID: nodeID, token: owner.token)
    }
}

/// 一句不扣东西的提示。
public enum PlayQuestionHint {
    /// 提示阶梯里挑一层：扣分的、看答案的、要用掉免费次数的都不给。没看过的在前，都看过就给最后那一句。
    public static func freeRow(_ help: PlayHelpProjection) -> PlayHelpRow? {
        let text = help.rows.filter { $0.type == "TEXT" }
        return text.first { $0.state == .free && ($0.arrivalFree || help.freeLeft == nil) } ?? text.last { $0.state == .review }
    }

    /// 站点直接带下来的提示：没上锁、看了不影响得分。
    public static func open(_ extra: PlayNodeExtras?) -> String? {
        guard let extra, extra.hintLocked != true, extra.puzzleScoring != true else { return nil }
        return [extra.hint1, extra.hint2].compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }.first { !$0.isEmpty }
    }
}

extension PlayHelpClient {
    public func questionHintRow() async -> PlayHelpRow? {
        guard case .ok(let raw) = await view(), isCurrent() else { return nil }
        return PlayQuestionHint.freeRow(PlayHelpProjection.project(raw, identity: identity))
    }

    /// `requestID`：没拿到回话时，下一次用同一个。
    public func questionHint(_ row: PlayHelpRow, requestID: String) async -> String? {
        guard case .ok(let reply) = await use(row.level, requestID), isCurrent(), reply["level"].integer == row.level else { return nil }
        return reply["content"].text.flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 }
    }
}
