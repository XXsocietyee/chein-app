import Foundation
import SRCore

/// 把一个圆拨到最底下、松手，就是选它。它转回去，开始胀；胀到撑满就等回执。
/// 对了胀破屏幕，整屏翻成它的颜色；错了瘪下去，缩成回应末尾的那个句号，剩下的圆让开、变大。
public struct QZChoiceDotRing: Equatable, Sendable {
    public enum Stage: Equatable, Sendable { case enter, play, swell, bad, hit, seal, settled
        /// 没做对就结束了：瘪下去的那个当了句号，停住。
        case over
    }
    public enum Cue: Equatable, Sendable { case press, tick, bottom, submit(Int), burst, refused, right, settled }
    public struct Circle: Equatable, Sendable {
        public let index: Int
        public internal(set) var isDead = false
        /// 按下去的那一弹；胀了多少（1 是胀满）。
        public internal(set) var squash = 1.0, swell = 0.0
        var v = 0.0, from: QZChoiceDotLayout.Disc?, fromSize = 0.0
    }
    public private(set) var stage: Stage, circles: [Circle], cues: [Cue] = [], time = 0.0
    /// 整圈转了多少（弧度）；拨到底了没有；示范走到哪（0 到 1）。
    public private(set) var turn = 0.0, isAtBottom = false, demo: Double?
    public private(set) var picked: Int?, ring: QZChoiceDotLayout.Ring, head: QZChoiceDotLayout.Head, oldHead: QZChoiceDotLayout.Head?
    /// 标题：竖着被压多少，歪多少；这一版标题是什么时候换上的。
    public private(set) var headScale = 1.0, headTilt = 0.0, headAt = -9.0
    public private(set) var isUnsent = false
    private struct Hold: Equatable, Sendable { var index: Int, angle: Double, wound: Double, goal: Double }
    private var hold: Hold?, turnV = 0.0, scaleV = 0.0, tiltV = 0.0, since = 0.0, idle = 0.0, tick = 0, from = 0.0, turning = 0.0, verdict: QZVerdict?, regroup = -9.0, sag = 0.0, sagV = 0.0, burst: QZChoiceDotLayout.Disc?, note = "", isLast = false
    /// 停住了，不用再画。
    public private(set) var isStopped = false
    let layout: QZChoiceDotLayout, look: Look, reduced: Bool

    public static let enterTime = 2.05
    /// 示范（kit/play.js:67）：每 5.2 秒一轮，前 3.4 秒停着不动，后 1.8 秒往下带一带。
    public static let demoEvery = 5.2, demoAfter = 3.4
    /// 停着多久以后，示范走到哪；还没到就是 nil。
    public static func demo(idle: Double) -> Double? {
        let u = idle.truncatingRemainder(dividingBy: demoEvery)
        return u > demoAfter ? (u - demoAfter) / (demoEvery - demoAfter) : nil
    }
    /// 弹簧快慢：星尘松一点，末世硬一点。
    private var feel: (k: Double, c: Double) { switch look { case .stardust: (1, 0.72); case .survival: (1.5, 1.15); case .paper: (1.1, 1.25); case .cyber: (2, 0.9) } }

    public init(options: Int, confirmed: Int? = nil, layout: QZChoiceDotLayout, look: Look, reduced: Bool) {
        self.layout = layout; self.look = look; self.reduced = reduced
        circles = (0..<options).map { Circle(index: $0) }; ring = layout.ring(Array(0..<options)); head = layout.head(ring)
        picked = confirmed; stage = confirmed != nil ? .settled : reduced ? .play : .enter; isStopped = confirmed != nil
    }
    public static func == (a: Self, b: Self) -> Bool { a.stage == b.stage && a.circles == b.circles && a.turn == b.turn && a.time == b.time && a.head == b.head && a.headScale == b.headScale && a.demo == b.demo }
    public mutating func takeCues() -> [Cue] { defer { cues = [] }; return cues }
    public var alive: [Int] { circles.filter { !$0.isDead }.map(\.index) }
    public var isWaiting: Bool { stage == .swell && verdict == nil }
    public var isDragging: Bool { hold != nil }
    /// 这一步过了多久，画收尾、胀破、海报用。
    public var stageTime: Double { time - since }
    /// 胀破以前那个圆在哪。
    public var burstFrom: QZChoiceDotLayout.Disc? { burst }

    /// 拨到最底下要转多少，取近的一边。
    func need(_ i: Int) -> Double { var d = .pi / 2 - (ring.angles[i] ?? .pi / 2); while d > .pi { d -= .pi * 2 }; while d <= -.pi { d += .pi * 2 }; return d }

    // MARK: 每个圆在哪

