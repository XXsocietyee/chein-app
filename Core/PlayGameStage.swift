import Foundation

/// Story framing for a station game: 「第N站」, its chapter and the station's
/// lead line. Read only from the current route read; nothing is invented when a
/// field is missing, so a nil part simply is not shown.
public struct PlayGameStage: Equatable {
    public let ordinal: Int?
    public let stationName: String?
    public let chapterTitle: String?
    public let lead: String?

    public init(ordinal: Int?, stationName: String?, chapterTitle: String?, lead: String?) {
        self.ordinal = ordinal.flatMap { $0 > 0 ? $0 : nil }
        self.stationName = Self.clean(stationName)
        self.chapterTitle = Self.clean(chapterTitle)
        self.lead = Self.leadLine(lead)
    }

    /// True when there is anything worth drawing above the game.
    public var isEmpty: Bool { ordinal == nil && stationName == nil && chapterTitle == nil && lead == nil }

    /// MP `game-shell.js` `stationIndex`: the station number is the map place number — stations with
    /// coordinates counted in route order (`sortId` when every station carries one, otherwise server order),
    /// continuous across chapters. A station without coordinates gets no number (only its chapter is shown).
    public static func resolve(nodeID: Int, nodes: [PlayNode], chapters: [PlayChapter] = [], chapterTitle: String? = nil) -> PlayGameStage? {
        guard let node = nodes.first(where: { $0.id == nodeID }) else { return nil }
        let ordered: [PlayNode]
        if nodes.allSatisfy({ $0.sortID != nil }) {
            ordered = nodes.enumerated().sorted { lhs, rhs in
                let a = lhs.element.sortID ?? 0, b = rhs.element.sortID ?? 0
                return a == b ? lhs.offset < rhs.offset : a < b
            }.map(\.element)
        } else { ordered = nodes }
        let places = ordered.filter(Self.hasPlace)
        let ordinal = Self.hasPlace(node) ? places.firstIndex(where: { $0.id == nodeID }).map { $0 + 1 } : nil
        let chapter = clean(chapterTitle) ?? node.chapterID.flatMap { id in chapters.first { $0.id == id }?.name }
        return PlayGameStage(ordinal: ordinal, stationName: node.playerName, chapterTitle: chapter, lead: storyLead(node))
    }

    static func hasPlace(_ node: PlayNode) -> Bool {
        guard let lat = node.latitude, let lng = node.longitude else { return false }
        return lat != 0 && lng != 0
    }

    /// MP `NODE_DESC_FALLBACK`: the placeholder description is not this station's line.
    static let descriptionFallback = "走到这里，留意四周——故事就藏在细节里。"

    /// MP `storyLead`: hook → description (not the placeholder) → story, first sentence of the first one that is
    /// not the same as the station's title or question.
    static func storyLead(_ node: PlayNode) -> String? {
        let same = [node.gameTitle, node.playerName, node.question].compactMap { oneLine($0) }.filter { !$0.isEmpty }
        let description = node.playerDescription == descriptionFallback ? nil : node.playerDescription
        for candidate in [node.hookText, description, node.storyText] {
            guard let visible = PlayNode.isSeedLabel(candidate) ? nil : candidate,
                  let line = firstSentence(visible) else { continue }
            let bare = line.replacingOccurrences(of: "[。！？!?]$", with: "", options: .regularExpression)
            if !same.contains(line), !same.contains(bare) { return line }
        }
        return nil
    }

    static func oneLine(_ text: String?) -> String? {
        guard let text else { return nil }
        return text.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
    }

    /// MP `firstSentence`: one line, up to the first 。！？!? (kept); longer than 40 characters → 39 + 「…」.
    static func firstSentence(_ text: String?) -> String? {
        guard let line = oneLine(text), !line.isEmpty else { return nil }
        let sentence: String
        if let end = line.firstIndex(where: { "。！？!?".contains($0) }) { sentence = String(line[...end]) } else { sentence = line }
        return sentence.count <= 40 ? sentence : String(sentence.prefix(39)) + "…"
    }

    /// A lead is already one sentence; the stored value is only trimmed.
    static func leadLine(_ text: String?) -> String? { clean(text) }

    static func clean(_ text: String?) -> String? {
        guard let value = text?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }
}

/// What the story says once the server has answered. It mirrors the result block's
/// existing authority rules exactly; only the wording is chosen here.
/// Pass and fail stay on `CYPlayVerdict` / the existing result labels. This enum
/// only picks the story-voice key.
public enum PlayGameOutcome: String, Equatable {
    case passed, notPassed, recorded, noVerdict

    public static func resolve(_ projection: PlayKitScreenProjection) -> PlayGameOutcome? {
        if projection.kind == .photoCheck, projection.segment["degraded"].bool == true { return .noVerdict }
        if PlayKitNoRightAnswer.applies(kind: projection.kind, segment: projection.segment), projection.reportedPass != nil { return .recorded }
        if let passed = projection.reportedPass { return passed ? .passed : .notPassed }
        return projection.complete ? .recorded : nil
    }

