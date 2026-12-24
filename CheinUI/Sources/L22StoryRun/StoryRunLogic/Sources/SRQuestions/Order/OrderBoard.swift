import Foundation
import SRCore

/// 排序：拖着换位置，排好拿工具从上一路捋到下。照 kinds/order/kind.js。
/// 捋到底才交，一次捋只交一次；半路松手，工具停在原处，不交，接着捋就行。工具在最底下等回执，看不出对错。
/// 回来以后：接不上的缝从上往下一条条裂开；全接上就词显出来、整张长合。
public struct QZOrderBoard: Equatable, Sendable {
    /// enter 落下来，show 工具自己捋一下示范，play 可以动，fallen 有缝裂了、工具掉下去等着，over 没做对就结束，停在裂开的样子，fuse 长合。
    public enum Stage: Equatable, Sendable { case enter, show, play, fallen, over, right, fuse, settled }
    public enum Cue: Equatable, Sendable { case grab, moved, wipe, submit([String]), cracked(Int), refused, right, settled }

    public struct Strip: Equatable, Sendable {
        public let id: String, index: Int
        public internal(set) var slot: Int, y: Double, x = 0.0, turn = 0.0, lift = 0.0, alpha = 0.0
        /// 裂开以后往下让、往旁边错。
        public internal(set) var dropY = 0.0, dropX = 0.0
        /// 上沿、下沿被扯坏多少；裂缝以下的都灭掉。
        public internal(set) var tornTop = 0.0, tornBottom = 0.0, dead = false
        var vy = 0.0
    }
    public private(set) var strips: [Strip], stage: Stage, cues: [Cue] = [], time = 0.0
    /// 工具在哪；捋到哪了（从屏幕算）；捋过的痕迹还剩多少；长合到几成。
    /// 工具还差多少才到手的横位置，排笔跟着歪。
    public var toolLag: Double { toolGoal - toolX }
    public private(set) var toolX: Double, toolY: Double, front: Double, trace = 1.0, fused = 0.0
    /// 裂开的缝：第几条上面 → 什么时候裂的。
    public private(set) var cracks: [Int: Double] = [:]
    /// 条上切着的大字，和它从什么时候起可以出来（负数是还不行）。错过一次以后服务器给 `peek`，判对以后给词，除此以外一直没有。
    public private(set) var word: String?, wordAt = -1.0
    public private(set) var peek: QZPeek?
    /// 判对了词还没到：最多等到什么时候。字刚给：浮出来以前先别往下走。
    private var wordDue: Double?, bloomed = 0.0
    public static let wordPatience = 1.2, bloom = 0.55
    private let given: String?
    private enum Hold: Equatable, Sendable { case tool(Double), strip(Int, Double, Double) }
    private var hold: Hold?, finger = (x: 0.0, y: 0.0), toolV = 0.0, toolGoal: Double, since = 0.0, auto = false, clearing = 0.0
    private var asked = false, verdict: QZVerdict?, judgedAt = 0.0, unsent = false, idle = 0.0, isClosed = false
    let layout: QZOrderLayout, look: Look, reduced: Bool
    static let pad = 10.0

    /// `peek`：以前就错过，打开时已经有的。`word`：打开时就知道的词，多半没有。
    public init(items: [QZItem], confirmed: [String]? = nil, peek: QZPeek? = nil, word: String? = nil, layout: QZOrderLayout, look: Look, reduced: Bool) {
        self.layout = layout; self.look = look; self.reduced = reduced; given = Self.filled(word)
        let n = items.count
        strips = items.enumerated().map { i, item in
            let slot = confirmed?.firstIndex(of: item.id) ?? i, start: Double = switch look { case .stardust: 26 + Double(slot) * 14; case .survival: -30 - Double(n - slot) * 12; default: 40 + Double(slot) * 18 }
            return Strip(id: item.id, index: i, slot: slot, y: layout.top + Double(slot) * layout.row + (reduced || confirmed != nil ? 0 : start), alpha: reduced || confirmed != nil ? 1 : 0)
        }
        stage = confirmed != nil ? .settled : reduced ? .play : .enter
        toolX = layout.left + layout.columnX; toolGoal = toolX; toolY = layout.top + 30; front = layout.top - Self.pad
        if confirmed != nil { fused = 1; front = layout.top + layout.height + 10; self.word = given; wordAt = 0 }
        else if let peek, peek.fits(items.map(\.id)) { self.peek = peek; self.word = peek.text; wordAt = 0 }
    }
    private static func filled(_ word: String?) -> String? { word.flatMap { $0.allSatisfy(\.isWhitespace) ? nil : $0 } }
    /// 这一条露的是整张大字从哪个高度开始的一截。露字跟着条走，不跟着位置走；判对以后位置就是对的。
    public func shift(_ strip: Strip) -> Double {
        let place = verdict?.outcome == .right ? strip.slot : peek?.at[strip.id] ?? strip.slot
        return Double(place) * layout.row
    }
    public static func == (a: Self, b: Self) -> Bool { a.strips == b.strips && a.stage == b.stage && a.toolY == b.toolY && a.front == b.front && a.time == b.time }

