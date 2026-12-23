import Foundation
import SRCore

/// 分类：一笔从上走到下，从句子哪边绕过去就是判断；再用手把它分成两半。照 kinds/sorting/kind.js。
/// 原来在手机上比对的那一步换成问服务器：一动手拉就交这一轮，拉到第一句绷住等回执，
/// 这时多拉的距离记着，回来以后接着裂开。分错的那句由服务器说，说之前看不出来。
public struct QZSortingBoard: Sendable {
    /// draw 画线，pull 可以拉，held 被拽住，back 线退回去，parted 分开了，settled 全部做完，over 没做对就结束，停在被拽住的样子。
    public enum Stage: Equatable, Sendable { case draw, pull, held, back, parted, settled, over }
    public enum Cue: Equatable, Sendable { case turned, passed(Int), submit(QZPayload), stuck, parted, nextRound(Int), settled }
    public struct Row: Equatable, Sendable {
        public let id: String, lines: [String], width: Double, top: Double, bottom: Double
        /// -1 线从左边绕（归右边那类）、1 从右边绕（归左边这一类）、0 还没到。
        public internal(set) var side = 0
        /// 让开多远；线在哪；哪一刻拐的；多烫；拽过没有。
        public internal(set) var shift = 0.0, lineX: Double, turnedAt = 0.0, heat = 0.0, scarred = false
        var goalX: Double?, started = false
    }
    public struct Point: Equatable, Sendable { public var x: Double, y: Double, time: Double, along: Double }

    public private(set) var layout: QZSortingLayout, rows: [Row], stage = Stage.draw, round: Int, cues: [Cue] = []
    /// 画笔尖；裂到哪（沿线的长度和高度）；进场；绷多紧；分开以后的收尾。
    public private(set) var tip: (x: Double, y: Double), front = 0.0, frontY: Double, intro = 0.0, strain = 0.0, finish = 0.0, gold = 0.0, time = 0.0
    /// 左右两半各挪开多少。
    public private(set) var half: (left: Double, right: Double) = (0, 0)
    public private(set) var path: [Point] = [], isDemonstrating = false
    public let bins: [QZItem]
    public private(set) var placement: [String: String]
    private var remaining: [QZItem], raw: (x: Double, y: Double), torn = 0.0, jam: Int?, lock = 0, full = false, backTo = 0.0, wait = 0.0
    private var asked = false, verdict: QZVerdict?, owed = 0.0, idle = 0.0, demoFrom: Double?, unsent = false, goesOn = false
    private struct Finger: Sendable { var last: (x: Double, y: Double), start: (x: Double, y: Double), far = 0.0, drawing: Bool, editing: Bool, near: Bool, left: Bool }
    private var finger: Finger?
    let context: QZContext, measure: QZSortingLayout.Measure
    private var look: Look { context.look }
    private var reduced: Bool { context.reduced }

    public init(bins: [QZItem], items: [QZItem], confirmed: [String: String] = [:], rounds: Int = 0, context: QZContext, measure: @escaping QZSortingLayout.Measure) {
        self.bins = bins; self.context = context; self.measure = measure; placement = confirmed; round = rounds
        remaining = items.filter { confirmed[$0.id] == nil }
        let isWhole = rounds >= bins.count || (rounds == bins.count - 1 && remaining.isEmpty)
        let l = Self.arrange(bins, remaining, isWhole ? bins.count - 2 : rounds, context, measure)
        layout = l; rows = Self.rows(l); tip = (l.middle, l.start); raw = tip; frontY = l.top - 40
        if isWhole { stage = .settled; intro = 1; finish = 1; gold = 1 }
        trace()
    }
    private static func arrange(_ bins: [QZItem], _ items: [QZItem], _ round: Int, _ c: QZContext, _ m: QZSortingLayout.Measure) -> QZSortingLayout {
        let k = min(max(0, round), bins.count - 1)
        return QZSortingLayout(heads: [bins[k].text, bins.dropFirst(k + 1).map(\.text).joined(separator: "\n")], items: items, context: c, measure: m)
    }
    private static func rows(_ l: QZSortingLayout) -> [Row] { l.rows.map { Row(id: $0.id, lines: $0.lines, width: $0.width, top: $0.top, bottom: $0.bottom, lineX: l.middle) } }

