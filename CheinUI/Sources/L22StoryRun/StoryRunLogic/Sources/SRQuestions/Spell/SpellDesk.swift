import Foundation
import SRCore

/// 选字的画面和外壳之间：把手和匾的动静换成 `QZEvent`，把外壳的 `phase` 换回给匾的回执。
/// 对错只从 `phase` 来，这里不比对。
public struct QZSpellDesk: Equatable, Sendable {
    /// 药水里的一圈波纹：两倍像素、什么时候、多重。只有星尘用。
    public struct Ripple: Equatable, Sendable { public var x: Double, y: Double, at: Double, weight: Double }

    public private(set) var board: QZSpellBoard
    public private(set) var ripples: [Ripple] = []
    public private(set) var tubes: QZSpellTubes?
    public let layout: QZSpellLayout, look: Look, reduced: Bool
    /// 交了没有：外壳接下来了没有、什么时候交的。
    private var sawSending = false, sentAt = 0.0, refusals: Int, wasDragging = false
    private var finger: QZPoint?, rubbed = 0.0, lastRipple: QZPoint?, throbAt = 0.0, wrongAt = -9.0, healedAt = -9.0, lastBad: Set<Int> = [], still = 0.0, hopAt = -9.0, told = false
    /// 减弱动态的示范：不动，摆一条已经摸过的痕迹。手一碰就收掉。
    private var guide: QZRubField?
    private let pool: [String]
    /// 城市：示范时亮起来的那一小截灯管，离得近的在前。
    private var tipTube: [Int] = []

    public init?(question: QZQuestion, context: QZContext, letters: [Int: String] = [:], isTipped: Bool = false, tips: Bool = true) {
        guard case let .spell(slots, pool) = question.body, let layout = Self.layout(question, context) else { return nil }
        var confirmed: [Int: String]?
        if case let .slots(map)? = question.confirmed { confirmed = map }
        // 重新排版时，手里已经摆好的字当成服务器记着的那样摆回去
        let kept = slots.map { s -> QZSlot in
            guard s.isFillable, let c = letters[s.index] else { return s }
            return QZSlot(index: s.index, kind: .filled, char: c)
        }
        self.layout = layout; self.pool = pool; look = context.look; reduced = context.reduced; refusals = context.refusals
        board = QZSpellBoard(slots: kept, pool: pool, confirmed: confirmed, layout: layout, look: context.look, reduced: context.reduced, isTipped: isTipped)
        board.tips = tips
        given = slots.filter { $0.kind != .separator }.map { $0.isFillable ? nil : $0.char }
        if reduced, isUntouched { guide = Self.guide(layout, context.look) }
    }
    private let given: [String?]

    /// 照匾的示范走的那条路摸一遍，水和药都等它显完。
    private static func guide(_ l: QZSpellLayout, _ look: Look, row: Double? = nil) -> QZRubField {
        var f = QZRubField(width: l.canvas.width, height: l.canvas.height, look: look)
        let path = guidePath(l, row)
        for _ in 0..<(look == .survival ? 4 : 1) { for (a, b) in zip(path, path.dropFirst()) { f.line(QZPoint(a.x - l.canvas.x, a.y - l.canvas.y), QZPoint(b.x - l.canvas.x, b.y - l.canvas.y)) } }
        for _ in 0..<60 { f.step(0.064) }
        return f
    }
    static func guidePath(_ l: QZSpellLayout, _ row: Double? = nil) -> [QZPoint] {
        let b = l.board, first = l.cells.first?.frame ?? b, row = row ?? first.y + first.height / 2
        return (0...24).map { let e = Double($0) / 24; return QZPoint(b.x + b.width * (0.24 + 0.56 * e), row + sin(e * 13) * 12) }
    }
    /// 示范那只手在哪；减弱动态时停在那条痕迹的头上。
    public var hand: QZPoint? { board.hint ?? board.tipHand ?? (guide == nil ? nil : Self.guidePath(layout, board.handRow).last) }
    /// 那只手多实：淡入淡出 0.16 秒，照 kind.css 的 .sp-p。
    public var handShown: Double { board.hint != nil ? board.hintShown : board.tipHand != nil ? board.tip?.open ?? 1 : 1 }
    /// 减弱动态：要擦的那一格亮一下，在哪、多亮。
    public var tipGlow: (frame: QZRect, shown: Double)? { reduced ? board.tip.map { (layout.cells[$0.cell].frame, $0.open) } : nil }
    /// 示范完了，字块挨个跳一下：接下来是把它们放进缺口。填满了就不跳。返回往上多少点。
    public func hop(_ tile: Int) -> Double {
        let u = (board.time - hopAt - Double(tile) * 0.06) / 0.34
        return u > 0 && u < 1 && !board.isUsed(tile) ? sin(u * .pi) * 9 : 0
    }

