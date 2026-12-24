import Foundation
import SRCore

/// 接着写：手指顺着一句往右写，印刷体一路变成自己的字，写到最后一个字就定了。没有对错。照 kinds/story/kind.js。
/// 写完以后笔迹停着等回执；下一段由服务器给，从写完的句尾长出来。
public struct QZStoryBoard: Equatable, Sendable {
    public enum Stage: Equatable, Sendable { case enter, write, asking, turn, finish, settled }
    public enum Cue: Equatable, Sendable { case press(Int), character(Int), submit(Int), next(String), settled }
    /// 星尘的水纹：哪里，什么时候，多大。
    public struct Ripple: Equatable, Sendable { public var x: Double, y: Double, at: Double, power: Double }

    public private(set) var stage = Stage.enter, cues: [Cue] = [], time = 0.0
    /// 画面上的每一段，从上到下。
    public private(set) var runs: [QZStoryRun] = []
    /// 整页往上走了多少；纸纹跟着故事走了多远；末世那道光亮到几成，从哪亮起。
    public private(set) var scroll = 0.0, paper = 0.0, glow = 0.0, glowAt = QZPoint(195, 400)
    public private(set) var ripples: [Ripple] = []
    /// 正在写的是第几句；写完的都在 `said`。
    public private(set) var current: Int?, said: [QZStorySaid], isUnsent = false
    public private(set) var scene: QZStoryStep, sizes: QZStoryLayout.Sizes
    private struct Finger: Equatable, Sendable { var x: Double, y: Double, from: Double, moved = 0.0 }
    private var finger: Finger?, auto = false, since = 0.0, upAt = -9.0, idle = 0.0, reply: QZVerdict?, memory: [String: [Int: [Double]]] = [:], note = "", shift = 0.0
    let layout: QZStoryLayout, look: Look, reduced: Bool

    /// - earlier: 前几段写过的（杀掉重进时从存着的里面来）。
    public init(step: QZStoryStep, earlier: [QZStorySaid] = [], layout: QZStoryLayout, look: Look, reduced: Bool) {
        scene = step; self.layout = layout; self.look = look; self.reduced = reduced; said = earlier; sizes = layout.fit(step, previous: earlier.last?.text)
        begin(step, previous: earlier.last.map { again($0) })
    }
    public mutating func takeCues() -> [Cue] { defer { cues = [] }; return cues }
    public var isWaiting: Bool { stage == .asking && reply == nil }
    public var isDragging: Bool { finger != nil }
    public var stageTime: Double { time - since }
    public func payload(_ i: Int) -> QZPayload { .branch(index: i, optionID: scene.options[i].id) }
    /// 第 i 句现在的样子；整句的点按区，给旁白用。
    public func option(_ i: Int) -> QZStoryRun? { runs.first { $0.kind == .option(i) } }
    public func frame(_ i: Int) -> QZRect { guard let r = option(i) else { return QZRect(x: 0, y: 0, width: 0, height: 0) }; let h = max(44, r.height + 8); return QZRect(x: r.x - 10, y: r.y + r.height / 2 - h / 2, width: layout.inner + 20, height: h) }
    /// 写了几成（不算替他起好的头）。
    public func progress(_ i: Int) -> Double { option(i).map { min(1, max(0, ($0.written - $0.head) / max(1, $0.length - $0.head))) } ?? 0 }
    /// 这一格还有多湿（1 刚写，慢慢干）。
    public func wet(_ r: QZStoryRun, _ bin: Int) -> Double { exp(-max(0, time - r.inkedAt[bin]) / drying) }
    private var drying: Double { switch look { case .stardust: 1.1; case .paper: 1.5; case .survival: 0.2; case .cyber: 0.3 } }

    // MARK: 手

    public mutating func down(x: Double, y: Double) {
        if stage == .enter { for i in runs.indices { finishEntrance(i) }; stage = .write; since = time }
        guard stage == .write, finger == nil, let i = near(y) else { return }
        auto = false; current = i; finger = Finger(x: x, y: y, from: option(i)!.written); idle = 0; ripple(x, y, 1); cues.append(.press(i))
    }
    public mutating func move(x: Double, y: Double) {
        guard var f = finger else { return }
        f.moved += hypot(x - f.x, y - f.y); f.x = x; f.y = y; finger = f
        if let r = ripples.last, hypot(x - r.x, y - r.y) > 34 { ripple(x, y, 0.55) }
    }
    public mutating func up() { guard finger != nil else { return }; finger = nil; upAt = time; idle = 0 }
    /// 旁白：替他把这一句写完。
    public mutating func write(_ i: Int) { guard stage == .write || stage == .enter, scene.options.indices.contains(i) else { return }; if stage == .enter { for k in runs.indices { finishEntrance(k) }; stage = .write; since = time }; finger = nil; current = i; auto = true; cues.append(.press(i)) }
    private func near(_ y: Double) -> Int? {
        var best: (Int, Double)?
        for r in runs { guard case let .option(i) = r.kind else { continue }; let d = max(0, max(r.y - y, y - r.y - r.height)); if d < 20, d < best?.1 ?? 99 { best = (i, d) } }
        return best?.0
    }
    private mutating func ripple(_ x: Double, _ y: Double, _ k: Double) { guard look == .stardust, !reduced else { return }; ripples.append(Ripple(x: x, y: y, at: time, power: k)); if ripples.count > 6 { ripples.removeFirst() } }