    public mutating func takeCues() -> [Cue] { defer { cues = [] }; return cues }
    public var isWaiting: Bool { asked && verdict == nil }
    public var isDragging: Bool { finger != nil }
    /// 现在按下去就收：能画，或者能拉。
    public var isOpen: Bool { finger == nil && (stage == .draw || stage == .pull) }

    // MARK: 手

    public mutating func down(x: Double, y: Double) {
        guard finger == nil, stage == .draw || stage == .pull else { return }
        stopDemo(); idle = 0
        let nearTip = hypot(x - tip.x, y - min(tip.y, layout.bottom))
        finger = Finger(last: (x, y), start: (x, y), drawing: stage == .draw, editing: stage == .pull && !asked && nearTip < 56, near: nearTip < 110, left: x < lineX(at: y))
    }

    public mutating func move(x: Double, y: Double) {
        guard var f = finger else { return }
        var dx = x - f.last.x, dy = y - f.last.y; guard hypot(dx, dy) >= 0.5 else { return }
        f.last = (x, y); let far = hypot(x - f.start.x, y - f.start.y)
        // 画完了又抓住笔尖往回走：接着改线。
        if f.editing, far > 7 { f.editing = false; if y - f.start.y < -abs(x - f.start.x) { f.drawing = true; stage = .draw; f.near = true } }
        if f.drawing {
            if f.near, far > 4 { dx += (x - raw.x - dx) * 0.3; dy += (y - raw.y - dy) * 0.3 }
            finger = f; draw(dx, dy); return
        }
        if far > 6, far > f.far { let g = far - max(6, f.far); f.far = far; finger = f; pull(g) }
        else { if far < f.far - 12 { f.start = (x, y); f.far = 0 }; finger = f }
    }

    public mutating func up(cancelled: Bool = false) {
        guard let f = finger else { return }
        finger = nil; idle = 0
        if !cancelled, full, f.far == 0, hypot(f.last.x - f.start.x, f.last.y - f.start.y) < 7, let i = row(at: f.last.y) { flip(i) }
        if stage == .draw, let last = rows.last, last.side != 0, raw.y > (last.top + last.bottom) / 2 { draw(0, 99) }
        if stage == .draw, full { stage = .pull }
        if stage == .pull, strain > 0.3, !isWaiting, jam != nil { stick() }
    }

    /// 点在这个高度，点到的是哪一句。上下各多收 8，一行字不到 44 点高的收到 44；两句都够得着时取近的。
    public func row(at y: Double) -> Int? {
        var best: (index: Int, far: Double, middle: Double)?
        for (i, r) in rows.enumerated() {
            let reach = max(8, (44 - (r.bottom - r.top)) / 2), far = max(r.top - y, y - r.bottom, 0), middle = abs(y - (r.top + r.bottom) / 2)
            guard far <= reach else { continue }
            if let b = best, b.far < far || (b.far == far && b.middle <= middle) { continue }
            best = (i, far, middle)
        }
        return best?.index
    }

