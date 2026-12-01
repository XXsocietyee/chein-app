import Foundation

/// Source: play_check.dart. Optional server numbers never become invented zero readings.
public struct JourneyCheckMod: Equatable {
    public let label: String; public let value: Int?; public let active: Bool
    init(_ raw: PlayWireValue) {
        label = raw["label"].text ?? ""; value = raw["value"].tolerantInteger
        active = raw["held"].journeyBool == true || raw["applied"].journeyBool == true
    }
}
extension PlayWireValue {
    var journeyBool: Bool? { bool ?? text.flatMap { $0 == "true" ? true : ($0 == "false" ? false : nil) } }
    var journeyDouble: Double? { double ?? text.flatMap(Double.init) }
}
public struct JourneyCheckProblem: Equatable {
    public let checkID: String; public let skill: String; public let tier: String
    public let mods: [JourneyCheckMod]; public let advantage: Bool; public let disadvantage: Bool
    public init?(encounter: PlayWireValue) {
        let raw = encounter["check"]
        let id = (raw["checkId"].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard encounter["allowedActions"].array?.contains(.string("check")) == true, !id.isEmpty else { return nil }
        checkID = id; skill = raw["skill"].text ?? ""; tier = raw["tier"].text ?? ""
        mods = (raw["mods"].array ?? []).filter { $0.object != nil }.map(JourneyCheckMod.init)
        advantage = raw["advantage"].journeyBool == true; disadvantage = raw["disadvantage"].journeyBool == true
    }
}
/// One line of MP `checkReceiptView.breakdownRows` (骰子 / 属性 / 条件修正 / 魔鬼交易 / 动量 / 一项隐藏的加成).
/// Only server-published values; nothing is derived back from the total.
public struct JourneyCheckBreakdownRow: Equatable {
    public enum Label: Equatable { case die, skill(String?), hiddenBonus, situational, mod(String), bargain, momentum }
    public let label: Label
    /// Signed for modifiers (+2 / -1), plain for the die; empty for the hidden bonus (MP 已计入).
    public let value: String
}
public struct JourneyCheckReceipt: Equatable {
    public let tier: String; public let dc: Int?; public let dice: [Int]; public let kept: Int?; public let total: Int?
    public let success: Bool?; public let nat: String; public let rerolled: Bool; public let settled: Bool
    public let text: String; public let failCostLabel: String; public let hp: Int?; public let luck: Int?
    public let exhausted: Bool; public let mods: [JourneyCheckMod]
    /// MP `detailsHidden`: a hidden / redacted receipt shows 检定明细已隐藏 and no numbers, mods or die.
    public let detailsHidden: Bool
    public let breakdownRows: [JourneyCheckBreakdownRow]
    public init(_ raw: PlayWireValue) throws {
        guard raw.object != nil, let settled = raw["settled"].journeyBool,
              let rerolled = raw["rerolled"].journeyBool else { throw PlayExperienceError.malformed }
        self.settled = settled; self.rerolled = rerolled
        let b = raw["breakdown"]
        func flagged(_ v: PlayWireValue) -> Bool { v["hidden"].bool == true || v["redacted"].bool == true }
        let hidden = raw["detailsHidden"].bool == true || flagged(raw)
            || (b.object != nil && (flagged(b) || flagged(b["skill"]) || flagged(b["situational"])))
        detailsHidden = hidden
        tier = raw["tier"].text ?? ""
        success = raw["success"].journeyBool
        // A premature server field must not leak settlement narrative before settlement.
        text = settled ? (raw["text"].text ?? "") : ""
        failCostLabel = settled ? (raw["failCostLabel"].text ?? "") : ""
        hp = raw["hp"].tolerantInteger; luck = raw["luck"].tolerantInteger
        exhausted = raw["exhausted"].journeyBool == true
        if hidden {
            dc = nil; dice = []; kept = nil; total = nil; nat = ""; mods = []; breakdownRows = []
            return
        }
        dc = raw["dc"].tolerantInteger
        dice = (raw["dice"].array ?? []).compactMap(\.tolerantInteger)
        kept = raw["kept"].tolerantInteger; total = raw["total"].tolerantInteger
        nat = raw["nat"].text ?? ""
        mods = (raw["mods"].array ?? []).filter { $0.object != nil }.map(JourneyCheckMod.init)
        breakdownRows = Self.rows(b, mods: raw["mods"])
    }
    static func number(_ value: Double) -> String {
        value.rounded() == value && abs(value) < 1e15 ? String(Int(value)) : String(value)
    }
    static func signed(_ value: Double) -> String { (value > 0 ? "+" : "") + number(value) }
    /// MP order: 骰子 → 属性 → 条件修正 (named mods only when they add up to the applied value) → 魔鬼交易 → 动量.
    static func rows(_ b: PlayWireValue, mods: PlayWireValue) -> [JourneyCheckBreakdownRow] {
        guard b.object != nil else { return [] }
        var rows: [JourneyCheckBreakdownRow] = []
        if let die = b["die"].double { rows.append(.init(label: .die, value: number(die))) }
        let skill = b["skill"]
        if skill["hidden"].bool == true || skill["redacted"].bool == true {
            rows.append(.init(label: .hiddenBonus, value: ""))
        } else if let value = skill["value"].double {
            let label = skill["label"].text.flatMap { $0.isEmpty ? nil : $0 }
            rows.append(.init(label: .skill(label), value: signed(value)))
        }
        let situational = b["situational"]
        if situational["hidden"].bool != true, situational["redacted"].bool != true,
           let applied = situational["applied"].double, applied != 0 {
            let held: [(String, Double)] = (mods.array ?? []).compactMap { mod in
                guard mod["applied"].journeyBool == true, let label = mod["label"].text, !label.isEmpty,
                      let value = mod["value"].double ?? mod["value"].text.flatMap(Double.init), value != 0 else { return nil }
                return (label, value)
            }
            if !held.isEmpty, held.reduce(0, { $0 + $1.1 }) == applied {
                rows += held.map { .init(label: .mod($0.0), value: signed($0.1)) }
            } else {
                rows.append(.init(label: .situational, value: signed(applied)))
            }
        }
        if let bargain = b["bargain"].double, bargain != 0 { rows.append(.init(label: .bargain, value: signed(bargain))) }
        if let momentum = b["momentum"].double, momentum != 0 { rows.append(.init(label: .momentum, value: signed(momentum))) }
        return rows
    }
    public var canReroll: Bool { !settled && !rerolled && (luck ?? 0) > 0 }
}
public enum JourneyCheckAction: String, CaseIterable { case roll, reroll, settle }
public struct JourneyCheckReview: Equatable, Identifiable {
    public let id: UUID; public let session: PlayExperienceSession; public let topicID: Int; public let nodeID: Int
    public let checkID: String; public let action: JourneyCheckAction; public let receipt: JourneyCheckReceipt?
    init(session: PlayExperienceSession, topicID: Int, nodeID: Int, checkID: String, action: JourneyCheckAction, receipt: JourneyCheckReceipt?) {
        id = UUID(); self.session = session; self.topicID = topicID; self.nodeID = nodeID
        self.checkID = checkID; self.action = action; self.receipt = receipt
    }
}
public struct JourneyEgg: Equatable, Identifiable, Decodable {
    public let id: Int; public let latitude: Double; public let longitude: Double; public let radius: Double; public let text: String
    public init?(raw: PlayWireValue) {
        guard let id = raw["id"].tolerantInteger, id > 0,
              let lat = raw["lat"].journeyDouble, let lng = raw["lng"].journeyDouble,
              lat.isFinite, lng.isFinite, abs(lat) <= 90, abs(lng) <= 180, lat != 0, lng != 0,
              let text = raw["text"].text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        let radius = raw["radius"].journeyDouble ?? 120
        guard radius.isFinite else { return nil }
        self.id = id; latitude = lat; longitude = lng; self.radius = min(1000, max(1, radius)); self.text = text
    }
    public init(from decoder: Decoder) throws {
        guard let value = Self(raw: try PlayWireValue(from: decoder)) else { throw APIError.malformedResponse }; self = value
    }
    public static func project(_ raw: PlayWireValue) -> [Self] {
        var ids: Set<Int> = []
        return (raw.array ?? []).compactMap(Self.init(raw:)).filter { ids.insert($0.id).inserted }
    }
}