    // MARK: 问服务器

    public mutating func receive(_ v: QZVerdict) { guard isWaiting else { return }; reply = v; isUnsent = false; turnPage() }
    public mutating func setUnsent(_ on: Bool) { isUnsent = on }
    /// 没收：最后几个字退回去，可以接着写，也可以换一句。
    public mutating func release() {
        guard isWaiting, let i = current, let k = index(i) else { return }
        runs[k].written = max(runs[k].head, runs[k].length - 24); stage = .write; since = time; upAt = time; isUnsent = false; idle = 0; auto = false
    }
    /// 提示插在正文和选项之间；写起来就收走。
    public mutating func say(_ text: String) {
        guard text != note, stage == .write || stage == .enter else { return }
        note = text; idle = 0; let old = runs; runs = arranged(runs.first { $0.kind == .previous }, hint: layout.hint(text, sizes))
        for i in runs.indices { if let o = old.first(where: { $0.kind == runs[i].kind }), o.text == runs[i].text { var n = o; _ = n.place(runs[i].y); if current == nil, stage == .write, case .option = n.kind { n.written = n.head }; runs[i] = n } else if runs[i].kind == .body || runs[i].kind == .title { runs[i].written = runs[i].length } }
    }

    // MARK: 一段一段

    private func index(_ i: Int) -> Int? { runs.firstIndex { $0.kind == .option(i) } }
    private func arranged(_ previous: QZStoryRun?, hint: QZStoryRun?) -> [QZStoryRun] { layout.arrange(previous: previous, title: layout.title(scene.title, sizes), body: layout.body(scene.text, sizes), hint: hint, options: scene.options.enumerated().map { layout.option($1.text, $0, sizes) }) }
    private func again(_ s: QZStorySaid) -> QZStoryRun {
        var r = layout.option(s.text, 0, sizes); r.kind = .previous; r.written = r.length + 40; r.inkedAt = r.inkedAt.map { _ in -99 }
        if !s.dwell.isEmpty { let n = r.dwell.count; r.dwell = (0..<n).map { Double(s.dwell[min(s.dwell.count - 1, $0 * s.dwell.count / n)]) / 9 } }
        return r
    }
    private mutating func begin(_ s: QZStoryStep, previous: QZStoryRun?) {
        scene = s; current = nil; reply = nil; note = ""; scroll = 0; glow = 0; auto = false; finger = nil; idle = 0; since = time
        runs = arranged(previous, hint: nil)
        for k in runs.indices { guard case let .option(i) = runs[k].kind else { continue }
            let c = runs[k].lines[0].cells, n = c.count > 2 && QZStoryLayout.neverLast.contains(c[0].char.first!) ? 2 : 1
            runs[k].head = min(c[n - 1].x + c[n - 1].width + (look == .stardust || look == .paper ? 2 : 0), runs[k].length * 0.45); runs[k].gone = 1
            if let d = memory[s.id]?[i], d.count == runs[k].dwell.count { runs[k].dwell = d }
        }
        if reduced { for k in runs.indices { finishEntrance(k) }; stage = .write } else { stage = .enter }
        if s.options.isEmpty || s.terminal { for k in runs.indices { finishEntrance(k) }; stage = .settled }
    }
    private mutating func finishEntrance(_ k: Int) { switch runs[k].kind { case .option: runs[k].gone = 0; if runs[k].written < runs[k].head { ink(k, runs[k].head, 0.004) }; case .body, .title: runs[k].written = runs[k].length; default: break } }

    // MARK: 每一帧

