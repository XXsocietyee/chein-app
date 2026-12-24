import Foundation
import SRCore

/// 一道剧情选择写到哪了。存在本机：杀掉重进时前几段的字迹、做完以后的那一件，都从这里来。
public struct QZStoryRecord: Codable, Equatable, Sendable {
    /// `said` 后面接的是哪一段；写完还没有回执的那一句单放在 `pending`。
    public var step = "", said: [QZStorySaid] = [], pending: QZStorySaid?
    /// 字号的倍数；做完时第一句停在哪。
    public var scale = 1.0, top: Double?
    /// 最后一段的字：回执里没有回应时，跟在写过的几句后面。
    public var title = "", text = "", isDone = false
    /// 是哪一局、哪条路线的。同一道题在不同的局里各记各的；空串就是不分。
    public private(set) var scope = ""
    public init(scope: String = "") { self.scope = scope }
    /// 以前存下的没有 `scope`，也要读得出来。
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        step = try c.decode(String.self, forKey: .step); said = try c.decode([QZStorySaid].self, forKey: .said); pending = try c.decodeIfPresent(QZStorySaid.self, forKey: .pending)
        scale = try c.decode(Double.self, forKey: .scale); top = try c.decodeIfPresent(Double.self, forKey: .top)
        title = try c.decode(String.self, forKey: .title); text = try c.decode(String.self, forKey: .text); isDone = try c.decode(Bool.self, forKey: .isDone)
        scope = try c.decodeIfPresent(String.self, forKey: .scope) ?? ""
    }
    /// 本机按这个名字存。没有范围时就是题的编号，和以前一样。
    public static func key(_ id: String, scope: String = "") -> String { scope.isEmpty ? id : scope + "\u{1F}" + id }

    /// 现在这一段前面写过什么。对不上（换了手机、从头再来）就当没写过。
    public func entering(_ step: QZStoryStep) -> QZStoryRecord {
        var r = QZStoryRecord(scope: scope); r.step = step.id
        guard !isDone else { return r }
        if self.step == step.id { r.said = said } else if var last = pending { last.after = step.text; r.said = said + [last] } // 交过的那句送到了，杀掉以前没来得及记
        return r
    }
}

/// 剧情选择的画面和外壳之间：把手和纸面的动静换成 `QZEvent`，把外壳的 `phase`、新的一段换回给纸面。
/// 没有对错，这里也不判。
public struct QZStoryDesk: Equatable, Sendable {
    /// 末世崩下来的石屑、城市的火星。`page` 是它冒出来时页走到哪。
    public struct Spark: Equatable, Sendable { public var x: Double, y: Double, vx: Double, vy: Double, size: Double, alpha: Double, life: Double, page: Double }
    /// 最后一段的字接在写过的几句下面。
    private struct Tail: Equatable, Sendable { var runs: [QZStoryRun], first: Int, at: Double, shift: Double, paper: Double, isFresh: Bool }

    public private(set) var board: QZStoryBoard, record: QZStoryRecord, sparks: [Spark] = []
    public private(set) var isUnsent = false, isSettled = false
    /// 该念出来的：新的一段、最后一段。
    public private(set) var spoken = ""
    public let layout: QZStoryLayout, look: Look, reduced: Bool
    private var pending: Int?, sawSending = false, sentAt = 0.0, refusals: Int, wasDragging = false
    private var ending: QZStoryStep?, tail: Tail?, extra = 0.0, wave = 0.0, waveFrom = 0.0, veil = 0.0, seed = 7

    public init?(question: QZQuestion, record old: QZStoryRecord?, scope: String = "", context: QZContext, measure: @escaping QZStoryLayout.Measure) {
        guard case let .story(step) = question.body else { return nil }
        var fresh = QZStoryRecord(scope: scope); fresh.step = step.id
        let r = old?.entering(step) ?? fresh
        record = r; look = context.look; reduced = context.reduced; refusals = context.refusals
        layout = QZStoryLayout(context: context, question: question, measure: measure)
        board = QZStoryBoard(step: step, earlier: r.said, layout: layout, look: context.look, reduced: context.reduced)
        record.scale = board.sizes.scale
    }