    public func place(_ i: Int) -> QZChoiceDotLayout.Disc {
        let q = circles[i], w = q.swell
        if q.isDead { return sinking(q) }
        let a = (ring.angles[i] ?? .pi / 2) + turn; var x = layout.width / 2 + cos(a) * ring.reach, y = ring.centerY + sin(a) * ring.reach, r = ring.r * q.squash
        if let p = q.from { let k = ease(seg(time, regroup, regroup + 0.55)); x = p.x + (x - p.x) * k; y = p.y + (y - p.y) * k; r = p.r + (r - p.r) * k }
        if w != 0 { x += (layout.width / 2 - x) * w * 0.35; y += (ring.centerY - y) * w * 0.35; r *= 1 + w * 0.62 }
        else if let p = picked, p != i, circles[p].swell > 0 {
            // 被胀起来的那个挤开；顶上是字，挤不上去就往旁边滑。
            let o = place(p), d = max(1e-6, hypot(x - o.x, y - o.y)), push = max(0, o.r + r + 3 - d); x += (x - o.x) / d * push; y += (y - o.y) / d * push
            let low = ring.headBottom + 8 + r
            if push > 0, y < low { let D = o.r + r + 3, dy = low - o.y; y = low; if abs(dy) < D { x = o.x + (x < o.x ? -1 : 1) * max(abs(x - o.x), (D * D - dy * dy).squareRoot()) } }
        }
        return .init(x: x, y: y, r: r)
    }
    /// 错的那个：先瘪，再飞到话的末尾当句号。
    private func sinking(_ q: Circle) -> QZChoiceDotLayout.Disc {
        guard let p = q.from, let d = head.dot else { return .init(x: 0, y: 0, r: 0) }
        let k = stage == .bad ? ease(seg(stageTime, 0.46, 0.98)) : 1, r = p.r * (1 + q.swell * 0.62)
        return .init(x: p.x + (d.x - p.x) * k, y: p.y + (d.y - p.y) * k, r: r + (d.r - r) * k)
    }
    /// 圆里的字要缩放多少（圆在变大变小时跟着走）。
    public func labelScale(_ i: Int) -> Double {
        let q = circles[i]
        if q.isDead { return q.from.map { place(i).r / max(1, $0.r) } ?? 0 }
        if q.fromSize > 0, let s = ring.labels[i]?.size, time < regroup + 0.55 { let k = ease(seg(time, regroup, regroup + 0.55)); return q.fromSize / s * (1 - k) + k }
        return place(i).r / ring.r
    }

    // MARK: 手

    public mutating func down(x: Double, y: Double) {
        guard stage == .play, hold == nil, let i = alive.first(where: { let o = place($0); return hypot(o.x - x, o.y - y) < o.r + 4 }) else { return }
        demo = nil; idle = 0; tick = 0; isAtBottom = false
        hold = Hold(index: i, angle: atan2(y - ring.centerY, x - layout.width / 2), wound: turn, goal: turn); circles[i].v = -3; cues.append(.press)
    }
    /// 从哪一边绕下来都行。
    public mutating func move(x: Double, y: Double) {
        guard var h = hold else { return }
        let a = atan2(y - ring.centerY, x - layout.width / 2); var d = a - h.angle; if d > .pi { d -= .pi * 2 }; if d < -.pi { d += .pi * 2 }
        h.angle = a; h.wound += d
        let n = need(h.index), s = h.wound < 0 ? -1.0 : 1.0, far = n * s > 0 ? abs(n) : .pi * 2 - abs(n); var v = min(far, abs(h.wound)); if far - v < 0.12 { v = far }
        h.goal = v * s; hold = h
        let at = v >= far - 0.001, k = Int(v / 0.26); if k != tick { tick = k; cues.append(.tick) }
        if at != isAtBottom { isAtBottom = at; if at { cues.append(.bottom) } }
    }
    public mutating func up(cancelled: Bool = false) {
        guard let h = hold else { return }
        hold = nil; idle = 0; if isAtBottom, !cancelled { choose(h.index) }; isAtBottom = false
    }
    /// 旁白：直接选这个。
    public mutating func choose(_ i: Int) {
        guard stage == .play, circles.indices.contains(i), !circles[i].isDead else { return }
        demo = nil; hold = nil; picked = i; verdict = nil; from = turn; tick = 0; turning = reduced ? 0 : 0.34 + abs(from) * 0.2; stage = .swell; since = time; cues.append(.submit(i))
    }

    // MARK: 问服务器

    public mutating func receive(_ v: QZVerdict) { guard isWaiting else { return }; verdict = v; isUnsent = false }
    public mutating func setUnsent(_ on: Bool) { isUnsent = on }
    /// 没收：放气，圆回原位。
    public mutating func release() { guard isWaiting, let i = picked else { return }; circles[i].swell = 0; picked = nil; isUnsent = false; stage = .play; since = time; idle = 0 }
    /// 外壳要说的话（提示）。空就回到只有题目。
    public mutating func say(_ text: String) { guard text != note, stage == .play || stage == .enter else { return }; swap(text, stop: false, at: time) }