    /// 匾上的字从右往左念，题目里会说；服务器没有这个字段。照原型 open() 的认法。
    public static func layout(_ question: QZQuestion, _ context: QZContext) -> QZSpellLayout? {
        guard case let .spell(slots, pool) = question.body, slots.contains(where: { $0.kind != .separator }) else { return nil }
        return QZSpellLayout(slots: slots, pool: pool, rightToLeft: question.title.contains("从右往左") || question.title.contains("从右向左"), context: context)
    }
    /// 每一帧给着色器的那块有几列几行：痕迹一格 2 点；灯管的光晕一格 4 点。
    public static func frameSize(_ l: QZSpellLayout, _ look: Look) -> (columns: Int, rows: Int) {
        let g = look == .cyber ? 4.0 : QZRubField.grain
        return (max(1, Int((l.canvas.width / g).rounded(.up))), max(1, Int((l.canvas.height / g).rounded(.up))))
    }

    /// 等回执时还能摸，字块不能动（匾自己拦着）；没送到时外壳接手，做完了什么都不能碰。
    public static func canTouch(_ phase: QZSession.Phase) -> Bool { phase.canTouch || phase == .sending }

    /// 每一格现在写的字；nil 是空缺口。
    public var letters: [String?] { layout.cells.indices.map { layout.cells[$0].isGap ? board.text($0) : given[$0] } }
    /// 已经填进去的：格号 → 字。
    public var placed: [Int: String] {
        var out: [Int: String] = [:]
        for (i, c) in layout.cells.enumerated() where c.isGap { if let t = board.text(i) { out[c.index] = t } }
        return out
    }
    public var isUnsent: Bool { board.isUnsent }
    /// 服务器说对了：残字和放上去的字合成一个。
    public var isJoined: Bool { board.stage == .right || board.stage == .settled }
    /// 还没动过手，也没在等：重新排版不会丢东西。
    public var isUntouched: Bool { placed.isEmpty && !board.isWaiting && !board.isDragging && [.show, .play].contains(board.stage) }
    public var isCalm: Bool { !board.isEnded && !board.isWaiting && !board.isDragging && board.stage != .right }

    // MARK: 灯管

    /// 字换了：灯管跟着换。`fresh` 是 `QZSpellPlate.write` 给的那几格。
    public mutating func rewire(_ fresh: [Int: [Float]], plate: QZSpellPlate) {
        if board.stage == .show { board.handRow = plate.handRow }
        for i in fresh.keys where layout.cells[i].isGap { board.corners[i] = plate.corner(i) }
        // 残字写好了才知道走哪一行
        if guide != nil, board.handRow == nil, let row = plate.handRow { board.handRow = row; guide = Self.guide(layout, look, row: row) }
        guard look == .cyber else { return }
        if tubes == nil { tubes = QZSpellTubes(plate: plate) }
        for (i, tube) in fresh { tubes?.set(i, tube: tube, plate: plate, now: board.time) }
        if board.stage == .settled || (board.stage == .right && reduced) { tubes?.finish() }
        // 判对那一下整格换成完整的字：没亮的接着由近到远亮
        if board.stage == .right { tubes?.strikeAll(x: (board.healFrom.x - layout.canvas.x) * 2, y: (board.healFrom.y - layout.canvas.y) * 2, now: board.time) }
        if guide != nil {
            for p in Self.guidePath(layout, board.handRow) { tubes?.strike(x: (p.x - layout.canvas.x) * 2, y: (p.y - layout.canvas.y) * 2, now: board.time - 9) }
            tubes?.hold()
        }
    }
    /// 手一碰：示范收掉。
    private mutating func wake() {
        hopAt = -9
        guard guide != nil else { return }
        guide = nil; tubes?.dark()
    }

