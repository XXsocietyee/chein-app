import Foundation
import SRCore

/// 照片题进来以前等照片。
public enum QZImageWait {
    /// 最多等多久。故事页收走站卡以后 1.5 秒题没开就把卡放回来（`StoryPageView.tell`），要比它短。
    public static let limit = 1.2
}

/// 选图：手指贴着图看，镜片在手指上方打开；绕一张图画一圈，圈合上就是回答。照 kinds/image/kind.js。
/// 圈合上以后等回执：圈稳稳留着，慢慢呼吸，对错都看不出来。
public struct QZImageBoard: Equatable, Sendable {
    public enum Stage: Equatable, Sendable { case play, asking, wrong, right, settled }
    public enum Cue: Equatable, Sendable { case pen, submit(Int), refused, right, settled }
    /// 镜片：圆心、半径、看的是哪一点。
    public struct Lens: Equatable, Sendable { public var x = 0.0, y = 0.0, radius = 0.0, atX = 0.0, atY = 0.0; var toX = 0.0, toY = 0.0, to = 0.0, hold = 0.0 }
    /// 对了以后整张推到哪：先放大再挪。
    public struct Camera: Equatable, Sendable { public var x = 0.0, y = 0.0, zoom = 1.0 }

    public private(set) var stage = Stage.play, cues: [Cue] = [], time = 0.0, lens = Lens()
    /// 正在画的、或者合上了的那一圈；墨还剩多少。
    public private(set) var stroke: [QZLoop.Dot] = [], ink = 1.0, isClosed = false
    /// 圈的是哪张。错过的每一张都留着旧样子（0 到 1）。
    public private(set) var picked: Int?, spoiled: [Double]
    /// 着色器的钟：对了多久、坏了多久、别的图还剩多少、进场几成、手的动静。
    public private(set) var won = 0.0, broken = 0.0, others = 1.0, shown = 0.0, touch = 0.0, camera = Camera()
    /// 笔尖在哪，圈从哪合上。
    public private(set) var tip = QZPoint(0, 0), join = QZPoint(0, 0)
    public private(set) var isUnsent = false
    /// 没做对就结束了：坏完停住，不再让圈。
    public private(set) var isEnded = false
    private enum Mode: Equatable, Sendable { case undecided, look, pen }
    private struct Hand: Equatable, Sendable { var mode: Mode, start: QZPoint, at: Double, length = 0.0, spoiled = false, points: [QZLoop.Dot] }
    private enum Demo: Equatable, Sendable { case none, lens(Double), pen(Double) }
    private var hand: Hand?, demo: Demo, fading = false, idle = 0.0, since = 0.0, turn = 0, isTouched = false, end = Camera()
    /// 刚点过哪一张：只点没圈，多半是不知道要圈起来。
    private var tapped: Int?
    /// 开了掷骰才有点了以后那一次示范。
    public var isDice = false
    let layout: QZImageLayout, look: Look, reduced: Bool, optionIDs: [String]
    private(set) var replyHeight: Double

    /// - confirmed: 做完了再进来，圈着的是第几张。
    /// - replyHeight: 回应大概多高，对了以后图停在它上面；没有就给 0。
    public init(items: [QZItem], confirmed: Int? = nil, layout: QZImageLayout, look: Look, reduced: Bool, replyHeight: Double = 0) {
        self.layout = layout; self.look = look; self.reduced = reduced; self.replyHeight = replyHeight; optionIDs = items.map(\.id)
        spoiled = Array(repeating: 0, count: items.count); demo = confirmed == nil && items.count > 1 ? .lens(0) : .none
        if reduced { shown = 1 }
        if let i = confirmed, layout.photos.indices.contains(i) { picked = i; stroke = QZLoop.around(layout.photos[i], i, look: look); isClosed = true; stage = .settled; shown = 1; won = 3; others = 0; frame(i); camera = end }
    }
    public mutating func takeCues() -> [Cue] { defer { cues = [] }; return cues }
    public var isWaiting: Bool { stage == .asking }
    public var isDragging: Bool { hand != nil }
    public var isDemonstrating: Bool { demo != .none }
    public func payload(_ i: Int) -> QZPayload { .pick(index: i, optionID: optionIDs[i]) }

    // MARK: 手