    public static func canTouch(_ phase: QZSession.Phase) -> Bool { phase.canTouch }
    public var now: Double { board.time + extra }
    /// 手没按着、没有写到一半的、没在等：这时候重新排版不会丢东西。
    public var isCalm: Bool {
        guard pending == nil, !board.isDragging, ending == nil else { return false }
        return board.stage == .enter || (board.stage == .write && board.current == nil)
    }
    public var isWaiting: Bool { pending != nil }

    // MARK: 手

    public mutating func down(x: Double, y: Double, phase: QZSession.Phase) -> [QZEvent] {
        guard Self.canTouch(phase) else { return [] }
        board.down(x: x, y: y); return touched(phase) + drain()
    }
    public mutating func move(x: Double, y: Double) -> [QZEvent] { board.move(x: x, y: y); return drain() }
    public mutating func up() -> [QZEvent] { board.up(); return drain() }
    /// 旁白：替他把第 i 句写完。
    public mutating func write(_ i: Int, phase: QZSession.Phase) -> [QZEvent] {
        guard Self.canTouch(phase) else { return [] }
        board.write(i); return touched(phase) + drain()
    }
    private func touched(_ phase: QZSession.Phase) -> [QZEvent] { if case .wrong = phase { [.touched] } else { [] } }

    // MARK: 外壳

    public mutating func say(_ hint: String) { board.say(hint) }

    public mutating func sync(phase: QZSession.Phase, question: QZQuestion, refusals count: Int) -> [QZEvent] {
        if count != refusals { refusals = count; if pending != nil { letGo() } }
        guard pending != nil else { return drain() }
        switch phase {
        case .sending: sawSending = true; unsent(false)
        case .unsent: sawSending = true; unsent(true)
        case let .ended(v), let .right(v): answer(v)
        case .playing where sawSending:
            if case let .story(step) = question.body, step != board.scene { answer(QZVerdict(.next(step))) } else { letGo() }
        case .wrong where sawSending: letGo()
        default: break
        }
        return drain()
    }
    private mutating func answer(_ v: QZVerdict) {
        pending = nil; unsent(false)
        if case let .next(s) = v.outcome {
            record.step = s.id
            let silent = v.reply.allSatisfy(\.isWhitespace), words = !(s.title + s.text).allSatisfy(\.isWhitespace)
            if s.terminal || s.options.isEmpty, silent, words { ending = s }
        }
        board.receive(v); record.said = board.said; record.pending = nil
    }
    /// 没收：退回去接着写，不算错。
    private mutating func letGo() { pending = nil; unsent(false); record.pending = nil; board.release() }
    private mutating func unsent(_ on: Bool) { isUnsent = on; board.setUnsent(on) }

    // MARK: 每一帧

    public mutating func tick(_ dt: Double) -> [QZEvent] {
        guard !isSettled else { return [] }
        if !board.step(dt) { extra += dt }
        if pending != nil, !sawSending, board.time - sentAt > 0.5 { letGo() } // 外壳没接这一份：松开，不让它一直停着
        let on = pending != nil && !isUnsent && !reduced && board.stageTime > 0.6
        if on, wave < 0.01 { waveFrom = now }
        wave += ((on ? 1 : 0) - wave) * min(1, dt * 5)
        veil = reduced ? (isUnsent ? 1 : 0) : veil + ((isUnsent ? 1 : 0) - veil) * min(1, dt * 8)
        for i in sparks.indices.reversed() {
            sparks[i].x += sparks[i].vx * dt; sparks[i].y += sparks[i].vy * dt; sparks[i].vy += (look == .cyber ? 260 : 150) * dt; sparks[i].vx *= 0.97
            sparks[i].alpha -= dt / sparks[i].life; if sparks[i].alpha <= 0 { sparks.remove(at: i) }
        }
        var events = drain()
        if tail != nil { events += writeTail() } else if board.stage == .settled, !isSettled { events += close() }
        return events
    }

