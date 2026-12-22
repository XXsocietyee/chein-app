import Foundation

/// UG-05…UG-09 hint ladder for a route run (mini-program pages/play/utils/play-help-panel.js).
/// `runId` is `topic_route_session.id`. The panel only shows when `GET /api/play/help` returns a usable
/// layer; otherwise the legacy hint and reveal entries stay as they are. Rows, the shared free counter,
/// charges and the score detail are server facts. Nothing is decremented, judged or scored locally.
/// Use and skip keep their request id on disk before sending and resend the same id while the result is unknown.

/// One bounded reply. `refused` is a definitive 4xx business code; everything else that is not 200 stays unknown.
public enum PlayHelpReply: Equatable {
    case ok(PlayWireValue)
    case refused(code: Int, reason: String?, message: String?)
    case unauthorized
    case unknown
    /// A sentence arrived, and the write is not a proven 4xx refusal. The same request id is still the retry.
    case retryable(message: String)

    /// Mini-program `definitive`: only a 4xx business code proves the server did not apply the request.
    /// A non-empty `msg` on any other outcome is kept so the panel can show it beside the same-id retry.
    static func classify(data: Data, status: Int) -> PlayHelpReply {
        let envelope = try? JSONDecoder().decode(PlayWireValue.self, from: data)
        let code = envelope?["code"].tolerantInteger
        let raw = envelope?["msg"].text
        if status == 401 || code == 401 { return .unauthorized }
        guard (200..<300).contains(status), let envelope, let code else {
            if let sentence = PlayerGapReply.sentence(raw) { return .retryable(message: sentence) }
            return .unknown
        }
        if code == 200 { return .ok(envelope["data"]) }
        guard (400..<500).contains(code) else {
            if let sentence = PlayerGapReply.sentence(raw) { return .retryable(message: sentence) }
            return .unknown
        }
        let reason = envelope["reasonCode"].text ?? envelope["data"]["reason"].text ?? envelope["data"]["reasonCode"].text
        return .refused(code: code, reason: reason, message: raw)
    }
}

/// Who and where a help request belongs to. A reply for another owner, run or node is dropped.
public struct PlayHelpIdentity: Equatable, Sendable {
    public let owner: String
    public let runID: Int
    public let nodeID: Int

    public init?(owner: String, runID: Int?, nodeID: Int) {
        guard !owner.isEmpty, let runID, runID > 0, nodeID > 0 else { return nil }
        self.owner = owner; self.runID = runID; self.nodeID = nodeID
    }

    func storageKey(_ action: PlayHelpAction, level: Int = 0) -> String {
        [owner, String(runID), String(nodeID), action.rawValue, String(level)].joined(separator: "|")
    }
}

public enum PlayHelpAction: String, Sendable { case use, skip }

/// Saved request ids for use and skip. `remember` returns false when the id could not be read back.
@MainActor public protocol PlayHelpRequestStore: AnyObject {
    func requestID(for key: String) -> String?
    func remember(_ requestID: String, for key: String) -> Bool
    func forget(_ key: String)
}

@MainActor public final class PlayHelpMemoryRequestStore: PlayHelpRequestStore {
    private var values: [String: String] = [:]
    public init() {}
    public func requestID(for key: String) -> String? { values[key] }
    public func remember(_ requestID: String, for key: String) -> Bool { values[key] = requestID; return true }
    public func forget(_ key: String) { values.removeValue(forKey: key) }
}

/// The four server calls for one node of one run, bound to the session that issued them.
@MainActor public struct PlayHelpClient {
    public let identity: PlayHelpIdentity
    let view: () async -> PlayHelpReply
    let use: (_ level: Int, _ requestID: String) async -> PlayHelpReply
    /// r17 #10: the ANSWER level after the player confirmed "this stop scores 0" (`confirmZeroScore: true`).
    /// Nil falls back to `use` (older hosts and fixtures), and the server keeps its own unlock gate either way.
    let useConfirmed: ((_ level: Int, _ requestID: String) async -> PlayHelpReply)?
    let skip: (_ requestID: String) async -> PlayHelpReply
    let receipt: () async -> PlayHelpReply
    let isCurrent: () -> Bool
    let onSkipped: () async -> Void
    let onUnauthorized: () -> Void