    public mutating func takeCues() -> [Cue] { defer { cues = [] }; return cues }
    public var order: [String] { strips.sorted { $0.slot < $1.slot }.map(\.id) }
    public var isDragging: Bool { hold != nil }
    /// 旁白双击以后，工具自己往下捋。
    public var isWiping: Bool { auto }
    public var isWaiting: Bool { asked && verdict == nil }
    /// 交了以后到知道结果之前，谁也不能再挪。裂缝一出来就能去挪条，不用等它裂完。
    public var isLocked: Bool { asked && stage == .play && verdict?.outcome != .wrong }
    /// 交了，还没演到底：在等，或者缝正在裂。
    public var isAsked: Bool { asked && stage == .play }
    /// 该演的都演完了，不会再动。
    public var isDone: Bool { stage == .settled || isClosed }
    /// 示范时第二条自己抬一下：条也能动。减弱动态时一条都不抬。
    public func hop(_ strip: Strip) -> Double {
        guard !reduced, stage == .show, strip.slot == 1 else { return 0 }
        return sin(clamp((time - since - 0.3) / 0.6) * .pi) * 9
    }
    private var rest: Double { layout.top + 30 }
    private var bottom: Double { layout.top + layout.height + 8 + (strips.map(\.dropY).max() ?? 0) }

    // MARK: 手

    public mutating func down(x: Double, y: Double) {
        guard stage == .play || stage == .fallen, hold == nil else { return }
        idle = 0; finger = (x, y)
        if abs(x - toolX) < layout.column / 2 + 10, y > toolY - 70, y < toolY + 24 {
            // 掉下去的工具，一碰就回到上面。
            if stage == .fallen { wipeOff(); return }
            guard !asked else { return }
            hold = .tool(toolY - y); auto = false; return
        }
        guard !isLocked, let i = strips.firstIndex(where: { y >= $0.y && y < $0.y + layout.row }) else { return }
        wipeOff(); hold = .strip(i, strips[i].y - y, x); cues.append(.grab)
    }
    public mutating func move(x: Double, y: Double) { if hold != nil { finger = (x, y) } }
    /// 半路松手只是停下：痕迹和工具都留在原处（kind.js 的 up()）。
    public mutating func up() { hold = nil; idle = 0 }

    /// 旁白：把一条挪到第几位；从头捋到尾。
    public mutating func place(_ i: Int, at slot: Int) {
        guard !isLocked, stage == .play || stage == .fallen, strips.indices.contains(i), strips.indices.contains(slot) else { return }
        idle = 0; wipeOff(); shift(i, to: slot)
    }
    public mutating func wipeAll() { guard stage == .fallen || (stage == .play && !asked) else { return }; wipeOff(); idle = 0; auto = true }

    private mutating func shift(_ i: Int, to k: Int) {
        let a = strips[i].slot; guard a != k else { return }
        for j in strips.indices where j != i {
            if a < k, strips[j].slot > a, strips[j].slot <= k { strips[j].slot -= 1 } else if a > k, strips[j].slot < a, strips[j].slot >= k { strips[j].slot += 1 }
        }
        strips[i].slot = k; cues.append(.moved)
    }

    /// 动了哪一条，刚才捋的就散掉，从头再来。
    private mutating func wipeOff() {
        auto = false; if front > layout.top - Self.pad + 1, clearing == 0 { clearing = 1; cues.append(.wipe) }
        cracks = [:]; asked = false; verdict = nil; stage = .play; since = time
    }

    // MARK: 问服务器