    /// Localization key for the story-voice line.
    public var key: String { "playkit.story." + rawValue }

    /// A miss while the game is still open invites another try instead of closing the scene.
    public func key(open: Bool) -> String { self == .notPassed && open ? "playkit.story.tryAgain" : key }

    /// The continue-story action belongs to a finished game only: a terminal
    /// server state with nothing still in flight.
    public static func showsContinue(complete: Bool, pending: Bool, phase: String) -> Bool {
        complete && !pending && phase == "ready"
    }
}

/// A number with its unit right beside it: 「120 米」 / "120 m". Whole numbers drop
/// the decimal; others keep at most two places. No unit means the bare number.
public enum PlayGameNumber {
    public static func text(_ value: Double, unit: String?, locale: Locale = .current) -> String {
        guard value.isFinite else { return "—" }
        let number = value.formatted(.number.precision(.fractionLength(0...2)).locale(locale))
        guard let unit = unit?.trimmingCharacters(in: .whitespacesAndNewlines), !unit.isEmpty else { return number }
        return number + " " + unit
    }
}

/// Lines drawn between paired match items, by row index. Pairs that point at an
/// unknown row are skipped rather than drawn to a guessed place.
public struct PlayGameMatchLine: Equatable, Hashable {
    public let left: Int
    public let right: Int
    public init(left: Int, right: Int) { self.left = left; self.right = right }

    public static func lines(left: [String], right: [String], placement: [String: String]) -> [PlayGameMatchLine] {
        left.enumerated().compactMap { index, id in
            guard let target = placement[id], let column = right.firstIndex(of: target) else { return nil }
            return PlayGameMatchLine(left: index, right: column)
        }
    }
}

/// CG-01-P2-9 stage events. Names match the server allow-list. Properties carry
/// only codes (node id, kit, issue kind). No answers, typed text or photos.
/// The events go through the existing `AnalyticsEventClient`; this type does not queue or post.
/// PLAY-r11-3: on, as in the MP (这一站有问题 → `stage_issue_report`, toast 已记录;
/// pages/play/play-help.wxml:47, :68, utils/stage-events.js:36-50).
public enum PlayStageAnalyticsGate {
    public static var enabled: Bool { true }
}

public enum PlayStageEvent: String, Equatable, CaseIterable {
    case stageEnter = "stage_enter"
    case hintOpen = "hint_open"
    case stageSkip = "stage_skip"
    case stageIssueReport = "stage_issue_report"
    case materialView = "material_view"
}

/// `stage_issue_report` categories. The server rejects the event without one of these.
public enum PlayStageIssueKind: String, Equatable, CaseIterable {
    case altMaterial = "ALT_MATERIAL"
    case notFound = "NOT_FOUND"
    case unreadable = "UNREADABLE"
    case logicError = "LOGIC_ERROR"
    public var labelKey: String {
        switch self {
        case .altMaterial: return "playkit.issue.altMaterial"
        case .notFound: return "playkit.issue.notFound"
        case .unreadable: return "playkit.issue.unreadable"
        case .logicError: return "playkit.issue.logicError"
        }
    }
}

public enum PlayStageAnalytics {
    public static let pagePath = "/pages/play/index"
    public static let bizType = "topic_node"

    /// Codes only. `nodeId` is omitted when it is not a positive id.
    public static func properties(nodeID: Int?, kit: String?, issueKind: PlayStageIssueKind?) -> [String: PlayWireValue] {
        var fields: [String: PlayWireValue] = [:]
        if let nodeID, nodeID > 0 { fields["nodeId"] = .int(nodeID) }
        if let kit, !kit.isEmpty { fields["kit"] = .string(kit) }
        if let issueKind { fields["issueKind"] = .string(issueKind.rawValue) }
        return fields
    }

    /// False when the gate is off, the issue report has no category, or there is no client.
    /// These five names are on `AnalyticsEventClient.allowedEvents`. Any other name is still dropped.
    @MainActor
    @discardableResult
    public static func track(_ client: AnalyticsEventClient?, _ event: PlayStageEvent, nodeID: Int?, kit: String?,
                              issueKind: PlayStageIssueKind? = nil, gate: Bool = PlayStageAnalyticsGate.enabled) -> Bool {
        guard gate else { return false }
        if event == .stageIssueReport, issueKind == nil { return false }
        guard let client else { return false }
        let node = nodeID.flatMap { $0 > 0 ? $0 : nil }
        return client.track(event.rawValue, bizType: bizType, bizID: node, pagePath: pagePath,
                            properties: properties(nodeID: node, kit: kit, issueKind: issueKind))
    }
}