    public init(identity: PlayHelpIdentity, view: @escaping () async -> PlayHelpReply,
                use: @escaping (Int, String) async -> PlayHelpReply, skip: @escaping (String) async -> PlayHelpReply,
                receipt: @escaping () async -> PlayHelpReply, isCurrent: @escaping () -> Bool = { true },
                onSkipped: @escaping () async -> Void = {}, onUnauthorized: @escaping () -> Void = {},
                useConfirmed: ((Int, String) async -> PlayHelpReply)? = nil) {
        self.identity = identity; self.view = view; self.use = use; self.skip = skip; self.receipt = receipt
        self.useConfirmed = useConfirmed
        self.isCurrent = isCurrent; self.onSkipped = onSkipped; self.onUnauthorized = onUnauthorized
    }
}

/// MP wave2 play-help-panel.js:42-72, 204-266 (`hintChallenge`, 898094d2 / cc2e9485): a free hint is unlocked by a short
/// charge ritual — shake the phone or tap the orb. `targetTaps` = min(12, floor(target ?? targetTaps)) when positive,
/// else 6; the prompt is the author's or 摇一摇手机或轻点光球 N 次充能.
public struct PlayHintChallenge: Equatable, Sendable {
    public let targetTaps: Int
    public let prompt: String?
    public init(targetTaps: Int = 6, prompt: String? = nil) { self.targetTaps = targetTaps; self.prompt = prompt }
    public init?(raw: PlayWireValue) {
        guard raw.object != nil else { return nil }
        let rawTarget = raw["target"] != .null ? raw["target"] : raw["targetTaps"]
        let target = rawTarget.double ?? rawTarget.text.flatMap { Double($0.trimmingCharacters(in: .whitespaces)) }
        targetTaps = (target ?? 0) > 0 ? min(12, Int(floor(target ?? 6))) : 6
        prompt = raw["prompt"].text.flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 }
    }
}

/// One charge in progress. Each orb tap or accepted shake adds one; at 100 % the hint is used.
public struct PlayHintCharge: Equatable, Sendable {
    public let level: Int
    public let typeLabelKey: String
    public let targetTaps: Int
    public let prompt: String?
    public private(set) var taps = 0
    public init(row: PlayHelpRow, challenge: PlayHintChallenge?) {
        level = row.level; typeLabelKey = row.typeLabelKey
        let rule = challenge ?? PlayHintChallenge()
        targetTaps = max(1, rule.targetTaps); prompt = rule.prompt
    }
    /// 0…100, rounded (MP `Math.round(taps / target * 100)`).
    public var progress: Int { min(100, Int((Double(taps) / Double(targetTaps) * 100).rounded())) }
    /// Adds one; true when the charge is full.
    public mutating func tap() -> Bool { taps += 1; return progress >= 100 }
    /// MP shake rule: accelerometer magnitude ≥ 1.85 g, at least 260 ms after the last accepted shake.
    public static func acceptsShake(x: Double, y: Double, z: Double, now: TimeInterval, last: TimeInterval?) -> Bool {
        (x * x + y * y + z * z).squareRoot() >= 1.85 && now - (last ?? -.infinity) >= 0.26
    }
}

