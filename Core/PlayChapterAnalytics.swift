import Foundation

/// r17-L04 "make stuck visible": chapter-level events, same names and fields as the mini program
/// (`pages/play/utils/chapter-events.js`). bizType `topic_chapter`, bizId = chapter id; properties carry
/// ids and codes only (topicId, runId, chapterIdx, blocked, screen, msSinceShown, isFinal, control, taps).
/// Sending follows `PlayStageAnalyticsGate` (default off); the events go through `AnalyticsEventClient`.
public enum PlayChapterEvent: String, Equatable, CaseIterable {
    case chapterEnter = "chapter_enter"
    case chapterEndShown = "chapter_end_shown"
    case chapterContinueTap = "chapter_continue_tap"
    case tapDead = "tap_dead"
    case kitFail = "kit_fail"
}

/// Why a continue tap did nothing. Native has no read cursor or lead hold today, so it sends `none`;
/// the codes stay shared with the mini program and the server alert rule (R2 counts blocked != none).
public enum PlayChapterBlock: String, Equatable { case none, readCursor = "read_cursor", leadHold = "lead_hold" }

/// `kit_fail.code`. The mini program also sends `subpkg_load`; native has no subpackages.
public enum PlayKitFailCode: String, Equatable { case net, server, render, unknown }

/// Per-chapter-visit state: dedupe for enter/end, the ten-taps-per-screen cap, and the
/// three-blocked-taps-in-three-seconds dead tap (once per run, chapter and control).
public struct PlayChapterAnalyticsTracker {
    public struct Emission: Equatable {
        public let event: PlayChapterEvent
        public let properties: [String: PlayWireValue]
        public let idempotencyKey: String?
    }

    public static let pagePath = "/pages/play/index"
    public static let bizType = "topic_chapter"
    static let deadTaps = 3
    static let deadWindow: TimeInterval = 3
    static let maxTapsPerScreen = 10

    public let topicID: Int?
    public let runID: Int?
    public let chapterID: Int
    public let chapterIndex: Int
    private var sentKeys = Set<String>()
    private var shownAt: Date?
    private var taps = 0
    private var blockedHits: [Date] = []

    public init(topicID: Int?, runID: Int?, chapterID: Int, chapterIndex: Int) {
        self.topicID = topicID; self.runID = runID; self.chapterID = chapterID; self.chapterIndex = chapterIndex
    }

    private var base: [String: PlayWireValue] {
        ["topicId": .string(topicID.map(String.init) ?? ""), "runId": .string(runID.map(String.init) ?? ""), "chapterIdx": .int(chapterIndex)]
    }

    private mutating func once(_ event: PlayChapterEvent, _ suffix: String, _ extra: [String: PlayWireValue]) -> Emission? {
        let key = [event.rawValue, runID.map(String.init) ?? topicID.map(String.init) ?? "", String(chapterID), suffix].joined(separator: ":")
        guard sentKeys.insert(key).inserted else { return nil }
        return Emission(event: event, properties: base.merging(extra) { $1 }, idempotencyKey: key)
    }

    /// The opening gate or the chapter-end card is on screen. End screens also emit `chapter_end_shown`.
    public mutating func shown(end: Bool, isFinal: Bool = false, at now: Date = Date()) -> Emission? {
        shownAt = now; taps = 0; blockedHits = []
        return end ? once(.chapterEndShown, isFinal ? "final" : "1", ["isFinal": .bool(isFinal)]) : nil
    }

    public mutating func enter(look: String?) -> Emission? {
        once(.chapterEnter, "1", ["look": .string(String((look ?? "").prefix(24)))])
    }

    /// Every continue tap, blocked or not. Returns the tap and, on the third blocked tap within three seconds, `tap_dead`.
    public mutating func tap(blocked: PlayChapterBlock, endScreen: Bool, at now: Date = Date()) -> [Emission] {
        taps += 1
        guard taps <= Self.maxTapsPerScreen else { return [] }
        let ms = shownAt.map { max(0, Int((now.timeIntervalSince($0) * 1000).rounded())) } ?? 0
        var out = [Emission(event: .chapterContinueTap, properties: base.merging([
            "blocked": .string(blocked.rawValue), "screen": .string(endScreen ? "end" : "open"), "msSinceShown": .int(ms)]) { $1 },
            idempotencyKey: nil)]
        guard blocked != .none else { return out }
        blockedHits = blockedHits.filter { now.timeIntervalSince($0) < Self.deadWindow } + [now]
        if blockedHits.count == Self.deadTaps,
           let dead = once(.tapDead, "chapter_continue", ["control": .string("chapter_continue"), "blocked": .string(blocked.rawValue), "taps": .int(Self.deadTaps)]) {
            out.append(dead)
        }
        return out
    }

    /// `kit_fail` for a node's game (bizType `topic_node`), at most once per run, node and attempt.
    public mutating func kitFail(nodeID: Int, kitKey: String, code: PlayKitFailCode, attempt: Int) -> Emission? {
        guard attempt >= 1, attempt <= 3 else { return nil }
        return once(.kitFail, "\(nodeID):\(attempt)", ["kitKey": .string(String(kitKey.prefix(32))), "code": .string(code.rawValue),
                                                         "attempt": .int(attempt), "nodeId": .int(nodeID)])
    }

    /// Sends through the shared client; false when the gate is off or there is no client.
    @MainActor
    @discardableResult
    public static func send(_ emission: Emission?, via client: AnalyticsEventClient?, chapterID: Int,
                            gate: Bool = PlayStageAnalyticsGate.enabled) -> Bool {
        guard gate, let emission, let client else { return false }
        let isKit = emission.event == .kitFail
        let bizID = isKit ? emission.properties["nodeId"]?.integer : chapterID
        return client.track(emission.event.rawValue, bizType: isKit ? "topic_node" : bizType, bizID: bizID, pagePath: pagePath,
                            properties: emission.properties, idempotencyKey: emission.idempotencyKey)
    }
}
