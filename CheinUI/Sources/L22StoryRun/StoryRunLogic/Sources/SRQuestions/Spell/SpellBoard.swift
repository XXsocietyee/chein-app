import Foundation
import SRCore

/// 手摸过的痕迹：一张粗格子，每格 0 到 1。四种材料的手感照 kit/mat.js 的 touch、step。给着色器当贴图用。
public struct QZRubField: Equatable, Sendable {
    /// 一格 2 点（原型是 2 倍图的 4 像素）。
    public static let grain = 2.0
    public let columns: Int, rows: Int, look: Look
    /// 显出来多少；纸和相纸还有一层水、药，慢慢洇开。
    public private(set) var shown: [Float], wet: [Float]
    public private(set) var isMoving = false
    /// 还湿着的那一块，只算这里。
    private var x0 = Int.max, x1 = 0, y0 = Int.max, y1 = 0
    public init(width: Double, height: Double, look: Look) {
        columns = max(1, Int((width / Self.grain).rounded(.up))); rows = max(1, Int((height / Self.grain).rounded(.up))); self.look = look
        shown = [Float](repeating: 0, count: columns * rows); wet = shown
    }
    /// 手指多粗（半径，点）。照 mat.js 的 r：那里一格 4 像素、画布两倍，半径除以 2 是格数，再乘 2 点正好还是这个数。
    public static func radius(_ look: Look) -> Double { switch look { case .survival: 33; case .paper: 24; case .stardust: 50; case .cyber: 17 } }

    /// 从一点摸到另一点，每 9 点落一下。坐标从画面左上角算。
    public mutating func line(_ a: QZPoint, _ b: QZPoint) {
        let n = max(1, Int((hypot(b.x - a.x, b.y - a.y) / 9).rounded()))
        for i in 1...n { let t = Double(i) / Double(n); touch(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t) }
    }
    /// 星尘：手刚按上就落一份药，不等擦开。
    public mutating func dab(_ p: QZPoint) { if look == .stardust { touch(p.x, p.y) } }
    private mutating func touch(_ x: Double, _ y: Double) {
        let r = Self.radius(look) / Self.grain, cx = x / Self.grain, cy = y / Self.grain
        let x0 = max(0, Int(cx - r)), x1 = min(columns, Int(cx + r + 1)), y0 = max(0, Int(cy - r)), y1 = min(rows, Int(cy + r + 1)); guard x0 < x1, y0 < y1 else { return }
        if look == .paper || look == .stardust { self.x0 = min(self.x0, x0); self.x1 = max(self.x1, x1); self.y0 = min(self.y0, y0); self.y1 = max(self.y1, y1); isMoving = true }
        for j in y0..<y1 { for k in x0..<x1 {
            let a = (Double(k) - cx) / r, b = (Double(j) - cy) / r, z = Float(1 - a * a - b * b), i = j * columns + k; guard z > 0 else { continue }
            switch look {
            case .survival: shown[i] += (1 - shown[i]) * z * 0.24
            // 灯管是一碰就通电，不分轻重。
            case .cyber: shown[i] = 1
            // 最外一圈不参与晾干，沾了水就永远湿着，旁边也干不了
            case .paper: if k > 0, k < columns - 1, j > 0, j < rows - 1 { wet[i] = min(1, wet[i] + z * 0.3) }
            case .stardust: wet[i] = min(1, wet[i] + z * 0.2)
            }
        } }
    }
    public mutating func clear(_ f: QZRect) { each(f) { $0.shown[$1] = 0; $0.wet[$1] = 0 } }
    /// 只动这几格（缺口）。
    mutating func clear(_ spots: [Int]) { for i in spots { shown[i] = 0; wet[i] = 0 } }
    /// 照 mat.js 的 cover，隔一格看一格。
    func cover(_ spots: [Int]) -> Double {
        var a = 0.0, n = 0.0
        for i in spots where (i % columns) % 2 == 0 && (i / columns) % 2 == 0 { a += min(1, Double(shown[i]) * 1.25); n += 1 }
        return n > 0 ? a / n : 0
    }
    public mutating func fill() { for i in shown.indices { shown[i] = 1; wet[i] = 0 }; isMoving = false }