    @discardableResult public mutating func step(_ dt: Double) -> Bool {
        guard stage != .settled else { return false }
        time += dt
        switch stage {
        case .enter: enter()
        case .write: writing(dt)
        case .turn: turning()
        case .finish: finishing(dt)
        case .asking, .settled: break
        }
        return true
    }
    /// 正文从句尾长出来，再是几句话，各自起个头。
    private mutating func enter() {
        let t = stageTime; var lead = 0.0, done = true, n = 0
        for k in runs.indices {
            switch runs[k].kind {
            case .body, .title:
                let v = runs[k].kind == .title ? 620.0 : 1250, s = min(runs[k].length, max(0, t - lead) * v); stamp(k, runs[k].written, s); runs[k].written = s; lead += runs[k].length / v * 0.82; if s < runs[k].length { done = false }
            case .option:
                let u = seg(t - lead * 0.8 - 0.1 - Double(n) * 0.13, 0, 0.5); n += 1; runs[k].gone = 1 - u; if u < 1 { done = false }
                if u > 0.3 { let s = min(runs[k].head, (u - 0.3) / 0.7 * runs[k].head); if s > runs[k].written { ink(k, s, 0.004) } }
            default: break
            }
        }
        if done { for k in runs.indices { finishEntrance(k) }; stage = .write; since = time }
    }
    private mutating func writing(_ dt: Double) {
        let busy = finger != nil || auto
        if busy, !note.isEmpty { say("") } // 提示一收，下面的段都往上挪一格，所以先收再找
        if busy, let i = current, let k = index(i) {
            idle = 0
            let r = runs[k]; var go = 0.0
            if let f = finger {
                var gap = r.aim(f.x, f.y) - r.written
                // 写到行尾，下一行自己先起个头，手再跟下来。
                if gap <= 0, let l = r.lines.first(where: { $0.start > 0 && abs(r.written - $0.start) < 1.5 }) { gap = min(24, 24 + l.start - r.written) }
                go = gap <= 0 ? 0 : gap < 90 ? min(gap, max(gap * min(1, dt * 22), 60 * dt)) : 270 * dt
                // 手走多远才写多远：按住不动只渗一点，按在句尾也不会自己写完。
                go = max(0, min(go, f.moved < 6 ? 90 * dt : go, f.from + 8 + f.moved * 1.6 - r.written))
            } else { go = reduced ? r.length : 520 * dt }
            let was = r.written; ink(k, was + go, dt); glowAt = runs[k].tip
            for l in r.lines { for c in l.cells { let e = l.start + c.x + c.width / 2; if was < e, runs[k].written >= e { cues.append(.character(i)) } } }
            if runs[k].written >= r.length - 5 { commit(i, k); return }
        } else {
            idle += dt
            // 松手一会儿，写到一半的慢慢退回去；这中间可以接着写，也可以换一句。
            if time - upAt > 0.75 { for k in runs.indices { if case .option = runs[k].kind, runs[k].written > runs[k].head { runs[k].written = max(runs[k].head, runs[k].written - dt * (260 + (runs[k].written - runs[k].head) * 1.6)) } } }
        }
        // 写得越多，别的句子退得越多。
        let p = current.map { progress($0) } ?? 0; if !busy, p <= 0 { current = nil }
        for k in runs.indices { if case let .option(j) = runs[k].kind { let g = j == current ? 0 : smooth(p) * 0.62; runs[k].gone += (g - runs[k].gone) * min(1, dt * 9) } }
        demonstrate(busy)
    }
    /// 没动手的时候，几句轮流往前探一小截，一共两次；动过手就不来。
    private mutating func demonstrate(_ busy: Bool) {
        guard !busy, !reduced, upAt < 0, current == nil, idle > 1.4 else { return }
        let q = min(Double(QZStill.demos) - 0.001, (idle - 1.4) / 2.6), turn = Int(q) % max(1, scene.options.count), e = q - q.rounded(.down)
        for k in runs.indices { guard case let .option(i) = runs[k].kind else { continue }
            let g = i == turn && e < 0.62 ? sin(.pi * smooth(e / 0.62)) * min(46, runs[k].length - runs[k].head - 8) : 0, s = runs[k].head + max(0, g)
            stamp(k, runs[k].written, s); runs[k].written = s
        }
    }
    private mutating func commit(_ i: Int, _ k: Int) {
        for n in runs.indices { if case let .option(j) = runs[n].kind { memory[scene.id, default: [:]][j] = runs[n].dwell } }
        runs[k].written = runs[k].length; glowAt = runs[k].tip; runs[k].written = runs[k].length + 40; finger = nil; auto = false; stage = .asking; since = time; ripple(glowAt.x, glowAt.y, 1.3); cues.append(.submit(i))
    }
    private mutating func turnPage() {
        guard let i = current, let k = index(i) else { return }
        for n in runs.indices { runs[n].goneFrom = runs[n].gone }
        var after = ""; if case let .next(s) = reply?.outcome { after = s.text } else { after = reply?.reply ?? "" }
        said.append(QZStorySaid(text: runs[k].text, after: after, fontSize: runs[k].size, lines: runs[k].lines.map(\.text), dwell: runs[k].dwell.map { Int((min(1, max(0, $0)) * 9).rounded()) }))
        stage = .turn; since = time
    }
    private var nextStep: QZStoryStep? { if case let .next(s) = reply?.outcome, !s.terminal, !s.options.isEmpty { return s }; return nil }
    /// 其余几句退掉，纸往上走，写好的这句到页顶，接下一段。
    private mutating func turning() {
        guard let i = current, let k = index(i) else { return }
        let t = stageTime * (reduced ? 6 : 1), fade = smooth((t - 0.55) / 0.5); glow = max(glow, smooth((t - 0.05) / 1.05))
        for n in runs.indices { switch runs[n].kind {
        case .option: if n != k { runs[n].gone = runs[n].goneFrom + (1 - runs[n].goneFrom) * smooth(t / 0.8) }
        case .body, .title: runs[n].gone = fade; runs[n].written = runs[n].length * (1 - fade)
        case .previous, .hint: runs[n].gone = fade } }
        guard let s = nextStep else { if t >= 1.35 { gather(k) }; return }
        scroll = (runs[k].y - layout.top) * smooth((t - 0.95) / 0.75)
        guard t >= 1.72 else { return }
        paper += runs[k].y - layout.top; let done = said.last!; sizes = layout.fit(s, previous: done.text, atMost: sizes.scale)
        var p = again(done); if p.dwell.count == runs[k].dwell.count { p.dwell = runs[k].dwell }
        begin(s, previous: p); cues.append(.next(s.id))
    }
    /// 走到头：写过的每一句按顺序排回来（最多六句），成为留在故事里的那一件。
    private mutating func gather(_ k: Int) {
        let kept = said.suffix(6), old = runs[k]; stage = .finish; since = time; guard kept.count > 1 else { return }
        var y = layout.top, rows = kept.map { again($0) }; for n in rows.indices { y = rows[n].place(y) + 16 }
        while rows.count > 1, y - 16 > layout.bottom { rows.removeFirst(); y = layout.top; for n in rows.indices { y = rows[n].place(y) + 16 } }
        let last = rows.count - 1; if rows[last].dwell.count == old.dwell.count { rows[last].dwell = old.dwell; rows[last].inkedAt = old.inkedAt }
        runs = rows; shift = rows[last].y - old.y; scroll = shift; paper -= shift
    }
    private mutating func finishing(_ dt: Double) {
        for k in runs.indices { for b in runs[k].inkedAt.indices { runs[k].inkedAt[b] -= dt * (reduced ? 120 : 5) } } // 落卡前先干透
        let t = stageTime * (reduced ? 6 : 1), one = said.count == 1; glow = 1; scroll = shift * (1 - smooth(t / 0.8))
        if t >= (one ? 0.35 : 1.15) { scroll = 0; stage = .settled; cues.append(.settled) }
    }

