import Foundation
import SRCore

/// 竹简多选：一根竹简往右抽，抽出一半就停住，再点一下推回去；按了按钮才算交。照小程序 q-choice/engine/multi.js。
/// 对：没抽的压扁，抽出来的归位撑大。错：抽出来的一起被撞回去，墨晃开又收拢，不说是哪几根。
/// 排字、材质都用单选那一套（`QZChoiceBambooLayout`、`QZChoiceBambooMap`），这里只管手和时间。
public struct QZChoiceBambooMulti: Equatable, Sendable {
    public enum Stage: Equatable, Sendable { case open, hold, crush, win, done
        /// 没做对就结束了，停住。
        case over
    }
    /// 给界面的动静，每帧取走。`changed`：哪几句抽着变了。
    public enum Cue: Equatable, Sendable { case touch, snap, changed, submit([Int]), crushed, won, settled }

    public struct Slat: Equatable, Sendable {
        public let home: Double, extent: Double
        public internal(set) var top: Double, height: Double
        public internal(set) var squash = 0.0, fail = 0.0, win = 0.0
        public internal(set) var isOn = false
        /// 抽出来几成；等结果时轻轻颤多少。
        public internal(set) var pull = 0.0, shake = 0.0
        var speed = 0.0, scale = 1.0
    }
    private struct Hold: Equatable, Sendable { var index: Int, x: Double, y: Double, from: Double, to = 0.0, isDragging = false, isOff = false }
    private struct Demo: Equatable, Sendable { var index: Int, at: Double }

    /// 抽出来多远；整卷两边各再窄多少；字从哪起。
    public static let out = 30.0, inset = 10.0, left = 48.0
    /// 绷着至少这么久才揭晓；撞回去演多久。
    public static let holdTime = 0.62, crushTime = 1.1
    /// 第一次示范以后隔多久再来；手停下以后多久来（q-shell/index.js 的 PACE、core/nudge.js）。
    static let demoEvery = 6.4, demoRest = 5.0

    public private(set) var slats: [Slat], stage = Stage.open, cues: [Cue] = []
    public private(set) var time = 0.0, shown: Double, glow = 0.0, dust = 0.0
    /// 上一次没交上：按钮写「重试」。
    public private(set) var isLost = false
    /// 没送到，等外壳重交：不颤，也不能改。
    public private(set) var isUnsent = false
    /// 停住了，不用再画。
    public private(set) var isStopped = false
    private var unroll: Double, stageTime = 0.0, verdict: QZVerdict?, hit: [Int] = [], hold: Hold?, demo: Demo?, turn = 0, demoAt: Double?
    let look: Look, reduced: Bool, centre: Double
    public var isReduced: Bool { reduced }

    /// `on`：上次抽着的那几根。有就不演开场。
    public init(layout: QZChoiceBambooLayout, look: Look, reduced: Bool, on: [Int] = []) {
        self.look = look; self.reduced = reduced
        slats = layout.slats.map { Slat(home: $0.top, extent: $0.extent, top: $0.top, height: $0.extent) }
        centre = ((layout.slats.first?.top ?? 0) + (layout.slats.last.map { $0.top + $0.extent } ?? 0)) / 2
        unroll = reduced ? 1 : 0; shown = reduced ? 1 : 0
        for i in on where slats.indices.contains(i) { slats[i].isOn = true; slats[i].pull = 1; unroll = 1; shown = 1 }
        place()
    }

    public mutating func takeCues() -> [Cue] { defer { cues = [] }; return cues }
    public var picks: [Int] { slats.indices.filter { slats[$0].isOn } }
    /// 现在能不能动手。
    public var canTouch: Bool { stage == .open && !isUnsent }
    public var isWaiting: Bool { stage == .hold && verdict == nil }
    public var isTouching: Bool { hold != nil }
    public var isDragging: Bool { hold?.isDragging ?? false }
    /// 按钮上的字；空就是没有按钮。
    public var button: String { !canTouch || picks.isEmpty ? "" : isLost ? "重试" : "提交" }
    public var top: Double { (slats.first?.top ?? 0) - QZChoiceBambooLayout.cap }
    public var bottom: Double { (slats.last.map { $0.top + $0.height } ?? 0) + QZChoiceBambooLayout.cap }
    /// 水和电从哪两道缝走：抽着的那几根的最上沿和最下沿。
    public var jaws: (upper: Double, lower: Double) {
        guard let first = slats.first, let last = slats.last else { return (0, 0) }
        let on = slats.filter(\.isOn), a = on.first ?? first, b = on.last ?? last
        return (a.top, b.top + b.height)
    }

