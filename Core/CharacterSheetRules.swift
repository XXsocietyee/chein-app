import Foundation

// MARK: - Character Sheet & RPG Status Rules (Ported from subpackageMember/character/index.js & utils/user-character.js)

public struct CharacterAttributeLevel: Equatable, Sendable {
    public let at: Int
    public let label: String

    public init(at: Int, label: String) {
        self.at = at
        self.label = label
    }
}

extension CharacterAttributeLevel {
    /// Mirrors `utils/user-character.js` `attribute()`: only `rules.levels` rows with an integer `at`
    /// and a non-empty text `label` are kept. Anything else is ignored; raw rules never reach the UI.
    static func read(rules: PlayWireValue) -> [CharacterAttributeLevel] {
        guard let rows = rules["levels"].array else { return [] }
        var result: [CharacterAttributeLevel] = []
        for row in rows {
            guard let at = row["at"].integer,
                  let raw = row["label"].text else { continue }
            let label = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if label.isEmpty { continue }
            result.append(CharacterAttributeLevel(at: at, label: label))
        }
        return result
    }
}

public struct CharacterStarPip: Equatable, Identifiable, Sendable {
    public var id: Int { index }
    public let index: Int
    public let filled: Bool

    public init(index: Int, filled: Bool) {
        self.index = index
        self.filled = filled
    }
}

extension CharacterCardAttribute {
    public init(
        stateKey: String,
        label: String,
        value: Int,
        min: Int,
        max: Int,
        displayType: String,
        persistScope: String,
        levels: [CharacterAttributeLevel]
    ) {
        self.init(
            stateKey: stateKey,
            label: label,
            value: value,
            min: min,
            max: max,
            displayType: displayType,
            persistScope: persistScope
        )
    }

    public func levelLabel(levels: [CharacterAttributeLevel] = []) -> String {
        let sorted = levels.filter { !$0.label.isEmpty }.sorted { $0.at < $1.at }
        var matched = ""
        for level in sorted where value >= level.at {
            matched = level.label
        }
        return matched
    }

    public var scopeText: String {
        switch persistScope {
        case "topic": return W8Text.t("同主题跨局保留", "Kept across runs of this theme")
        case "run": return W8Text.t("每局重置", "Reset every run")
        default: return W8Text.t("保留范围未记录", "Retention not recorded")
        }
    }

    public var rangeText: String {
        W8Text.t("范围 \(min)–\(max)", "Range \(min)–\(max)")
    }

    public var percent: Int {
        guard max > min else { return 0 }
        let raw = Double(value - min) / Double(max - min) * 100.0
        return Swift.max(0, Swift.min(100, Int(raw.rounded())))
    }

    public var stars: [CharacterStarPip] {
        guard displayType == "stars", min == 0, max > 0, max <= 10 else { return [] }
        return (0..<max).map { idx in
            CharacterStarPip(index: idx, filled: idx < value)
        }
    }
}

public struct CharacterRpgMomentum: Equatable, Sendable {
    public let value: Int
    public let max: Int
    public let percent: Int

    public init(value: Int, max: Int) {
        let clampedMax = Swift.max(1, max)
        let clampedVal = Swift.max(0, Swift.min(clampedMax, value))
        self.value = clampedVal
        self.max = clampedMax
        self.percent = Int((Double(clampedVal) / Double(clampedMax) * 100.0).rounded())
    }
}

public struct CharacterRpgClock: Equatable, Identifiable, Sendable {
    public var id: String { key }
    public let key: String
    public let label: String
    public let value: Int
    public let segments: Int
    public let percent: Int

    public init(key: String, label: String, value: Int, segments: Int) {
        let seg = Swift.max(1, segments)
        let val = Swift.max(0, Swift.min(seg, value))
        self.key = key
        self.label = label
        self.value = val
        self.segments = seg
        self.percent = Int((Double(val) / Double(seg) * 100.0).rounded())
    }
}

public struct CharacterRpgTrait: Equatable, Identifiable, Sendable {
    public var id: String { "\(tag):\(key)" }
    public let key: String
    public let label: String
    public let desc: String
    public let tag: String

    public init(key: String, label: String, desc: String, tag: String) {
        self.key = key
        self.label = label
        self.desc = desc
        self.tag = tag
    }
}

public struct CharacterRpgSheet: Equatable, Sendable {
    public let momentum: CharacterRpgMomentum?
    public let clocks: [CharacterRpgClock]
    public let facets: [CharacterRpgTrait]
    public let aspects: [CharacterRpgTrait]

    public init(
        momentum: CharacterRpgMomentum?,
        clocks: [CharacterRpgClock],
        facets: [CharacterRpgTrait],
        aspects: [CharacterRpgTrait]
    ) {
        self.momentum = momentum
        self.clocks = clocks
        self.facets = facets
        self.aspects = aspects
    }