    // MARK: 手

    public mutating func down(x: Double, y: Double, phase: QZSession.Phase) -> [QZEvent] {
        guard Self.canTouch(phase) else { return [] }
        wake(); board.down(x: x, y: y)
        let c = layout.canvas
        finger = board.isDragging && y >= c.y && y < c.y + c.height ? QZPoint(x, y) : nil; rubbed = 0
        if let finger { ripple(finger, 1) }
        return touched(phase) + drain()
    }
    public mutating func move(x: Double, y: Double) -> [QZEvent] {
        board.move(x: x, y: y)
        if let from = finger {
            let far = hypot(x - from.x, y - from.y)
            if far >= 1.5 { rubbed += far; if rubbed > 7 { stroke(from, QZPoint(x, y)) }; finger = QZPoint(x, y) }
        }
        return drain()
    }
    public mutating func up(x: Double, y: Double, cancelled: Bool = false) -> [QZEvent] { finger = nil; board.up(x: x, y: y, cancelled: cancelled); return drain() }

    /// 旁白：放进第一个空缺口，或者指定的那格；已经在匾上的再选一次就退回。
    public mutating func choose(tile: Int, cell: Int? = nil, phase: QZSession.Phase) -> [QZEvent] {
        guard Self.canTouch(phase) else { return [] }
        wake()
        if cell == nil, let at = board.filled.first(where: { $0.value == tile })?.key { board.take(at) } else { board.put(tile, in: cell) }
        return touched(phase) + drain()
    }
    public mutating func take(cell: Int, phase: QZSession.Phase) -> [QZEvent] {
        guard Self.canTouch(phase) else { return [] }
        board.take(cell); return touched(phase) + drain()
    }
    /// 旁白：把整块匾摸一遍。
    public mutating func rubAll(phase: QZSession.Phase) -> [QZEvent] {
        guard Self.canTouch(phase) else { return [] }
        wake(); board.rubAll()
        let b = layout.board
        tubes?.strikeAll(x: (b.x - layout.canvas.x) * 2, y: (b.y - layout.canvas.y) * 2, now: board.time)
        return touched(phase) + drain()
    }
    private func touched(_ phase: QZSession.Phase) -> [QZEvent] { if case .wrong = phase { [.touched] } else { [] } }

    private mutating func stroke(_ a: QZPoint, _ b: QZPoint) {
        let far = hypot(b.x - a.x, b.y - a.y), n = max(1, Int((far / 9).rounded()))
        for i in 1...n {
            let t = Double(i) / Double(n), p = QZPoint(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t)
            tubes?.strike(x: (p.x - layout.canvas.x) * 2, y: (p.y - layout.canvas.y) * 2, now: board.time)
            if let last = lastRipple, hypot(p.x - last.x, p.y - last.y) <= 22 { continue }
            ripple(p, 0.62)
        }
    }
    private mutating func ripple(_ p: QZPoint, _ weight: Double) {
        guard look == .stardust, !reduced else { return }
        lastRipple = p
        ripples.append(Ripple(x: (p.x - layout.canvas.x) * 2, y: (p.y - layout.canvas.y) * 2, at: board.time, weight: weight))
        if ripples.count > 8 { ripples.removeFirst() }
    }

    // MARK: 外壳

