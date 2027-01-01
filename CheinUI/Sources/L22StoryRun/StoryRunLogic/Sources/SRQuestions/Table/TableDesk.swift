import Foundation
import SRCore

/// 做到哪了，存在本机：划掉的、选错过的、亮着的规则、选着的那一行。退出、杀掉重进都照它摆回来。
public struct QZTableRecord: Codable, Equatable, Sendable {
    public var struck: [String], wrong: [String], rule: Int, selected: String?
    public init(struck: [String] = [], wrong: [String] = [], rule: Int = 0, selected: String? = nil) {
        self.struck = struck; self.wrong = wrong; self.rule = rule; self.selected = selected
    }
    public static func key(_ table: QZTable, _ question: String, scope: String) -> String { scope + "\n" + (table.memo.isEmpty ? question : table.memo) }
}

/// 证据表和外壳之间：把手的动静换成 `QZEvent`，把外壳的 `phase` 换成回执。对错只从 `phase` 来。
public struct QZTableDesk: Equatable, Sendable {
    public private(set) var board: QZTableBoard
    /// 没在动：可以少画几帧。
    public private(set) var isQuiet = false
    private let ids: [String]
    /// 交上去、还没有回执的是第几行。
    private var sent: Int?, sawSending = false, sentAt = 0.0, refusals: Int, last: QZSession.Phase?, isDragging = false

    public init(_ table: QZTable, record: QZTableRecord = QZTableRecord(), layout: QZTableLayout, phase: QZSession.Phase, context: QZContext) {
        ids = table.rows.map(\.id); refusals = context.refusals; last = phase
        board = QZTableBoard(layout, struck: Set(record.struck), isReduced: context.reduced)
        // 错过没有以服务器为准：「重新来过」以后本机记着的就不算了
        var wrong: [String] = [], rule = 0
        if let id = table.wrongID {
            wrong = record.wrong.contains(id) ? record.wrong : record.wrong + [id]
            rule = table.wrongRule > 0 ? table.wrongRule : record.wrong.last == id ? record.rule : 0
        }
        board.restore(wrong: wrong, rule: rule, selected: record.selected)
        // 杀掉重进：交过的那一行先摆回去，回执来了就在它身上演
        if phase.waitsForPick, let i = context.lastPick, ids.indices.contains(i) {
            sent = i; sawSending = true
            board.pickUp(i, isLost: phase == .unsent)
            if case let .wrong(v) = phase { answer(.wrong(rule: v.rule, isOver: false)) }
        } else if phase.isOver { board.stop() }
    }

    public var record: QZTableRecord {
        QZTableRecord(struck: ids.filter { board.struck.contains($0) }, wrong: board.rows.filter(\.isBad).map(\.id), rule: board.hot, selected: board.selected.map { ids[$0] })
    }
    public var isWaiting: Bool { sent != nil }

    // MARK: 手

    public mutating func down(x: Double, y: Double, phase: QZSession.Phase) -> [QZEvent] {
        // 左边缘 24 以内是「返回」：不锁它，点一下照样算
        act(phase) { if $0.board.down(x: x, y: y), x >= 24 { $0.isDragging = true; return [.dragging(true)] }; return [] }
    }
    public mutating func move(x: Double, y: Double) -> [QZEvent] { board.move(x: x, y: y); isQuiet = false; return drain() }
    public mutating func up(cancelled: Bool = false) -> [QZEvent] {
        board.up(cancelled: cancelled)
        var events = drain()
        if isDragging { isDragging = false; events.append(.dragging(false)) }
        return events
    }
    public mutating func choose(_ i: Int, phase: QZSession.Phase) -> [QZEvent] { act(phase) { $0.board.choose(i); return [] } }
    public mutating func strike(_ i: Int, phase: QZSession.Phase) -> [QZEvent] { act(phase) { $0.board.strike(i); return [] } }
    public mutating func toggle(rule i: Int, phase: QZSession.Phase) -> [QZEvent] { act(phase) { $0.board.toggle(i); return [] } }
    public mutating func restoreAll(phase: QZSession.Phase) -> [QZEvent] { act(phase) { $0.board.restoreAll(); return [] } }
    public mutating func submit(phase: QZSession.Phase) -> [QZEvent] { act(phase) { $0.board.submit(); return [] } }

    private mutating func act(_ phase: QZSession.Phase, _ work: (inout QZTableDesk) -> [QZEvent]) -> [QZEvent] {
        guard phase.canTouch, sent == nil, !board.isBusy else { return [] }
        isQuiet = false
        var events: [QZEvent] = []
        if case .wrong = phase { events.append(.touched) }
        events += work(&self)
        return events + drain()
    }

    // MARK: 外壳

