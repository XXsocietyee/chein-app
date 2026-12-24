import Foundation
import SRCore
import SRSkins

// 圆形句号铺满整屏、自己画题面和回应。外壳在它上面只剩「提示」「再交一次」和冷却那条线，颜色跟着它的底走。

/// 故事页的返回按钮和状态栏跟着换的颜色。nil 就是换回主题自己的。
public struct QZBarColors: Equatable, Sendable {
    public var ground: RGBA, ink: RGBA
    public init(ground: RGBA, ink: RGBA) { self.ground = ground; self.ink = ink }
    public init(_ page: QZChoiceDotPage) { self.init(ground: page.ground, ink: page.ink) }

    public var lightness: Double { ground.r * 0.3 + ground.g * 0.59 + ground.b * 0.11 }
    /// 状态栏的字要不要和主题原来的反过来（原型 tint() 里的 cd-inv）。不深不浅的底不反。
    public func flipsStatusBar(_ skin: Skin) -> Bool {
        let l = lightness, isPale = l > 0.62
        return isPale == !skin.isLight && (isPale || l < 0.4)
    }
}

/// 什么时候换成哪一张底的颜色。照 7-dot.js 的 step() 和 tint()。
/// 题的画面不报时间，只能听它的震动：胀破是 `.right`，缩回句号是 `.drop`。
public struct QZShellTint: Equatable, Sendable {
    public struct Later: Equatable, Sendable { public var after: Double, page: Int; fileprivate var turn: Int }
    /// 句号胀到快盖住屏幕；胀破以后海报盖住大半。
    public static let enterAt = 0.9, burstAt = 0.3
    /// 第几张底：0 是能玩的那一屏，1 是胀破以后的海报，nil 是主题自己的颜色。
    public private(set) var page: Int?
    private var turn = 0
    public init() {}

    /// 打开。没有开场（减弱动态、找回来的那一份）就马上换。
    public mutating func opened(skips: Bool) -> Later? {
        turn += 1
        if skips { page = 0; return nil }
        return Later(after: QZShellTint.enterAt, page: 0, turn: turn)
    }
    public mutating func heard(_ event: QZEvent) -> Later? {
        switch event {
        case .feel(.right):
            turn += 1
            return Later(after: QZShellTint.burstAt, page: 1, turn: turn)
        case .feel(.drop), .settled:
            turn += 1; page = nil
            return nil
        default: return nil
        }
    }
    /// 到点了。中间又有别的事，就不算。
    public mutating func due(_ later: Later) { if later.turn == turn { page = later.page } }
}

public extension QZShell {
    /// 整屏归题的画面管：题面、回应、提示的字都由它画，外壳不再画一遍。
    static func isCovered(_ question: QZQuestion, _ look: Look) -> Bool { question.body.kind == .choice && question.table == nil && look.choiceStyle == .dot }
    /// 找回来的那一份，题的画面自己摆得回去，外壳不用拿成品顶着。
    static func putsBack(_ kind: QZKind) -> Bool { kind == .choice }

    /// 题的画面多久还没准备好，就告诉主机换现有的画面。
    static let readyLimit = 3.0

    /// 这份题面，这个画面收不收得下。收不下就别打开，用现有的画面。
    static func canStart(_ question: QZQuestion, look: Look) -> Bool {
        func sound(_ items: [QZItem], _ count: ClosedRange<Int>) -> Bool {
            count.contains(items.count) && !items.contains { $0.id.isEmpty } && Set(items.map(\.id)).count == items.count
        }
        switch question.body {
        case let .choice(items) where question.table != nil: return sound(items, 2...Int.max)
        case let .choice(items):
            // 竹简六句是材料画得下的上限，圆围成一圈也最多六个
            return sound(items, 1...QZKit.most.choice) && items.allSatisfy { !$0.text.isEmpty }
        case let .image(items): return sound(items, 1...QZKit.most.image)
        case let .spell(slots, pool):
            let open = slots.filter(\.isFillable)
            return !open.isEmpty && pool.count >= open.count && Set(slots.map(\.index)).count == slots.count
        case let .order(items, _): return sound(items, 2...QZKit.most.order)
        case let .match(left, right):
            return sound(left, 1...QZKit.most.match) && sound(right, 1...QZKit.most.match) && right.count >= left.count
        case let .sorting(bins, items): return sound(bins, 2...Int.max) && sound(items, 1...Int.max)
        case let .story(step): return !step.terminal && sound(step.options, 1...Int.max)
        }
    }
}

public extension QZShellLayout {
    /// 句号的题面从 `questionTop - 10` 开始往下铺满，上面只有「提示」那一行空着：「再交一次」放这一行的右边，冷却的线放两行中间。
    var coverRetryY: Double { hintY }
    var coverLineY: Double { questionTop - 18 }
}

// MARK: - 找回来的那一份，摆回选择题的画面

public extension QZChoiceDotDesk {
    /// 上次选的是第 `i` 个：跳过开场，直接胀着等。回执已经是错的，就从这里瘪下去。
    /// 不再交一遍：外壳手里已经有同一份。
    mutating func pickUp(_ i: Int, phase: QZSession.Phase, refusals: Int) -> [QZEvent] {
        guard phase.waitsForPick, pending == nil else { return sync(phase: phase, refusals: refusals) }
        for _ in 0..<60 { if ring.stage != .enter { break }; _ = tick(0.1) }
        guard !choose(i, phase: .playing).isEmpty else { return sync(phase: phase, refusals: refusals) }
        _ = sync(phase: .sending, refusals: refusals)
        for _ in 0..<60 { _ = tick(0.02) }
        return sync(phase: phase, refusals: refusals)
    }
}

public extension QZChoiceBambooStack {
    /// 上次选的是第 `i` 句：直接压到只剩它，绷着等。回执已经是错的，就从这里塌。摆得回去才返回 true。
    @discardableResult mutating func pickUp(_ i: Int, phase: QZSession.Phase) -> Bool {
        guard phase.waitsForPick, canTouch, slats.indices.contains(i) else { return false }
        choose(i)
        guard chosen == i else { return false }
        for _ in 0..<120 { if stage != .fall { break }; step(1.0 / 60) }
        for _ in 0..<40 { step(1.0 / 60) }
        _ = takeCues()
        if case let .wrong(verdict) = phase { receive(verdict) }
        if phase == .unsent { setUnsent(true) }
        return true
    }
}

public extension QZSession.Phase {
    /// 玩家选过、还没演完结果：等回执、没送到、刚判错。
    var waitsForPick: Bool {
        switch self {
        case .sending, .unsent, .wrong: true
        default: false
        }
    }
}