public struct PlayHelpRow: Equatable, Identifiable {
    /// `locked` (r17 #9): the ANSWER level before one attempt or 90 s at the stop. The server sends the wait text.
    public enum State: String, Equatable { case review, gated, free, cost, unavailable, locked }
    public enum Problem: Equatable {
        /// Sent, no definitive answer. The only action is to resend the same id.
        case pending
        /// Same as pending, with the server sentence to show beside the resend.
        case pendingNote(String)
        case insufficient
        case refused(String?)
    }
    public let level: Int
    /// TEXT, IMAGE, LETTER, DIGIT or ANSWER. Anything else is unavailable.
    public let type: String
    public internal(set) var state: State
    /// Author points for a first unlock. Only meaningful for `.cost`.
    public internal(set) var cost: Int
    public internal(set) var content: String?
    public internal(set) var contentType: String?
    public internal(set) var chargedPoints: Int?
    public internal(set) var balanceAfter: Int?
    public internal(set) var problem: Problem?
    /// The layer's own `hintChallenge`, else the view's (MP `layer.hintChallenge || rootChallenge`).
    public internal(set) var hintChallenge: PlayHintChallenge? = nil
    /// r17 #10 ladder v2, server text shown as is: 「去哪看 · 地点」. Nil for older ladders.
    public internal(set) var tag: String? = nil
    /// r17 #9 server text for a locked ANSWER level: 「先试一次或 60 秒后」.
    public internal(set) var lockText: String? = nil
    /// r17 #10: the one free hint per arrival (`freeReason == "ARRIVAL"`).
    public internal(set) var arrivalFree = false
    public var id: Int { level }
    /// The ANSWER level always confirms "this stop scores 0" before its first unlock, free or charged.
    public var isAnswer: Bool { type == "ANSWER" }
    public var pending: Bool {
        switch problem {
        case .pending, .pendingNote: return true
        default: return false
        }
    }
    public var tappable: Bool { pending || state == .review || state == .free || state == .cost }
    /// First unlocks confirm; a re-view or a resend of the same request does not.
    public var needsConfirmation: Bool { !pending && (state == .free || state == .cost) }
    /// What the first-unlock confirm says. A charged row always names its price before anything is charged;
    /// the ANSWER level also says this stop scores 0, so a paid 「看答案」 never charges unseen.
    public enum ConfirmMessage: Equatable { case free, cost(Int), answer, answerCost(Int) }
    public var confirmMessage: ConfirmMessage {
        switch (isAnswer, state == .cost) {
        case (true, true): return .answerCost(cost)
        case (true, false): return .answer
        case (false, true): return .cost(cost)
        case (false, false): return .free
        }
    }
    /// G5 wave2 (`play-help.wxml` data-charge='1' on every free row): a free first unlock is charged, not confirmed.
    public var needsCharge: Bool { !pending && state == .free }
    /// The ritual for this row: its own (or the panel's) challenge, else the MP default of 6 taps.
    public var charge: PlayHintChallenge { hintChallenge ?? PlayHintChallenge() }
    public var typeLabelKey: String { "playHelp.type." + (PlayHelpProjection.renderable.contains(type) ? type.lowercased() : "other") }
}

public struct PlayHelpProjection: Equatable {
    /// POOL_TRIM is requestable only while `poolTrimEnabled` is true. The gate defaults off.
    public static let renderable: [String] = ["TEXT", "IMAGE", "LETTER", "DIGIT", "ANSWER", "POOL_TRIM"]
    public let enabled: Bool
    public let rows: [PlayHelpRow]
    /// Level of a usable SKIP layer. Nil hides the skip row.
    public let skipLevel: Int?
    /// `remainingFreeUses` as sent. Missing or malformed stays nil and is never shown as 0.
    public let freeLeft: Int?
    /// The view's root `hintChallenge` (MP `helpPanel.hintChallenge`).
    public var hintChallenge: PlayHintChallenge? = nil
    /// r17 #10 `hintReady`: the entry may pulse; nothing ever opens the panel by itself.
    public var ready: PlayHelpReady? = nil
    /// r17 #10 "can't find the place": free directions, separate from the paid hint ladder.
    public var directionAvailable = false

    public static let disabled = PlayHelpProjection(enabled: false, rows: [], skipLevel: nil, freeLeft: nil)