    // MARK: 收尾

    /// 写过的几句排好了。最后一段的字没人替它说，就接在下面写出来；有回应的由外壳显示。
    private mutating func close() -> [QZEvent] {
        guard let s = ending else { return finish(board.runs.first { $0.gone < 0.999 }?.y) }
        var z = board.sizes, rows = board.runs.filter { $0.gone < 0.999 }, fresh = false
        for k in rows.indices { rows[k].kind = .previous; rows[k].gone = 0 }
        let from = rows.last?.y ?? layout.top
        func words() -> [QZStoryRun] { [layout.title(s.title, z), layout.body(s.text, z)].compactMap { $0 } }
        var more = words()
        func tall(_ list: [QZStoryRun]) -> Double { list.reduce(0) { $0 + $1.height } + Double(max(0, list.count - 1)) * 6 + 20 }
        // 放不下：先让最早的几句走上去；只剩一句还放不下，再整页小一号
        var first = 0
        while first < rows.count - 1, rows[first...].reduce(-16, { $0 + $1.height + 16 }) + tall(more) > layout.bottom - layout.top { first += 1 }
        if first == rows.count - 1, let one = rows.last, one.height + tall(more) > layout.bottom - layout.top {
            let quiet = QZStoryStep(id: s.id, title: s.title, text: s.text, options: [])
            z = layout.fit(quiet, previous: one.text, atMost: z.scale); more = words(); fresh = true
            rows = [QZStoryKeep.line(QZStorySaid(text: one.text, after: "", fontSize: z.option, lines: [], dwell: one.dwell.map { Int((min(1, max(0, $0)) * 9).rounded()) }), z, layout)]; first = 0
        }
        // 一句的时候留在写下的地方，够不着底再往上让
        var y = rows.count == 1 ? max(layout.top, min(from, layout.bottom - rows[0].height - tall(more))) : layout.top
        let start = y
        for k in first..<rows.count { y = rows[k].place(y) + 16 }
        var above = start
        for k in (0..<first).reversed() { above -= rows[k].height + 16; _ = rows[k].place(above) }
        y += 4
        for k in more.indices { y = more[k].place(y) + 6 }
        let shift = fresh ? 0 : (rows.last?.y ?? from) - from
        record.scale = z.scale; record.title = s.title; record.text = s.text; spoken = [s.title, s.text].filter { !$0.isEmpty }.joined(separator: "。")
        tail = Tail(runs: rows + more, first: first, at: now, shift: shift, paper: board.paper - shift, isFresh: fresh)
        return writeTail()
    }

    private mutating func writeTail() -> [QZEvent] {
        guard var end = tail else { return [] }
        let t = (now - end.at) * (reduced ? 9 : 1), lead = abs(end.shift) > 1 || end.isFresh ? 0.35 : 0.05; var wait = lead, done = t > 0.5
        for k in end.runs.indices {
            switch end.runs[k].kind {
            case .title, .body:
                let v = end.runs[k].kind == .title ? 620.0 : 1250, s = min(end.runs[k].length, max(0, t - wait) * v), was = end.runs[k].written
                if s > was { for b in Int(was / QZStoryRun.bin)...Int(s / QZStoryRun.bin) where b < end.runs[k].inkedAt.count { end.runs[k].inkedAt[b] = now }; end.runs[k].written = s }
                wait += end.runs[k].length / v * 0.82; if s < end.runs[k].length { done = false }
            default: end.runs[k].gone = k < end.first ? smooth(t / 0.4) : end.isFresh ? 1 - smooth(t / 0.5) : 0
            }
        }
        // 再晾一会儿，字都干了才交出去
        let dry = !end.runs.contains { r in !QZStoryField.isHand(r.kind) && now - (r.inkedAt.max() ?? -9) < (reduced ? 0 : 0.8) }
        tail = end
        guard done, dry else { return [] }
        for k in end.runs.indices { end.runs[k].inkedAt = end.runs[k].inkedAt.map { _ in now - 99 } }
        tail = end
        return finish(end.runs[end.first].y)
    }
    private mutating func finish(_ top: Double?) -> [QZEvent] {
        isSettled = true; sparks = []; record.top = top; record.isDone = true
        return drain() + [.settled]
    }