    public static func read(_ raw: PlayWireValue) -> CharacterRpgSheet? {
        guard raw.object != nil, raw["enabled"].bool == true else { return nil }
        let momentum: CharacterRpgMomentum?
        // user-character.js rpgView: momentum is { value, max }. The integer momentum/momentumMax pair stays for older payloads.
        if let value = raw["momentum"]["value"].integer, let max = raw["momentum"]["max"].integer,
           value >= 0, max >= value {
            momentum = CharacterRpgMomentum(value: value, max: max)
        } else if let mVal = raw["momentum"].integer, let mMax = raw["momentumMax"].integer, mMax > 0 {
            momentum = CharacterRpgMomentum(value: mVal, max: mMax)
        } else {
            momentum = nil
        }
        let clocks: [CharacterRpgClock] = (raw["clocks"].array ?? []).compactMap { c in
            guard c.object != nil, !Self.hidden(c),
                  let key = Self.visibleLabel(c["var"]),
                  let val = c["value"].integer,
                  let seg = c["segments"].integer, seg > 0, val >= 0, val <= seg,
                  let label = Self.visibleLabel(c["label"]) else { return nil }
            return CharacterRpgClock(key: key, label: label, value: val, segments: seg)
        }
        let facets: [CharacterRpgTrait] = (raw["facets"].array ?? []).enumerated().compactMap { _, f in
            guard f.object != nil, !Self.hidden(f),
                  let key = Self.visibleLabel(f["key"]),
                  let label = Self.visibleLabel(f["label"]) else { return nil }
            let desc = f["desc"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return CharacterRpgTrait(key: key, label: label, desc: desc, tag: W8Text.t("侧面", "Aspect"))
        }
        let aspects: [CharacterRpgTrait] = (raw["aspects"].array ?? []).enumerated().compactMap { _, a in
            guard a.object != nil, !Self.hidden(a),
                  let key = Self.visibleLabel(a["key"]),
                  let label = Self.visibleLabel(a["label"]) else { return nil }
            let desc = a["desc"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return CharacterRpgTrait(key: key, label: label, desc: desc, tag: W8Text.t("本局特质", "Run trait"))
        }
        if momentum == nil && clocks.isEmpty && facets.isEmpty && aspects.isEmpty {
            return nil
        }
        return CharacterRpgSheet(momentum: momentum, clocks: clocks, facets: facets, aspects: aspects)
    }

    /// user-character.js drops `visible: false` and `hidden: true` before the page sees a row.
    private static func hidden(_ raw: PlayWireValue) -> Bool {
        raw["visible"].bool == false || raw["hidden"].bool == true
    }

    /// A blank label is not a name. The state key is never painted in its place.
    private static func visibleLabel(_ raw: PlayWireValue) -> String? {
        guard let label = raw.text?.trimmingCharacters(in: .whitespacesAndNewlines), !label.isEmpty else { return nil }
        return label
    }
}

extension CharacterCard {
    public var heading: String {
        created ? W8Text.t("本人角色卡", "My character card") : W8Text.t("角色模板", "Character template")
    }

    public var statusText: String {
        if created {
            return running ? W8Text.t("本局进行中", "Run in progress") : W8Text.t("已建立", "Created")
        }
        return W8Text.t("尚未建卡", "Card not created yet")
    }

    /// `user-character.js` `projectCard` definitionNote. These are the only notes the card paints.
    public func definitionNote(for definitionSource: String? = nil) -> String {
        switch definitionSource {
        case "SESSION_SNAPSHOT_PARTIAL":
            return W8Text.t("本局属性使用开始时的配置；部分展示信息未记录", "This run uses the configuration from the start; some display details were not recorded.")
        case "SESSION_SNAPSHOT_V1":
            return W8Text.t("属性定义已随本局冻结", "Attribute definitions are frozen with this run.")
        case "LEGACY_LIVE":
            return W8Text.t("旧局未保存完整配置，当前展示可能随主题更新", "This older run did not save a complete configuration; what is shown may change with the theme.")
        default:
            return created
                ? W8Text.t("属性以当前已保存的记录为准", "Attributes follow the saved record.")
                : W8Text.t("以下为角色模板的初始属性，尚未创建角色", "These are the template's starting attributes. No character has been created.")
        }
    }
}

/// Ported from `utils/user-character.js` for character sheet & topic relation checks.
public enum CharacterSheetPresenter {
    public struct FailureView: Equatable, Sendable {
        public let state: String
        public let error: String
        public let canRetry: Bool
    }

    public static func exactId(_ value: String?) -> String {
        let text = (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.range(of: "^[1-9]\\d*$", options: .regularExpression) != nil else { return "" }
        return text
    }

    public static func exactId(_ value: Int?) -> String {
        guard let value, value > 0 else { return "" }
        return String(value)
    }

    public static func registrationTopic(_ item: PlayWireValue) -> (topicId: String, activityId: String)? {
        guard item.object != nil else { return nil }
        let topicId = exactId(item["topicId"].text ?? item["topicId"].integer.map(String.init))
            .isEmpty ? exactId(item["ownerType"].integer == 1 ? (item["ownerId"].text ?? item["ownerId"].integer.map(String.init)) : nil)
            : exactId(item["topicId"].text ?? item["topicId"].integer.map(String.init))
        guard !topicId.isEmpty else { return nil }
        let actRaw = item["activityId"].text ?? item["activityId"].integer.map(String.init)
        let ownerActRaw = item["ownerType"].integer == 0 ? (item["ownerId"].text ?? item["ownerId"].integer.map(String.init)) : nil
        let activityId = !exactId(actRaw).isEmpty ? exactId(actRaw) : exactId(ownerActRaw)
        return (topicId: topicId, activityId: activityId)
    }

    public static func hasTopicRelation(rows: [PlayWireValue], topicID: String) -> Bool {
        let target = exactId(topicID)
        guard !target.isEmpty else { return false }
        return rows.contains { registrationTopic($0)?.topicId == target }
    }

    public static func failure(code: Int?, message: String?) -> FailureView {
        if code == 401 {
            return FailureView(state: "unauthorized", error: W8Text.t("请先登录后查看角色卡", "Sign in to view the character card"), canRetry: false)
        }
        let msg = (message ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if code == 403 || msg.contains("无权") {
            return FailureView(state: "forbidden", error: msg.isEmpty ? W8Text.t("无权查看该角色卡", "You do not have access to this character card") : msg, canRetry: false)
        }
        return FailureView(state: "error", error: msg.isEmpty ? W8Text.t("角色卡加载失败，请稍后重试", "Could not load the character card. Try again later.") : msg, canRetry: true)
    }
}
