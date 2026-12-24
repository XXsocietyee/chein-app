import Foundation
import SRCore

/// 一叠竹简：几句话叠成一张，从上往下推、从下往上推，压到只剩一句再松手就是选它。
/// 手势、弹簧、揭晓的时间表照 kinds/choice/kind.js；原来在手机上比答案的那一步换成等服务器：
/// `hold` 一直绷着，回执到了才撑住（win）或者塌掉（crush）。
public struct QZChoiceBambooStack: Equatable, Sendable {
    public enum Stage: Equatable, Sendable { case intro, free, fall, hold, crush, open, win, done
        /// 没做对就结束了：选的那句坏在原地，停住。
        case over
    }
    /// 给界面的动静：震动、落点、交答案。界面每帧取走。
    public enum Cue: Equatable, Sendable { case notch(Bool), landed, submit(Int), crushed, won, settled }

    public struct Slat: Equatable, Sendable {
        public let home: Double, extent: Double
        /// 现在的上沿和高度。
        public internal(set) var top: Double, height: Double
        /// 压扁多少 0…1；坏了多少；站住多少。
        public internal(set) var squash = 0.0, fail = 0.0, win = 0.0
        var scale = 1.0
        /// 服务器给的回应，坏了以后写在它原来的地方。
        public internal(set) var reply = ""
        public var isBroken: Bool { fail >= 1 }
    }
    struct Jaw: Equatable, Sendable { var target = 0.0, x = 0.0, v = 0.0, nudge = 0.0, notch = 0 }
    struct Finger: Equatable, Sendable { var start: Double, upper: Bool?, base = 0.0, travel = 0.0 }

    public private(set) var slats: [Slat]
    public private(set) var stage: Stage
    public private(set) var cues: [Cue] = []
    /// 选中的那句；揭晓前后都在。
    public private(set) var chosen: Int?
    /// 站住时字放大到多少。
    public private(set) var textScale = 1.0
    public private(set) var progress = 0.0, time = 0.0, glow = 0.0
    var above = Jaw(), below = Jaw()
    private var fingers: [Int: Finger] = [:], stageTime = 0.0, verdict: QZVerdict?, unsent = false, isLast = false
    /// 停住了，不用再画。
    public private(set) var isStopped = false
    private var hintAt: Double?, hintBoth = true, hintSide = (true, true), idle = 0.0, demos = 0, isTouched = false
    /// 刚点过哪一句、什么时候点的：只点没推，多半是不知道要把别的压掉。
    private var tapped: (index: Int, at: Double)?
    /// 开了掷骰才有上面这一次示范。
    public var isDice = false
    let look: Look, reduced: Bool, layout: QZChoiceBambooLayout

    static let flat = QZChoiceBambooLayout.flat, idleSeconds = 5.0

    public init(layout: QZChoiceBambooLayout, look: Look, reduced: Bool) {
        self.layout = layout; self.look = look; self.reduced = reduced
        slats = layout.slats.map { Slat(home: $0.top, extent: $0.extent, top: $0.top, height: $0.extent) }
        stage = reduced ? .free : .intro
        if !reduced { above.x = Double(slats.count) * 0.5 }
        place()
    }

    public static func == (a: Self, b: Self) -> Bool {
        a.slats == b.slats && a.stage == b.stage && a.chosen == b.chosen && a.above == b.above && a.below == b.below && a.time == b.time
    }

    public mutating func takeCues() -> [Cue] { defer { cues = [] }; return cues }
    public var top: Double { (slats.first?.top ?? 0) - QZChoiceBambooLayout.cap }
    public var bottom: Double { (slats.last.map { $0.top + $0.height } ?? 0) + QZChoiceBambooLayout.cap }
    /// 只剩一句没压扁时，就是它。松手就选它，画面据此把它提亮。
    public var standing: Int? { let open = slats.indices.filter { slats[$0].squash < 0.5 }; return open.count == 1 ? open[0] : nil }
    public var canTouch: Bool { stage == .free || stage == .intro }
    /// 上下两道缝现在在哪；手指在缝外面就是推那一头。
    public var jaws: (upper: Double, lower: Double) {
        let n = slats.count, a = min(n - 1, Int((max(0, above.x) + 0.5).rounded(.down))), b = max(0, n - 1 - Int((max(0, below.x) + 0.5).rounded(.down)))
        return (slats[a].top, slats[b].top + slats[b].height)
    }