    // MARK: 画面要的

    /// 这一帧。
    public var scene: QZStoryScene {
        let runs = tail?.runs ?? board.runs, chosen = board.current, along = now - waveFrom
        // 没送到时外壳在最上面放「再交一次」，压着的那几行先淡掉
        let cover = layout.top + 58
        // 减弱动态的示范：不动，第一句已经往前写了一小截
        let sample = reduced && board.stage == .write && chosen == nil && tail == nil
        let tones = runs.map { r -> QZStoryTone in
            var t = QZStoryTone(written: r.written, gone: r.gone)
            if sample, r.kind == .option(0) { t.written = max(t.written, r.head + max(0, min(46, r.length - r.head - 8))) }
            if case let .option(i) = r.kind, i == chosen {
                if wave > 0.01, look != .survival { let trip = r.length + 90, u = along / 1.8; t.wave = wave * 0.55; t.waveAt = (u - u.rounded(.down)) * trip - 45 }
            } else if veil > 0.001, r.y < cover {
                if QZStoryField.isHand(r.kind) { t.gone = max(t.gone, veil * 0.92) } else { t.written = min(t.written, r.length * (1 - veil)) }
            }
            return t
        }
        var s = QZStoryScene(runs: runs, tones: tones, look: look, reduced: reduced, now: now)
        s.scroll = board.scroll; s.paper = board.paper; s.glow = board.glow; s.glowAt = board.glowAt; s.ripples = board.ripples
        // 石头上没有水：等回执时，笔尖边上的裂缝里有一点金在喘气
        if look == .survival, wave > 0.01 { s.glow = max(s.glow, wave * (0.13 + 0.07 * sin(along * 3.2))) }
        if let tail {
            s.glow = 1; s.scroll = tail.shift * (1 - smooth((now - tail.at) * (reduced ? 9 : 1) / 0.5)); s.paper = tail.paper
        }
        if tail != nil || ((board.stage == .finish || board.stage == .settled) && board.said.count > 1), let last = runs.last(where: { QZStoryField.isHand($0.kind) }) {
            s.glowAt = QZPoint(last.x + 200, last.y + last.height / 2) // 几句排回来以后，光从最后一句亮起
        }
        if tail == nil, board.stage != .finish { s.gilt = runs.firstIndex { $0.kind == .previous } }
        return s
    }
    /// 做完以后留下来的那几段，不算让上去的。
    public var final: [QZStoryRun] { (tail?.runs ?? board.runs).filter { $0.gone < 0.999 } }
    /// 没什么在动，可以少画几帧。
    public var isQuiet: Bool {
        guard sparks.isEmpty, tail == nil, !board.isDragging, abs(veil - (isUnsent ? 1 : 0)) < 0.01 else { return false }
        switch board.stage {
        case .settled: return true
        case .asking: return board.stageTime > 4 && (isUnsent || reduced)
        case .write: return reduced && board.current == nil && board.stageTime > 4
        default: return false
        }
    }

    // MARK: 旁白

    public struct Voice: Identifiable, Equatable, Sendable {
        public var id: String, option: Int?, label: String, value: String, frame: QZRect, isButton: Bool
    }
    public var voices: [Voice] {
        let moving = board.stage == .turn || board.stage == .finish
        guard !moving else { return [] }
        return (tail?.runs ?? board.runs).enumerated().compactMap { n, r -> Voice? in
            guard case let .option(i) = r.kind else {
                let name = switch r.kind { case .previous: "你写的："; case .hint: "提示："; default: "" }
                return r.gone < 0.999 && !r.text.isEmpty ? Voice(id: "\(board.scene.id)·字\(n)", option: nil, label: name + r.text, value: "", frame: QZRect(x: r.x, y: r.y, width: layout.inner, height: r.height), isButton: false) : nil
            }
            guard r.gone < 0.999 else { return nil }
            let mine = board.current == i, value: String
            if mine, isUnsent { value = "写好了，没送到" } else if mine, pending != nil { value = "写好了，等结果" } else if mine, board.stage == .settled { value = "写好了" }
            else if mine, board.progress(i) > 0.02 { value = "写到一半" } else { value = "还没写" }
            return Voice(id: "\(board.scene.id)·\(i)", option: i, label: r.text, value: value, frame: board.frame(i), isButton: board.stage == .write || board.stage == .enter)
        }
    }

