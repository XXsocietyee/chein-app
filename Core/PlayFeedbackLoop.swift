import Foundation

// r17-L22 player feedback loop, mirrored 1:1 from the mini program
// (chengyin `pages/playkit/components/play-report/model.js` + `pages/play/utils/play-feedback.js`, branch feat/r17-L22).
// Same event names, bizType/bizId and property keys as the backend `ApiAnalyticsController` allow-list:
//   stage_issue_report{issueKind, surface, topicId, chapterId}  (issueKind STUCK is new in r17)
//   route_survey{score 1...3, topicId, chapterId}  play_start / route_finish (key "<runId>:start|finish")
//   flow_dead_end{lastKind}  play_hide{msOnScreen}  verdict_wait{kind, waitedMs}  client_error{kind}
//   node_abandon{nodeId, chapterId, via: "leave"}
// Properties carry ids and codes only. The run id can be a long number, so it never goes into properties
// (the server rejects 15–19 digit strings as sensitive); it only appears in idempotency keys and the feedback body.

/// "遇到问题" choices. `issueKind` feeds `stage_issue_report`; `category` feeds `/api/play/feedback/submit`
/// (PLACE / QUESTION / OTHER; the `play_run_feedback` CHECK constraint is unchanged).
public enum PlayReportChoice: String, CaseIterable, Equatable, Sendable {
    case stuck = "STUCK"
    case notFound = "NOT_FOUND"
    case altMaterial = "ALT_MATERIAL"
    case logicError = "LOGIC_ERROR"
    case other = "OTHER"

    /// Nil for `.other`: no analytics event, only the written feedback.
    public var issueKind: String? { self == .other ? nil : rawValue }

    public var category: PostGameFeedbackCategory {
        switch self {
        case .notFound, .altMaterial: .place
        case .logicError: .question
        case .stuck, .other: .other
        }
    }

    /// The exact mini-program label. Also the feedback content when the player writes nothing,
    /// so both clients store the same text for the same choice.
    public var label: String {
        switch self {
        case .stuck: "卡住了，点了没反应"
        case .notFound: "找不到地方"
        case .altMaterial: "现场和描述不一样"
        case .logicError: "题目或提示不对"
        case .other: "其他"
        }
    }

    public var localizationKey: String { "play.report.choice." + rawValue.lowercased() }
}

/// Entry point codes (`surface`), same strings as the mini program `data-s`.
public enum PlayReportSurface: String, CaseIterable, Sendable {
    case menu, chapterEnd = "chapter_end", finale, leave, survey, stage, report

    var ticketLabel: String {
        switch self {
        case .menu: "菜单"
        case .chapterEnd: "章末"
        case .finale: "结局"
        case .leave: "离开"
        case .survey: "满意度"
        case .stage: "本站"
        case .report: "战报"
        }
    }
}

/// Ids of where the player is. Every field is a positive decimal string or nil.
public struct PlayFeedbackContext: Equatable, Sendable {
    public let topicID: String?
    public let chapterID: String?
    public let nodeID: String?
    public let runID: String?
    public let surface: PlayReportSurface

    public init(topicID: String?, chapterID: String? = nil, nodeID: String? = nil, runID: String? = nil, surface: PlayReportSurface = .menu) {
        self.topicID = Self.id(topicID); self.chapterID = Self.id(chapterID)
        self.nodeID = Self.id(nodeID); self.runID = Self.id(runID); self.surface = surface
    }

    static func id(_ value: String?) -> String? {
        guard let value, value.range(of: "^[1-9][0-9]{0,18}$", options: .regularExpression) != nil else { return nil }
        return value
    }

    fileprivate var idProperties: [String: PlayWireValue] {
        var out: [String: PlayWireValue] = [:]
        if let topicID { out["topicId"] = .string(topicID) }
        if let chapterID { out["chapterId"] = .string(chapterID) }
        if let nodeID { out["nodeId"] = .string(nodeID) }
        return out
    }
}

/// One analytics event ready for `AnalyticsEventClient.track`.
public struct PlayFeedbackEvent: Equatable, Sendable {
    public let name: String
    public let bizType: String
    public let bizID: Int?
    public let properties: [String: PlayWireValue]
    public let idempotencyKey: String?

    @MainActor @discardableResult
    public func track(on client: AnalyticsEventClient?, pagePath: String = "/pages/play/index") -> Bool {
        client?.track(name, bizType: bizType, bizID: bizID, pagePath: pagePath, properties: properties, idempotencyKey: idempotencyKey) ?? false
    }
}

public enum PlayFeedbackLoop {
    public static let verdictWaitMs = [30_000, 120_000]