    /// 这一块摸出来多少，0 到 1。
    public func cover(_ f: QZRect) -> Double {
        var a = 0.0, n = 0.0; var copy = self
        copy.each(f) { a += min(1, Double($0.shown[$1]) * 1.25); n += 1 }
        return n > 0 ? a / n : 0
    }
    private mutating func each(_ f: QZRect, _ go: (inout QZRubField, Int) -> Void) {
        let g = Self.grain, x0 = max(0, Int(f.x / g)), x1 = min(columns, Int((f.x + f.width) / g)), y0 = max(0, Int(f.y / g)), y1 = min(rows, Int((f.y + f.height) / g))
        guard x0 < x1, y0 < y1 else { return }
        for j in y0..<y1 { for k in x0..<x1 { go(&self, j * columns + k) } }
    }

    /// 水洇开、药水显影，每 16 毫秒一步。
    public mutating func step(_ dt: Double) {
        guard isMoving else { return }
        var most: Float = 0
        let w = columns, h = rows, paper = look == .paper; var box = (x0, x1, y0, y1)
        shown.withUnsafeMutableBufferPointer { shown in wet.withUnsafeMutableBufferPointer { wet in
            for _ in 0..<max(1, min(4, Int((dt / 0.016).rounded()))) {
                most = 0
                // 水往外洇，一步一格。
                if paper { box = (max(1, box.0 - 1), min(w - 1, box.1 + 1), max(1, box.2 - 1), min(h - 1, box.3 + 1)) }
                var j = box.2
                while j < box.3 {
                    var i = j * w + box.0; let end = j * w + box.1
                    while i < end {
                        var a = wet[i]
                        if paper {
                            let b = (wet[i - 1] + wet[i + 1] + wet[i - w] + wet[i + w]) * 0.25
                            if a >= 0.003 || b >= 0.003 {
                                a = (a + (b - a) * 0.34) * 0.9945; wet[i] = a; let z = min(1, a * 1.9); if a > most { most = a }
                                if z > shown[i] { shown[i] += (z - shown[i]) * 0.14 }
                            }
                        } else if a >= 0.004 { a *= 0.985; wet[i] = a; if a > most { most = a }; shown[i] += (1 - shown[i]) * a * 0.035 }
                        i += 1
                    }
                    j += 1
                }
            }
        } }
        (x0, x1, y0, y1) = box
        isMoving = most > 0.03
        if !isMoving { x0 = .max; x1 = 0; y0 = .max; y1 = 0 }
    }
}

/// 选字：摸出剩下的笔画，挑一个字放进缺口，再摸一遍。照 kinds/spell/kind.js。
/// 摸出来的样子从不说对错；每个缺口都填上、都摸过，手抬起来才交。
public struct QZSpellBoard: Equatable, Sendable {
    public enum Stage: Equatable, Sendable { case show, play, refused, right, settled }
    public enum Cue: Equatable, Sendable { case grab, put(Int), take(Int), submit([Int: String]), refused, right, settled, over }
    /// 拖着的字块：第几块，中心在哪。
    public struct Drag: Equatable, Sendable { public var tile: Int, x: Double, y: Double }