    public mutating func sync(phase: QZSession.Phase, refusals count: Int) -> [QZEvent] {
        let before = last
        last = phase; isQuiet = false
        if QZChoiceAgain.clears(from: before, to: phase) { startOver() }
        if count != refusals {
            refusals = count
            if sent != nil { letGo() }
        }
        guard sent != nil else {
            // 时间到，手里的没交
            if phase.isOver, before != phase { board.stop() }
            return drain()
        }
        switch phase {
        case .right: answer(.win)
        case let .ended(v): answer(.wrong(rule: v.rule, isOver: true))
        case let .wrong(v): if sawSending || before != phase { answer(.wrong(rule: v.rule, isOver: false)) }
        case .sending: sawSending = true; board.resend()
        case .unsent: sawSending = true; board.receive(.back, pick: sent)
        case .playing: if sawSending { letGo() }
        case .entering: break
        }
        return drain()
    }
    private mutating func answer(_ v: QZTableBoard.Verdict) { board.receive(v, pick: sent); sent = nil; sawSending = false }
    /// 服务器没收：放开，不算错，选着的还在。
    private mutating func letGo() { board.release(); sent = nil; sawSending = false }
    /// 「重新来过」：选错过的都复原，划掉的还在。
    private mutating func startOver() { board = QZTableBoard(board.layout, struck: board.struck, isReduced: board.isReduced); sent = nil; sawSending = false }

    public mutating func refit(_ layout: QZTableLayout) { board.refit(layout); isQuiet = false }

    public mutating func tick(_ dt: Double) -> [QZEvent] {
        let isMoving = board.step(dt)
        // 外壳没接这一份：放开，不一直等
        if sent != nil, !sawSending, board.time - sentAt > 0.6 { letGo() }
        isQuiet = !isMoving
        return drain()
    }

    private mutating func drain() -> [QZEvent] {
        board.takeCues().map { cue in
            switch cue {
            case let .feel(name): return .feel(name)
            case let .submit(i): sent = i; sawSending = false; sentAt = board.time; return .submit(.pick(index: i, optionID: ids[i]))
            case .settled: return .settled
            }
        }
    }
}

/// 旁白念的话。
public enum QZTableVoice {
    /// 一行：每一格带着列名。
    public static func row(_ i: Int, _ t: QZTable) -> String {
        zip(t.columns, t.rows[i].cells).map { "\($0)：\($1.isEmpty ? "空" : $1)" }.joined(separator: "，")
    }
    public static func state(_ i: Int, _ b: QZTableBoard) -> String {
        let r = b.rows[i]
        if r.isBad { return "不对，不能再选" }
        if b.selected == i { return b.stage == .hold ? "已选，等结果" : b.isLost ? "已选，没送到" : "已选" }
        return r.isStruck ? "已划掉" : ""
    }
    public static func cut(_ isStruck: Bool) -> String { isStruck ? "恢复这一行" : "划掉这一行" }
    public static func rule(_ i: Int, _ t: QZTable) -> String { "规则 \(t.rules[i].k)：\(t.rules[i].t)" }
}

/// 宠物看着你查表。照小程序 q-table/pet.js。
public enum QZTablePet {
    public static let cue = QZPetCue(right: ["我也数到这一行了。", "一行一行看，就它不对劲。", "我刚要指给你看。"], rightAfterMiss: ["这回对上了。", "绕了一圈，还是它。"],
                                     wrong: ["我也看串行了。", "少一行，更好找了。", "再对一遍，我陪你。"], waitRight: 1.2, waitWrong: 1.1)
    public static let spot = QZPetSpot(right: 4, bottom: -6)
}

public extension QZSamples {
    /// 证据表：虚构主题《最后一件失物》，和小程序 tests/playrun/v-1/kits.js 同一份。
    static func table(long: Bool = false) -> QZQuestion {
        let s = Array("那天夜里最后一班船靠岸的时候码头上只剩下一个抱着录音机等人的姑娘灯还亮着没有人答应")
        func cut(_ n: Int, _ k: Int) -> String { String((0..<n).map { s[($0 + k) % s.count] }) }
        let cells = [["守桥人", "周一", "一只手套"], ["卖花的", "周三", "半张船票"], ["画家", "周四", "一把伞"], ["阿禾", "周六", "一盘录音带"], ["送信的", "周日", "一枚邮票"]]
        // 后端的上限：5 列 12 行，列名 12 字，格子 24 字，规则 6 条各 30 字
        let t: QZTable = long
            ? QZTable(columns: (0..<5).map { cut(12, $0 * 3) }, rows: (0..<12).map { r in QZTable.Row(id: "r\(r + 1)", cells: (0..<5).map { cut(24, r * 5 + $0 * 7) }) },
                      rules: (0..<6).map { QZTable.Rule(k: "规\($0 + 1)", t: cut(30, $0 * 4)) })
            : QZTable(columns: ["来的人", "哪天", "说丢了什么"], rows: cells.enumerated().map { QZTable.Row(id: "r\($0.offset + 1)", cells: $0.element) },
                      rules: [QZTable.Rule(k: "①", t: "周一闭馆，没人来过"), QZTable.Rule(k: "②", t: "她坐的是周六的末班船"), QZTable.Rule(k: "③", t: "她丢的东西会出声")])
        var q = QZQuestion(id: long ? "table-long" : "table", title: long ? cut(60, 0) : "簿子上哪一行，写的是她？",
                           body: .choice(t.rows.map { QZItem(id: $0.id, text: $0.cells[0]) }), canHint: true)
        q.table = t
        return q
    }
}