    // MARK: 手

    public mutating func down(_ id: Int, y: Double) {
        guard canTouch, fingers.count < 2 else { return }
        if stage == .intro { finishIntro() }
        isTouched = true; tapped = nil; stopHint(); fingers[id] = Finger(start: y, upper: nil)
    }

    public mutating func move(_ id: Int, y: Double) {
        guard stage == .free, var f = fingers[id] else { return }
        var dy = y - f.start; f.travel = max(f.travel, abs(dy))
        if f.upper == nil {
            guard abs(dy) >= 5 else { fingers[id] = f; return }
            let (upper, lower) = jaws
            var side = f.start < upper ? true : f.start > lower ? false : dy > 0
            if fingers.contains(where: { $0.key != id && $0.value.upper == side }) { side.toggle() }
            f.upper = side; f.base = distance(side, side ? above.target : below.target)
            f.start = y - (dy > 0 ? 2 : -2); dy = y - f.start
        }
        guard let side = f.upper else { return }
        let other = side ? below.target : above.target, limit = Double(slats.count - 1) - other.rounded()
        let v = min(limit, count(side, max(0, f.base + (side ? dy : -dy)))), notch = Int((v + 0.5).rounded(.down))
        fingers[id] = f
        if side { above.target = v } else { below.target = v }
        let before = side ? above.notch : below.notch
        if notch != before {
            cues.append(.notch(notch > before)); glow = 1
            if side { above.notch = notch } else { below.notch = notch }
        }
    }

    /// `cancelled`：系统把手势收走了，那一头退回去，不算选。
    public mutating func up(_ id: Int, cancelled: Bool = false) {
        guard let f = fingers.removeValue(forKey: id), stage == .free else { return }
        if let side = f.upper {
            if side { above.target = cancelled ? 0 : above.target.rounded(); above.notch = Int(above.target) }
            else { below.target = cancelled ? 0 : below.target.rounded(); below.notch = Int(below.target) }
        } else if f.travel < 6 { lean(at: f.start); if cancelled { tapped = nil } }
        if fingers.isEmpty { settle() }
    }

    /// 旁白里直接选这一句，走和手一样的路。
    public mutating func choose(_ index: Int) {
        guard canTouch, slats.indices.contains(index), !slats[index].isBroken else { return }
        if stage == .intro { finishIntro() }
        stopHint(); tapped = nil; fingers = [:]
        above.target = Double(index); above.notch = index
        below.target = Double(slats.count - 1 - index); below.notch = slats.count - 1 - index
        settle()
    }

    private mutating func settle() {
        guard Int(above.target + below.target) >= slats.count - 1 else { return }
        let index = Int(above.target)
        guard !slats[index].isBroken else { reopen(); return }
        chosen = index; enter(.fall)
    }

    private mutating func reopen() { above.target = 0; below.target = 0; above.notch = 0; below.notch = 0 }

    // MARK: 回执

    /// 服务器说了。绷到最短时间以后才演，不抢在重量落下来之前。
    public mutating func receive(_ v: QZVerdict) { if stage == .fall || stage == .hold { verdict = v; unsent = false } }
    /// 没送到：还压着，不抖了，等玩家重交。
    public mutating func setUnsent(_ on: Bool) { unsent = on }
    /// 服务器没收：松开，不算坏。
    public mutating func release() {
        guard stage == .fall || stage == .hold else { return }
        if let i = chosen { slats[i].scale = 1 }
        chosen = nil; verdict = nil; unsent = false; reopen(); enter(.free)
    }

    // MARK: 每一帧

    @discardableResult public mutating func step(_ dt: Double) -> Bool {
        guard !isStopped else { return false }
        time += dt; stageTime += dt; glow *= exp(-dt * 3.4); if glow < 0.01 { glow = 0 }
        if stage == .intro, time < 0.25 { place(); return true }
        stepHint(dt)
        let moving = [spring(&above, dt), spring(&below, dt)].contains(true)
        if stage == .intro, abs(above.x) < 0.02, abs(above.v) < 0.3 { finishIntro(); demos = 1; startHint(after: 0.55, both: true) }
        reveal(); place()
        return moving || stage != .free || glow > 0 || hintAt != nil || !fingers.isEmpty
    }