    /// 点一句换边；旁白也用它。点到还没走到的，上面空着的先归这一类。
    public mutating func flip(_ i: Int) {
        guard stage == .draw || stage == .pull, !asked, i >= lock, rows.indices.contains(i) else { return }
        stopDemo(); idle = 0
        for j in lock..<i where rows[j].side == 0 { rows[j].side = 1; rows[j].turnedAt = time }
        rows[i].side = rows[i].side > 0 ? -1 : 1; rows[i].turnedAt = time
        for j in rows.indices where rows[j].side != 0 { let e = edge(rows[j], rows[j].side); rows[j].goalX = rows[j].side < 0 ? (layout.left + e) / 2 + 8 : (layout.right + e) / 2 - 8 }
        let last = rows.lastIndex { $0.side != 0 } ?? 0, all = rows.allSatisfy { $0.side != 0 }
        raw = (rows[last].goalX ?? layout.middle, rows[last].bottom + (all ? 12 : 6)); full = all; stage = all ? .pull : .draw
        if !all { raw.y = min(raw.y, rows[last + 1].top - 8) }
        cues.append(.turned)
    }
    /// 旁白的「分开」。
    public mutating func pullApart() { guard stage == .pull, full else { return }; idle = 0; ask(); owed = 9999 }

    private func gap(_ r: Row) -> Double { min(62, (layout.right - layout.left) / 2 - 17 - r.width / 2) }
    private func push(_ r: Row, _ side: Int) -> Double { side < 0 ? gap(r) : side > 0 ? -gap(r) : 0 }
    private func edge(_ r: Row, _ side: Int) -> Double { side < 0 ? layout.middle - r.width / 2 + gap(r) - 13 : layout.middle + r.width / 2 - gap(r) + 13 }
    private func lineX(at y: Double) -> Double { rows.first { y >= $0.top - 10 && y <= $0.bottom + 10 }?.lineX ?? layout.middle }

    private mutating func draw(_ dx: Double, _ dy: Double) {
        guard let last = rows.last else { return }
        let n = max(1, Int((hypot(dx, dy) / 5).rounded(.up))), low = lock > 0 ? rows[lock - 1].bottom + 8 : layout.start - 6, high = last.bottom + 12
        for _ in 0..<n {
            raw.x = max(layout.left + 14, min(layout.right - 14, raw.x + dx / Double(n))); raw.y = max(low, min(high, raw.y + dy / Double(n)))
            for j in lock..<rows.count {
                let r = rows[j]
                if raw.y < r.top - 7 { rows[j].side = 0; continue }
                guard raw.y <= r.bottom + 5 else { continue }
                if r.side == 0 { rows[j].side = raw.x < layout.middle ? -1 : 1; rows[j].turnedAt = time; cues.append(.turned) }
                else if (raw.x - layout.middle) * Double(r.side) < -30 { rows[j].side = -r.side; rows[j].turnedAt = time; cues.append(.turned) }
                let s = rows[j].side, e = edge(r, s)
                let ideal = s < 0 ? max(layout.left + 16, min(e, (layout.left + e) / 2 + 8)) : min(layout.right - 16, max(e, (layout.right + e) / 2 - 8))
                rows[j].goalX = ideal + ((s < 0 ? min(e, raw.x) : max(e, raw.x)) - ideal) * 0.35
            }
            full = raw.y >= high - 0.5
        }
    }

    // MARK: 拉开

    private mutating func ask() {
        guard !asked else { return }
        asked = true; verdict = nil
        cues.append(.submit(.round(bin: bins[round].id, rows: rows.map(\.id), inside: rows.filter { $0.side > 0 }.map(\.id))))
    }

    private var badRow: Int? {
        guard let v = verdict, v.outcome == .wrong || v.outcome == .ended, let id = v.wrongIDs?.first else { return nil }
        return rows.firstIndex { $0.id == id }
    }

    private mutating func pull(_ distance: Double) {
        guard stage == .pull else { return }
        ask(); var left = distance / 32; let n = rows.count
        while left > 0 {
            let k = Int((torn + 1e-6).rounded(.down)), row = k - 1
            if row >= 0, row < n, isWaiting {
                // 还不知道对错：每一轮都在第一句绷住，松紧和分错时起初一样。
                owed += left * 32; strain = min(0.45, strain + left / 3); torn = min(Double(k) + 0.2, torn + left * 0.1); return
            }
            if row >= 0, row < n, row == badRow {
                jam = row; torn = min(Double(k) + 0.3, torn + left * 0.25); strain = min(1, strain + left / 1.5)
                if strain >= 1 { stick() }; return
            }
            if k > n { return }
            let step = min(left, Double(k) + 1 - torn); torn += step; left -= step
            guard torn >= Double(k) + 1 - 1e-6 else { continue }
            torn = Double(k) + 1; if row >= 0 { cues.append(.passed(row)) }
            if torn >= Double(n + 1) { part(); return }
        }
    }