    /// Author order. A layer after a not-yet-unlocked (non-skip) layer is gated.
    public static func project(_ view: PlayWireValue, identity: PlayHelpIdentity? = nil, poolTrimEnabled: Bool = false) -> PlayHelpProjection {
        guard view["enabled"].bool == true, let layers = view["layers"].array else { return .disabled }
        let rootChallenge = PlayHintChallenge(raw: view["hintChallenge"])
        if let identity {
            if let run = view["runId"].tolerantInteger, run != identity.runID { return .disabled }
            if let node = view["nodeId"].tolerantInteger, node != identity.nodeID { return .disabled }
        }
        var rows: [PlayHelpRow] = []
        var skip: Int?
        var previousUnlocked = true
        for layer in layers {
            guard let level = layer["level"].integer, level > 0 else { continue }
            let type = layer["type"].text ?? ""
            if type == "POOL_TRIM", !poolTrimEnabled {
                previousUnlocked = layer["unlocked"].bool == true
                continue
            }
            if type == "SKIP" {
                if layer["usable"].bool == true { skip = level }
                continue
            }
            let usable = renderable.contains(type) && layer["usable"].bool == true
            let unlocked = layer["unlocked"].bool == true
            let cost = layer["costPoints"].integer.flatMap { $0 >= 0 ? $0 : nil }
            let state: PlayHelpRow.State
            if usable && unlocked { state = .review }
            else if usable && !previousUnlocked { state = .gated }
            else if usable && layer["locked"].bool == true { state = .locked }
            else if usable && layer["free"].bool == true { state = .free }
            else if usable, let cost, cost > 0 { state = .cost }
            else if usable, cost == 0 { state = .free }
            else { state = .unavailable }
            var row = PlayHelpRow(level: level, type: type, state: state, cost: state == .cost ? (cost ?? 0) : 0,
                                  content: nil, contentType: nil, chargedPoints: nil, balanceAfter: nil, problem: nil,
                                  hintChallenge: PlayHintChallenge(raw: layer["hintChallenge"]) ?? rootChallenge)
            row.tag = layer["tag"].text.flatMap { $0.isEmpty ? nil : $0 }
            row.lockText = layer["lockText"].text
            row.arrivalFree = state == .free && layer["freeReason"].text == "ARRIVAL"
            rows.append(row)
            previousUnlocked = unlocked
        }
        let free = view["remainingFreeUses"].integer.flatMap { $0 >= 0 ? $0 : nil }
        var projection = PlayHelpProjection(enabled: !rows.isEmpty || skip != nil, rows: rows, skipLevel: skip, freeLeft: free,
                                            hintChallenge: rootChallenge)
        projection.ready = PlayHelpReady(view["hintReady"])
        projection.directionAvailable = view["direction"]["available"].bool == true
        return projection
    }
}

/// r17 #10 `hintReadyAfter{wrong, idleSec}` as the server reports it. `ready` pulses the hint entry; it never opens it.
public struct PlayHelpReady: Equatable, Sendable {
    public let ready: Bool
    public let wrong: Int?
    public let idleSec: Int?
    /// Seconds since arrival when the view was read. Nil when the server does not know the arrival time.
    public let sinceArrivalSec: Int?

    public init?(_ raw: PlayWireValue) {
        guard raw.object != nil else { return nil }
        ready = raw["ready"].bool == true
        wrong = raw["wrong"].integer.flatMap { $0 > 0 ? $0 : nil }
        idleSec = raw["idleSec"].integer.flatMap { $0 > 0 ? $0 : nil }
        sinceArrivalSec = raw["sinceArrivalSec"].integer.flatMap { $0 >= 0 ? $0 : nil }
    }

    /// Seconds until the idle threshold, when both numbers are known and it has not passed yet.
    public var secondsUntilIdleReady: Int? {
        guard !ready, let idleSec, let sinceArrivalSec else { return nil }
        return max(0, idleSec - sinceArrivalSec)
    }

    /// The wrong count is a server fact from the answer reply; the threshold comes from the same view.
    public func readyAfter(wrongCount: Int) -> Bool { ready || (wrong.map { wrongCount >= $0 } ?? false) }
}

/// UG-07 detail lines. Only server numbers; a missing number is left out, never written as 0.
public enum PlayHelpReceiptLine: Equatable, Identifiable {
    case skipped
    case revealed
    case notScored
    case baseScore(Int)
    case bonus(Int)
    case helpDeduction(Int)
    case skipDeduction(Int)
    /// r17 #9: wrong answers cost 15 each down to the 40 floor; only sent when non-zero.
    case wrongDeduction(Int)
    case netScore(Int)
    case pointsCharged(Int)
    case level(level: Int, type: String, free: Bool, points: Int?)
    case detailMissing