    // MARK: 墨

    private mutating func stamp(_ k: Int, _ a: Double, _ b: Double) { guard b > a else { return }; for n in Int(a / QZStoryRun.bin)...Int(b / QZStoryRun.bin) where n < runs[k].inkedAt.count { runs[k].inkedAt[n] = time } }
    /// 写到 s：经过的格子记下时间，笔尖附近停得越久渗得越多。
    private mutating func ink(_ k: Int, _ s: Double, _ dt: Double) {
        var r = runs[k]; let a = r.written; r.written = min(r.length, max(a, s)); let b0 = Int(a / QZStoryRun.bin), b1 = min(r.dwell.count - 1, Int(r.written / QZStoryRun.bin))
        if r.written > a, b0 <= b1 { for b in b0...b1 { if b > b0 || r.inkedAt[b] < 0 { r.inkedAt[b] = time }; r.dwell[b] = max(r.dwell[b], 0.02) } }
        for d in -8...8 where r.dwell.indices.contains(b1 + d) { let b = b1 + d; r.dwell[b] = min(1, r.dwell[b] + dt * 0.95 * exp(-Double(d * d) / 15)); if look != .survival, -d <= 1 { r.inkedAt[b] = time } }
        runs[k] = r
    }
    private func seg(_ t: Double, _ a: Double, _ b: Double) -> Double { min(1, max(0, (t - a) / (b - a))) }
    private func smooth(_ u: Double) -> Double { let k = min(1, max(0, u)); return k * k * (3 - 2 * k) }
}
