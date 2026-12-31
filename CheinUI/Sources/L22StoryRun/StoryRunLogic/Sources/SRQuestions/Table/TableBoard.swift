import Foundation
import SRCore

// 证据表的手和状态。照小程序 q-table/engine/model.js：点一行是选它，横着划过去是划掉，再划一下或者点一下就恢复。
// 划掉选着的那行就取消选中；选错过的行不能再选。对错只听外面的回执，这里不判。

public struct QZTableBoard: Equatable, Sendable {
    public enum Stage: Equatable, Sendable { case play, hold, bad, win, done, end }
    public struct Row: Equatable, Sendable {
        public var id: String, isStruck = false, isBad = false
        /// 选中铺开多少、从哪铺开；划掉的那道划到哪、往哪边；错的那两道。
        public var on = 0.0, startX: Double, cut = 0.0, direction = 1.0, wrong = 0.0
    }
    public struct TableRuleMark: Equatable, Sendable { public var hot = 0.0, open = 0.0 }
    public enum Verdict: Equatable, Sendable {
        case win
        /// `rule` 从 1 数，0 是没说。`isOver`：没有下一次了。
        case wrong(rule: Int, isOver: Bool)
        /// 没送到：选着的还在，按钮写「重试」。
        case back
    }
    public enum Cue: Equatable, Sendable { case feel(FeelCue), submit(Int), settled }
    public struct Demo: Equatable, Sendable { public var row: Int, isCut: Bool, amount: Double }

    /// 至少等这么久才揭晓；错的样子、对的收尾演多久；停手多久示范一次。
    public static let holdTime = 0.62, wrongTime = 1.15, winTime = 1.35, idleTime = 5.0
    static let demoTime = 1.05

    public private(set) var layout: QZTableLayout
    public private(set) var stage = Stage.play
    public private(set) var rows: [Row], rules: [TableRuleMark]
    public private(set) var selected: Int?
    /// 上次没送到，还能再交同一份。
    public private(set) var isLost = false
    public private(set) var scroll = 0.0
    /// 亮着的规则（从 1 数），展开着的规则。
    public private(set) var hot = 0, open: Int?
    public private(set) var shown: Double, win = 0.0, wait = 0.0, shake = 0.0, shaking: Int?, time = 0.0
    public private(set) var demo: Demo?
    public let isReduced: Bool

    private enum Grip: Equatable, Sendable { case none, cut, roll }
    private struct Hand: Equatable, Sendable { var x: Double, y: Double, row: Int?, rule: Int?, scroll: Double, grip = Grip.none, x1: Double, y1: Double }
    private struct Show: Equatable, Sendable { var row: Int, isCut: Bool, t: Double }
    private var hand: Hand?, showing: Show?, turn = 0, idle = 0.0, hasTouched = false
    private var speed = 0.0, goal: Double?, stageTime = 0.0, verdict: Verdict?, cues: [Cue] = []

    public init(_ layout: QZTableLayout, struck: Set<String> = [], isReduced: Bool = false) {
        self.layout = layout; self.isReduced = isReduced; shown = isReduced ? 1 : 0
        rows = layout.rows.map { r in
            let isStruck = struck.contains(r.id)
            return Row(id: r.id, isStruck: isStruck, startX: layout.x + layout.width / 2, cut: isStruck ? 1 : 0)
        }
        rules = layout.rules.map { _ in TableRuleMark() }
    }

    public var isBusy: Bool { stage != .play }
    public var isStopped: Bool { stage == .done || stage == .end }
    public var isHeld: Bool { hand != nil }
    public var struck: Set<String> { Set(rows.filter(\.isStruck).map(\.id)) }
    public var canRestore: Bool { stage == .play && rows.contains(where: \.isStruck) }
    /// 「确认」上写什么；nil 是不出来。
    public var button: String? { stage != .play || selected == nil ? nil : isLost ? "重试" : "确认" }
    public mutating func takeCues() -> [Cue] { defer { cues = [] }; return cues }

    // MARK: 在哪