    public private(set) var stage: Stage, cues: [Cue] = [], time = 0.0, rub: QZRubField
    /// 第几格 → 第几块字。
    public private(set) var filled: [Int: Int] = [:], drag: Drag?
    /// 示范那只手在哪，nil 就不显示。
    public private(set) var hint: QZPoint?
    /// 城市：每一格缺口里的灯管亮了几成。没有灯管时看手擦过的面积。
    var lit: [Double]?
    /// 选满了没擦，擦给他看的那一下：第几格、擦开的那一角在哪、多大、开到几成。只画上去，不算玩家擦的，痕迹一格不动。
    public struct Tip: Equatable, Sendable {
        public var cell: Int, x: Double, y: Double, radius: Double, open = 0.0, sweep = 0.0
        /// 手从这一角的左边划到右边。
        public var hand: QZPoint { QZPoint(x + radius * (sweep * 1.4 - 0.7), y + sin(sweep * 6) * radius * 0.16) }
    }
    /// 手停多久才示范、一次多长、手碰上来多久收回，照小程序 q-spell 的 TIP。次数单算：一局这道题只有一次，不占 `QZStill.demos`。
    public static let tipAfter = 2.0, tipFor = 1.2, tipBack = 0.25
    public private(set) var tip: Tip?
    /// 这一局示范过了。重新排版要带过去。
    public private(set) var isTipped = false
    /// 没开掷骰的主题不示范，和原来一样。
    var tips = true
    /// 每一格擦开哪一角最看得出字（页面坐标），写字的时候算好；没有就擦格子正中。
    var corners: [Int: QZPoint] = [:]
    private struct TipOff: Equatable, Sendable { var from: Double, at: Double }
    private var tipAt = 0.0, tipOff: TipOff?, isRubbed = false
    /// 那只手多实，0 到 1。
    public private(set) var hintShown = 0.0
    private var hintOff: Double?
    /// 没做对就结束了：停在错的样子，不能再动。
    public private(set) var isEnded = false
    /// 有残字的格子，缺口在痕迹那张格子里占哪几格。用到才算。
    private var spots: [Int: [Int]] = [:]
    /// 收尾走到几成（笔画接上那一下从手指处往外走），从哪开始。
    public private(set) var heal = 0.0, healFrom: QZPoint
    /// 错在哪几格；没说就是全部缺口。
    public private(set) var wrongCells: [Int] = []
    private enum Hold: Equatable, Sendable { case rub, tile(Int, Double, Double) }
    private var hold: Hold?, last = QZPoint(0, 0), moved = 0.0, idle = 0.0, demos = 1, isTouched = false, since = 0.0, target: Int?, dirty = true, demoAt: QZPoint?
    /// 示范的手走哪一行（页面里的 y）；没有残字就从格子正中过。
    var handRow: Double?
    private var overTold = false
    private var asked: [Int: String]?, unsent = false, refusedAnswer: [Int: String]?
    let layout: QZSpellLayout, pool: [String], look: Look, reduced: Bool

    /// - confirmed: 服务器已经判对的，重进时直接是做完的样子。
    /// - filled: 服务器记着的已填的字（`FILLED`），照字找到字块摆回去。
    public init(slots: [QZSlot], pool: [String], confirmed: [Int: String]? = nil, layout: QZSpellLayout, look: Look, reduced: Bool, isTipped: Bool = false) {
        self.layout = layout; self.pool = pool; self.look = look; self.reduced = reduced; self.isTipped = isTipped
        rub = QZRubField(width: layout.canvas.width, height: layout.canvas.height, look: look)
        stage = confirmed != nil ? .settled : reduced ? .play : .show
        healFrom = QZPoint(layout.board.x + layout.board.width / 2, layout.board.y + layout.board.height / 2)
        let old = confirmed ?? Dictionary(uniqueKeysWithValues: slots.filter { $0.kind == .filled && !$0.char.isEmpty }.map { ($0.index, $0.char) })
        for (i, c) in layout.cells.enumerated() where c.isGap { if let t = old[c.index], let k = pool.indices.first(where: { pool[$0] == t && !filled.values.contains($0) }) { filled[i] = k } }
        if confirmed != nil { heal = 1; rub.fill() }
    }

    public mutating func takeCues() -> [Cue] { defer { cues = [] }; return cues }
    public var isWaiting: Bool { asked != nil && stage == .play }
    public var isUnsent: Bool { unsent }
    public var isDragging: Bool { hold != nil }
    public func isUsed(_ tile: Int) -> Bool { filled.values.contains(tile) || drag?.tile == tile }
    public func text(_ cell: Int) -> String? { filled[cell].map { pool[$0] } }
    private var gaps: [Int] { layout.cells.indices.filter { layout.cells[$0].isGap } }
    private var canAct: Bool { !isEnded && [.show, .play, .refused].contains(stage) && !isWaiting }
    private var answer: [Int: String] { Dictionary(uniqueKeysWithValues: filled.map { (layout.cells[$0.key].index, pool[$0.value]) }) }
    private func local(_ f: QZRect) -> QZRect { QZRect(x: f.x - layout.canvas.x, y: f.y - layout.canvas.y, width: f.width, height: f.height) }
    private func local(_ x: Double, _ y: Double) -> QZPoint { QZPoint(x - layout.canvas.x, y - layout.canvas.y) }