    public mutating func sync(phase: QZSession.Phase, refusals count: Int) -> [QZEvent] {
        if count != refusals { refusals = count; if board.isWaiting { letGo() } }
        guard board.isWaiting else {
            // 打开就已经结束、没做对：直接停在错的样子
            if case let .ended(v) = phase {
                guard !told, !board.isEnded else { return drain() }
                told = true; guide = nil; board.end(v); markWrong(); wrongAt = board.time - 9; tubes?.finish(); tubes?.dark(lastBad)
                return [.settled]
            }
            // 打开就已经做完、或者没等着就说对了：直接是做完的样子
            if case let .right(v) = phase, board.stage != .right, !told { return settleNow(v) }
            return drain()
        }
        switch phase {
        case let .right(v): sawSending = false; board.receive(v)
        case .sending: sawSending = true; board.setUnsent(false)
        case .unsent: sawSending = true; board.setUnsent(true)
        case let .wrong(v), let .ended(v): sawSending = false; board.receive(v)
        case .playing where sawSending: letGo()
        default: break
        }
        return drain()
    }
    private mutating func letGo() { sawSending = false; board.release() }
    private mutating func settleNow(_ v: QZVerdict) -> [QZEvent] {
        told = true
        if board.stage == .settled { return [.settled] }
        var all = placed
        if case let .slots(map)? = v.confirmed { all = map }
        let slots = layout.cells.map { QZSlot(index: $0.index, kind: $0.isGap ? .blank : .prefilled) }
        board = QZSpellBoard(slots: slots, pool: pool, confirmed: all, layout: layout, look: look, reduced: reduced)
        guide = nil; tubes?.finish(); ripples = []
        return [.settled]
    }

    // MARK: 每一帧

    public mutating func tick(_ dt: Double) -> [QZEvent] {
        let showing = board.stage == .show
        // 外壳没接这一份（没变成等回执）：半秒后松开，不让它一直等。要在推进之前查：推进时才交出去的那份，交的时刻还没记。
        if board.isWaiting, !sawSending, board.time - sentAt > 0.5 { board.release() }
        if let tubes { board.lit = tubes.cells.indices.map(tubes.lit) }
        guard board.step(dt) else { ripples = []; return drain() }
        let now = board.time
        if board.stage == .show, let p = board.hint { stroke(p, p) }
        if showing, board.stage == .play, !board.isDragging, placed.count < layout.cells.filter(\.isGap).count { hopAt = now }
        tubes?.step(now)
        if look == .cyber, !reduced, let tip = board.tip {
            if tipTube.isEmpty { tipTube = tubes?.near(tip.cell, x: (tip.x - layout.canvas.x) * 2, y: (tip.y - layout.canvas.y) * 2, reach: tip.radius * 2) ?? [] }
        } else { tipTube = [] }
        ripples.removeAll { now - $0.at > 3 }
        // 相纸等回执：药水从缺口一圈一圈漾开。
        if look == .stardust, board.isWaiting, !isUnsent, now - throbAt > 1.1 {
            throbAt = now
            for c in layout.cells where c.isGap { ripple(QZPoint(c.frame.x + c.frame.width / 2, c.frame.y + c.frame.height / 2), 0.5) }
        }
        let busy = board.isDragging || board.stage != .play || board.tip != nil || board.rub.isMoving || !ripples.isEmpty || board.isWaiting || now - healedAt < 0.4 || now - hopAt < 1.2 || (tubes?.isMoving(now) ?? false)
        still = busy ? 0 : still + dt
        return drain()
    }
    /// 什么都没在动：可以少画几帧。
    public var isQuiet: Bool { still > 0.3 }

    /// 摊开几成：进场那 0.55 秒，手一动就摊好。
    public var unfold: Double { reduced || board.stage != .show ? 1 : Self.ramp(board.time / 0.55) }
    static func ramp(_ x: Double) -> Double { let t = min(1, max(0, x)); return t * t * (3 - 2 * t) }
    /// 成品从画面里裁哪一块：末世、城市照匾，纸本、星尘照衬纸，四边各留一点。照 kind.js 的 finish()。坐标从画面左上角算。
    public var crop: QZRect {
        let pad: Double = switch look { case .survival: 7; case .cyber: 24; case .paper: 5; case .stardust: 8 }
        let f = look == .survival || look == .cyber ? layout.board : layout.sheet, c = layout.canvas
        let x = max(0, f.x - c.x - pad), y = max(0, f.y - c.y - pad)
        return QZRect(x: x, y: y, width: min(c.width, f.x - c.x + f.width + pad) - x, height: min(c.height, f.y - c.y + f.height + pad) - y)
    }
    /// 等回执时缺口的边：一明一暗。减弱动态就一直亮着，没送到就停在半亮。每个缺口都一样，看不出对错。
    public var pulse: Double {
        guard board.isWaiting else { return 0 }
        if reduced { return isUnsent ? 0.35 : 0.8 }
        return isUnsent ? 0.35 : min(1, (board.time - sentAt) / 0.3) * (0.55 - 0.45 * cos((board.time - sentAt) * 4.2))
    }
    /// 答错的那一格错开多少：0 对齐，1 错开到头，会过一点再回来。城市不错开，只灭灯。
    public func bad(_ cell: Int) -> Double {
        guard look != .cyber, lastBad.contains(cell) else { return 0 }
        if board.stage == .refused {
            if reduced { return 1 }
            let t = board.time - wrongAt
            return QZStill.land(t)
        }
        return reduced ? 0 : max(0, 1 - (board.time - healedAt) / 0.2)
    }

