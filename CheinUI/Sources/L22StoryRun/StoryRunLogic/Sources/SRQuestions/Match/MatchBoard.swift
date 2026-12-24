import Foundation
import SRCore

/// 连线：把撕下来的一条推到左边的茬口上。手、弹簧、时间表照 kinds/match/kind.js；
/// 原来在手机上比对的那一步换成问服务器：碰上就交这一对，回执到之前一直贴着、绷着劲，看不出对错。
/// 坐标：x 是屏幕上的点，y 从第一行上沿算。
public struct QZMatchBoard: Equatable, Sendable {
    public enum Cue: Equatable, Sendable { case grab, swap, bit(Int), submit(QZPair), held(Int), refused(Int), sprang(Int), finale, settled }

    public struct Strip: Equatable, Sendable {
        public let id: String
        public internal(set) var slot: Int
        /// 离撕口多远、上沿、转了多少、拿起来多少、透明度。
        public internal(set) var x = 0.0, y: Double, turn = 0.0, lift = 0.0, alpha = 0.0
        public internal(set) var done = false
        var vx = 0.0, vy = 0.0, vr = 0.0, goalX = 0.0, goalY = 0.0, moved = false, dwell = 0.0, freeAt = 0.0
        let restX: Double, restTurn: Double
    }
    public enum Bond: Equatable, Sendable { case open, waiting, right, wrong, springing }
    public struct Row: Equatable, Sendable {
        public let id: String
        public internal(set) var strip: Int?, bond = Bond.open, near = 0.0, contactY: Double
        var since = 0.0, judged: Double?, answer: Bool?, left = 0.0
    }
    /// 给着色器的一行：长合推到多远、多近、多坏、鼓泡、潮、字显出多少、灯亮不亮、模式。
    public struct Mark: Equatable, Sendable { public var grow = 0.0, near = 0.0, bad = 0.0, bulge = 0.0, wet = 0.0, text = 0.0, lamp = 1.0, mode = 0.0 }

    public private(set) var strips: [Strip], rows: [Row], cues: [Cue] = []
    public private(set) var time = 0.0, sheetX = 0.0, alpha = 0.0
    /// 全部合上以后：从最后那行往外漫的一圈，和整张往右挪回来的距离。
    public private(set) var finaleRow: Int?, sweep = 0.0, shift = 0.0
    public private(set) var isSettled = false, selected: Int?
    /// 没做对就结束了：最后那对弹开以后停住，不再问，也碰不动。
    public private(set) var isEnded = false
    private var dragging: Int?, start = (x: 0.0, y: 0.0), origin = (x: 0.0, y: 0.0), sheetV = 0.0, pushingSheet = false, touching = false, tapRow: Int?
    private var queue: [Int] = [], asking: Int?, unsent = false, idle = 0.0, shown = false, isTaught = false, nudge: (strip: Int, until: Double)?
    private var split = false, finaleAt = 0.0, rang = false, autoRow: (strip: Int, row: Int, at: Double)?
    let look: Look, reduced: Bool, layout: QZMatchLayout

    public init(left: [QZItem], right: [QZItem], confirmed: [QZPair] = [], layout: QZMatchLayout, look: Look, reduced: Bool) {
        self.layout = layout; self.look = look; self.reduced = reduced
        let h = layout.row
        // 每条歪得都不一样，但同一题每次一样。
        func wobble(_ i: Int, _ k: Double) -> Double { let v = sin(Double(i + 1) * 12.9898 + k) * 43758.5453; return v - v.rounded(.down) - 0.5 }
        strips = right.enumerated().map { i, item in
            Strip(id: item.id, slot: i, y: Double(i) * h, restX: look == .cyber ? 0 : wobble(i, 1) * 3,
                  restTurn: look == .cyber ? 0 : wobble(i, 2) * (look == .survival ? 0.014 : 0.03))
        }
        rows = left.map { Row(id: $0.id, strip: nil, contactY: h / 2) }
        for pair in confirmed {
            guard let k = rows.firstIndex(where: { $0.id == pair.left }), let i = strips.firstIndex(where: { $0.id == pair.right }) else { continue }
            put(i, at: k); strips[i].y = Double(k) * h; strips[i].done = true
            rows[k].strip = i; rows[k].bond = .right; rows[k].since = -99; rows[k].judged = -99; rows[k].answer = true
        }
        if !rows.isEmpty, rows.allSatisfy({ $0.bond == .right }) { finaleRow = 0; sweep = 4000; shift = 9; isSettled = true; alpha = 1; split = true }
    }