    /// 缺口占哪几格；没有残字就是 nil，整格都算。
    private mutating func gapSpots(_ i: Int) -> [Int]? {
        guard layout.cells[i].stub != nil else { return nil }
        if let old = spots[i] { return old }
        let gap = QZSpellGap(layout, i)
        var all: [Int] = []
        for y in max(0, gap.y / 4 - 1)..<max(1, min(rub.rows, (gap.y + gap.height) / 4 + 1)) { for x in max(0, gap.x / 4 - 1)..<max(1, min(rub.columns, (gap.x + gap.width) / 4 + 1)) where gap.contains(x * 4 + 2, y * 4 + 2) { all.append(y * rub.columns + x) } }
        spots[i] = all
        return all
    }
    /// 换了字：缺口里重新摸，外面的残字摸出来的还在。
    private mutating func wipe(_ i: Int) { if let s = gapSpots(i) { rub.clear(s) } else { rub.clear(local(layout.cells[i].frame)) } }
    /// 这一格摸出来多少。
    private mutating func rubbedOut(_ i: Int) -> Double { if let s = gapSpots(i) { return rub.cover(s) } else { return rub.cover(local(layout.cells[i].frame)) } }

    // MARK: 手

    public mutating func down(x: Double, y: Double) {
        guard hold == nil, !isEnded, stage == .play || stage == .show || stage == .refused else { return }
        wake(); moved = 0; last = QZPoint(x, y)
        if let i = layout.tiles.firstIndex(where: { x >= $0.x && x < $0.x + $0.width && y >= $0.y && y < $0.y + $0.height }) {
            if canAct { hold = .tile(i, x, y) }
        } else if y >= layout.canvas.y, y < layout.canvas.y + layout.canvas.height { hold = .rub; rub.dab(local(x, y)); dirty = true }
    }
    public mutating func move(x: Double, y: Double) {
        idle = 0
        switch hold {
        case .rub?:
            let l = hypot(x - last.x, y - last.y); guard l >= 3 else { return }
            moved += l
            if moved > 7 { isRubbed = true; rub.line(local(last.x, last.y), local(x, y)); dirty = true; if let c = layout.cell(x: x, y: y), layout.cells[c].isGap { target = c } }
            last = QZPoint(x, y)
        case let .tile(i, x0, y0)?:
            if drag == nil, hypot(x - x0, y - y0) > 6, !isUsed(i) { drag = Drag(tile: i, x: x, y: y); cues.append(.grab) }
            // 抓在哪就还在哪，只往上抬 26 点，不把字块的正中跳到手指上
            if drag != nil { let f = layout.tiles[i]; drag = Drag(tile: i, x: f.x + f.width / 2 + x - x0, y: f.y + f.height / 2 + y - y0 - 26) }
        case nil: break
        }
    }
    /// - cancelled: 手势被系统收走，拖着的放回去，不当成点了一下。
    public mutating func up(x: Double, y: Double, cancelled: Bool = false) {
        defer { hold = nil; drag = nil; idle = 0 }
        switch hold {
        case .rub?: if moved < 7, !cancelled, canAct, let c = layout.cell(x: x, y: y), layout.cells[c].isGap { target = c; take(c) }
        case let .tile(i, _, _)?:
            guard !cancelled, canAct else { return }
            if drag != nil {
                // 字块在手指上方，先看字块落在哪，再看手指。
                if let c = layout.cell(x: x, y: y - 26) ?? layout.cell(x: x, y: y), layout.cells[c].isGap { put(i, in: c) }
            } else if let c = filled.first(where: { $0.value == i })?.key { take(c) } else { put(i) }
        case nil: break
        }
    }