    public var id: String {
        switch self {
        case .skipped: return "skipped"
        case .revealed: return "revealed"
        case .notScored: return "notScored"
        case .baseScore: return "base"
        case .bonus: return "bonus"
        case .helpDeduction: return "help"
        case .skipDeduction: return "skip"
        case .wrongDeduction: return "wrong"
        case .netScore: return "net"
        case .pointsCharged: return "points"
        case .level(let level, _, _, _): return "level.\(level)"
        case .detailMissing: return "missing"
        }
    }

    public static func lines(_ raw: PlayWireValue) -> [PlayHelpReceiptLine]? {
        guard raw.object != nil else { return nil }
        var out: [PlayHelpReceiptLine] = []
        let notScored = raw["scoreState"].text == "NOT_SCORED"
        if raw["skipped"].bool == true { out.append(.skipped) }
        else if raw["assisted"].bool == true { out.append(.revealed) }
        if notScored { out.append(.notScored) }
        else {
            if let base = raw["baseScore"].integer { out.append(.baseScore(base)) }
            if let bonus = raw["bonus"].integer, bonus != 0 { out.append(.bonus(bonus)) }
            if let help = raw["helpDeduction"].integer, help != 0 { out.append(.helpDeduction(help)) }
            if let skip = raw["skipDeduction"].integer, skip != 0 { out.append(.skipDeduction(skip)) }
            if let wrong = raw["wrongDeduction"].integer, wrong > 0 { out.append(.wrongDeduction(wrong)) }
            if let net = raw["netScore"].integer { out.append(.netScore(net)) }
        }
        if let points = raw["pointsCharged"].integer, points > 0 { out.append(.pointsCharged(points)) }
        if let levels = raw["levels"].array {
            for row in levels {
                guard let level = row["level"].integer else { continue }
                out.append(.level(level: level, type: row["type"].text ?? "", free: row["free"].bool == true, points: row["pointsCharged"].integer))
            }
        } else if !notScored {
            out.append(.detailMissing)
        }
        return out
    }
}

@MainActor @Observable public final class PlayHelpLadderModel {
    public enum Notice: Equatable {
        case storageUnavailable
        /// MP play-help-panel.js:287 / :352 「无法保存原请求，暂不提交」: the request id could not be saved.
        case saveFailed
        case pending
        case pendingNote(String)
        case refused(String?)
    }
    public private(set) var projection = PlayHelpProjection.disabled
    public private(set) var rows: [PlayHelpRow] = []
    public private(set) var skipPending = false
    public private(set) var skipped = false
    public private(set) var busyLevel: Int?
    public private(set) var busy = false
    public private(set) var notice: Notice?
    public private(set) var receipt: [PlayHelpReceiptLine]?
    public private(set) var receiptUnavailable = false
    public private(set) var receiptOpen = false
    public private(set) var loaded = false
    /// A failed read. Cached rows stay; an empty ladder is the offline state, not a blank sheet.
    public private(set) var readFailed = false
    /// Bumps after a POOL_TRIM use so the host can re-read the trimmed pool.
    public private(set) var poolTrimGeneration = 0

    @ObservationIgnored private let client: PlayHelpClient
    @ObservationIgnored private let poolTrimEnabled: Bool
    @ObservationIgnored private let store: any PlayHelpRequestStore
    @ObservationIgnored private let makeRequestID: () -> String
    @ObservationIgnored private var epoch: UInt64 = 0

    public var identity: PlayHelpIdentity { client.identity }
    public var enabled: Bool { projection.enabled }
    public var freeLeft: Int? { projection.freeLeft }
    public var hintChallenge: PlayHintChallenge? { projection.hintChallenge }
    /// r17 #10: the entry pulses once the server says ready, or once the answer reply's wrong count reaches the threshold.
    public private(set) var pulse = false
    public var directionAvailable: Bool { projection.directionAvailable }
    /// Server wrong count from the latest answer reply. Never counted locally.
    public func noteWrong(_ wrongCount: Int) {
        if projection.ready?.readyAfter(wrongCount: wrongCount) == true { pulse = true }
    }
    /// Idle threshold reached while the stop stays open. The host schedules it from `projection.ready`.
    public func noteIdleReached() { if projection.ready != nil { pulse = true } }
    /// Opening the panel stops the pulse.
    public func clearPulse() { pulse = false }
    public var showsSkip: Bool { (projection.skipLevel != nil && !skipped) || skipPending }