    public static func == (a: Self, b: Self) -> Bool { a.strips == b.strips && a.rows == b.rows && a.time == b.time && a.isSettled == b.isSettled }
    public mutating func takeCues() -> [Cue] { defer { cues = [] }; return cues }
    public var isDragging: Bool { dragging != nil }

    // MARK: 手

    private func locked(_ k: Int) -> Bool { rows.indices.contains(k) && [.waiting, .right, .wrong].contains(rows[k].bond) }
    private func at(_ slot: Int) -> Int? { strips.firstIndex { $0.slot == slot } }
    private func row(of strip: Int) -> Int? { rows.firstIndex { $0.strip == strip && $0.bond != .open } }

    /// 两条换位置。
    private mutating func put(_ i: Int, at slot: Int) {
        guard strips[i].slot != slot else { return }
        if let other = at(slot) { detach(other); strips[other].slot = strips[i].slot }
        strips[i].slot = slot
    }
    private mutating func detach(_ i: Int) {
        if let k = row(of: i), rows[k].bond == .springing { rows[k].bond = .open; rows[k].strip = nil }
    }

    public mutating func down(x: Double, y: Double) {
        guard finaleRow == nil, !isEnded, !touching else { return }
        touching = true; pushingSheet = false; tapRow = nil; start = (x, y); idle = 0; nudge = nil
        let k = Int((y / layout.row).rounded(.down)), i = at(k)
        if x < layout.seam + 4, !(i.map { x > layout.seam + strips[$0].x - 12 } ?? false) { tapRow = k; return }
        guard let i, !strips[i].done, !locked(k) else { return }
        detach(i); dragging = i; origin = (strips[i].x, strips[i].y)
        strips[i].goalX = strips[i].x; strips[i].goalY = strips[i].y; strips[i].moved = false; strips[i].dwell = 0
    }

    public mutating func move(x: Double, y: Double) {
        guard touching else { return }
        let dx = x - start.x, dy = y - start.y, far = hypot(dx, dy)
        if tapRow != nil {
            // 推的是左边那张：跟着让一下，提示要动的是右边。
            if far > 6 { pushingSheet = true; if sheetX < 2 { sheetV += dx * 0.8; start.x = x } }
            return
        }
        guard let i = dragging else { return }
        if !strips[i].moved { guard far > 5 else { return }; strips[i].moved = true; selected = nil; cues.append(.grab) }
        strips[i].goalX = origin.x + dx; strips[i].goalY = origin.y + dy
        guard row(of: i) == nil else { return }
        let slot = max(0, min(strips.count - 1, Int((strips[i].goalY / layout.row).rounded())))
        if slot != strips[i].slot, !locked(slot) { put(i, at: slot); cues.append(.swap) }
    }

    public mutating func up(cancelled: Bool = false) {
        guard touching else { return }
        touching = false; idle = 0
        if let k = tapRow { tapRow = nil; if !pushingSheet, !cancelled { choose(row: k) }; return }
        guard let i = dragging else { return }
        dragging = nil
        let s = strips[i]
        if s.moved, !cancelled, s.slot < rows.count, row(of: i) == nil, rows[s.slot].bond == .open, s.x < 10, abs(s.y - Double(s.slot) * layout.row) < layout.row * 0.5 { bite(i, s.slot) }
        else if !s.moved, !cancelled { choose(strip: i) }
        strips[i].moved = false
    }

    /// 点一下拿起，再点左边一行放过去。旁白也走这两步。
    public mutating func choose(strip i: Int) {
        guard finaleRow == nil, !isEnded, strips.indices.contains(i), !strips[i].done, !locked(strips[i].slot) else { return }
        selected = selected == i ? nil : i; idle = 0; nudge = nil; cues.append(.grab)
    }
    public mutating func choose(row k: Int) {
        guard finaleRow == nil, !isEnded, let i = selected, rows.indices.contains(k), !locked(k) else { return }
        detach(i); put(i, at: k); selected = nil; idle = 0
        autoRow = (i, k, time + (reduced ? 0.02 : 0.34))
    }

    // MARK: 问服务器