    /// 第 i 条规则的上沿。收成一排编号时都在同一行。
    public func ruleY(_ i: Int) -> Double {
        if layout.isChips { return layout.top }
        return layout.rules.prefix(i).reduce(layout.top) { $0 + Double(layout.isFolded ? 1 : $1.lines.count) * layout.ruleLineHeight + 4 }
    }
    private func rule(atX x: Double, y: Double) -> Int? {
        let l = layout
        if l.isChips {
            if let open, y > l.top + 34, y < l.top + 44 + Double(l.rules[open].lines.count) * l.ruleLineHeight { return open }
            return l.rules.firstIndex { y > l.top - 8 && y <= l.top + 34 && x >= $0.x && x < $0.x + $0.width }
        }
        return l.rules.indices.first { i in
            let top = ruleY(i), lines = l.isFolded && open != i ? 1 : l.rules[i].lines.count
            return y >= top - 2 && y < top + Double(lines) * l.ruleLineHeight + 3
        }
    }
    private func row(atY y: Double) -> Int? {
        let v = y - layout.body
        guard v >= 0, v <= layout.viewHeight else { return nil }
        return layout.rows.firstIndex { v + scroll >= $0.y && v + scroll < $0.y + $0.height }
    }
    private func clamped(_ y: Double) -> Double { max(0, min(layout.most, y)) }

    // MARK: 手

    /// 按在一行、一条规则上才返回 true。
    @discardableResult public mutating func down(x: Double, y: Double) -> Bool {
        guard !isBusy, hand == nil else { return false }
        touched()
        goal = nil; speed = 0
        if shown < 1 { shown = 1 }
        let onRule = rule(atX: x, y: y), onRow = onRule == nil ? row(atY: y) : nil
        hand = Hand(x: x, y: y, row: onRow, rule: onRule, scroll: scroll, x1: x, y1: y)
        return onRow != nil || onRule != nil
    }
    public mutating func move(x: Double, y: Double) {
        guard var h = hand else { return }
        let dx = x - h.x, dy = y - h.y
        if h.grip == .none, hypot(dx, dy) > 8 { h.grip = abs(dx) > abs(dy) && h.row != nil ? .cut : .roll }
        h.x1 = x
        if h.grip == .roll {
            speed = QZEase.mix(speed, (h.y1 - y) * 60, 0.5)
            h.y1 = y
            scroll = clamped(h.scroll - dy)
        }
        hand = h
    }
    /// `cancelled`：手势被收走，不算。
    public mutating func up(cancelled: Bool = false) {
        guard let h = hand else { return }
        hand = nil
        if cancelled { speed = 0; return }
        switch h.grip {
        case .cut:
            let far = h.x1 - h.x
            if let i = h.row, abs(far) > layout.width * 0.26 { strike(i, !rows[i].isStruck, direction: far < 0 ? -1 : 1) }
        case .roll: break
        case .none:
            speed = 0
            if let i = h.row {
                if layout.isChips { open = nil }
                pick(i, x: h.x)
            } else if let i = h.rule { toggle(i) }
        }
    }
    private mutating func touched() { showing = nil; demo = nil; idle = 0; hasTouched = true }

    /// 划掉、恢复一行。
    public mutating func strike(_ i: Int) { if rows.indices.contains(i) { touched(); strike(i, !rows[i].isStruck, direction: 1) } }
    private mutating func strike(_ i: Int, _ on: Bool, direction: Double) {
        guard !isBusy, rows[i].isStruck != on else { return }
        rows[i].isStruck = on; rows[i].direction = direction
        if on, selected == i { selected = nil }
        cues.append(.feel(.snap))
    }
    /// 直接选这一行（旁白）：先滚到看得见。
    public mutating func choose(_ i: Int) { guard !isBusy, rows.indices.contains(i) else { return }; touched(); show(i); pick(i, x: nil) }
    private mutating func pick(_ i: Int, x: Double?) {
        guard !isBusy else { return }
        cues.append(.feel(.grab))
        if rows[i].isBad { shake = 0.5; shaking = i; return }
        rows[i].isStruck = false
        if selected != i { selected = i; rows[i].on = 0; rows[i].startX = x ?? layout.x + 30; isLost = false }
    }
    public mutating func restoreAll() {
        guard canRestore else { return }
        touched()
        for i in rows.indices { rows[i].isStruck = false }
        cues.append(.feel(.snap))
    }
    /// 这条规则点了有没有东西可展开。
    public func canOpen(_ i: Int) -> Bool { layout.isFolded && layout.rules.indices.contains(i) && (layout.isChips || layout.rules[i].lines.count > 1) }
    public mutating func toggle(_ i: Int) { if canOpen(i) { touched(); open = open == i ? nil : i } }

    // MARK: 交