    public mutating func receive(_ v: QZVerdict) {
        guard isWaiting else { return }
        verdict = v; unsent = false; judgedAt = time
        if v.outcome == .right {
            if let known = Self.filled(v.word) ?? given ?? peek?.text { show(known) } else if !layout.hasWord { show(nil) } else { wordDue = time + Self.wordPatience }
        } else if isMiss, let new = v.peek, new.fits(strips.map(\.id)) { peek = new; show(new.text) }
    }
    /// 词比「对」来得晚。已经照没有词的演了，就不再换。
    public mutating func supply(_ late: String?) {
        guard verdict?.outcome == .right, wordDue != nil, let late = Self.filled(late) else { return }
        show(late)
    }
    private mutating func show(_ text: String?) {
        wordDue = nil; word = text
        if wordAt < 0 { wordAt = time; bloomed = reduced ? time : time + Self.bloom }
    }
    /// 没在等回执，外壳就说结束了（过时、次数用完）：没有缝可裂，直接停住。
    public mutating func end() {
        guard [.enter, .show, .play, .fallen].contains(stage), !asked || stage == .fallen else { return }
        for i in strips.indices { strips[i].alpha = 1 }
        stage = .over; since = time; hold = nil; auto = false
    }
    public mutating func setUnsent(_ on: Bool) { unsent = on }
    public mutating func release() { guard isWaiting else { return }; wipeOff(); unsent = false; hold = nil }

    private var isMiss: Bool { verdict?.outcome == .wrong || verdict?.outcome == .ended }
    /// 哪几条缝接不上：服务器给的是缝下面那条。没说就是空的，不猜。
    private var broken: Set<Int> { Set((isMiss ? verdict?.wrongIDs ?? [] : []).compactMap { id in strips.first { $0.id == id }?.slot }.filter { $0 > 0 }) }

    // MARK: 每一帧

    private struct Feel { var k, c, turn, gap, speed, wait, fuse: Double }
    private var feel: Feel {
        switch look {
        case .paper: Feel(k: 150, c: 17, turn: 0.00075, gap: 7, speed: 620, wait: 1.35, fuse: 1.7)
        case .survival: Feel(k: 520, c: 46, turn: 0, gap: 5, speed: 900, wait: 0.3, fuse: 1.45)
        case .cyber: Feel(k: 760, c: 40, turn: 0.0002, gap: 3, speed: 1100, wait: 0.55, fuse: 1.2)
        case .stardust: Feel(k: 58, c: 9.5, turn: 0.0003, gap: 6, speed: 640, wait: 1.3, fuse: 1.9)
        }
    }

    @discardableResult public mutating func step(_ dt: Double) -> Bool {
        guard !isDone else { return false }
        time += dt; let t = time - since
        if let due = wordDue, time >= due { show(nil) }
        switch stage {
        case .enter:
            for i in strips.indices { strips[i].alpha = clamp((t - Double(strips[i].slot) * 0.07) / 0.3) }
            if t > 0.75 { for i in strips.indices { strips[i].alpha = 1 }; stage = .show; since = time }
        case .show:
            let u = clamp(t / 0.95); toolY = rest + sin(u * .pi) * 26
            if u >= 1 { stage = .play; since = time; toolY = rest; clearing = 1 }
        case .play, .fallen: moveTool(dt)
        case .over:
            moveTool(dt)
            // 最后一条缝也裂开了再报
            if t > (reduced ? 0.05 : max(0.9, feel.wait)) { isClosed = true; cues.append(.settled) }
        case .right: if t > (reduced ? 0.05 : feel.wait), wordDue == nil, time >= bloomed { stage = .fuse; since = time }
        case .fuse: fused = reduced ? 1 : clamp(t / feel.fuse); if fused >= 1 { stage = .settled; cues.append(.settled) }
        case .settled: break
        }
        if clearing > 0 {
            clearing -= dt / (look == .cyber ? 0.1 : look == .survival ? 0.22 : 0.32)
            if clearing <= 0 { clearing = 0; front = layout.top - Self.pad }
        }
        trace = clearing > 0 ? clamp(clearing) : 1
        sweep(dt, t); judge(); moveStrips(dt)
        return true
    }

    private mutating func moveTool(_ dt: Double) {
        if case var .tool(d) = hold {
            d *= exp(-dt * 6); hold = .tool(d)
            toolY = max(front > layout.top ? max(rest, front) : rest, min(bottom, finger.y + d))
            toolGoal = layout.left + layout.columnX + max(-14, min(14, finger.x - layout.left - layout.columnX)) * 0.7
        } else if stage == .fallen || stage == .over {
            let out = bottom + 74; toolY += (out - toolY) * (reduced ? 1 : 1 - exp(-dt * 7))
            // 一直没碰：六秒后自己收拾好，工具回到上面。
            if stage == .fallen, time - since > 6 { wipeOff() }
        } else if auto { toolY = min(bottom, toolY + dt * 330) }
        else if front > layout.top, toolY > bottom - layout.row * 0.35 { toolY = bottom }
        else if !(front > layout.top + 2 && clearing == 0) {
            if reduced { toolY = rest; toolV = 0 } else { toolV += ((rest - toolY) * (look == .stardust ? 70 : 150) - toolV * (look == .survival ? 26 : 17)) * dt; toolY += toolV * dt }
            toolGoal = layout.left + layout.columnX
            idle += dt; if idle > 5, !reduced, hold == nil, clearing == 0 { idle = 0; stage = .show; since = time }
        }
        toolX += (toolGoal - toolX) * (1 - exp(-dt * 14))
    }

