import Foundation
import SRCore

/// 连线的画面和外壳之间：把手和牌面的动静换成 `QZEvent`，把外壳的 `phase` 换回给牌面的回执。
/// 对错只从 `phase` 和 `question.confirmed` 来，这里不比对。
public struct QZMatchDesk: Equatable, Sendable {
    /// 药水里的一圈波纹：两倍坐标、什么时候、多重。只有星尘用。
    public struct Ripple: Equatable, Sendable { public var x: Double, y: Double, at: Double, weight: Double }

    public private(set) var board: QZMatchBoard
    public private(set) var ripples: [Ripple] = []
    /// 交上去、还没有回执的那一对。
    public private(set) var pending: QZPair?
    public private(set) var isUnsent = false
    /// 什么都没在动：可以少画几帧。
    public private(set) var isQuiet = false
    /// 整张现在往下让了多少、缩了多少，和要让到哪。
    public private(set) var given = QZMatchYield(), goal = QZMatchYield()
    private var nextGoal: QZMatchYield?, nextAt = 0.0
    private var sawSending = false, sentAt = 0.0, refusals: Int, wasDragging = false, bitAt: [Int: Double] = [:], heldAt: [Int: Double] = [:], still = 0.0, throbAt = 0.0

    public init(question: QZQuestion, layout: QZMatchLayout, context: QZContext) {
        var left: [QZItem] = [], right: [QZItem] = [], confirmed: [QZPair] = []
        if case let .match(l, r) = question.body { left = l; right = r }
        if case let .pairs(list)? = question.confirmed { confirmed = list }
        board = QZMatchBoard(left: left, right: right, confirmed: confirmed, layout: layout, look: context.look, reduced: context.reduced)
        refusals = context.refusals
    }

    /// 等回执时别的条照样能推，推上去排队；没送到、做完了就不能碰。
    public static func canTouch(_ phase: QZSession.Phase) -> Bool { phase.canTouch || phase == .sending }

    // MARK: 手

    public mutating func down(x: Double, y: Double, phase: QZSession.Phase) -> [QZEvent] {
        guard Self.canTouch(phase) else { return [] }
        let p = local(x, y); board.down(x: p.x, y: p.y)
        if board.isDragging { ripple(p.x, p.y, 0.45) }
        return touched(phase) + drain()
    }
    public mutating func move(x: Double, y: Double) -> [QZEvent] { let p = local(x, y); board.move(x: p.x, y: p.y); return drain() }
    public mutating func up(cancelled: Bool = false) -> [QZEvent] { board.up(cancelled: cancelled); return drain() }

    /// 旁白：拿起、放下。
    public mutating func choose(strip i: Int, phase: QZSession.Phase) -> [QZEvent] {
        guard Self.canTouch(phase) else { return [] }
        board.choose(strip: i); return touched(phase) + drain()
    }
    public mutating func choose(row k: Int, phase: QZSession.Phase) -> [QZEvent] {
        guard Self.canTouch(phase) else { return [] }
        board.choose(row: k); return touched(phase) + drain()
    }
    /// 旁白的一步到位：把这条推到第几行。
    public mutating func send(strip i: Int, to k: Int, phase: QZSession.Phase) -> [QZEvent] {
        guard Self.canTouch(phase) else { return [] }
        if board.selected != i { board.choose(strip: i) }
        board.choose(row: k); return touched(phase) + drain()
    }
    private func touched(_ phase: QZSession.Phase) -> [QZEvent] { if case .wrong = phase { [.touched] } else { [] } }

    /// 屏幕上的点 → 牌面上的点。`y` 从没让开时第一行的上沿算。照 kind.js 的 pt。
    private func local(_ x: Double, _ y: Double) -> (x: Double, y: Double) {
        let middle = (board.layout.sheet + 34) / 2
        return ((x - middle) / given.scale + middle - board.shift, (y - given.y) / given.scale)
    }

    // MARK: 外壳