    // MARK: 动静 → 事件

    private mutating func drain() -> [QZEvent] {
        var out: [QZEvent] = [], ticked = false
        for cue in board.takeCues() {
            switch cue {
            case .press, .settled: break
            case let .character(i):
                // 原型 sound()（kind.js:158）：石头一字一顿（4）、灯管一字一跳（3），一帧里写出几个字也只震一下；纸和水没有
                if look == .survival || look == .cyber, !ticked { ticked = true; out.append(.feel(.tick)); if let r = board.option(i) { puff(r.tip) } }
            case let .submit(i):
                pending = i; sawSending = false; sentAt = board.time
                if let r = board.option(i) { record.pending = QZStorySaid(text: r.text, after: "", fontSize: r.size, lines: r.lines.map(\.text), dwell: r.dwell.map { Int((min(1, max(0, $0)) * 9).rounded()) }) }
                out += [.feel(.snap), .submit(board.payload(i))]
            case .next: record.scale = board.sizes.scale; spoken = [board.scene.title, board.scene.text].filter { !$0.isEmpty }.joined(separator: "。")
            }
        }
        if board.isDragging != wasDragging { wasDragging = board.isDragging; out.append(.dragging(wasDragging)) }
        return out
    }
    private mutating func roll() -> Double { seed = seed * 16807 % 2147483647; return Double(seed) / 2147483647 }
    private mutating func puff(_ at: QZPoint) {
        guard !reduced else { return }
        let neon = look == .cyber
        for _ in 0..<(neon ? 3 : 5) {
            let a = roll() * 6.28, v = neon ? 40 + roll() * 120 : 12 + roll() * 50
            sparks.append(Spark(x: at.x + (roll() - 0.5) * 8, y: at.y + (roll() - 0.5) * 20, vx: cos(a) * v, vy: sin(a) * v - (neon ? 40 : 14),
                                size: neon ? 1.2 + roll() * 1.6 : 0.8 + roll() * 1.7, alpha: neon ? 1 : 0.85, life: neon ? 0.35 + roll() * 0.3 : 0.6 + roll() * 0.5, page: board.scroll))
        }
    }
    private func smooth(_ u: Double) -> Double { let k = min(1, max(0, u)); return k * k * (3 - 2 * k) }
}

/// 做完以后留在故事里的那一件：写过的几句按顺序排着（最多六句），没人说的最后一段接在下面。
public struct QZStoryKeep: Equatable, Sendable {
    /// 四周留多少。
    public static let margin = 12.0
    public var scene: QZStoryScene, top: Double, height: Double

    /// 画面刚做完时直接拿那一页来用，一个像素都不跳。
    public init(final: QZStoryDesk) {
        let old = final.scene
        self.init(final.final, look: final.look, paper: old.paper)
        scene.glow = old.glow; scene.glowAt = old.glowAt; scene.stilled = old.reduced ? old.stilled : old.now
    }
    public init(_ runs: [QZStoryRun], look: Look, paper: Double = 0) {
        var s = QZStoryScene(runs: runs, tones: runs.map { QZStoryTone(written: $0.written, gone: 0) }, look: look, reduced: true, now: 0)
        for k in s.runs.indices { s.runs[k].gone = 0; s.runs[k].inkedAt = s.runs[k].inkedAt.map { _ in -99 } }
        s.paper = paper; s.glow = 9
        scene = s; top = (runs.first?.y ?? 0) - Self.margin; height = max(1, (runs.last.map { $0.y + $0.height } ?? 0) + Self.margin - top)
    }