    private mutating func bite(_ i: Int, _ k: Int) {
        guard rows[k].bond == .open, !strips[i].done else { return }
        rows[k].strip = i; rows[k].bond = .waiting; rows[k].since = time; rows[k].judged = nil; rows[k].answer = nil; rows[k].contactY = layout.row / 2
        cues.append(.bit(k)); queue.append(k); ask()
    }
    /// 一次只问一对，后推上去的排队。
    private mutating func ask() {
        guard asking == nil, !queue.isEmpty else { return }
        let k = queue.removeFirst(); asking = k
        if let i = rows[k].strip { cues.append(.submit(QZPair(left: rows[k].id, right: strips[i].id))) }
    }
    public mutating func receive(_ verdict: QZVerdict) {
        guard let k = asking else { return }
        asking = nil; unsent = false; rows[k].answer = verdict.outcome == .step || verdict.outcome == .right
        if verdict.outcome == .ended { end() } else { ask() }
    }
    /// 没做对就结束：手里的、选着的、排着队的都放下，等正贴着的那对弹开。
    public mutating func end() {
        guard !isEnded, finaleRow == nil else { return }
        isEnded = true; dragging = nil; touching = false; tapRow = nil; selected = nil; autoRow = nil; nudge = nil
        for i in strips.indices { strips[i].moved = false }
        for k in queue { loosen(k) }
        queue = []
    }
    public mutating func setUnsent(_ on: Bool) { unsent = on }
    /// 服务器没收：松开，不算错。排着队的也一起松开。
    public mutating func release() {
        for k in [asking].compactMap({ $0 }) + queue { loosen(k) }
        asking = nil; queue = []; unsent = false
    }
    private mutating func loosen(_ k: Int) { rows[k].bond = .open; if let i = rows[k].strip { strips[i].vx += 60 }; rows[k].strip = nil }

    // MARK: 每一帧

    /// 碰上以后至少绷多久才揭晓。
    private var hold: Double { Self.hold(look, reduced: reduced) }
    /// 碰上以后绷多久才亮对错。掉心、那句话、宠物都等它，不抢在前面。
    public static func hold(_ look: Look, reduced: Bool) -> Double { if reduced { 0.02 } else { switch look { case .paper: 0.40; case .survival: 0.14; case .stardust: 0.44; case .cyber: 0.30 } } }
    private var drawn: (k: Double, c: Double) { switch look { case .paper: (120, 20); case .survival: (330, 36); case .stardust: (46, 9); case .cyber: (460, 27) } }
    private var gripped: (k: Double, c: Double) { switch look { case .stardust: (260, 25); case .paper: (440, 35); case .survival: (300, 32); case .cyber: (900, 56) } }

    @discardableResult public mutating func step(_ dt: Double) -> Bool {
        guard !isSettled else { return false }
        time += dt; alpha = reduced ? 1 : min(1, time / 0.4)
        if !split, time > (reduced ? 0 : 0.6) { split = true; for i in strips.indices { strips[i].freeAt = time + (reduced ? 0 : Double(strips[i].slot) * 0.085) } }
        demonstrate(dt)
        if let a = autoRow, time >= a.at { autoRow = nil; if strips[a.strip].slot == a.row, dragging != a.strip { bite(a.strip, a.row) } }
        for k in rows.indices where rows[k].bond == .open { rows[k].near = 0; rows[k].strip = nil }
        feelOut(dt)
        for i in strips.indices { move(i, dt) }
        sheetV += (-sheetX * 420 - sheetV * 30) * dt; sheetX += sheetV * dt
        judge(); finish()
        return true
    }

    /// 手里那条靠近茬口：越近越起反应，贴住 0.13 秒就算碰上。
    private mutating func feelOut(_ dt: Double) {
        guard let i = dragging, strips[i].slot < rows.count, row(of: i) == nil else { return }
        let k = strips[i].slot, off = strips[i].y - Double(k) * layout.row
        guard rows[k].bond == .open else { return }
        rows[k].strip = i; rows[k].contactY = layout.row / 2 + off * 0.4
        rows[k].near = clamp(1 - strips[i].x / 24) * clamp(1.3 - abs(off) / (layout.row * 0.5))
        if strips[i].x < 2.5, abs(off) < layout.row * 0.42, hypot(strips[i].vx, strips[i].vy) < 260 {
            strips[i].dwell += dt; if strips[i].dwell > 0.13 { bite(i, k) }
        } else { strips[i].dwell = 0 }
    }