    /// 题面底下多了一句 `message` 点高的话（0 是没了），`delay` 秒以后才出来。`layout` 是现在摆着的那份。
    public mutating func make(room message: Double, layout: QZMatchLayout, screen: Double, after delay: Double = 0) {
        let to = QZMatchYield.target(layout, message: message, screen: screen)
        if delay > 0 { nextGoal = to; nextAt = board.time + delay } else { nextGoal = nil; goal = to }
        still = 0; isQuiet = false
    }

    public mutating func sync(phase: QZSession.Phase, confirmed: QZPayload?, refusals count: Int) -> [QZEvent] {
        if count != refusals {
            refusals = count
            if pending != nil { letGo() }
        }
        guard let pair = pending else {
            // 没有正在等的就结束了：没有哪一对可弹，停住就行
            if case .ended = phase { board.end() }
            return drain()
        }
        var known = false
        if case let .pairs(list)? = confirmed { known = list.contains(pair) }
        switch phase {
        case let .right(v), let .ended(v): answer(v)
        case _ where known: answer(QZVerdict(.step))
        case .sending: sawSending = true; unsent(false)
        case .unsent: sawSending = true; unsent(true)
        case let .wrong(v) where sawSending: answer(v)
        case .playing where sawSending: letGo()
        default: break
        }
        return drain()
    }
    private mutating func answer(_ v: QZVerdict) { pending = nil; isUnsent = false; board.receive(v) }
    /// 没收：松开，不算错。
    private mutating func letGo() { pending = nil; isUnsent = false; board.release() }
    private mutating func unsent(_ on: Bool) { isUnsent = on; board.setUnsent(on) }

    // MARK: 每一帧

    public mutating func tick(_ dt: Double) -> [QZEvent] {
        let before = board.strips, sheet = board.sheetX, held = given
        if let to = nextGoal, board.time >= nextAt { goal = to; nextGoal = nil }
        // 全合上了就回到原位：外壳从那里接过成品
        given.step(dt, to: board.finaleRow == nil ? goal : QZMatchYield(), reduced: board.reduced)
        guard board.step(dt) else { ripples = []; isQuiet = true; return drain() }
        // 外壳没接这一份（没变成等回执）：半秒后松开，不让它一直贴着。
        if pending != nil, !sawSending, board.time - sentAt > 0.5 { letGo() }
        let events = drain()
        throb()
        ripples.removeAll { board.time - $0.at > 3 }
        var busy = board.isDragging || board.finaleRow != nil || !ripples.isEmpty || board.time < 1.5
        if abs(sheet - board.sheetX) > 0.01 || held != given || nextGoal != nil { busy = true }
        for (a, b) in zip(before, board.strips) {
            if abs(a.x - b.x) + abs(a.y - b.y) > 0.02 || abs(a.turn - b.turn) > 0.0001 || a.lift != b.lift || a.alpha != b.alpha { busy = true }
        }
        for k in board.rows.indices where isBusy(k) { busy = true }
        still = busy ? 0 : still + dt; isQuiet = still > 0.3
        return events
    }

    private func isBusy(_ k: Int) -> Bool {
        switch board.rows[k].bond {
        case .open: return false
        case .right: return board.time - (heldAt[k] ?? -99) < 3
        case .waiting: return !isUnsent && !board.reduced
        case .wrong, .springing: return true
        }
    }

    /// 相纸等回执时没有别的动静：药水从茬口一圈一圈漾开。
    private mutating func throb() {
        guard board.look == .stardust, !board.reduced, !isUnsent, let k = waitingRow, board.time - (bitAt[k] ?? board.time) > 1, board.time - throbAt > 1.1 else { return }
        throbAt = board.time; ripple(board.layout.seam, (Double(k) + 0.5) * board.layout.row, 0.5)
    }
    public var waitingRow: Int? { pending.flatMap { p in board.rows.firstIndex { $0.id == p.left && $0.bond == .waiting } } }

    /// 没有哪一对正贴着、正弹开，也没在收尾：这时候重新排版不会丢东西。
    public var isCalm: Bool { pending == nil && board.finaleRow == nil && board.rows.allSatisfy { $0.bond == .open || $0.bond == .right } }