    /// 点一下或旁白：放进刚摸过的缺口，没有就放第一个空的。
    public mutating func put(_ tile: Int, in cell: Int? = nil) {
        guard canAct, pool.indices.contains(tile), let c = cell ?? target.flatMap({ filled[$0] == nil ? $0 : nil }) ?? gaps.first(where: { filled[$0] == nil }) ?? target ?? gaps.first, layout.cells[c].isGap else { return }
        wake()
        if let old = filled.first(where: { $0.value == tile })?.key { filled[old] = nil; wipe(old) }
        closeTip(); isRubbed = false; filled[c] = tile; target = c; wipe(c); dirty = true; idle = 0; cues.append(.put(layout.cells[c].index))
    }
    /// 退回盘里。
    public mutating func take(_ cell: Int) {
        guard canAct, filled[cell] != nil else { return }
        wake(); closeTip(); filled[cell] = nil; wipe(cell); dirty = true; idle = 0; cues.append(.take(layout.cells[cell].index))
    }
    /// 旁白：把整块匾摸一遍。
    public mutating func rubAll() {
        guard !isEnded, stage == .play || stage == .show || stage == .refused else { return }
        wake(); closeTip(); isRubbed = true; let b = local(layout.board); idle = 0; dirty = true
        for _ in 0..<(look == .survival ? 5 : 2) { for i in 0...Int(b.height / 8) { let y = b.y + Double(i) * 8; rub.line(QZPoint(b.x, y), QZPoint(b.x + b.width, y)) } }
    }
    /// 手一动：示范停，错的样子收掉。
    private mutating func wake() { isTouched = true; foldTip(); hint = nil; hintOff = nil; demoAt = nil; idle = 0; if stage == .show || stage == .refused { stage = .play; wrongCells = []; dirty = true } }

    // MARK: 问服务器

    public mutating func receive(_ v: QZVerdict) {
        guard isWaiting else { return }
        closeTip()
        let sent = asked; asked = nil; unsent = false; since = time
        if v.outcome == .wrong || v.outcome == .ended {
            refusedAnswer = sent; blame(v); isEnded = v.outcome == .ended
            stage = .refused; cues.append(.refused)
        } else { healFrom = last.x == 0 && last.y == 0 ? healFrom : last; stage = .right; cues.append(.right) }
    }
    private mutating func blame(_ v: QZVerdict) {
        let named = Set(v.wrongIDs ?? [])
        wrongCells = gaps.map { layout.cells[$0].index }.filter { named.isEmpty || named.contains(String($0)) }
    }
    /// 打开时就已经结束、没做对：不演，直接停在错的样子。
    public mutating func end(_ v: QZVerdict) {
        closeTip(); hint = nil; demoAt = nil; hold = nil; drag = nil; asked = nil; unsent = false; since = time - 9
        blame(v); isEnded = true; overTold = true; stage = .refused
    }
    public mutating func setUnsent(_ on: Bool) { unsent = on }
    /// 没收：字留着，再动一下才会再交。
    public mutating func release() { guard isWaiting else { return }; asked = nil; unsent = false; dirty = false }

    // MARK: 每一帧

    /// 全部填上、每个缺口都摸出一半以上（城市数亮着的灯管，碰到一截就整段亮）、手抬着、停了一会，就交。同一份错的不交第二次。
    private mutating func ask() {
        guard stage == .play, asked == nil, dirty, hold == nil, idle >= (look == .cyber ? 0.8 : 0.3), !gaps.isEmpty, gaps.allSatisfy({ filled[$0] != nil }) else { return }
        let a = answer; guard a != refusedAnswer else { return }
        for i in gaps {
            if let lit { if lit[i] <= 0.55 { return } } else if rubbedOut(i) <= (look == .cyber ? 0.3 : 0.55) { return }
        }
        asked = a; dirty = false; cues.append(.submit(a))
    }

    @discardableResult public mutating func step(_ dt: Double) -> Bool {
        guard stage != .settled, !overTold else { return false }
        time += dt; let t = time - since
        rub.step(dt)
        runTip()
        switch stage {
        case .show: demo(t)
        case .play:
            if hold == nil { idle += dt }
            if hint != nil { fadeHint() }
            ask()
            showTip()
            // 五秒没动，再示范一次；碰过就不来。
            if !reduced, !isTouched, demos < QZStill.demos, hold == nil, asked == nil, idle > 5 { idle = 0; demos += 1; stage = .show; since = time - 0.75 }
        case .refused:
            // 错的样子演多久照 kind.js 的 judge：灯管 1.1 秒，别的 0.7 秒
            if isEnded, t > (reduced ? 0.05 : look == .cyber ? 1.1 : 0.7) { overTold = true; cues.append(.over) }
        case .settled: break
        case .right:
            heal = reduced ? 1 : min(1, max(0, (t - 0.2) / 1.5))
            if t > (reduced ? 0.05 : 2.1) { heal = 1; rub.fill(); stage = .settled; cues.append(.settled) }
        }
        return true
    }