    private mutating func move(_ i: Int, _ dt: Double) {
        var s = strips[i]; let k = row(of: i), bond = k.map { rows[$0].bond } ?? .open, held = dragging == i && bond != .right
        let loose = split && time >= s.freeAt && !s.done
        var tx = loose ? QZMatchLayout.loose + s.restX : 0, ty = Double(s.slot) * layout.row, tr = loose ? s.restTurn : 0, q = drawn
        if let k, bond == .waiting || bond == .right || bond == .wrong {
            tx = 0; ty = Double(k) * layout.row; tr = 0; q = (640, 48)
            if bond == .wrong, held {
                let beat: Double = switch look { case .paper: 31; case .survival: 74; case .stardust: 14; case .cyber: 90 }
                tx = max(0.6, s.goalX * 0.25) + (reduced ? 0 : (look == .paper ? 0.8 : 1.6) * (sin(time * beat) * 0.5 + 0.5))
                ty += reduced ? 0 : sin(time * 43) * 0.5
            }
        } else if held {
            tx = s.slot < rows.count ? max(0, s.goalX) : max(-60, s.goalX); ty = s.goalY; q = gripped
            tr = look == .cyber ? 0 : clamp(abs(s.vy) / 1300) * (s.vy > 0 ? 0.035 : -0.035)
        } else if let n = nudge, n.strip == i, time < n.until { tx = 5 }
        if look == .stardust, !reduced, loose, !held, bond == .open { ty += sin(time * 0.9 + Double(i) * 2) * 1.2; tr += sin(time * 0.7 + Double(i)) * 0.005 }
        if reduced, !held { s.x = tx; s.y = ty; s.turn = tr; s.vx = 0; s.vy = 0; s.vr = 0 } else {
            let n = max(3, Int((dt / 0.006).rounded(.up))), h = dt / Double(n)
            for _ in 0..<n {
                s.vx += ((tx - s.x) * q.k - s.vx * q.c) * h; s.vy += ((ty - s.y) * q.k - s.vy * q.c) * h; s.vr += ((tr - s.turn) * q.k - s.vr * q.c) * h
                s.x += s.vx * h; s.y += s.vy * h; s.turn += s.vr * h
                if s.x < 0, s.slot < rows.count { s.x = 0; s.vx *= look == .survival ? -0.15 : 0 }
            }
        }
        let lift = held && s.moved && bond == .open ? 1 : selected == i ? 0.6 : 0
        s.lift += (lift - s.lift) * min(1, dt * 14); if lift == 0, s.lift < 0.01 { s.lift = 0 }
        // 全部合上以后，多出来的条淡掉。
        let shown = finaleRow != nil && !s.done ? 0 : alpha
        s.alpha += (shown - s.alpha) * (alpha < 1 || reduced ? 1 : min(1, dt * 7)); if abs(shown - s.alpha) < 0.004 { s.alpha = shown }
        strips[i] = s
    }

    private mutating func judge() {
        for k in rows.indices {
            guard let i = rows[k].strip else { continue }
            switch rows[k].bond {
            case .waiting:
                guard time - rows[k].since >= hold, let ok = rows[k].answer else { continue }
                rows[k].judged = time; rows[k].bond = ok ? .right : .wrong
                if ok {
                    if dragging == i { dragging = nil }
                    strips[i].done = true; sheetV = look == .survival ? 60 : 0; cues.append(.held(k))
                    if rows.allSatisfy({ $0.bond == .right }) { finaleRow = k; finaleAt = time }
                } else { cues.append(.refused(k)) }
            case .wrong:
                let t = time - (rows[k].judged ?? time)
                guard t > 0.22, dragging != i || t > 1.5 else { continue }
                if dragging == i { dragging = nil }
                rows[k].bond = .springing; rows[k].left = time
                if !reduced {
                    let kick: Double = switch look { case .paper: 90; case .survival: 760; case .stardust: 110; case .cyber: 360 }
                    strips[i].vx += kick
                    if look == .cyber { strips[i].vy += 70 }
                }
                sheetV = look == .survival ? -90 : look == .cyber ? -30 : 0; cues.append(.sprang(k))
            case .springing where time - rows[k].left > (look == .paper ? 3 : 1.6): rows[k].bond = .open; rows[k].strip = nil
            default: break
            }
        }
    }

