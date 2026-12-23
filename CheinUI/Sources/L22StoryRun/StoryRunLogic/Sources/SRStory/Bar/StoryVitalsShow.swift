import Foundation
import SRCore
import SRSkins

public extension StatKind {
    var most: Int { RunRules.caps[self] }
    func name(english: Bool) -> String {
        switch self {
        case .hp: english ? "life" : "生命"
        case .sta: english ? "stamina" : "体力"
        case .luck: english ? "luck" : "幸运"
        }
    }
}

/// 一个数从几变到几。只比较服务器给的前后两份，不推算原因。
public struct StoryVitalChange: Equatable, Sendable {
    /// 变化的样子：少了一些、少到没了、多了一些、从没有到有。
    public enum Manner: Equatable, Sendable { case lost, emptied, gained, refilled }

    public var vital: StatKind, from: Int, to: Int
    public init(vital: StatKind, from: Int, to: Int) { self.vital = vital; self.from = from; self.to = to }

    public var delta: Int { to - from }
    public var manner: Manner { delta < 0 ? (to == 0 ? .emptied : .lost) : (from == 0 ? .refilled : .gained) }
    /// 「+2」「−1」，用真正的减号。
    public var label: String { delta > 0 ? "+\(delta)" : "\u{2212}\(-delta)" }

    /// 三个数第一次出现、或者整个收走，都不算变化。
    public static func between(_ old: RunStats?, _ new: RunStats?) -> [StoryVitalChange] {
        guard let old, let new else { return [] }
        return StatKind.allCases.compactMap {
            let change = StoryVitalChange(vital: $0, from: old[$0], to: new[$0])
            return change.delta == 0 ? nil : change
        }
    }
}

/// 正在给玩家看的「变了多少」。前一个还没收，同一个数又变，就合成一个；加减抵消了就收起来。
public struct StoryVitalsFlash: Equatable, Sendable {
    public struct Shown: Equatable, Sendable { public var change: StoryVitalChange, serial: Int }

    /// 停留的时间。减弱动态时没有进出场，多留一会儿。
    /// 网页的 statF：1.05 秒，边走边淡掉。
    public static func hold(still: Bool) -> Double { still ? 2.4 : 1.05 }

    private var shown: [StatKind: Shown] = [:]
    private var last = 0
    public init() {}

    public subscript(_ vital: StatKind) -> Shown? { shown[vital] }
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
    public mutating func expire(_ vital: StatKind, serial: Int) {
        if shown[vital]?.serial == serial { shown[vital] = nil }
    }
}

public enum StoryVitalsSpeech {
    /// 「生命 3，体力 8，幸运 2」
    public static func whole(_ vitals: RunStats, english: Bool) -> String {
        let text = StatKind.allCases.map { "\($0.name(english: english)) \(vitals[$0])" }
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

/// 三个数的颜色和提醒。幸运一颗比一颗暖，满 5 颗才是金色；四套主题各有各的金。
/// 幸运的五档在公用外观的 `glow.lucky`；其余照网页的 .stats__c。
public enum StoryVitalsTint {
    public static let life = RGBA(0xFF453A), sta = RGBA(0xFFD60A), up = RGBA(0x34C759), down = RGBA(0xFF453A)

    public static func gold(_ skin: Skin) -> RGBA { skin.glow.lucky[RunRules.caps.luck - 1] }
    public static func isGold(_ luck: Int) -> Bool { luck >= RunRules.caps.luck }

    /// 只剩一颗心：一直提醒，直到不是一颗。
    public static func lastHeart(_ vitals: RunStats) -> Bool { vitals.hp == 1 }

    /// 数字变红：剩下不到四分之一（网页的 .low）。三样都一样。
    public static func low(_ vital: StatKind, _ vitals: RunStats) -> Bool {
        share(vital, vitals) <= 0.25
    }

    public static func share(_ vital: StatKind, _ vitals: RunStats) -> Double {
        min(1, max(0, Double(vitals[vital]) / Double(vital.most)))
    }

    /// 心跳：一轮里每一拍的大小和用时，照网页 flb 的 1.05 秒。
    public static let heartbeat: [(scale: Double, seconds: Double)] = [
        (1.42, 0.126), (1.04, 0.126), (1.26, 0.063), (1, 0.105), (1, 0.63),
    ]
}

/// 变的那一个怎么动（网页 paintStats 的弹簧和 statF）。
public enum StoryVitalMove {
    /// 一下子胀大或缩小，再弹回来：刚度 260、阻尼 10。
    public static let stiffness = 260.0, damping = 10.0, settle = 1.0
    public static func kick(up: Bool) -> (x: Double, y: Double) { up ? (1.18, 1.18) : (0.86, 0.9) }

    /// 「+1」「−1」往上飘：前两成现出来，剩下的淡掉。`rise` 是字高的几倍，往上为正。
    public static func float(_ progress: Double) -> (rise: Double, opacity: Double) {
        let p = min(1, max(0, progress)), ease = StoryFrontCurve(0, 0, 0.58, 1)
        // 不透明度每两格各走一遍曲线；位置只有头尾两格，整段一遍。
        return (1.5 * ease.at(p), p < 0.2 ? ease.at(p / 0.2) : 1 - ease.at((p - 0.2) / 0.8))
    }
}