    public mutating func submit() {
        guard !isBusy, let selected else { return }
        waitAgain()
        cues += [.feel(.snap), .submit(selected)]
    }
    /// 外壳把同一份又交了一次。
    public mutating func resend() {
        // 「没送到」还没演出来就又交了：接着等
        if stage == .hold { verdict = nil } else if stage == .play, selected != nil { waitAgain() }
    }
    /// 服务器没收：放开，选着的还在。
    public mutating func release() {
        isLost = false
        if stage == .hold { stage = .play; verdict = nil; idle = 0 }
    }
    private mutating func waitAgain() {
        hand = nil; showing = nil; demo = nil; verdict = nil; isLost = false
        stage = .hold; stageTime = 0
        if let selected { show(selected) }
    }
    private mutating func show(_ i: Int) {
        let r = layout.rows[i]
        goal = clamped(r.y < scroll ? r.y : r.y + r.height > scroll + layout.viewHeight ? r.y + r.height - layout.viewHeight : scroll)
    }

    /// 不慢慢滚，直接到。
    mutating func jump() { if let goal { scroll = goal }; goal = nil }

    /// 回执。当成没交上以后才到的，照样演完。`pick` 是交的那一行。
    public mutating func receive(_ next: Verdict, pick: Int?) {
        guard stage == .play || stage == .hold || stage == .bad else { return }
        if stage != .hold {
            if case .back = next { return }
            hand = nil; stage = .hold; stageTime = Self.holdTime; isLost = false
        }
        if let pick, rows.indices.contains(pick) { selected = pick }
        verdict = next
    }
    /// 时间到，什么都没交：停在这里。
    public mutating func stop() { guard !isStopped else { return }; hand = nil; demo = nil; showing = nil; stage = .end; cues.append(.settled) }

    // MARK: 摆回去

    /// 重进：选错过的、亮着的规则、选着的那一行。
    public mutating func restore(wrong: [String], rule: Int, selected id: String?) {
        for i in rows.indices where wrong.contains(rows[i].id) { rows[i].isBad = true; rows[i].wrong = 1 }
        if rule > 0, rules.indices.contains(rule - 1) {
            hot = rule; rules[rule - 1].hot = 1
            if layout.isFolded { open = rule - 1; rules[rule - 1].open = 1 }
        }
        if let id, let i = rows.firstIndex(where: { $0.id == id }), !rows[i].isBad, !rows[i].isStruck { selected = i; rows[i].on = 1; show(i); scroll = goal ?? scroll }
    }
    /// 杀掉重进：交过、还没有回执的那一行。
    public mutating func pickUp(_ i: Int, isLost lost: Bool) {
        guard stage == .play, rows.indices.contains(i) else { return }
        shown = 1; rows[i].isStruck = false; rows[i].isBad = false; rows[i].wrong = 0; rows[i].cut = 0; rows[i].on = 1
        selected = i; show(i); scroll = goal ?? scroll
        if lost { isLost = true } else { waitAgain(); wait = 1 }
    }
    /// 已经做完的样子：只剩表头和那一行。
    public static func finished(_ i: Int, _ layout: QZTableLayout) -> QZTableBoard {
        var b = QZTableBoard(layout, isReduced: true)
        guard b.rows.indices.contains(i) else { return b }
        b.selected = i; b.finish(); b.cues = []
        return b
    }
    /// 换了屏幕宽、题面高度：手里的都不丢。
    public mutating func refit(_ next: QZTableLayout) {
        guard next.rows.map(\.id) == rows.map(\.id), next.rules.count == rules.count else { return }
        layout = next; hand = nil; goal = nil; speed = 0; scroll = clamped(scroll)
        if !next.isFolded { open = nil }
        if isReduced || stage != .play, let selected { show(selected) }
    }

    // MARK: 每一帧

    private mutating func finish() {
        stage = .done; win = 1; wait = 0
        for i in rows.indices { rows[i].on = i == selected ? 1 : 0 }
        cues.append(.settled)
    }
    private mutating func judge() {
        let t = stageTime
        switch stage {
        case .hold:
            guard let v = verdict, t >= (isReduced ? 0.1 : Self.holdTime) else { return }
            stageTime = 0
            switch v {
            case .back: stage = .play; isLost = true; idle = 0
            case .win:
                stage = .win; hot = 0; open = nil
                for i in rows.indices { rows[i].isStruck = false }
                cues.append(.feel(.right))
            case let .wrong(rule, _):
                stage = .bad
                if let i = selected { rows[i].isBad = true; shaking = i }
                selected = nil
                hot = rules.indices.contains(rule - 1) ? rule : 0
                // 违反的那条自己展开
                if hot > 0, layout.isFolded { open = hot - 1 }
                shake = 1
                cues.append(.feel(.wrong))
            }
        case .bad:
            guard t > (isReduced ? 0.1 : Self.wrongTime), case let .wrong(_, isOver)? = verdict else { return }
            idle = 0
            if isOver { stage = .end; cues.append(.settled) } else { stage = .play }
        case .win:
            win = isReduced ? 1 : QZTableShape.smooth(0.1, 0.85, t)
            if t > (isReduced ? 0.05 : Self.winTime) { finish() }
        case .play, .done, .end: break
        }
    }