    // MARK: 手

    /// 点在哪一根上；不在竹简上是 nil。
    public func index(at y: Double) -> Int? { slats.firstIndex { y >= $0.top && y < $0.top + $0.height } }

    public mutating func down(x: Double, y: Double) {
        guard canTouch, hold == nil else { return }
        wake()
        guard let i = index(at: y) else { return }
        hold = Hold(index: i, x: x, y: y, from: slats[i].isOn ? 1 : 0)
        cues.append(.touch)
    }
    public mutating func move(x: Double, y: Double) {
        guard var h = hold else { return }
        let d = x - h.x, dy = abs(y - h.y)
        if !h.isDragging {
            if dy > 14, dy > abs(d) { h.isOff = true }
            guard abs(d) >= 6, !h.isOff else { hold = h; return }
            h.isDragging = true
        }
        h.to = max(-0.12, min(1.3, h.from + d / (Self.out * 1.6)))
        hold = h
    }
    /// `cancelled`：系统把手势收走了，当作没碰。
    public mutating func up(cancelled: Bool = false) {
        guard let h = hold else { return }
        hold = nil; demoAt = time + Self.demoRest
        guard canTouch, !cancelled else { return }
        if h.isDragging { set(h.index, h.to > 0.5) } else if !h.isOff { set(h.index, !slats[h.index].isOn) }
    }
    /// 旁白：点一下抽出来，再点一下推回去。
    public mutating func toggle(_ i: Int) {
        guard canTouch, slats.indices.contains(i) else { return }
        wake(); set(i, !slats[i].isOn)
    }
    private mutating func set(_ i: Int, _ on: Bool) {
        guard slats[i].isOn != on else { return }
        slats[i].isOn = on; dust = 0.5
        cues += [.snap, .changed]
    }
    private mutating func wake() {
        demo = nil; demoAt = time + Self.demoRest
        if unroll < 1 { unroll = 1; shown = 1 }
        place()
    }

    // MARK: 交

    public mutating func submit() {
        guard canTouch, !picks.isEmpty else { return }
        hold = nil; demo = nil; verdict = nil; isLost = false; dust = 1
        enter(.hold)
        cues += [.snap, .submit(picks)]
    }
    /// 服务器说了。绷够时间才演。
    public mutating func receive(_ v: QZVerdict) {
        guard stage == .hold else { return }
        verdict = v; isUnsent = false
    }
    /// 没送到：抽着的原样留着，不颤。重交时从头绷起。
    public mutating func setUnsent(_ on: Bool) {
        guard on != isUnsent else { return }
        if on {
            guard stage == .hold, verdict == nil else { return }
            isUnsent = true; isLost = true; calm()
        } else {
            isUnsent = false; isLost = false; enter(.hold)
        }
    }
    /// 服务器没收：还能改，也能再交。
    public mutating func release() {
        guard stage == .hold, verdict == nil else { return }
        isUnsent = false; isLost = true; calm(); enter(.open); demoAt = time + Self.demoRest
    }
    /// 杀掉重进：找回来的那几根已经抽着，直接绷着等。
    public mutating func putBack() {
        guard stage == .open, !picks.isEmpty else { return }
        unroll = 1; shown = 1; demo = nil; enter(.hold); place()
    }
    /// 换了屏幕大小、主题重新摆：开场演过的不再演，没交上的还记着。
    public mutating func carry(_ old: QZChoiceBambooMulti) {
        isLost = old.isLost
        guard old.unroll >= 1 else { return }
        unroll = 1; shown = 1; place()
    }
    private mutating func calm() { for i in slats.indices { slats[i].shake = 0 } }
    private mutating func enter(_ next: Stage) { stage = next; stageTime = 0 }

    // MARK: 每一帧

    /// 返回 true 就是还在动。
    @discardableResult public mutating func step(_ dt: Double) -> Bool {
        guard !isStopped else { return false }
        time += dt; stageTime += dt
        var moving = false
        if shown < 1 { shown = clamp(time / 0.8); moving = true }
        if unroll < 1 {
            let u = clamp((time - 0.25) / 0.7)
            unroll = 1 - pow(1 - u, 3)
            if u >= 1 { unroll = 1; demo = Demo(index: 0, at: time + 0.5); turn = 1; demoAt = time + 0.5 + Self.demoEvery }
            moving = true
        }
        nudge()
        if stage != .open { judge(); moving = true }
        for i in slats.indices where pull(i, dt) { moving = true }
        dust *= exp(-dt * 3.4)
        if dust > 0.01 { moving = true } else { dust = 0 }
        if !isStopped { place() }
        return moving || hold != nil || demo != nil
    }