    public mutating func down(x: Double, y: Double) {
        // 错的那一下还没演完，手已经画下一笔：让手先走。
        if stage == .wrong, !isEnded, time - since > 0.8 { rest() }
        guard stage == .play, hand == nil else { return }
        stopDemo(); idle = 0; isTouched = true; tapped = nil; let p = QZPoint(x, y), i = layout.hit(p); tip = p
        hand = Hand(mode: i.map { layout.photos[$0].reach(p) < 0.8 } == true ? .look : .undecided, start: p, at: time, points: [.init(x, y, QZLoop.width(look, speed: 0, at: 0))])
        if hand!.mode == .look { open(p) }
    }
    public mutating func move(x: Double, y: Double) {
        guard var h = hand, stage == .play else { return }
        let p = QZPoint(x, y), q = h.points.last!, v = hypot(x - q.x, y - q.y); tip = p; touch = 1
        if h.mode == .undecided, hypot(x - h.start.x, y - h.start.y) > 5 { h.mode = .pen; wipe(); cues.append(.pen) }
        if h.mode == .look { open(p) }
        guard v >= 2.6 else { hand = h; return }
        h.points.append(.init(x, y, q.r + (QZLoop.width(look, speed: v, at: h.points.count) - q.r) * 0.35)); h.length += v
        if h.mode == .pen { stroke = h.points }
        hand = h
        if h.mode == .look, h.length < 200 { return }
        switch QZLoop.find(h.points, layout.photos, need: 5.75, inner: h.mode == .look ? 0.62 : 0.42) {
        case .two: hand!.spoiled = true
        case let .one(i, from): if !h.spoiled { shut(i, h.points, from) }
        case .none: break
        }
    }
    public mutating func up(cancelled: Bool = false) {
        guard let h = hand else { return }
        hand = nil; idle = 0; guard stage == .play else { return }
        if h.mode == .pen {
            // 差一点没合上也算。
            if !cancelled, !h.spoiled, case let .one(i, from) = QZLoop.find(h.points, layout.photos, need: 4.95, inner: 0.42) { shut(i, h.points, from) } else { fading = true }
        } else if time - h.at < 0.26, h.length < 12, !cancelled {
            if let i = layout.hit(h.start) { open(h.start); tapped = !isDice || spoiled[i] > 0 ? nil : i }; lens.hold = time + 1.3
        } else { lens.to = 0 }
    }
    /// 旁白：圈第几张。
    public mutating func choose(_ i: Int) {
        if stage == .wrong, !isEnded { rest() }
        guard stage == .play, layout.photos.indices.contains(i) else { return }
        stopDemo(); tapped = nil; hand = nil; shut(i, QZLoop.around(layout.photos[i], i, look: look), 0)
    }

    private mutating func open(_ p: QZPoint) {
        let r = 62.0, roof = 78.0; var y = p.y - r - 26, x = p.x
        if y < roof + r { y = roof + r; x += (p.x < layout.width / 2 ? 1 : -1) * smooth(r + 30, r - 30, p.y - y) * (r + 34) }
        lens.toX = min(layout.width - 10 - r * 0.7, max(10 + r * 0.7, x)); lens.toY = y
        if lens.radius < 3 { lens.x = p.x; lens.y = p.y - 10 }
        lens.atX = p.x; lens.atY = p.y; lens.to = r; lens.hold = 0
    }
    private mutating func wipe() { stroke = []; ink = 1; fading = false; isClosed = false }
    private mutating func shut(_ i: Int, _ points: [QZLoop.Dot], _ from: Int) {
        let Q = QZLoop.close(points, from: from, around: layout.photos[i]); hand = nil; lens.to = 0; lens.hold = 0; wipe()
        stroke = Q; isClosed = true; picked = i; join = QZPoint(points[from].x, points[from].y); stage = .asking; since = time; cues.append(.submit(i))
    }
    private mutating func stopDemo() { if demo != .none { demo = .none; lens.to = 0; if !stroke.isEmpty { fading = true }; turn += 1 } }

    // MARK: 问服务器

    public mutating func receive(_ v: QZVerdict) {
        guard isWaiting, let i = picked else { return }
        isUnsent = false; since = time
        // 没做对就结束（次数用完、过时）也是错
        isEnded = v.outcome == .ended
        if v.outcome == .wrong || isEnded { stage = .wrong; cues.append(.refused) } else {
            if !v.reply.isEmpty { replyHeight = QZImageStill.replyHeight(v.reply) }
            frame(i); stage = .right; cues.append(.right)
        }
    }
    public mutating func setUnsent(_ on: Bool) { isUnsent = on }
    /// 没收：圈自己退掉，不算错。
    public mutating func release() { guard isWaiting else { return }; stage = .play; picked = nil; isUnsent = false; fading = true; idle = 0 }

    /// 错过的图留一点旧样子，圈退掉，接着找。
    private mutating func rest() { if let i = picked { spoiled[i] = [.stardust: 0.3, .paper: 0.5, .survival: 0.5, .cyber: 0.6][look] ?? 0.5 }; broken = 0; picked = nil; wipe(); stage = .play; idle = 0 }