    /// 秒。返回 true 就是还在动。
    @discardableResult public mutating func step(_ dt: Double) -> Bool {
        time += dt; stageTime += dt
        var isMoving = false
        if shown < 1 {
            shown = QZEase.clamp(time / 0.9); isMoving = true
            if shown >= 1 { showing = showing ?? Show(row: 0, isCut: true, t: -0.5) }
        }
        if isBusy, !isStopped { judge(); isMoving = true }
        let still = isReduced
        func go(_ v: Double, _ want: Double, _ k: Double) -> Double {
            if still || abs(want - v) < 0.004 { return want }
            isMoving = true
            return v + (want - v) * (1 - exp(-dt * k))
        }
        wait = go(wait, stage == .hold ? 1 : 0, 9)
        demonstrate(dt)
        if showing != nil { isMoving = true }
        for i in rows.indices {
            var r = rows[i], want: Double = r.isStruck ? 1 : 0, lit: Double = selected == i ? 1 : 0, pace = 14.0
            if let h = hand, h.row == i {
                if h.grip == .cut {
                    let far = QZEase.clamp(abs(h.x1 - h.x) / (layout.width * 0.8))
                    want = r.isStruck ? 1 - far : far
                    r.direction = h.x1 < h.x ? -1 : 1
                    pace = 40
                } else if h.grip == .none, lit == 0, !r.isStruck { lit = 0.3 }
            } else if let demo, demo.row == i {
                if demo.isCut, !r.isStruck { want = demo.amount * 0.5; r.direction = 1 } else if !demo.isCut, lit == 0 { lit = demo.amount * 0.5 }
            }
            r.cut = go(r.cut, want, pace)
            r.on = go(r.on, lit, 10)
            r.wrong = go(r.wrong, r.isBad ? 1 : 0, 6)
            rows[i] = r
        }
        for i in rules.indices {
            rules[i].hot = go(rules[i].hot, hot == i + 1 ? 1 : 0, 6)
            rules[i].open = go(rules[i].open, open == i ? 1 : 0, 14)
        }
        if shake > 0.01 { shake = still ? 0 : shake * exp(-dt * 5); isMoving = true } else { shake = 0 }
        if let to = goal {
            scroll = go(scroll, to, 10)
            if scroll == to { goal = nil }
        } else if hand == nil, abs(speed) > 6 {
            scroll = clamped(scroll + speed * dt)
            speed *= exp(-dt * 4.5)
            if scroll <= 0 || scroll >= layout.most { speed = 0 }
            isMoving = true
        }
        return isMoving || hand != nil
    }

    /// 示范：停手一会儿，划一下、点一下轮着来。减弱动态时半道划痕一直摆着，碰过就没了。
    private mutating func demonstrate(_ dt: Double) {
        guard stage == .play, hand == nil, shown >= 1 else { showing = nil; demo = nil; return }
        if isReduced {
            let isFresh = !hasTouched && selected == nil && !rows.contains { $0.isStruck || $0.isBad }
            demo = isFresh ? Demo(row: 0, isCut: true, amount: 1) : nil
            return
        }
        if showing == nil {
            idle += dt
            if idle >= Self.idleTime {
                idle = 0
                let free = rows.indices.filter { i in
                    let r = layout.rows[i]
                    return !rows[i].isStruck && !rows[i].isBad && i != selected && r.y >= scroll && r.y + r.height <= scroll + layout.viewHeight + 1
                }
                if !free.isEmpty { showing = Show(row: free[turn % free.count], isCut: turn % 2 == 0, t: 0) }
            }
        }
        if var s = showing {
            s.t += dt
            if s.t > Self.demoTime { turn += 1; showing = nil } else { showing = s }
        }
        demo = showing.flatMap { s in s.t > 0 ? Demo(row: s.row, isCut: s.isCut, amount: sin(.pi * QZEase.clamp(s.t / Self.demoTime))) : nil }
    }
}