    public init(client: PlayHelpClient, store: any PlayHelpRequestStore,
                poolTrimEnabled: Bool = false,
                makeRequestID: @escaping () -> String = PlayHelpLadderModel.newRequestID) {
        self.client = client; self.store = store; self.poolTrimEnabled = poolTrimEnabled; self.makeRequestID = makeRequestID
    }

    /// `h` plus 32 hex characters: printable ASCII, under the server's 64-character limit.
    nonisolated public static func newRequestID() -> String {
        "h" + UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
    }

    /// One read when the task opens. A failed read keeps rows already on screen.
    public func load() async {
        epoch &+= 1
        let ticket = epoch
        let reply = await client.view()
        guard current(ticket) else { return }
        loaded = true
        guard case .ok(let data) = reply else {
            if reply == .unauthorized {
                client.onUnauthorized()
                readFailed = false
                projection = .disabled
                rows = []
                return
            }
            readFailed = true
            if rows.isEmpty { projection = .disabled }
            return
        }
        readFailed = false
        apply(PlayHelpProjection.project(data, identity: client.identity, poolTrimEnabled: poolTrimEnabled), keepContent: false)
        pulse = projection.ready?.ready == true
    }

    public func row(_ level: Int) -> PlayHelpRow? { rows.first { $0.level == level } }

    /// A free or charged first unlock asks first. A re-view or a pending resend goes straight to `use`.
    public func needsConfirmation(_ level: Int) -> Bool { row(level)?.needsConfirmation ?? false }

    public func use(_ level: Int) async {
        guard !busy, let row = row(level), row.tappable else { return }
        // MP play-help-panel.js:268 (L02-078): a review row already showing its content is not sent again.
        if row.state == .review, row.content != nil, !row.pending { return }
        let key = client.identity.storageKey(.use, level: level)
        let requestID = store.requestID(for: key) ?? makeRequestID()
        guard store.remember(requestID, for: key), store.requestID(for: key) == requestID else {
            notice = .saveFailed; return
        }
        let ticket = epoch
        busy = true; busyLevel = level; notice = nil
        let reply: PlayHelpReply
        if row.isAnswer, row.state != .review, let confirmedUse = client.useConfirmed {
            reply = await confirmedUse(level, requestID)
        } else {
            reply = await client.use(level, requestID)
        }
        guard current(ticket) else { return }
        busy = false; busyLevel = nil
        switch reply {
        case .ok(let data):
            if data["reason"].text == "POINTS_INSUFFICIENT" {
                store.forget(key)
                patch(level) { $0.problem = .insufficient; $0.content = nil }
                return
            }
            if row.type == "POOL_TRIM" || data["type"].text == "POOL_TRIM" {
                guard data["level"].integer == level else {
                    patch(level) { $0.problem = .pending }
                    return
                }
                store.forget(key)
                let type = data["type"].text ?? "POOL_TRIM"
                patch(level) {
                    $0.problem = nil; $0.state = .review; $0.contentType = type
                    if let content = data["content"].text { $0.content = Self.renderable(content: content, type: type) }
                    $0.chargedPoints = data["chargedPoints"].integer
                    $0.balanceAfter = data["balanceAfter"].integer
                }
                poolTrimGeneration &+= 1
                await reloadCounter(ticket)
                return
            }
            guard data["level"].integer == level, let content = data["content"].text else {
                patch(level) { $0.problem = .pending }
                return
            }
            store.forget(key)
            let type = data["type"].text ?? row.type
            patch(level) {
                $0.problem = nil; $0.state = .review
                $0.content = Self.renderable(content: content, type: type)
                $0.contentType = type
                $0.chargedPoints = data["chargedPoints"].integer
                $0.balanceAfter = data["balanceAfter"].integer
            }
            await reloadCounter(ticket)
        case .refused(_, let reason, let message):
            store.forget(key)
            patch(level) { $0.content = nil; $0.problem = reason == "POINTS_INSUFFICIENT" ? .insufficient : .refused(message) }
        case .unauthorized:
            patch(level) { $0.problem = .pending }
            client.onUnauthorized()
        case .retryable(let message):
            patch(level) { $0.problem = .pendingNote(message) }
        case .unknown:
            patch(level) { $0.problem = .pending }
        }
    }