    /// 隔一阵没动，没抽的里轮着一根自己往外探一下。
    private mutating func nudge() {
        guard !reduced, canTouch, hold == nil, demo == nil, unroll >= 1 else { return }
        guard let at = demoAt else { demoAt = time + Self.demoRest; return }
        let off = slats.indices.filter { !slats[$0].isOn }
        guard time >= at else { return }
        demoAt = time + Self.demoEvery
        if !off.isEmpty { demo = Demo(index: off[turn % off.count], at: time); turn += 1 }
    }

    private mutating func pull(_ i: Int, _ dt: Double) -> Bool {
        var to = slats[i].isOn && stage != .win && stage != .done ? 1.0 : 0.0, moving = false
        if let h = hold, h.index == i { to = h.isDragging ? h.to : to > 0 ? 0.92 : 0.1 }
        if let d = demo, d.index == i {
            let u = (time - d.at) / 0.9
            if u >= 1 { demo = nil } else if u > 0 { to = sin(.pi * u) * 0.62 }
            moving = true
        }
        if reduced { slats[i].pull = to; slats[i].speed = 0; return moving }
        let k: Double = look == .cyber ? 420 : 210, c: Double = look == .cyber ? 30 : 19, n = max(1, Int((dt / 0.008).rounded(.up))), h = dt / Double(n)
        var x = slats[i].pull, v = slats[i].speed
        for _ in 0..<n { v += ((to - x) * k - v * c) * h; x += v * h }
        if abs(to - x) < 0.002, abs(v) < 0.02 { x = to; v = 0 } else { moving = true }
        slats[i].pull = x; slats[i].speed = v
        return moving
    }

    private mutating func judge() {
        let t = stageTime
        switch stage {
        case .hold:
            guard !isUnsent else { return }
            // 抽出来的几根绷着轻轻颤，对和错一个样
            for i in picks { slats[i].shake = reduced ? 0 : sin(t * 90 + Double(i)) * 0.03 * smooth(0.15, 0.6, t) }
            guard let v = verdict, t >= (reduced ? 0.15 : Self.holdTime) else { return }
            calm()
            if v.outcome == .wrong || v.outcome == .ended {
                hit = picks; dust = 1.6
                for i in hit { slats[i].isOn = false; slats[i].speed = -9 }
                enter(.crush); cues.append(.crushed)
            } else { verdict = nil; enter(.win); cues.append(.won) }
        case .crush:
            let end = reduced ? 0.02 : Self.crushTime
            for i in hit { slats[i].fail = t >= end ? 0 : 0.46 * sin(.pi * clamp(t / end)) }
            guard t >= end else { return }
            let isLast = verdict?.outcome == .ended
            hit = []; verdict = nil; cues.append(.changed); demoAt = time + Self.demoRest
            enter(isLast ? .over : .open)
            if isLast { stop() }
        case .win:
            let end = reduced ? 0.02 : look == .cyber ? 1.0 : 1.35, e = reduced ? 1 : 1 - exp(-t * 6.5) * cos(t * 13)
            for i in slats.indices {
                if slats[i].isOn { slats[i].scale = 1 + 0.1 * e; slats[i].win = smooth(0, 0.8, t / end) } else { slats[i].squash = smooth(0, 0.3, t) }
            }
            glow = clamp(t / end)
            if t > end + 0.45 { finish() }
        case .open, .done, .over: break
        }
    }
    private mutating func finish() {
        for i in slats.indices {
            slats[i].shake = 0; slats[i].pull = 0; slats[i].speed = 0; slats[i].fail = 0
            if slats[i].isOn { slats[i].scale = 1.1; slats[i].win = 1; slats[i].squash = 0 } else { slats[i].squash = 1 }
        }
        glow = 1; shown = 1; unroll = 1; dust = 0
        enter(.done); place(); stop()
    }
    private mutating func stop() { isStopped = true; cues.append(.settled) }

    /// 从正中往两头摊开，压扁的往中间靠。
    private mutating func place() {
        for i in slats.indices {
            if stage == .open { slats[i].squash = 1 - unroll }
            let s = slats[i]
            slats[i].height = (QZChoiceBambooLayout.flat + (s.extent - QZChoiceBambooLayout.flat) * (1 - s.squash)) * s.scale
        }
        var y = centre - slats.reduce(0) { $0 + $1.height } / 2
        for i in slats.indices { slats[i].top = y; y += slats[i].height }
    }