    private static func int(_ id: String?) -> Int? { id.flatMap { Int($0) } }

    /// Per stop when a stop is known, else per chapter. `.other` sends nothing.
    public static func issueEvent(_ ctx: PlayFeedbackContext, choice: PlayReportChoice) -> PlayFeedbackEvent? {
        guard let kind = choice.issueKind else { return nil }
        var props: [String: PlayWireValue] = ["issueKind": .string(kind), "surface": .string(ctx.surface.rawValue)]
        if let topicID = ctx.topicID { props["topicId"] = .string(topicID) }
        if let chapterID = ctx.chapterID { props["chapterId"] = .string(chapterID) }
        return PlayFeedbackEvent(name: "stage_issue_report", bizType: ctx.nodeID == nil ? "topic_chapter" : "topic_node",
                                 bizID: int(ctx.nodeID ?? ctx.chapterID), properties: props, idempotencyKey: nil)
    }

    /// The feedback draft for `/api/play/feedback/submit`; nil without a run (only the event is sent then).
    public static func feedbackDraft(_ ctx: PlayFeedbackContext, choice: PlayReportChoice, note: String) -> PostGameFeedbackDraft? {
        guard let runID = ctx.runID else { return nil }
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let text = trimmed.isEmpty ? choice.label : String(String.UnicodeScalarView(trimmed.unicodeScalars.prefix(PostGameFeedbackDraft.maxContent)))
        return PostGameFeedbackDraft(runID: runID, nodeID: ctx.nodeID, category: choice.category, content: text)
    }

    /// Support ticket text: an id prefix, then the choice and the player's words. Same as the mini program.
    public static func ticketContent(_ ctx: PlayFeedbackContext, choice: PlayReportChoice?, note: String) -> String {
        var where_ = ["路线 " + (ctx.topicID ?? "?")]
        if let chapterID = ctx.chapterID { where_.append("章 " + chapterID) }
        if let nodeID = ctx.nodeID { where_.append("站 " + nodeID) }
        if let runID = ctx.runID { where_.append("局 " + runID) }
        where_.append(ctx.surface.ticketLabel)
        let text = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let line = "[" + where_.joined(separator: " · ") + "] " + (choice?.label ?? "想联系客服") + (text.isEmpty ? "" : "：" + text)
        return String(line.prefix(2000))
    }

    /// `POST /api/support/ticket` form fields (the endpoint reads form parameters, not JSON).
    /// A signed-in member may leave `contact` empty (r17 backend); the reply goes through the member id.
    public static func ticketForm(_ ctx: PlayFeedbackContext, choice: PlayReportChoice?, note: String) -> [String: String] {
        ["type": "consult", "content": ticketContent(ctx, choice: choice, note: note)]
    }

    /// Round-2: every occurrence gets its own idempotency key (the server's unique key is event + member + key, so a
    /// reused key silently drops a genuine repeat). A network retry resends the queued event with its original key.
    /// "Once per run" is enforced by the caller's in-session guard, not by colliding server keys. Same shape as the mini program.
    public static func occurrence(now: Date = Date(), rand: UInt32 = UInt32.random(in: 0..<1_679_616)) -> String {
        String(Int64(now.timeIntervalSince1970 * 1000), radix: 36) + String(rand, radix: 36)
    }

    /// A stop where the flow is cut is still reachable when it has coordinates outside the carol theme (the compass /
    /// arrival flow is always shown) or an arrival check / play kit overlay is open. Only unreachable stops are dead ends.
    public static func deadEndReachable(hasCoordinates: Bool, carol: Bool, entryOpen: Bool) -> Bool {
        (hasCoordinates && !carol) || entryOpen
    }

    public static func surveyEvent(_ ctx: PlayFeedbackContext, score: Int, occurrence occ: String = PlayFeedbackLoop.occurrence()) -> PlayFeedbackEvent? {
        guard (1...3).contains(score), let topicID = ctx.topicID else { return nil }
        var props: [String: PlayWireValue] = ["score": .integer(Int64(score)), "topicId": .string(topicID)]
        if let chapterID = ctx.chapterID { props["chapterId"] = .string(chapterID) }
        return PlayFeedbackEvent(name: "route_survey", bizType: "topic", bizID: int(topicID), properties: props,
                                 idempotencyKey: ctx.runID.map { "survey:" + $0 + ":" + occ })
    }