    public mutating func receive(_ v: QZVerdict) {
        guard isWaiting else { return }
        verdict = v; unsent = false; strain = 0; owed = max(owed, 0.01)
        guard v.outcome == .wrong || v.outcome == .ended else { return }
        // 服务器没说是哪句，或者说的不在画面上：整叠一起松回去，不猜。
        if badRow == nil { stick() } else { owed = max(owed, 9999) }
    }
    /// 没在等回执，外壳就说结束了（过时、次数用完）：停在现在的样子。
    public mutating func end() {
        guard stage == .draw || stage == .pull || stage == .back, !isWaiting else { return }
        stopDemo(); stage = .over; finger = nil; owed = 0; cues.append(.settled)
    }
    public mutating func setUnsent(_ on: Bool) { unsent = on }
    /// 服务器没收：松手，线还在，不算错。
    public mutating func release() { guard isWaiting else { return }; asked = false; owed = 0; strain = 0; torn = 0; stage = .pull; unsent = false }

    private mutating func stick() {
        guard stage == .pull else { return }
        stage = .held; finger = nil; owed = 0; wait = 0; if let j = jam ?? badRow { jam = j; rows[j].scarred = true }; cues.append(.stuck)
    }

    private mutating func part() {
        for r in rows where r.side > 0 { placement[r.id] = bins[round].id }
        // 最后两类一次分完。服务器说还没完，就把剩下那一类单独再分一次。
        goesOn = round == bins.count - 2 && verdict?.outcome == .step && rows.contains { $0.side < 0 }
        if round == bins.count - 2, !goesOn { for r in rows where r.side < 0 { placement[r.id] = bins[round + 1].id } }
        stage = .parted; finger = nil; owed = 0; wait = 0; cues.append(.parted)
    }

    private mutating func advance() {
        guard round < bins.count - 2 || goesOn else { stage = .settled; cues.append(.settled); return }
        remaining = remaining.filter { placement[$0.id] == nil }; round += 1
        layout = Self.arrange(bins, remaining, round, context, measure); rows = Self.rows(layout)
        tip = (layout.middle, layout.start); raw = tip; front = 0; frontY = layout.top - 40; intro = 0; finish = 0; gold = 0; strain = 0; half = (0, 0)
        torn = 0; jam = nil; lock = 0; full = false; asked = false; verdict = nil; goesOn = false; stage = .draw; path = []; cues.append(.nextRound(round))
    }

    // MARK: 每一帧