    public func skip() async {
        guard !busy, showsSkip else { return }
        let key = client.identity.storageKey(.skip)
        let requestID = store.requestID(for: key) ?? makeRequestID()
        guard store.remember(requestID, for: key), store.requestID(for: key) == requestID else {
            notice = .saveFailed; return
        }
        let ticket = epoch
        busy = true; notice = nil
        let reply = await client.skip(requestID)
        guard current(ticket) else { return }
        busy = false
        switch reply {
        case .ok(let data) where data["skipped"].bool == true:
            store.forget(key)
            skipPending = false; skipped = true
            receipt = PlayHelpReceiptLine.lines(data["helpReceipt"])
            receiptUnavailable = receipt == nil
            receiptOpen = true
            await client.onSkipped()
        case .refused(_, _, let message):
            store.forget(key)
            skipPending = false; notice = .refused(message)
        case .unauthorized:
            skipPending = true; notice = .pending
            client.onUnauthorized()
        case .retryable(let message):
            skipPending = true; notice = .pendingNote(message)
        case .ok, .unknown:
            skipPending = true; notice = .pending
        }
    }

    /// Opening the panel marks requests that were sent and never settled, so only "keep checking" is offered.
    public func markSavedRequests() {
        for index in rows.indices where store.requestID(for: client.identity.storageKey(.use, level: rows[index].level)) != nil {
            rows[index].problem = .pending
        }
        skipPending = store.requestID(for: client.identity.storageKey(.skip)) != nil
    }

    public func toggleReceipt() async {
        if receiptOpen { receiptOpen = false; return }
        receiptOpen = true; receiptUnavailable = false
        let ticket = epoch
        let reply = await client.receipt()
        guard current(ticket) else { return }
        if case .ok(let data) = reply, let lines = PlayHelpReceiptLine.lines(data) { receipt = lines }
        else { receipt = nil; receiptUnavailable = true }
    }

    /// MP play-help.wxml:15 draws every text layer as given (LETTER / DIGIT included, any length).
    static func renderable(content: String, type: String) -> String? {
        return PlayHelpProjection.renderable.contains(type) ? content : nil
    }

    private func current(_ ticket: UInt64) -> Bool { ticket == epoch && client.isCurrent() }

    private func patch(_ level: Int, _ change: (inout PlayHelpRow) -> Void) {
        guard let index = rows.firstIndex(where: { $0.level == level }) else { return }
        change(&rows[index])
    }

    /// Re-read the counter and row states after a use. The counter is never decremented here.
    /// Re-reads the view while keeping hint text already on screen: a wrong answer or the 90 s wait unlocks 看答案.
    public func refreshLocks() async {
        guard loaded, !busy, rows.contains(where: { $0.state == .locked }) else { return }
        await reloadCounter(epoch)
    }

    private func reloadCounter(_ ticket: UInt64) async {
        guard case .ok(let data) = await client.view(), current(ticket) else { return }
        apply(PlayHelpProjection.project(data, identity: client.identity, poolTrimEnabled: poolTrimEnabled), keepContent: true)
    }

    private func apply(_ next: PlayHelpProjection, keepContent: Bool) {
        let old = Dictionary(uniqueKeysWithValues: rows.map { ($0.level, $0) })
        projection = next
        rows = next.rows.map { row in
            guard keepContent, let previous = old[row.level] else { return row }
            var merged = row
            merged.content = previous.content; merged.contentType = previous.contentType
            merged.chargedPoints = previous.chargedPoints; merged.balanceAfter = previous.balanceAfter
            return merged
        }
    }
}