    public static func runStart(_ ctx: PlayFeedbackContext, occurrence occ: String = PlayFeedbackLoop.occurrence()) -> PlayFeedbackEvent? { runEvent("play_start", suffix: "start", ctx, occ) }
    public static func runFinish(_ ctx: PlayFeedbackContext, occurrence occ: String = PlayFeedbackLoop.occurrence()) -> PlayFeedbackEvent? { runEvent("route_finish", suffix: "finish", ctx, occ) }

    private static func runEvent(_ name: String, suffix: String, _ ctx: PlayFeedbackContext, _ occ: String) -> PlayFeedbackEvent? {
        guard let runID = ctx.runID, let topicID = ctx.topicID else { return nil }
        return PlayFeedbackEvent(name: name, bizType: "topic", bizID: int(topicID), properties: ["topicId": .string(topicID)],
                                 idempotencyKey: runID + ":" + suffix + ":" + occ)
    }

    /// The story flow was cut at an unfinished stop with nothing to tap. Log only; one per run/chapter/stop.
    public static func flowDeadEnd(_ ctx: PlayFeedbackContext, lastKind: String?, occurrence occ: String = PlayFeedbackLoop.occurrence()) -> PlayFeedbackEvent {
        var props = ctx.idProperties
        props["lastKind"] = .string(String((lastKind?.isEmpty == false ? lastKind! : "none").prefix(16)))
        let key = [ctx.runID ?? "", ctx.chapterID ?? "", ctx.nodeID ?? ""].joined(separator: ":")
        return PlayFeedbackEvent(name: "flow_dead_end", bizType: "topic_chapter", bizID: int(ctx.chapterID), properties: props,
                                 idempotencyKey: ctx.runID == nil ? nil : "dead:" + key + ":" + occ)
    }

    public static func playHide(_ ctx: PlayFeedbackContext, msOnScreen: Int) -> PlayFeedbackEvent {
        var props = ctx.idProperties
        props["msOnScreen"] = .integer(Int64(max(0, min(msOnScreen, 86_400_000))))
        return PlayFeedbackEvent(name: "play_hide", bizType: ctx.nodeID == nil ? "topic" : "topic_node",
                                 bizID: int(ctx.nodeID ?? ctx.topicID), properties: props, idempotencyKey: nil)
    }

    /// `kind` is the verdict route code: answer / photo / checkin / arrive / sensor_result / puzzle_reveal / preference / other.
    /// `attempt`: one `occurrence()` per submission, shared by its 30s and 120s events.
    public static func verdictWait(_ ctx: PlayFeedbackContext, kind: String, waitedMs: Int, attempt: String = PlayFeedbackLoop.occurrence()) -> PlayFeedbackEvent {
        var props = ctx.idProperties
        props["kind"] = .string(String(kind.prefix(16))); props["waitedMs"] = .integer(Int64(waitedMs))
        let key = (ctx.runID != nil && ctx.nodeID != nil) ? ["vw", ctx.runID!, ctx.nodeID!, kind, attempt, String(waitedMs)].joined(separator: ":") : nil
        return PlayFeedbackEvent(name: "verdict_wait", bizType: "topic_node", bizID: int(ctx.nodeID), properties: props, idempotencyKey: key)
    }

    public static func verdictKind(path: String) -> String {
        let routes = ["answer", "photo", "checkin", "arrive", "sensor-result", "puzzle/reveal", "preference"]
        guard let hit = routes.first(where: { path.contains("/api/play/" + $0) }) else { return "other" }
        return String(hit.replacingOccurrences(of: "[^a-z]", with: "_", options: .regularExpression).prefix(16))
    }

    /// Code-only error count (no message text). `kind`: error / rejection / net_fail / dead_end / kit_fail.
    public static func clientError(_ ctx: PlayFeedbackContext, kind: String) -> PlayFeedbackEvent {
        var props = ctx.idProperties
        props["kind"] = .string(String(kind.prefix(24)))
        return PlayFeedbackEvent(name: "client_error", bizType: ctx.nodeID == nil ? "" : "topic_node", bizID: int(ctx.nodeID),
                                 properties: props, idempotencyKey: nil)
    }

    /// Left the route before finishing (the leave confirmation's "back to topic").
    public static func leave(_ ctx: PlayFeedbackContext) -> PlayFeedbackEvent? {
        guard let topicID = ctx.topicID else { return nil }
        var props: [String: PlayWireValue] = ["via": .string("leave")]
        if let nodeID = ctx.nodeID { props["nodeId"] = .string(nodeID) }
        if let chapterID = ctx.chapterID { props["chapterId"] = .string(chapterID) }
        return PlayFeedbackEvent(name: "node_abandon", bizType: "topic", bizID: int(topicID), properties: props, idempotencyKey: nil)
    }
}