    private mutating func swap(_ text: String, stop: Bool, at: Double) { oldHead = head; note = text; head = layout.head(ring, note: text, stop: stop); headAt = at }

    // MARK: 每一帧

    @discardableResult public mutating func step(_ dt: Double) -> Bool {
        guard !isStopped else { return false }
        time += dt; let t = stageTime, f = feel
        for i in circles.indices { var q = circles[i]; Self.spring(&q.squash, &q.v, hold?.index == i ? (isAtBottom ? 1.1 : 1.05) : 1, 300 * f.k, 15 * f.c, dt); circles[i] = q }
        Self.spring(&headScale, &scaleV, 1, 210, 11, dt); Self.spring(&headTilt, &tiltV, 0, 170, 9, dt)
        if reduced { headScale = 1; headTilt = 0 }
        switch stage {
        case .enter: if t >= Self.enterTime { stage = .play; since = time; idle = 0 }
        case .play: play(dt, f)
        case .swell: swell(t)
        case .bad:
            Self.spring(&sag, &sagV, 0, 230, 8, dt); if let i = picked { circles[i].swell = reduced ? 0 : sag * (1 - seg(t, 0.4, 0.6)) }
            if t > (reduced ? 0.6 : 1.2) { if let i = picked { circles[i].swell = 0 }; picked = nil; stage = isLast ? .over : .play; since = time; idle = 0 }
        case .hit: if t > (reduced ? 0.1 : 1.75) { stage = .seal; since = time; cues.append(.right) }
        case .seal: if t > (reduced ? 0.05 : 1.4) { stage = .settled; isStopped = true; cues.append(.settled) }
        case .over: if t > (reduced ? 0 : 0.5) { headScale = 1; headTilt = 0; isStopped = true; cues.append(.settled) }
        case .settled: break
        }
        return true
    }
    private mutating func play(_ dt: Double, _ f: (k: Double, c: Double)) {
        if let h = hold { turn += (h.goal - turn) * (reduced ? 1 : 1 - exp(-dt * 26)); turnV = 0; return }
        idle += dt
        // 示范：先整整齐齐停着，过一会儿整圈往下带一带再弹回来，没动手就一直隔一阵来一次。
        demo = reduced || alive.isEmpty ? nil : Self.demo(idle: idle)
        let z = demo.map { sin(min(1, $0 * 1.1) * .pi) * 0.42 } ?? 0, side = alive.first.map { need($0) < 0 ? -1.0 : 1.0 } ?? 1
        if reduced { turn = 0 } else { Self.spring(&turn, &turnV, z * side, 70 * f.k, 13 * f.c, dt) }
    }
    private mutating func swell(_ t: Double) {
        guard let i = picked else { return }
        var u = turning > 0 ? min(1, t / turning) : 1; if look == .survival { u = min(1, (u * 7 + 0.3).rounded(.down) / 7) }
        turn = from * (1 - u); turnV = 0; let k = Int(abs(from) * u / 0.26); if k != tick { tick = k; cues.append(.tick) }
        let w = reduced ? 1 : min(1, max(0, (t - turning) / 0.62)), o = 1 - pow(1 - w, 3)
        // 胀满了还没回来：绷着轻轻抖。
        circles[i].swell = w <= 0 ? 0 : reduced ? 0.6 : o * (0.8 + 0.2 * w) + sin(time * 70) * 0.012 * w
        guard w >= 1, let v = verdict else { return }
        turn = 0; since = time
        if v.outcome != .wrong, v.outcome != .ended { burst = place(i); stage = .hit; cues.append(.burst); return }
        let full = circles[i].swell; circles[i].swell = 0
        for j in circles.indices where !circles[j].isDead { let p = place(j); circles[j].fromSize = ring.labels[j]?.size ?? 0; circles[j].from = p }
        isLast = v.outcome == .ended; circles[i].swell = full; circles[i].isDead = true; sag = full; sagV = -7; scaleV = -5; tiltV = 2.2
        regroup = time + (reduced ? -1 : 0.46); ring = layout.ring(alive); swap(v.reply, stop: true, at: regroup); stage = .bad; cues.append(.refused)
    }
    private static func spring(_ x: inout Double, _ v: inout Double, _ to: Double, _ k: Double, _ c: Double, _ dt: Double) { let n = max(1, Int((dt / 0.009).rounded(.up))), h = dt / Double(n); for _ in 0..<n { v += ((to - x) * k - v * c) * h; x += v * h } }
    private func seg(_ t: Double, _ a: Double, _ b: Double) -> Double { min(1, max(0, (t - a) / (b - a))) }
    private func ease(_ k: Double) -> Double { k <= 0 ? 0 : k >= 1 ? 1 : k < 0.5 ? pow(2, 18 * k - 9) / 2 : (2 - pow(2, 9 - 18 * k)) / 2 }
}