    // MARK: 每一帧

    /// 对了以后图和圈一起推近，停在回应上面。
    private mutating func frame(_ i: Int) {
        let f = QZImageStill.frame(layout.photos[i], stroke, width: layout.width, bottom: layout.bottom, reply: replyHeight)
        end = Camera(x: (layout.width - f.box.width * f.zoom) / 2 - f.box.x * f.zoom, y: f.top - f.box.y * f.zoom, zoom: f.zoom)
    }
    @discardableResult public mutating func step(_ dt: Double) -> Bool {
        guard stage != .settled else { return false }
        time += dt; let t = time - since; shown = min(1, shown + dt * (reduced ? 99 : 2.6))
        if stage == .play { play(dt) }
        if lens.hold > 0, time > lens.hold { lens.to = 0; lens.hold = 0 }
        let k = 1 - exp(-dt * (reduced ? 99 : lens.to > 0 ? 13 : 20))
        lens.radius += (lens.to - lens.radius) * k
        if lens.to > 0 { lens.x += (lens.toX - lens.x) * k; lens.y += (lens.toY - lens.y) * k } else if lens.radius > 0.5 { lens.y += (lens.atY - 10 - lens.y) * k * 0.5 } else { lens.radius = 0 }
        if fading { ink -= dt * (look == .cyber ? 4 : 2.1); if ink <= 0 { wipe() } }
        touch = hand != nil ? 1 : max(0, touch - dt * 1.6)
        switch stage {
        case .wrong: broken = reduced ? 0.9 : max(0.001, t); if t > (reduced ? 0.9 : 1.65) { rest(); if isEnded { stage = .settled; cues.append(.settled) } }
        case .right:
            won = reduced ? 3 : max(0.001, t); others = 1 - smooth(0.5, 1.25, won)
            let u = min(1, max(0, (won - 0.95) / 1.25)), e = ((1 - pow(1 - u, 3)) + u * u * (3 - 2 * u)) / 2, z = pow(end.zoom, e), f = abs(end.zoom - 1) < 1e-6 ? e : (z - 1) / (end.zoom - 1)
            camera = Camera(x: end.x * f, y: end.y * f, zoom: z)
            if won >= 2.75 { won = 3; others = 0; camera = end; stage = .settled; cues.append(.settled) }
        default: break
        }
        return true
    }

    private mutating func play(_ dt: Double) {
        if var h = hand { if h.mode == .undecided, time - h.at > 0.17, layout.hit(h.start) != nil { h.mode = .look; hand = h; open(tip) }; return }
        switch demo {
        case .none:
            idle += dt; if idle > 5, reduced || !isTouched && turn < QZStill.demos, !fading, lens.to == 0, !layout.photos.isEmpty { demo = reduced ? .lens(0) : .pen(0) }
            // 点了一张停在那儿：两秒后把那一张圈给他看，还是最多两次。
            else if tapped != nil, !reduced, idle >= QZStill.puzzled, turn < QZStill.demos, !fading, lens.to == 0 { demo = .pen(0) }
        case let .lens(t0):
            let t = t0 + dt; demo = .lens(t)
            // 减弱动态：大半圈直接摆着，手碰上才退掉；手放开五秒没动，再摆下一张。
            if reduced { if stroke.isEmpty { let i = turn % layout.photos.count; stroke = Array(QZLoop.around(layout.photos[i], i, look: look).prefix(66)) }; return }
            guard t > 0.55 else { return }
            if t < 2.05 { let a = layout.photos[0], b = layout.photos[1], u = smooth(0.25, 1.3, t - 0.55); open(QZPoint(a.x - a.halfWidth * 0.3 + (b.x + b.halfWidth * 0.2 - a.x + a.halfWidth * 0.3) * u, a.y + (b.y - a.y) * u)) } else { lens.to = 0; demo = .pen(0) }
        case let .pen(t0):
            let t = t0 + dt, i = tapped ?? turn % layout.photos.count; demo = .pen(t); if t0 == 0 { wipe() }
            let k = Int(smooth(-0.15, 1.2, t) * 64); stroke = Array(QZLoop.around(layout.photos[i], i, look: look).prefix(k + 1))
            if let p = stroke.last { tip = p.p; touch = max(touch, 0.4) }
            if t > 1.45 { demo = .none; tapped = nil; fading = true; turn += 1; idle = 0 }
        }
    }
    private func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double { let u = min(1, max(0, (x - a) / (b - a))); return u * u * (3 - 2 * u) }
}
