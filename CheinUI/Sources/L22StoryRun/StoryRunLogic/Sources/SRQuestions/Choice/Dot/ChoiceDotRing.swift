import Foundation
import SRCore

/// 把一个圆拨到最底下、松手，就是选它。它转回去，开始胀；胀到撑满就等回执。
/// 对了胀破屏幕，整屏翻成它的颜色；错了瘪下去，缩成回应末尾的那个句号，剩下的圆让开、变大。
public struct QZChoiceDotRing: Equatable, Sendable {
    public enum Stage: Equatable, Sendable { case enter, play, swell, bad, hit, seal, settled
        /// 没做对就结束了：瘪下去的那个当了句号，停住。
        case over
    }
    public enum Cue: Equatable, Sendable { case press, tick, bottom, submit(Int), burst, refused, right, settled
        /// 多选：按了按钮，交亮着的这几颗。
        case send([Int])
    }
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
    /// 多选才有：点一下就亮着，再点一下灭掉，圆不拨。单选是 nil。
    public private(set) var many: QZChoiceDotMany?
    private struct Hold: Equatable, Sendable { var index: Int, angle: Double, wound: Double, goal: Double, begin = 0.0 }
    private var hold: Hold?, turnV = 0.0, scaleV = 0.0, tiltV = 0.0, since = 0.0, idle = 0.0, isTouched = false, tick = 0, from = 0.0, turning = 0.0, verdict: QZVerdict?, regroup = -9.0, sag = 0.0, sagV = 0.0, burst: QZChoiceDotLayout.Disc?, note = "", isLast = false
    /// 刚点过哪一个：只点没拨，多半是不知道要拨到底下去。`shows` 是示范过几次。
    private var tapped: Int?, shows = 0
    /// 开了掷骰才有点了以后那一次示范。
    public var isDice = false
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
    private var pace: Double { switch look { case .stardust: 1; case .survival: 1.5; case .paper: 1.1; case .cyber: 2 } }