    @discardableResult public mutating func step(_ dt: Double) -> Bool {
        guard stage != .settled, stage != .over else { return false }
        time += dt; intro = reduced ? 1 : min(1, intro + dt * 2.4)
        let fast = reduced ? 1 : 1 - exp(-dt * 16), slow = reduced ? 1 : 1 - exp(-dt * 9)
        if stage == .held {
            wait += dt
            if wait > (reduced ? 0.1 : 0.5), verdict?.outcome == .ended {
                stage = .over; cues.append(.settled)
            } else if wait > (reduced ? 0.1 : 0.5) {
                // 上面几句服务器说都对，不用重画；从拽住的那句改起。
                let i = jam ?? 0; lock = i; backTo = i > 0 ? rows[i - 1].bottom + 8 : layout.start
                torn = 0; strain = 0; jam = nil; asked = false; verdict = nil; stage = .back
            }
        }
        if stage == .back {
            raw.y = max(backTo, raw.y - dt * (reduced ? 9999 : 900)); full = false
            for j in lock..<rows.count where raw.y < rows[j].top - 7 { rows[j].side = 0 }
            if raw.y <= backTo { stage = .draw; idle = 0 }
        }
        if owed > 0, stage == .pull, !isWaiting { let d = reduced ? owed : min(owed, dt * 700); owed -= d; pull(d) }
        // 前面几类已经把句子分完了，这一轮没有东西可划：自己分开
        if rows.isEmpty, stage == .draw, intro >= 1 { full = true; stage = .pull; pullApart() }
        demonstrate(dt)
        var goal = (x: raw.x, y: raw.y); if full { goal = (raw.x + (layout.middle - raw.x) * 0.3, layout.bottom + 12) }
        for i in rows.indices {
            let r = rows[i]
            if r.side != 0, raw.y >= r.top - 7, raw.y <= r.bottom + 5 { goal.x = r.goalX ?? goal.x }
            rows[i].shift += (push(r, r.side) - r.shift) * slow
            if r.side != 0, let g = r.goalX {
                if !r.started { rows[i].lineX = g; rows[i].started = true } else { rows[i].lineX += (g - r.lineX) * fast }
            } else { rows[i].started = false }
            let hot = i == jam ? strain : r.scarred && look == .survival ? 0.34 : 0
            rows[i].heat = i == jam && strain >= r.heat ? strain : r.heat + (hot - r.heat) * (1 - exp(-dt * 5))
        }
        tip.x += (goal.x - tip.x) * fast; tip.y += (goal.y - tip.y) * fast
        trace(); crack(dt)
        if !isWaiting, jam == nil, stage == .pull { strain = 0 }
        let apart: (x: Double, tug: Double) = (look == .paper ? 9 : look == .survival ? 5 : 0, 0)
        if apart.x > 0 {
            let tug = finger.map { $0.drawing ? 0 : min(7, $0.far * 0.06) } ?? 0, left = finger?.left ?? false
            half.left += (-apart.x * (torn > 0 || stage == .parted ? 1 : 0) - (left ? tug : 0) - strain * 5 - half.left) * slow
            half.right += (apart.x * (torn > 0 || stage == .parted ? 1 : 0) + (left ? 0 : tug) + strain * 5 - half.right) * slow
        }
        if stage == .parted {
            finish = min(1, finish + dt / (reduced ? 0.1 : 1.35)); let t = min(1, max(0, (finish - 0.08) / 0.87)); gold = t * t * (3 - 2 * t)
            if finish >= 1 { wait += dt; if wait > (reduced ? 0.05 : 0.35) { advance() } }
        }
        return true
    }

    /// 裂口走到哪：一句一停，先慢后快。
    private mutating func crack(_ dt: Double) {
        let marks = [layout.top - 26] + rows.map { $0.top - 9 } + [layout.bottom + 250], k = min(marks.count - 1, Int(torn)), part = torn - Double(k)
        var y = k >= marks.count - 1 ? marks[marks.count - 1] : marks[k] + (marks[k + 1] - marks[k]) * (reduced ? part : pow(part, 1.9))
        // 画完还没拉：顶上自己一张一合，告诉他该拉了。没送到时停住。
        if stage == .pull, torn < 0.3, finger == nil, !reduced, !unsent { y += 5 * (1 + sin(time * 3.2)) }
        frontY += (y - frontY) * (reduced ? 1 : 1 - exp(-dt * 13))
        guard let last = path.last else { return }
        if torn <= 0, stage != .pull { front = 0 } else if stage == .parted { front = last.along * 1.02 } else {
            front = last.along
            for (a, b) in zip(path, path.dropFirst()) where b.y >= frontY { front = a.along + (b.along - a.along) * min(1, max(0, b.y - a.y > 0.01 ? (frontY - a.y) / (b.y - a.y) : 1)); break }
        }
    }