    /// 给着色器的痕迹：显出来多少，再是多湿。收尾时长合扫过的地方跟着全显出来，水干得快一些。
    public func frame() -> [UInt8] {
        if look == .cyber { return tubes?.frame(board.time, also: tipTube.prefix(Int((Double(tipTube.count) * (board.tip?.open ?? 0)).rounded()))) ?? [UInt8](repeating: 0, count: 1) }
        let f = board.rub, n = f.columns * f.rows
        var out = [UInt8](repeating: 0, count: n * 2)
        let heals = board.stage == .right && board.heal > 0
        let cx = (board.healFrom.x - layout.canvas.x) / QZRubField.grain, cy = (board.healFrom.y - layout.canvas.y) / QZRubField.grain
        let span = 1.6 * 0.95 * layout.canvas.width / QZRubField.grain, dry = heals && look == .paper ? Float(pow(0.955 / 0.9945, board.heal * 1.5 / 0.016)) : 1
        let tip = reduced ? nil : board.tip
        for y in 0..<f.rows { for x in 0..<f.columns {
            let i = y * f.columns + x
            var r = max(f.shown[i], guide?.shown[i] ?? 0), wet = f.wet[i]
            if let tip, tip.open > 0 {
                let g = QZRubField.grain, e = tip.radius * tip.open, d = hypot((Double(x) + 0.5) * g + layout.canvas.x - tip.x, (Double(y) + 0.5) * g + layout.canvas.y - tip.y)
                if d < e * 1.25 { r = max(r, Float(1 - QZSpellBoard.smooth(e * 0.62, e, d))); wet = max(wet, Float((1 - QZSpellBoard.smooth(e * 0.8, e * 1.25, d)) * 0.5)) }
            }
            if heals {
                let after = board.heal - hypot(Double(x) - cx, Double(y) - cy) / span
                if after > 0 { r = 1 - (1 - r) * Float(pow(0.86, after * 1.5 / 0.0166)) }
            }
            out[i] = UInt8(min(1, max(0, r)) * 255); out[n + i] = UInt8(min(1, max(0, wet * dry)) * 255)
        } }
        return out
    }

    private mutating func markWrong() { lastBad = Set(layout.cells.indices.filter { board.wrongCells.contains(layout.cells[$0].index) }) }
    /// 演完了，不再动：做完，或者没做对就结束。
    public var isSettled: Bool { board.stage == .settled || (board.isEnded && told) }

    private mutating func drain() -> [QZEvent] {
        var out: [QZEvent] = []
        for cue in board.takeCues() {
            switch cue {
            case .grab: out.append(.feel(.grab))
            case .put: out.append(.feel(.drop))
            case .take: out.append(.feel(.tick))
            case let .submit(map): sawSending = false; sentAt = board.time; throbAt = board.time - 0.8; out.append(.submit(.slots(map)))
            case .refused:
                wrongAt = board.time; markWrong()
                tubes?.fail(lastBad, now: board.time)
                out.append(.feel(.wrong))
            case .right:
                let c = layout.canvas
                if reduced { tubes?.finish() } else { tubes?.strikeAll(x: (board.healFrom.x - c.x) * 2, y: (board.healFrom.y - c.y) * 2, now: board.time) }
                out.append(.feel(.right))
            case .over: told = true; ripples = []; out.append(.settled)
            case .settled: told = true; tubes?.finish(); ripples = []; out.append(.settled)
            }
        }
        // 手一动，错开的那块自己归位
        if board.stage == .refused { healedAt = board.time }
        if board.isDragging != wasDragging { wasDragging = board.isDragging; out.append(.dragging(wasDragging)) }
        return out
    }
}