    /// `many`：多选，里面带着上次亮着的那几颗。
    public init(options: Int, confirmed: Int? = nil, many: QZChoiceDotMany? = nil, layout: QZChoiceDotLayout, look: Look, reduced: Bool) {
        self.layout = layout; self.look = look; self.reduced = reduced
        circles = (0..<options).map { Circle(index: $0) }; ring = layout.ring(Array(0..<options)); head = layout.head(ring)
        picked = confirmed; stage = confirmed != nil ? .settled : reduced ? .play : .enter; isStopped = confirmed != nil
        if let many { self.many = many; (ring, head) = layout.arrange(Array(0..<options), note: "") }
    }
    public static func == (a: Self, b: Self) -> Bool { a.stage == b.stage && a.circles == b.circles && a.turn == b.turn && a.time == b.time && a.head == b.head && a.headScale == b.headScale && a.demo == b.demo && a.many == b.many }
    public mutating func takeCues() -> [Cue] { defer { cues = [] }; return cues }
    public var alive: [Int] { circles.filter { !$0.isDead }.map(\.index) }
    /// 等结果等久了，选中的那几颗暗下去几成。
    public var breath: Double { reduced || isUnsent || !isWaiting ? 0 : QZStill.breath(many == nil ? stageTime - turning : many?.time ?? 0) }
    public var isWaiting: Bool { (many.map { $0.state == .hold } ?? (stage == .swell)) && verdict == nil }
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
        return gathered(i, .init(x: x, y: y, r: r))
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
        if many != nil { press(x: x, y: y); return }
        guard stage == .play, hold == nil, let i = alive.first(where: { let o = place($0); return hypot(o.x - x, o.y - y) < o.r + 4 }) else { return }
        demo = nil; idle = 0; isTouched = true; tapped = nil; tick = 0; isAtBottom = false
        hold = Hold(index: i, angle: atan2(y - ring.centerY, x - layout.width / 2), wound: turn, goal: turn, begin: turn); circles[i].v = -3; cues.append(.press)
    }
    /// 从哪一边绕下来都行。
    public mutating func move(x: Double, y: Double) {
        if let m = many { if hypot(x - m.finger.x, y - m.finger.y) > 34 * layout.width / 390 { up(cancelled: true) }; return }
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
        if many != nil { hold = nil; idle = 0; if !cancelled { toggle(h.index) }; return }
        hold = nil; idle = 0; tapped = isDice && !cancelled && abs(h.wound - h.begin) < 0.06 ? h.index : nil
        if isAtBottom, !cancelled { choose(h.index) }; isAtBottom = false
    }
    /// 旁白：直接选这个。多选是点亮、灭掉。
    public mutating func choose(_ i: Int) {
        if many != nil { toggle(i); return }
        guard stage == .play, circles.indices.contains(i), !circles[i].isDead else { return }
        demo = nil; hold = nil; tapped = nil; picked = i; verdict = nil; from = turn; tick = 0; turning = reduced ? 0 : 0.34 + abs(from) * 0.2; stage = .swell; since = time; cues.append(.submit(i))
    }

    // MARK: 问服务器

    public mutating func receive(_ v: QZVerdict) { guard isWaiting else { return }; verdict = v; isUnsent = false }
    public mutating func setUnsent(_ on: Bool) { isUnsent = on }
    /// 没收：放气，圆回原位。
    public mutating func release() {
        if many != nil { letGo(); return }
        guard isWaiting, let i = picked else { return }; circles[i].swell = 0; picked = nil; isUnsent = false; stage = .play; since = time; idle = 0
    }
    /// 外壳要说的话（提示）。空就回到只有题目。
    public mutating func say(_ text: String) { guard text != note, stage == .play || stage == .enter else { return }; if many != nil { rearrange(text, at: time) } else { swap(text, stop: false, at: time) } }

    private mutating func swap(_ text: String, stop: Bool, at: Double) { oldHead = head; note = text; head = layout.head(ring, note: text, stop: stop); headAt = at }

    // MARK: 每一帧

    @discardableResult public mutating func step(_ dt: Double) -> Bool {
        guard !isStopped else { return false }
        time += dt; let t = stageTime, k = pace
        for i in circles.indices { var q = circles[i]; Self.spring(&q.squash, &q.v, hold?.index == i ? (isAtBottom ? 1.1 : 1.05) : 1, 300 * k, QZStill.damping(300 * k), dt); circles[i] = q }
        Self.spring(&headScale, &scaleV, 1, 210, QZStill.damping(210), dt); Self.spring(&headTilt, &tiltV, 0, 170, QZStill.damping(170), dt)
        if reduced { headScale = 1; headTilt = 0 }
        switch stage {
        case .enter: if t >= Self.enterTime { stage = .play; since = time; idle = 0 }
        case .play: if many != nil { together(dt) } else { play(dt) }
        case .swell: swell(t)
        case .bad:
            Self.spring(&sag, &sagV, 0, 230, QZStill.damping(230), dt); if let i = picked { circles[i].swell = reduced ? 0 : sag * (1 - seg(t, 0.4, 0.6)) }
            if t > (reduced ? 0.6 : 1.2) { if let i = picked { circles[i].swell = 0 }; picked = nil; stage = isLast ? .over : .play; since = time; idle = 0 }
        case .hit: if t > (reduced ? 0.1 : 1.75) { stage = .seal; since = time; cues.append(.right) }
        case .seal: if t > (reduced ? 0.05 : 1.4) { stage = .settled; isStopped = true; cues.append(.settled) }
        case .over: if t > (reduced ? 0 : 0.5) { headScale = 1; headTilt = 0; isStopped = true; cues.append(.settled) }
        case .settled: break
        }
        return true
    }
    private mutating func play(_ dt: Double) {
        if let h = hold { turn += (h.goal - turn) * (reduced ? 1 : 1 - exp(-dt * 26)); turnV = 0; return }
        idle += dt
        // 示范：先整整齐齐停着，过一会儿整圈往下带一带再回来；碰过就不来，只点了一个没拨的，两秒后再来一次。一共两次。
        let was = demo
        if let _ = tapped, !reduced, was != nil || shows < QZStill.demos {
            let u = (idle - QZStill.puzzled) / (Self.demoEvery - Self.demoAfter)
            demo = u > 0 && u < 1 ? u : nil
            if u >= 1 { tapped = nil }
        } else {
            demo = reduced || alive.isEmpty || isTouched || idle >= Self.demoEvery * Double(QZStill.demos) ? nil : Self.demo(idle: idle)
        }
        if demo != nil, was == nil { shows += 1 }
        let z = demo.map { sin(min(1, $0 * 1.1) * .pi) * 0.42 } ?? 0, side = (tapped ?? alive.first).map { need($0) < 0 ? -1.0 : 1.0 } ?? 1
        if reduced { turn = 0 } else { Self.spring(&turn, &turnV, z * side, 150 * pace, QZStill.damping(150 * pace), dt) }
    }
    private mutating func swell(_ t: Double) {
        guard let i = picked else { return }
        var u = turning > 0 ? min(1, t / turning) : 1; if look == .survival { u = min(1, (u * 7 + 0.3).rounded(.down) / 7) }
        turn = from * (1 - u); turnV = 0; let k = Int(abs(from) * u / 0.26); if k != tick { tick = k; cues.append(.tick) }
        let w = reduced ? 1 : min(1, max(0, (t - turning) / 0.62)), o = 1 - pow(1 - w, 3)
        // 胀满了还没回来：稳稳停着。
        circles[i].swell = w <= 0 ? 0 : reduced ? 0.6 : o * (0.8 + 0.2 * w)
        guard w >= 1, let v = verdict else { return }
        turn = 0; since = time
        if v.outcome != .wrong, v.outcome != .ended { burst = place(i); stage = .hit; cues.append(.burst); return }
        let full = circles[i].swell; circles[i].swell = 0
        for j in circles.indices where !circles[j].isDead { let p = place(j); circles[j].fromSize = ring.labels[j]?.size ?? 0; circles[j].from = p }
        isLast = v.outcome == .ended; circles[i].swell = full; circles[i].isDead = true; sag = full; sagV = 0; scaleV = -5
        regroup = time + (reduced ? -1 : 0.46); ring = layout.ring(alive); swap(v.reply, stop: true, at: regroup); stage = .bad; cues.append(.refused)
    }
    private static func spring(_ x: inout Double, _ v: inout Double, _ to: Double, _ k: Double, _ c: Double, _ dt: Double) { let n = max(1, Int((dt / 0.009).rounded(.up))), h = dt / Double(n); for _ in 0..<n { v += ((to - x) * k - v * c) * h; x += v * h } }
    private func seg(_ t: Double, _ a: Double, _ b: Double) -> Double { min(1, max(0, (t - a) / (b - a))) }
    private func ease(_ k: Double) -> Double { k <= 0 ? 0 : k >= 1 ? 1 : k < 0.5 ? pow(2, 18 * k - 9) / 2 : (2 - pow(2, 9 - 18 * k)) / 2 }
}