    /// 捋：痕迹跟着工具走，最快不超过这种材料的速度。
    private mutating func sweep(_ dt: Double, _ t: Double) {
        let showing = stage == .show && t < 0.5, playing = stage == .play && (auto || front > layout.top || { if case .tool = hold { true } else { false } }())
        guard showing || playing, !asked, clearing == 0, front < toolY - 0.5 else { return }
        var next = min(toolY, front + feel.speed * dt)
        if stage == .play, toolY >= bottom - 1, next > bottom - 1 { next = bottom + 2 }
        front = next
        // 前沿过了最底下才算捋完：这时交，只交这一次（kind.js 的 judge() 也在这里）。
        guard stage == .play, next > bottom else { return }
        auto = false; hold = nil; asked = true; verdict = nil; cues.append(.submit(order))
    }

    /// 回执到了：对就停一下再长合；错就等错位的字浮出来，再按捋的快慢从上往下裂。
    private mutating func judge() {
        guard asked, stage == .play, let v = verdict else { return }
        guard isMiss else { stage = .right; since = time; cues.append(.right); return }
        let gone = time - max(judgedAt, bloomed)
        guard gone >= 0 else { return }
        let reach = reduced ? layout.height : gone * feel.speed
        for k in broken.sorted() where cracks[k] == nil && reach >= Double(k) * layout.row { cracks[k] = time; cues.append(.cracked(k)) }
        guard reach >= layout.height else { return }
        stage = v.outcome == .ended ? .over : .fallen; since = time; cues.append(.refused)
    }

    private mutating func moveStrips(_ dt: Double) {
        let f = feel
        if case let .strip(i, d, _) = hold {
            let y = max(layout.top - 14, min(layout.top + layout.height - layout.row + 14, finger.y + d))
            shift(i, to: max(0, min(strips.count - 1, Int(((y - layout.top) / layout.row).rounded()))))
        }
        for i in strips.indices {
            var s = strips[i], mine = false, goal = layout.top + Double(s.slot) * layout.row, slide = 0.0
            if case let .strip(j, d, x0) = hold, j == i { mine = true; goal = max(layout.top - 14, min(layout.top + layout.height - layout.row + 14, finger.y + d)); slide = max(-22, min(22, (finger.x - x0) * 0.35)) }
            if reduced { s.y = goal; s.vy = 0 } else {
                let n = max(2, Int((dt / 0.008).rounded(.up))), h = dt / Double(n), k = f.k * (mine ? 2.4 : 1), c = f.c * (mine ? 1.6 : 1)
                for _ in 0..<n { s.vy += ((goal - s.y) * k - s.vy * c) * h; s.y += s.vy * h }
            }
            if reduced { s.lift = mine ? 1 : 0; s.x = slide; s.turn = 0; strips[i] = s; continue }
            s.lift += ((mine ? 1 : 0) - s.lift) * (1 - exp(-dt * 13)); s.x += (slide - s.x) * (1 - exp(-dt * 12))
            s.turn += (max(-0.045, min(0.045, s.vy * f.turn * (mine ? 1 : 0.5))) + (mine && look == .paper ? 0.008 : 0) - s.turn) * (1 - exp(-dt * 10))
            strips[i] = s
        }
        var drop = 0.0, dead = false
        for i in strips.indices.sorted(by: { strips[$0].slot < strips[$1].slot }) {
            let k = strips[i].slot, since = cracks[k]
            func open(_ at: Double?, _ s: Double) -> Double { at.map { reduced ? 1 : clamp((time - $0) / s) } ?? 0 }
            let a = open(since, look == .survival ? 0.1 : look == .cyber ? 0.08 : 0.9)
            if since != nil { drop += f.gap * a * (look == .survival ? 1 : a * (2 - a)); dead = true }
            let q = stage == .fuse ? 0 : drop
            strips[i].dropY += (q - strips[i].dropY) * (reduced ? 1 : look == .survival ? 0.6 : 1 - exp(-dt * 9))
            strips[i].dropX += ((look == .survival && dead ? (k % 2 == 1 ? 2 : -6) * a : 0) - strips[i].dropX) * (reduced ? 1 : 0.5)
            strips[i].tornTop = open(since, 0.7); strips[i].tornBottom = open(cracks[k + 1], 0.7); strips[i].dead = dead
        }
    }
    private func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
}