    /// 服务器说对以后停住的样子，不演。
    public static func finished(_ on: [Int], layout: QZChoiceBambooLayout, look: Look) -> QZChoiceBambooMulti {
        var m = QZChoiceBambooMulti(layout: layout, look: look, reduced: true, on: on)
        m.finish(); m.cues = []
        return m
    }

    private func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
    private func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double { let t = clamp((x - a) / (b - a)); return t * t * (3 - 2 * t) }

    // MARK: 画

    /// 着色器的数，每一格是什么见 `QZChoiceBambooFrame.values`。只有纸和灯箱两种材料。
    public func values(_ layout: QZChoiceBambooLayout, map: QZChoiceBambooMap, light: Bool) -> [Float] {
        let d = QZChoiceBambooMap.scale, n = slats.count, cap = QZChoiceBambooLayout.cap
        var u = [Double](repeating: 0, count: QZChoiceBambooFrame.count)
        guard n > 0, n <= 6 else { return u.map { Float($0) } }
        func y(_ v: Double) -> Double { (v - map.origin) * d }
        let seams = jaws, size = layout.slats[0].lines.first?.font.size ?? 20
        u[0] = Double(map.inkWidth); u[1] = Double(map.inkHeight)
        u[2] = (12 + Self.inset) * d; u[3] = y(top); u[4] = (map.width - 24 - Self.inset * 2) * d; u[5] = (bottom - top) * d
        u[6] = y(seams.upper); u[7] = y(seams.lower)
        u[8] = reduced ? 0 : time; u[9] = shown; u[10] = light ? 1 : 0; u[11] = clamp((size - 12) / 24)
        u[12] = glow; u[13] = 0; u[14] = min(1, dust)
        u[15] = 1; u[16] = (layout.centered ? map.width / 2 : Self.left) * d; u[17] = 0
        u[18] = Double(map.imageWidth); u[19] = Double(map.imageHeight); u[20] = Double(map.inkY); u[21] = Double(map.glowY)
        u[22] = Double(map.glowWidth); u[23] = Double(map.glowHeight)
        for (i, s) in slats.enumerated() {
            let a = 24 + i * 4, b = 56 + i * 4
            u[a] = y(s.top); u[a + 1] = y(s.top + s.height); u[a + 2] = y(s.home); u[a + 3] = s.extent * d
            u[b] = min(1, s.squash); u[b + 1] = s.fail; u[b + 2] = s.win
            u[88 + i] = (s.pull + s.shake) * Self.out * d
        }
        let first = slats[0], last = slats[n - 1], end = last.top + last.height
        for (k, edge) in [(first.top - cap, first.top), (end, end + cap)].enumerated() {
            let a = 24 + (n + k) * 4
            u[a] = y(edge.0); u[a + 1] = y(edge.1); u[a + 3] = cap * d
            u[a + 32] = 2
        }
        return u.map { Float($0) }
    }
}

/// 题面底下那句话有三四行时，竹简往下让；让到按钮上面还放不下就缩一点。手一碰话就收起，也就回来了。
public struct QZChoiceBambooMultiYield: Equatable, Sendable {
    public var y: Double, scale: Double
    public init(y: Double = 0, scale: Double = 1) { self.y = y; self.scale = scale }
    /// `message`：那句话多高，没有就是 0。`top`、`bottom`：竹简摊开时的上下沿。
    public static func target(top: Double, bottom: Double, message: Double, context: QZContext) -> QZChoiceBambooMultiYield {
        guard message > 0 else { return .init() }
        let need = context.top + QZShellLayout.messageGap + message + 6
        guard need > top + 0.5, bottom > top else { return .init() }
        let room = context.bottom - QZShellLayout.buttonHeight - 6 - need
        return .init(y: need - top, scale: max(0.3, min(1, room / (bottom - top))))
    }
    /// 屏幕上的高度 → 竹简自己的高度。
    public func inside(_ y: Double, top: Double) -> Double { top + (y - top - self.y) / scale }
}

public enum QZChoiceMultiPet {
    /// 多选错了一项都不少，不说「少一个」（q-shell/kinds.js 的 MANY）。
    public static func cue(_ base: QZPetCue) -> QZPetCue {
        var cue = base
        cue.wrong = ["它装得真像。", "我差点也信了。", "再挑一遍，我陪你。"]
        return cue
    }
}

/// 旁白念的话。只说玩家做了什么、服务器说了什么。
public enum QZChoiceMultiVoice {
    public static func state(isOn: Bool, isWaiting: Bool, isUnsent: Bool, isDone: Bool = false) -> String {
        guard isOn else { return "没选" }
        return isDone ? "对了" : isUnsent ? "已选，没送到" : isWaiting ? "已选，等结果" : "已选"
    }
}