/// 句号多选的状态。照小程序 q-dot/engine/many.js；手和时间在 `QZChoiceDotRing` 里走。
public struct QZChoiceDotMany: Equatable, Sendable {
    public enum State: Equatable, Sendable { case idle, hold, bad, win
        /// 已经并成一颗，后面接单选的胀破。
        case gone
    }
    public internal(set) var state = State.idle, time = 0.0
    public internal(set) var isOn: [Bool], lit: [Double]
    /// 上一次没交上：按钮写「重试」。灭掉一颗就不算了。
    public internal(set) var isLost = false
    /// 并成的那一颗里的字。
    public internal(set) var merged: QZChoiceDotLayout.Block?
    var demo: Int?, demoTime = 0.0, turn = 0, finger = QZPoint(0, 0)

    public static let holdTime = 0.62, mergeTime = 0.62, badTime = 1.2, demoSpan = 1.1
    /// 不动多久示范一次、隔多久再来（q-shell/index.js 的 PACE）。
    static let demoFirst = 3.4, demoEvery = 5.2

    public init(options: Int, on: [Int] = [], isLost: Bool = false) {
        isOn = (0..<options).map { on.contains($0) }; lit = isOn.map { $0 ? 1 : 0 }; self.isLost = isLost
    }
    public var picks: [Int] { isOn.indices.filter { isOn[$0] } }
    /// 并到一起的时候字先淡掉，不叠成一团。
    public var ink: Double { state == .win ? 1 - min(1, max(0, time / 0.28)) : 1 }
    /// 灯还在变、在示范、在等在演。
    public var isBusy: Bool { state != .idle || demo != nil || isOn.indices.contains { lit[$0] != (isOn[$0] ? 1 : 0) } }
}

extension QZChoiceDotRing {
    private var isClosed: Bool { many?.state != .idle || isUnsent || (stage != .play && stage != .enter) }