/// 旁白念的一个元素。
public struct QZSpellVoice: Identifiable, Equatable, Sendable {
    public enum Part: Equatable, Sendable { case board, cell(Int), tile(Int) }
    /// 旁白里能直接选的：放进哪一格。
    public struct Target: Identifiable, Equatable, Sendable { public var id: Int, name: String }
    public var id: String, part: Part, label: String, value: String, frame: QZRect, isButton: Bool, isSelected: Bool, targets: [Target]
}

public extension QZSpellDesk {
    var voices: [QZSpellVoice] {
        let gaps = layout.cells.indices.filter { layout.cells[$0].isGap }, over = board.stage == .right || board.stage == .settled
        let names = Dictionary(uniqueKeysWithValues: gaps.enumerated().map { ($0.element, "第 \($0.element + 1) 个字") })
        let closed = over || board.isEnded
        func state(_ i: Int) -> String {
            guard let t = board.text(i) else { return "缺，还空着" }
            if over { return "\(t)，对了" }
            if board.isWaiting { return isUnsent ? "\(t)，没送到" : "\(t)，等结果" }
            return board.wrongCells.contains(layout.cells[i].index) ? "\(t)，没接上" : "填了\(t)"
        }
        let filled = gaps.filter { board.filled[$0] != nil }.count
        let whole = over ? "做完了" : board.isWaiting ? (isUnsent ? "没送到" : "等结果") : board.stage == .refused ? "没接上" : "缺 \(gaps.count) 个字，填了 \(filled) 个"
        var out = [QZSpellVoice(id: "匾", part: .board, label: "匾", value: whole, frame: layout.board, isButton: !closed, isSelected: false, targets: [])]
        for i in layout.cells.indices {
            let gap = layout.cells[i].isGap
            out.append(QZSpellVoice(id: "格\(i)", part: .cell(i), label: names[i] ?? (letters[i] ?? ""), value: gap ? state(i) : "", frame: layout.cells[i].frame,
                                    isButton: gap && board.filled[i] != nil && !closed, isSelected: false, targets: []))
        }
        guard !over else { return out }
        for (k, char) in pool.enumerated() {
            let at = board.filled.first { $0.value == k }?.key
            out.append(QZSpellVoice(id: "字\(k)", part: .tile(k), label: char, value: at.map { "放在\(names[$0] ?? "")" } ?? "候选字", frame: layout.tiles[k], isButton: !closed, isSelected: at != nil,
                                    targets: board.isWaiting || closed ? [] : gaps.map { .init(id: $0, name: names[$0] ?? "") }))
        }
        return out
    }
}

/// 选字里宠物说什么、站哪。照 kinds/spell/pet.js：答错时手马上要去换字，它站到字块盘的上沿，不挡字块。
public enum QZSpellPet {
    public static let cue = QZPetCue(right: ["一笔都没差。", "接上了！", "这几个字我会念。"], rightAfterMiss: ["这下顺眼了。", "早该是它。"],
                                     wrong: ["好像差了一笔。", "看着有点别扭。", "我认字也不多。"], waitRight: 0.64, waitWrong: 0.52)
    /// `height` 是屏幕高。
    public static func petSpot(_ l: QZSpellLayout, width: Double, height: Double) -> QZPetSpot {
        guard let first = l.tiles.first else { return QZPetSpot(right: 8, bottom: 0, scale: 0.44, sink: 0) }
        let right = l.tiles.map { $0.x + $0.width }.max() ?? width
        return QZPetSpot(right: (width - right - 8).rounded(), bottom: (height - first.y - 1).rounded(), scale: 0.44, sink: 0)
    }
}