    /// 从本机存着的来；没有就只有最后选的那一句。
    public init?(question: QZQuestion, answer: QZPayload, record: QZStoryRecord?, context: QZContext, measure: @escaping QZStoryLayout.Measure) {
        guard case let .story(step) = question.body else { return nil }
        var text = ""
        if case let .branch(i, _) = answer, step.options.indices.contains(i) { text = step.options[i].text }
        let layout = QZStoryLayout(context: context, question: question, measure: measure), r = record ?? QZStoryRecord()
        var said: [QZStorySaid] = [], mine = false
        if let last = r.said.last, r.isDone, text.isEmpty || last.text == text { said = r.said; mine = true }
        else if let last = r.pending, last.text == text { said = r.said + [last] }
        else if !text.isEmpty { said = [QZStorySaid(text: text, after: "", fontSize: 0, lines: [], dwell: [])] }
        let z = mine || !r.said.isEmpty ? QZStoryLayout.sizes(r.scale) : layout.fit(step, previous: nil)
        let words = mine ? [layout.title(r.title, z), layout.body(r.text, z)].compactMap { $0 } : []
        var rows = said.suffix(6).map { Self.line($0, z, layout) }
        let below = words.isEmpty ? 0 : words.reduce(20.0) { $0 + $1.height } + Double(words.count - 1) * 6
        while rows.count > 1, rows.reduce(-16, { $0 + $1.height + 16 }) + below > layout.bottom - layout.top { rows.removeFirst() }
        guard !rows.isEmpty else { return nil }
        var y = layout.top, all: [QZStoryRun] = []
        for var row in rows { y = row.place(y) + 16; all.append(row) }
        y += 4
        for var word in words { y = word.place(y) + 6; word.written = word.length; all.append(word) }
        self.init(all, look: context.look)
    }

    static func line(_ s: QZStorySaid, _ z: QZStoryLayout.Sizes, _ layout: QZStoryLayout) -> QZStoryRun {
        var r = layout.option(s.text, 0, z); r.kind = .previous; r.written = r.length + 40; r.inkedAt = r.inkedAt.map { _ in -99 }
        let n = r.dwell.count; if !s.dwell.isEmpty { r.dwell = (0..<n).map { Double(s.dwell[min(s.dwell.count - 1, $0 * s.dwell.count / n)]) / 9 } }
        return r
    }
    public var label: String { scene.runs.map { ($0.kind == .previous ? "你写的：" : "") + $0.text }.joined(separator: "。") }
}

/// 剧情选择里的宠物：没有对错，它不欢呼、不说话，写完以后慢慢走进来，低头闻闻刚写的字，坐在旁边。照 kinds/story/pet.js。
public enum QZStoryPet {
    public static let cue = QZPetCue(right: [], rightAfterMiss: [], wrong: [], waitRight: 1.05, waitWrong: 0)
    /// 每一行字、「继续」的上沿都能当地面，找右边头顶最空的一块；没地方站就不来（nil）。
    /// - lines: 屏幕上要读的每一行字。`button` 是「继续」的上沿。
    public static func floor(lines: [QZRect], width: Double, height: Double, button: Double) -> QZPetSpot? {
        let tall = 112.0, wide = 114.0; var best: (y: Double, by: Double)?
        for y in [button] + lines.filter({ $0.x + $0.width > width - 90 }).map({ $0.y + 3 }) {
            var by = 0.86
            while by >= 0.4999 {
                let free = !lines.contains { $0.x + $0.width > width - 22 - wide * by && $0.y + $0.height > y - tall * by && $0.y < y - 4 }
                if y - tall * by > 100, free { if by > (best?.by ?? 0) + 0.01 { best = (y, by) }; break }
                by -= 0.04
            }
        }
        return best.map { QZPetSpot(right: 4, bottom: height - $0.y, scale: $0.by, sink: 0) }
    }
}