    private mutating func press(x: Double, y: Double) {
        guard !isClosed, hold == nil, let i = alive.first(where: { let o = place($0); return hypot(o.x - x, o.y - y) < o.r + 4 }) else { return }
        open()
        isAtBottom = false; many?.finger = QZPoint(x, y)
        hold = Hold(index: i, angle: 0, wound: 0, goal: 0)
    }
    /// 开场还没演完就动手：直接到能玩的样子。
    private mutating func open() {
        many?.demo = nil; idle = 0; isTouched = true
        if stage == .enter { stage = .play; since = time }
    }
    private mutating func toggle(_ i: Int) {
        guard var m = many, !isClosed, hold == nil, circles.indices.contains(i) else { return }
        let on = !m.isOn[i]
        m.isOn[i] = on; m.isLost = m.isLost && on
        if reduced { m.lit[i] = on ? 1 : 0 }
        many = m; open()
        circles[i].v = on ? 3.4 : -2.6
        cues.append(on ? .bottom : .tick)
    }
    /// 按了按钮。
    mutating func submit() {
        guard let m = many, !isClosed, !m.picks.isEmpty else { return }
        hold = nil; verdict = nil; many?.demo = nil; many?.isLost = false; enter(.hold)
        cues.append(.send(m.picks))
    }
    /// 没送到以后又交了一次：从头绷起。
    mutating func resent() { if isUnsent, many?.state == .hold { many?.time = 0 }; isUnsent = false }
    /// 杀掉重进：找回来的那几颗已经亮着，直接绷着等。
    mutating func putBack() {
        guard let m = many, m.state == .idle, !m.picks.isEmpty else { return }
        open(); enter(.hold); many?.time = QZChoiceDotMany.holdTime
    }
    private mutating func letGo() {
        guard isWaiting else { return }
        isUnsent = false; many?.isLost = true; idle = 0; enter(.idle)
    }
    private mutating func enter(_ state: QZChoiceDotMany.State) { many?.state = state; many?.time = 0 }
    private mutating func rearrange(_ text: String, at: Double) {
        oldHead = head; note = text; (ring, head) = layout.arrange(alive, note: text); headAt = at
    }
    var said: String { note }

    /// 多选在能玩那一屏里的每一帧：示范、绷着、错、并成一颗。
    private mutating func together(_ dt: Double) {
        guard var m = many else { return }
        m.time += dt
        if m.demo != nil { m.demoTime += dt; if m.demoTime > QZChoiceDotMany.demoSpan { m.demo = nil } }
        if m.state == .idle, hold == nil, !reduced {
            idle += dt
            let off = m.isOn.indices.filter { !m.isOn[$0] }
            if idle >= QZChoiceDotMany.demoFirst, !isTouched, m.turn < QZStill.demos {
                idle -= QZChoiceDotMany.demoEvery
                if !off.isEmpty { m.demo = off[m.turn % off.count]; m.demoTime = 0; m.turn += 1 }
            }
        }
        many = m
        switch m.state {
        case .hold:
            guard let v = verdict, m.time >= (reduced ? 0.05 : QZChoiceDotMany.holdTime) else { break }
            verdict = nil
            guard v.outcome == .wrong || v.outcome == .ended else { enter(.win); break }
            isLast = v.outcome == .ended
            for i in m.picks { many?.isOn[i] = false; circles[i].v = -7 }
            scaleV = -5; enter(.bad)
            rearrange(v.reply, at: time + (reduced ? -1 : 0.3)); cues.append(.refused)
        case .bad:
            guard m.time > (reduced ? 0.05 : QZChoiceDotMany.badTime) else { break }
            enter(.idle); idle = 0
            if isLast { stage = .over; since = time }
        case .win:
            guard m.time > (reduced ? 0.02 : QZChoiceDotMany.mergeTime) else { break }
            let one = layout.merged(ring, m.picks.map { layout.options[$0] }.joined(separator: "、"))
            many?.merged = one.label; burst = one.disc; enter(.gone)
            for i in circles.indices { circles[i].isDead = true }
            stage = .hit; since = time; cues.append(.burst)
        case .idle, .gone: break
        }
        guard var now = many else { return }
        let k = reduced ? 1 : 1 - exp(-dt * (now.state == .win ? 7 : 13))
        for i in now.lit.indices {
            let hint = now.demo == i ? sin(.pi * min(1, now.demoTime / QZChoiceDotMany.demoSpan)) * 0.62 : 0
            let to = now.state == .win ? 0 : now.isOn[i] ? 1 : hint
            now.lit[i] += (to - now.lit[i]) * k
            if abs(to - now.lit[i]) < 0.004 { now.lit[i] = to }
        }
        many = now
    }

    /// 对了，亮着的往正中并，没亮的缩没。
    private func gathered(_ i: Int, _ o: QZChoiceDotLayout.Disc) -> QZChoiceDotLayout.Disc {
        guard let m = many else { return o }
        var o = o
        func inOut(_ x: Double) -> Double { let v = min(1, max(0, x)); return v < 0.5 ? 4 * v * v * v : 1 - pow(-2 * v + 2, 3) / 2 }
        if m.state == .win, m.isOn[i] {
            let u = inOut(m.time / QZChoiceDotMany.mergeTime)
            o.x += (layout.width / 2 - o.x) * u; o.y += (ring.centerY - o.y) * u; o.r += (min(ring.r * 1.5, 150) - o.r) * u
        } else if m.state == .win { o.r *= 1 - inOut(m.time / 0.4) }
        return o
    }
}