    /// 线的样子：从类名中间下来，绕过每一句，拐角磨圆。
    private mutating func trace() {
        var p: [Point] = [Point(x: layout.middle, y: layout.top - 12, time: 0, along: 0), Point(x: layout.middle, y: layout.start - 8, time: 0, along: 0)], next: Row?
        for r in rows {
            guard r.side != 0, full || tip.y > r.bottom + 5 else { next = r; break }
            p.append(Point(x: r.lineX, y: r.top - 5, time: r.turnedAt, along: 0)); p.append(Point(x: r.lineX, y: r.bottom + 5, time: r.turnedAt + 0.06, along: 0))
        }
        if tip.y > p[p.count - 1].y + 1 {
            if let r = next, r.side != 0, tip.y > r.top - 5 { p.append(Point(x: tip.x, y: r.top - 5, time: r.turnedAt, along: 0)) }
            if tip.y > p[p.count - 1].y + 1 { p.append(Point(x: tip.x, y: tip.y, time: time, along: 0)) }
        }
        var q = [p[0]]
        for i in p.indices.dropFirst().dropLast() {
            let a = p[i - 1], b = p[i], c = p[i + 1], la = hypot(b.x - a.x, b.y - a.y), lc = hypot(c.x - b.x, c.y - b.y), k = min(15, la / 2, lc / 2)
            guard k >= 0.5 else { q.append(b); continue }
            for j in 0...4 {
                let z = Double(j) / 4, y = 1 - z, u = k / la, v = k / lc
                let s = (x: b.x + (a.x - b.x) * u, y: b.y + (a.y - b.y) * u), e = (x: b.x + (c.x - b.x) * v, y: b.y + (c.y - b.y) * v)
                q.append(Point(x: y * y * s.x + 2 * y * z * b.x + z * z * e.x, y: y * y * s.y + 2 * y * z * b.y + z * z * e.y, time: b.time, along: 0))
            }
        }
        q.append(p[p.count - 1])
        for i in q.indices.dropFirst() { q[i].along = q[i - 1].along + hypot(q[i].x - q[i - 1].x, q[i].y - q[i - 1].y) }
        path = q
    }

    // MARK: 示范：线自己从第一句右边绕一下、左边绕一下，再退回去。五秒没动再来。

    private mutating func demonstrate(_ dt: Double) {
        guard !reduced, stage == .draw, finger == nil, lock == 0, let r = rows.first, isDemonstrating || rows.allSatisfy({ $0.side == 0 }) else { idle = 0; return }
        if demoFrom == nil { idle += dt; if idle < (time < 5 && round == 0 ? 2.4 : 5) { return }; demoFrom = time; isDemonstrating = true }
        let t = time - (demoFrom ?? time), side = t < 2.5 ? 1 : -1
        guard t < 5 else { stopDemo(); idle = 0; return }
        func ease(_ a: Double, _ b: Double, _ x: Double) -> Double { let u = min(1, max(0, (x - a) / (b - a))); return u * u * (3 - 2 * u) }
        let u = t.truncatingRemainder(dividingBy: 2.5) / 2.5, p = u < 0.5 ? ease(0, 0.5, u) : 1 - ease(0.64, 0.96, u), e = edge(r, side)
        let x = side < 0 ? (layout.left + e) / 2 + 8 : (layout.right + e) / 2 - 8, y = layout.start + (r.bottom + 2 - layout.start) * p
        raw = (layout.middle + (x - layout.middle) * min(1, p * 2.2), y)
        if y >= r.top - 7 { if r.side != side { rows[0].side = side; rows[0].turnedAt = time }; rows[0].goalX = x } else { rows[0].side = 0 }
    }
    private mutating func stopDemo() {
        guard isDemonstrating else { return }
        isDemonstrating = false; demoFrom = nil; rows[0].side = 0; raw = (layout.middle, layout.start)
    }
}
