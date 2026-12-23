import Foundation

public enum StoryVital: String, CaseIterable, Sendable {
    case hp, stamina, luck

    public var most: Int {
        switch self {
        case .hp: StoryVitals.maxHP
        case .stamina: StoryVitals.maxStamina
        case .luck: StoryVitals.maxLuck
        }
    }

    public func value(in vitals: StoryVitals) -> Int {
        switch self {
        case .hp: vitals.hp
        case .stamina: vitals.stamina
        case .luck: vitals.luck
        }
    }

    public func name(english: Bool) -> String {
        switch self {
        case .hp: english ? "life" : "生命"
        case .stamina: english ? "stamina" : "体力"
        case .luck: english ? "luck" : "幸运"
        }
    }
}

/// 一个数从几变到几。只比较服务器给的前后两份，不推算原因。
public struct StoryVitalChange: Equatable, Sendable {
    /// 变化的样子：少了一些、少到没了、多了一些、从没有到有。
    public enum Manner: Equatable, Sendable { case lost, emptied, gained, refilled }

    public var vital: StoryVital, from: Int, to: Int
    public init(vital: StoryVital, from: Int, to: Int) { self.vital = vital; self.from = from; self.to = to }

    public var delta: Int { to - from }
    public var manner: Manner { delta < 0 ? (to == 0 ? .emptied : .lost) : (from == 0 ? .refilled : .gained) }
    /// 「+2」「−1」，用真正的减号。
    public var label: String { delta > 0 ? "+\(delta)" : "\u{2212}\(-delta)" }

    /// 三个数第一次出现、或者整个收走，都不算变化。
    public static func between(_ old: StoryVitals?, _ new: StoryVitals?) -> [StoryVitalChange] {
        guard let old, let new else { return [] }
        return StoryVital.allCases.compactMap {
            let change = StoryVitalChange(vital: $0, from: $0.value(in: old), to: $0.value(in: new))
            return change.delta == 0 ? nil : change
        }
    }
}

/// 正在给玩家看的「变了多少」。前一个还没收，同一个数又变，就合成一个；加减抵消了就收起来。
public struct StoryVitalsFlash: Equatable, Sendable {
    public struct Shown: Equatable, Sendable { public var change: StoryVitalChange, serial: Int }

    /// 停留的时间。减弱动态时没有进出场，多留一会儿。
    public static func hold(still: Bool) -> Double { still ? 2.4 : 1.6 }

    private var shown: [StoryVital: Shown] = [:]
    private var last = 0
    public init() {}

    public subscript(_ vital: StoryVital) -> Shown? { shown[vital] }
    public var isEmpty: Bool { shown.isEmpty }

    public mutating func take(_ changes: [StoryVitalChange]) {
        for change in changes {
            last += 1
            let from = shown[change.vital]?.change.from ?? change.from
            let merged = StoryVitalChange(vital: change.vital, from: from, to: change.to)
            shown[change.vital] = merged.delta == 0 ? nil : Shown(change: merged, serial: last)
        }
    }

    /// 到点收起；期间又变过的（序号对不上）不收。
    public mutating func expire(_ vital: StoryVital, serial: Int) {
        if shown[vital]?.serial == serial { shown[vital] = nil }
    }
}

public enum StoryVitalsSpeech {
    /// 「生命 3，体力 8，幸运 2」
    public static func whole(_ vitals: StoryVitals, english: Bool) -> String {
        let text = StoryVital.allCases.map { "\($0.name(english: english)) \($0.value(in: vitals))" }
        guard english else { return text.joined(separator: "，") }
        let line = text.joined(separator: ", ")
        return line.prefix(1).uppercased() + line.dropFirst()
    }

    /// 「生命减 1，剩 2；幸运加 1，共 3」
    public static func changes(_ changes: [StoryVitalChange], english: Bool) -> String {
        changes.map { change in
            let name = change.vital.name(english: english), n = abs(change.delta)
            if english { return change.delta < 0 ? "\(name) down \(n), \(change.to) left" : "\(name) up \(n), now \(change.to)" }
            return change.delta < 0 ? "\(name)减 \(n)，剩 \(change.to)" : "\(name)加 \(n)，共 \(change.to)"
        }.joined(separator: english ? "; " : "；")
    }
}

/// 三个数的颜色（0xRRGGBB）和提醒。幸运一颗比一颗暖，满 5 颗才是金色；四套主题各有各的金。
/// 色值照网页 skin.js 的 LUCK、run.css 的 .k-hp / .k-sta。
public enum StoryVitalsTint {
    public static let life = 0xFF453A, stamina = 0xE8A800, up = 0x34C759, down = 0xFF453A

    private static func ramp(_ look: StoryLook) -> [Int] {
        switch look {
        case .stardust: [0xB98A7C, 0xD28D6C, 0xEA9358, 0xFF9C4A, 0xFFD257]
        case .paper: [0xB0826A, 0xC9835A, 0xE0854A, 0xF58C42, 0xF0BD4A]
        case .survival: [0xB27F6C, 0xCF7F58, 0xEA8044, 0xFF8636, 0xFFBE32]
        case .cyber: [0xB88492, 0xD8867E, 0xF28A66, 0xFF9552, 0xFFC926]
        }
    }

    public static func gold(_ look: StoryLook) -> Int { ramp(look)[4] }
    public static func isGold(_ luck: Int) -> Bool { luck >= StoryVitals.maxLuck }

    /// nil：一颗都没有，只画空心。
    public static func luck(_ count: Int, look: StoryLook) -> Int? {
        count <= 0 ? nil : ramp(look)[min(count, StoryVitals.maxLuck) - 1]
    }

    /// 只剩一颗心：一直提醒，直到不是一颗。
    public static func lastHeart(_ vitals: StoryVitals) -> Bool { vitals.hp == 1 }

    /// 数字变红：剩下不到四分之一（网页的 .low），或只剩一颗心。幸运少是常事，不报警。
    public static func low(_ vital: StoryVital, _ vitals: StoryVitals) -> Bool {
        switch vital {
        case .hp: vitals.hp <= 1
        case .stamina: Double(vitals.stamina) / Double(StoryVitals.maxStamina) <= 0.25
        case .luck: false
        }
    }

    public static func share(_ vital: StoryVital, _ vitals: StoryVitals) -> Double {
        min(1, max(0, Double(vital.value(in: vitals)) / Double(vital.most)))
    }

    /// 心跳：一轮里每一拍的大小和用时，照网页 flb 的 1.05 秒。
    public static let heartbeat: [(scale: Double, seconds: Double)] = [
        (1.42, 0.126), (1.04, 0.126), (1.26, 0.063), (1, 0.105), (1, 0.63),
    ]
}