    private mutating func enter(_ next: Stage) { stage = next; stageTime = 0 }
    private mutating func finishIntro() { above = Jaw(); below = Jaw(); enter(.free) }

    private mutating func reveal() {
        if stage == .over {
            // 回应的字还要慢慢显出来，等它写完再停
            if stageTime > (reduced ? 0 : 0.5) { isStopped = true; glow = 0; cues.append(.settled) }
            return
        }
        guard let i = chosen else { return }
        let t = stageTime
        switch stage {
        case .fall:
            guard abs(above.x - above.target) + abs(below.x - below.target) < 0.03 || t > 1.1 else { return }
            above.x = above.target; below.x = below.target; above.v = 0; below.v = 0; glow = 1
            enter(.hold); cues.append(.landed); cues.append(.submit(i))
        case .hold:
            let e = min(1, t / 0.09)
            slats[i].scale = 1 - 0.13 * e * e
            if !reduced, !unsent { glow = max(glow, 0.5 * QZStill.breath(t)) }
            guard t > (reduced ? 0.15 : 0.62), let v = verdict else { return }
            verdict = nil
            if v.outcome == .wrong || v.outcome == .ended { isLast = v.outcome == .ended; slats[i].reply = v.reply; glow = 1.6; enter(.crush); cues.append(.crushed) }
            else { enter(.win); cues.append(.won) }
        case .crush:
            let c = reduced ? 1 : min(1, t / 0.17), low = Self.flat / slats[i].extent * 0.8
            slats[i].scale = mix(0.87, low, c * c * c); slats[i].fail = max(0.001, min(1, t / 0.55) * 0.5)
            if t > (reduced ? 0.1 : 0.62) { reopen(); enter(.open); cues.append(.notch(false)) }
        case .open:
            let u = reduced ? 1 : min(1, t / 0.5), z = 1 - pow(1 - u, 3)
            slats[i].scale = mix(Self.flat / slats[i].extent * 0.8, 1, z)
            slats[i].fail = 0.5 + 0.5 * min(1, t / (reduced ? 0.01 : 1))
            if slats[i].fail >= 1, above.x + below.x < 0.05 { slats[i].fail = 1; slats[i].scale = 1; chosen = nil; enter(isLast ? .over : .free) }
        case .win:
            let end = reduced ? 0.02 : look == .cyber ? 1.0 : 1.35, l = layout.slats[i]
            let grow = max(1, min(1.3, (layout.centered ? 300 : 302) / max(1, l.width))), tall = max(1.1, min(1.3, (l.height * grow + 46) / l.extent))
            let ease = reduced ? 1 : QZStill.land(t)
            slats[i].scale = mix(0.87, tall, ease); textScale = mix(1, grow, ease)
            slats[i].win = smooth(0, 0.8, t / end)
            if t > end + 0.45 { slats[i].scale = tall; textScale = grow; slats[i].win = 1; enter(.done); isStopped = true; cues.append(.settled) }
        case .intro, .free, .done, .over: break
        }
    }

    // MARK: 示范：上下各让一下再回来，五秒没动再来一次；碰过就不来，只点了一句没推的，两秒后再来一次。一共两次

    private mutating func startHint(after delay: Double, both: Bool, side: (Bool, Bool) = (true, true)) {
        guard !reduced else { return }
        hintAt = time + delay; hintBoth = both; hintSide = side; idle = 0
    }
    private mutating func stopHint() { hintAt = nil; above.nudge = 0; below.nudge = 0; idle = 0 }

    private mutating func lean(at y: Double) {
        let i = slats.firstIndex { y < $0.top + $0.height } ?? slats.count - 1
        startHint(after: 0, both: false, side: (i > 0, i < slats.count - 1))
        tapped = !isDice || slats[i].isBroken ? nil : (index: i, at: time)
    }