    private mutating func finish() {
        if isEnded {
            // 都弹开、停稳了才算演完
            guard time > (reduced ? 0 : 1.8), rows.allSatisfy({ $0.bond == .open || $0.bond == .right }) else { return }
            isSettled = true; cues.append(.settled)
            return
        }
        guard finaleRow != nil else { return }
        let wait = reduced ? 0 : look == .survival || look == .cyber ? 0.7 : 1.1, t = time - finaleAt - wait
        guard t > 0 else { return }
        if !rang { rang = true; cues.append(.finale) }
        sweep = reduced ? 4000 : t * 1150; shift = 9 * smooth(0, 0.6, t)
        if t > (reduced ? 0.1 : look == .stardust ? 1.7 : 1.35) { sweep = 4000; shift = 9; isSettled = true; cues.append(.settled) }
    }

    /// 最上面还没贴上的那条自己往撕口挪一下。开场一次，之后五秒没动再来；咬上过一条（对错都算）就会了，不再教。
    private mutating func demonstrate(_ dt: Double) {
        if let n = nudge, time > n.until { nudge = nil }
        if rows.contains(where: { $0.bond != .open }) { isTaught = true }
        guard !reduced, !isTaught, finaleRow == nil, !isEnded, !touching, selected == nil, asking == nil, autoRow == nil else { idle = 0; return }
        idle += dt
        if idle > (shown ? 5 : 2.2), let i = strips.indices.filter({ !strips[$0].done }).min(by: { strips[$0].slot < strips[$1].slot }) { nudge = (i, time + 0.38); idle = 0; shown = true }
    }

    // MARK: 给画面

    public func mark(_ k: Int) -> Mark {
        let r = rows[k]; var m = Mark(); guard let i = r.strip else { return m }
        let gap = max(0, strips[i].x) * 2
        switch r.bond {
        case .open:
            m.near = look == .stardust ? 0 : r.near
            if look == .paper { m.wet = 34 * r.near; m.bulge = min(gap * 0.46, 13) * r.near * (0.8 + 0.2 * sin(time * 5)) }
        case .waiting:
            // 等回执的样子和最后揭晓前一模一样：不透露对错。没送到时停住。
            let t = min(1, (time - r.since) / hold); m.near = unsent ? 0.5 : 1
            if look == .paper { m.wet = 34 + 24 * t; m.bulge = gap * 0.5 + 2 }
        case .right:
            let t = time - (r.judged ?? 0)
            let speed: Double = switch look { case .paper: 420; case .survival: 700; case .stardust: 460; case .cyber: 1100 }
            let read: Double = switch look { case .paper: 0.95; case .survival: 0.5; case .stardust: 1.3; case .cyber: 0.42 }
            m.mode = 1; m.grow = reduced ? 2000 : t * speed
            m.near = look == .cyber ? 0 : max(0, 1 - t / (look == .survival ? 0.55 : 0.3))
            if look == .paper { m.wet = (58 + 90 * (1 - exp(-t * 2.6))) * (1 - smooth(0.7, 2, t)); m.bulge = 2 }
            m.text = reduced ? 1 : smooth(0.12, read, t)
            if look == .cyber, !reduced, t < 0.36 { m.lamp = sin(t * 95) + sin(t * 61) > -0.1 ? 1 : 0.2 }
        case .wrong, .springing:
            let t = time - (r.judged ?? 0), q = r.bond == .springing ? time - r.left : -1, stuck = q < 0
            m.mode = -1; m.near = look == .stardust || (look == .cyber && q > 0.3) ? 0 : stuck ? 1 : max(0, 1 - q / 0.7)
            m.bad = smooth(0, 0.25, t) * (stuck ? 1 : 1 - smooth(0.35, 1.25, q))
            if look == .paper { m.wet = 58 * (stuck ? 1 : 1 - smooth(1.1, 2.9, q)); m.bulge = stuck ? gap * 0.5 + 1 : q < 0.22 ? min(gap * 0.5 + 1, 22) * (1 - smooth(0.12, 0.22, q)) : 0 }
            if look == .cyber, !reduced { m.lamp = sin(t * 80) + sin(t * 47) > 0.1 + t * 1.6 ? 1 : 0.06 }
        }
        return m
    }

    private func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
    private func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double { let t = clamp((x - a) / (b - a)); return t * t * (3 - 2 * t) }
}