    // MARK: 选满了没擦

    private mutating func showTip() {
        guard tips, !isTipped, !isRubbed, stage == .play, hold == nil, asked == nil, !isEnded, idle >= Self.tipAfter - 1e-6, !gaps.isEmpty, gaps.allSatisfy({ filled[$0] != nil }), let c = gaps.first(where: { !isCovered($0) }) else { return }
        let f = layout.cells[c].frame, p = corners[c] ?? QZPoint(f.x + f.width / 2, f.y + f.height / 2)
        isTipped = true; tipAt = time; tipOff = nil
        tip = Tip(cell: c, x: p.x, y: p.y, radius: 0.27 * min(f.width, f.height))
    }
    /// 擦够了没有，和交的那一条同一个数。
    private mutating func isCovered(_ i: Int) -> Bool { if let lit { lit[i] > 0.55 } else { rubbedOut(i) > (look == .cyber ? 0.3 : 0.55) } }
    private mutating func runTip() {
        guard var now = tip else { return }
        let u = time - tipAt
        if u >= Self.tipFor || stage != .play { closeTip(); return }
        if let off = tipOff {
            let b = (time - off.at) / Self.tipBack
            if b >= 1 { closeTip(); return }
            now.open = off.from * (1 - Self.smooth(0, 1, b))
        } else {
            now.open = Self.smooth(0, 0.42, u) * (1 - Self.smooth(0.72, Self.tipFor, u)); now.sweep = Self.smooth(0, Self.tipFor * 0.8, u)
        }
        tip = now
    }
    /// 手碰上来：手的印子当场没有，擦开的那一角 0.25 秒合上。减弱动态当场收。
    private mutating func foldTip() { if let tip, tipOff == nil { if reduced { closeTip() } else { tipOff = TipOff(from: tip.open, at: time) } } }
    private mutating func closeTip() { tip = nil; tipOff = nil }
    /// 示范的手还在不在。
    var tipHand: QZPoint? { reduced || tipOff != nil ? nil : tip?.hand }
    static func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double { let t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t) }

    /// 手淡出去。
    private mutating func fadeHint() {
        let from = hintOff ?? time
        hintOff = from; hintShown = 1 - Self.ease((time - from) / 0.16)
        if hintShown <= 0 { hint = nil; hintOff = nil }
    }
    /// CSS 默认的 ease：cubic-bezier(.25, .1, .25, 1)。
    static func ease(_ x: Double) -> Double {
        guard x > 0 else { return 0 }
        guard x < 1 else { return 1 }
        func at(_ s: Double, _ a: Double, _ b: Double) -> Double { 3 * (1 - s) * (1 - s) * s * a + 3 * (1 - s) * s * s * b + s * s * s }
        var low = 0.0, high = 1.0
        for _ in 0..<24 { let mid = (low + high) / 2; if at(mid, 0.25, 0.25) < x { low = mid } else { high = mid } }
        return at((low + high) / 2, 0.1, 1)
    }
    /// 示范：先摊开，再一只手从左摸到右，带出半行字。
    private mutating func demo(_ t: Double) {
        guard t > 0.75 else { return }
        let u = min(1, (t - 0.75) / 1.15), e = u * u * (3 - 2 * u), b = layout.board, first = layout.cells.first?.frame ?? b, row = handRow ?? first.y + first.height / 2
        let p = QZPoint(b.x + b.width * (0.24 + 0.56 * e), row + sin(e * 13) * 12)
        rub.line(local((demoAt ?? p).x, (demoAt ?? p).y), local(p.x, p.y)); demoAt = p; hint = p
        if u < 0.97 { hintOff = nil; hintShown = Self.ease((t - 0.75) / 0.16) } else { fadeHint() }
        if u >= 1 { demoAt = nil; stage = .play; idle = 0; since = time }
    }
}