    private mutating func stepHint(_ dt: Double) {
        if let at = hintAt {
            let u = (time - at) / 0.55, w = u <= 0 || u >= 1 ? 0 : sin(.pi * u) * 0.26 * (hintBoth ? 0.8 : 1)
            above.nudge = hintSide.0 ? w : 0; below.nudge = hintSide.1 ? w : 0
            if u >= 1 { stopHint() }
        } else if let tap = tapped, stage == .free, fingers.isEmpty, !reduced, demos < QZStill.demos {
            // 点了一句停在那儿：把它上下的往它身上压一压，还是最多两次
            if time - tap.at >= QZStill.puzzled { tapped = nil; demos += 1; startHint(after: 0, both: false, side: (tap.index > 0, tap.index < slats.count - 1)) }
        } else if stage == .free, fingers.isEmpty, !reduced, !isTouched, demos < QZStill.demos {
            idle += dt; if idle >= Self.idleSeconds { demos += 1; startHint(after: 0, both: true) }
        } else { idle = 0 }
    }

    // MARK: 位置

    /// 四套只是快慢不同，都不摆。
    private static let springs: [Look: Double] = [.paper: 170, .survival: 700, .cyber: 620, .stardust: 150]

    private func spring(_ j: inout Jaw, _ dt: Double) -> Bool {
        let goal = j.target + j.nudge
        if reduced { j.x = goal; j.v = 0; return false }
        let k = Self.springs[look] ?? 170, c = QZStill.damping(k), n = max(1, Int((dt / 0.008).rounded(.up))), h = dt / Double(n)
        for _ in 0..<n { j.v += ((goal - j.x) * k - j.v * c) * h; j.x += j.v * h }
        if abs(goal - j.x) < 0.002, abs(j.v) < 0.02 { j.x = goal; j.v = 0; return false }
        return true
    }

    private func height(_ s: Slat) -> Double { (Self.flat + (s.extent - Self.flat) * (1 - s.squash)) * s.scale }

    private mutating func place() {
        let n = slats.count, last = Double(n - 1), intro = stage == .intro
        guard n > 0 else { return }
        var a = max(0, min(last, above.x)), b = max(0, min(last, below.x))
        if intro { a = above.x; b = 0 } else if a + b > last { let o = a + b - last; a = max(0, a - o / 2); b = max(0, b - o / 2) }
        for i in slats.indices {
            var u = intro ? clamp(a / (Double(n) * 0.5)) : max(clamp(a - Double(i)), clamp(b - Double(n - 1 - i)))
            // 石头一格一格地塌
            if look == .survival, u > 0, u < 1 { let w = u * 5, f = w.rounded(.down); u = (f + smooth(0.45, 1, w - f)) / 5 }
            slats[i].squash = u; slats[i].height = 0
        }
        for i in slats.indices { slats[i].height = height(slats[i]) }
        let m = intro ? n / 2 : max(0, min(n - 1, Int((a - 1e-4).rounded(.up)))), pivot = slats[m]
        var y = pivot.home + (pivot.scale == 1 ? 0 : (pivot.extent - pivot.height) / 2)
        if intro {
            let centre = (slats[0].home + slats[n - 1].home + slats[n - 1].extent) / 2, all = slats.reduce(0) { $0 + $1.height }
            y = centre - all / 2 + slats[..<m].reduce(0) { $0 + $1.height }
        }
        var c = y
        for i in stride(from: m - 1, through: 0, by: -1) { c -= slats[i].height; slats[i].top = c }
        c = y
        for i in m..<n { slats[i].top = c; c += slats[i].height }
        progress = clamp((a + b) / max(1, last))
    }

    /// 手走了多远 → 压掉几句。每一句先顶一下再让开。
    func count(_ upper: Bool, _ distance: Double) -> Double {
        var v = 0.0, d = distance
        for i in 0..<max(0, slats.count - 1) {
            let h = full(upper, i)
            if d >= h { v += 1; d -= h; continue }
            let u = max(0, d / h); return v + u * 0.45 + u * u * (3 - 2 * u) * 0.55
        }
        return v
    }
    func distance(_ upper: Bool, _ count: Double) -> Double { (0..<Int(count)).reduce(0) { $0 + full(upper, $1) } }
    private func full(_ upper: Bool, _ i: Int) -> Double { slats[upper ? i : slats.count - 1 - i].extent - Self.flat }

    private func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
    private func mix(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
    private func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double { let t = clamp((x - a) / (b - a)); return t * t * (3 - 2 * t) }
}