    /// 等得比揭晓那一下还久：绷着劲轻轻抖，看不出对错。没送到就不抖了。
    public func strain(_ k: Int) -> Double {
        guard board.rows[k].bond == .waiting, !board.reduced, !isUnsent, let t = bitAt[k], board.time - t > 0.5 else { return 0 }
        let beat: Double = switch board.look { case .paper: 31; case .survival: 74; case .stardust: 14; case .cyber: 90 }
        return min(1, (board.time - t - 0.5) * 2) * 0.35 * (sin(board.time * beat) + 1)
    }
    /// 减弱动态的示范：不动，只让该拿的那条最亮、浮起一点，别的暗下去。
    public var hintStrip: Int? {
        guard board.reduced, board.finaleRow == nil, !board.isDragging, board.selected == nil, pending == nil else { return nil }
        return board.strips.indices.filter { !board.strips[$0].done }.min { board.strips[$0].slot < board.strips[$1].slot }
    }

    private mutating func ripple(_ x: Double, _ y: Double, _ weight: Double) {
        guard board.look == .stardust, !board.reduced else { return }
        ripples.append(Ripple(x: x * 2, y: y * 2, at: board.time, weight: weight))
        if ripples.count > 8 { ripples.removeFirst() }
    }

    private mutating func drain() -> [QZEvent] {
        var out: [QZEvent] = []
        let seam = board.layout.seam, row = board.layout.row
        func middle(_ k: Int) -> Double { (Double(k) + 0.5) * row }
        for cue in board.takeCues() {
            switch cue {
            case .grab: out.append(.feel(.grab))
            case .swap: out.append(.feel(.tick))
            case let .bit(k): bitAt[k] = board.time; ripple(seam, middle(k), 0.8); out.append(.feel(.drop))
            case let .submit(pair): pending = pair; sawSending = false; sentAt = board.time; out.append(.submit(.pairs([pair])))
            case let .held(k): heldAt[k] = board.time; ripple(seam, middle(k), 1); out.append(.feel(.snap))
            case .refused: out.append(.feel(.wrong))
            case let .sprang(k): ripple(seam + 6, middle(k), 0.9); out.append(.feel(board.look == .survival ? .drop : .tick))
            case .finale: if let k = board.finaleRow { ripple(seam, middle(k), 1) }; out.append(.feel(.right))
            case .settled: out.append(.settled)
            }
        }
        if board.isDragging != wasDragging { wasDragging = board.isDragging; out.append(.dragging(wasDragging)) }
        return out
    }
}

/// 连线里宠物说什么、站哪。照 kinds/match/pet.js。
public enum QZMatchPet {
    public static let cue = QZPetCue(right: ["一次就全认对了！", "我连缝都找不着了。", "我在边上使劲来着。"], rightAfterMiss: ["这回咬紧了。", "我就说它们认识。"],
                                     wrong: ["它俩好像不熟。", "没咬住，再来。", "我还以为要成了。"], waitRight: 1.5, waitWrong: 1.7)
    /// 最下面一行字到屏幕底不够一颗头，就缩小了贴着底边。`height` 是屏幕高。
    public static func petSpot(_ l: QZMatchLayout, height: Double) -> QZPetSpot {
        let rows = max(l.leftCells.count, l.rightCells.count); guard rows > 0 else { return QZPetSpot() }
        let last = max(l.rightCells.last?.lines.count ?? 0, l.leftCells.count == rows ? l.leftCells.last?.lines.count ?? 0 : 0)
        // 它来的时候那句回应已经在了，整张按两行让开算
        let give = QZMatchYield.target(l, message: QZShellLayout.messageHeight, screen: height)
        let bottom = l.top + give.y + ((Double(rows) - 0.5) * l.row + Double(last) * l.lineHeight / 2) * give.scale
        return QZPetSpot(right: 4, bottom: 0, scale: height - bottom < 46 ? 0.54 : 0.9)
    }
}
