import Foundation
import SRCore
@testable import SRQuestions

/// 一种题的画面，去掉画的部分：动手、等回执、放开。界面里的 Model 在 SwiftUI 模块里，这里测不到，
/// 所以没有 Desk 的四种（竹简、排序、分类、剧情）照 Model 的 update / drain 抄了接线；有 Desk 的直接用 Desk。
protocol AcceptRig {
    /// 现在能重新作答。
    var canAct: Bool { get }
    var isWaiting: Bool { get }
    mutating func tick(_ dt: Double) -> [QZEvent]
    mutating func sync(_ phase: QZSession.Phase, _ question: QZQuestion, _ refusals: Int) -> [QZEvent]
    /// 摆出对的（或错的）那份，做到会交为止；走旁白那条路，和手走的是同一段代码。
    mutating func act(right: Bool, _ phase: QZSession.Phase) -> [QZEvent]
    /// 动了手又反悔：什么都不该交。
    mutating func undo(_ phase: QZSession.Phase) -> [QZEvent]
}

/// 假服务器：第几个对就是对。逐项判的按合同第 9 节回 `run.judge`。
struct AcceptServer {
    var seq = 0, pairs: [[String]] = [], placement: [String: String] = [:], bins: [String] = []
    static let sides = ["i1": "b1", "i2": "b2", "i3": "b1", "i4": "b2"]

    mutating func verdict(_ request: QZSession.Request, _ question: QZQuestion, cooldown: Double = 0) -> QZVerdict? {
        let body = question.body
        switch request.payload {
        case let .pick(index, _): return QZVerdict(index == 1 ? .right : .wrong, reply: index == 1 ? "是它。" : "不是。", cooldown: index == 1 ? 0 : cooldown)
        case .branch: return QZVerdict(.ended, reply: "门关上了。")
        default: break
        }
        var bad: [JSONValue] = [], isSolved = true
        switch request.payload {
        case let .slots(map): if map != [2: "将"] { bad = [.number(2)] }
        case let .order(ids): bad = zip(ids, ids.dropFirst()).filter { a, b in Int(a.dropFirst())! + 1 != Int(b.dropFirst())! }.map { JSONValue.string($0.1) }
        case let .pairs(list):
            let p = list[0]
            if p.left.dropFirst() != p.right.dropFirst() { bad = [.string(p.left), .string(p.right)] } else { pairs.append([p.left, p.right]); isSolved = pairs.count == 3 }
        case let .round(bin, rows, inside):
            if let id = rows.first(where: { (Self.sides[$0] == bin) != inside.contains($0) }) { bad = [.string(id)] } else { placement = Self.sides; bins.append(bin) }
        default: return nil
        }
        seq += 1
        let done: JSONValue
        switch request.payload {
        case .slots: done = .object(["text": .string(bad.isEmpty ? "振威将军第" : "")])
        case let .order(ids): done = .object(["order": .array(bad.isEmpty ? ids.map(JSONValue.string) : [])])
        case .pairs: done = .object(["pairs": .array(pairs.map { .array($0.map(JSONValue.string)) })])
        default: done = .object(["placement": .object(placement.mapValues(JSONValue.string)), "cats": .object(Dictionary(uniqueKeysWithValues: bins.map { ($0, JSONValue.number(1)) }))])
        }
        let judge = QZJudge(stop: 1, kind: body.kind, seq: seq, result: bad.isEmpty ? (isSolved ? "solved" : "step") : "wrong", bad: bad, done: done)
        guard var v = judge.verdict(for: body) else { return nil }
        if v.outcome == .wrong { v.cooldown = cooldown }
        return v
    }
}

enum AcceptText {
    static func width(_ text: String, _ size: Double) -> Double { text.reduce(0.0) { $0 + ($1.isASCII ? 0.55 : 1.0) * size } }
    static func items(_ q: QZQuestion) -> [QZItem] {
        switch q.body {
        case let .choice(o), let .image(o): return o
        case let .order(o, _): return o
        default: return []
        }
    }
    static func isWrong(_ p: QZSession.Phase) -> Bool { if case .wrong = p { return true }; return false }
    static func wasSent(_ p: QZSession.Phase) -> Bool { p == .sending || p == .unsent }
}

/// 照 `QZChoiceBambooModel`。
struct AcceptBambooRig: AcceptRig {
    var stack: QZChoiceBambooStack, items: [QZItem], phase = QZSession.Phase.playing, refusals = 0
    init(_ q: QZQuestion, _ c: QZContext) {
        items = AcceptText.items(q)
        let layout = QZChoiceBambooLayout(texts: items.map(\.text), context: c, measure: { text, font in AcceptText.width(text, font.size) })
        stack = QZChoiceBambooStack(layout: layout, look: c.look, reduced: c.reduced)
    }
    var canAct: Bool { stack.stage == .free }
    var isWaiting: Bool { stack.stage == .hold || stack.stage == .fall }
    mutating func drain() -> [QZEvent] {
        var out: [QZEvent] = []
        for cue in stack.takeCues() {
            switch cue {
            case let .submit(i): out.append(.submit(.pick(index: i, optionID: items[i].id)))
            case .crushed: out.append(.feel(.wrong))
            case .won: out.append(.feel(.right))
            case .settled: out.append(.settled)
            case .notch, .landed: break
            }
        }
        return out
    }
    mutating func tick(_ dt: Double) -> [QZEvent] { stack.step(dt); return drain() }
    mutating func sync(_ next: QZSession.Phase, _ question: QZQuestion, _ count: Int) -> [QZEvent] {
        let was = phase; phase = next
        switch next {
        case let .right(v), let .wrong(v): stack.setUnsent(false); stack.receive(v)
        case .unsent: stack.setUnsent(true)
        case .sending: stack.setUnsent(false)
        case .playing: if AcceptText.wasSent(was) { stack.setUnsent(false); stack.release() }
        case .entering, .ended: break
        }
        if count != refusals { refusals = count; stack.setUnsent(false); stack.release() }
        return drain()
    }
    mutating func act(right: Bool, _ phase: QZSession.Phase) -> [QZEvent] {
        guard phase.canTouch, stack.canTouch else { return [] }
        stack.choose(right ? 1 : 0)
        return (AcceptText.isWrong(phase) ? [.touched] : []) + drain()
    }
    mutating func undo(_ phase: QZSession.Phase) -> [QZEvent] {
        let y = stack.jaws.upper - 6
        stack.down(1, y: y); for i in 1...20 { stack.move(1, y: y + Double(i) * 20) }; stack.up(1, cancelled: true)
        return drain()
    }
}

struct AcceptDotRig: AcceptRig {
    var desk: QZChoiceDotDesk
    init(_ q: QZQuestion, _ c: QZContext) {
        let items = AcceptText.items(q)
        desk = QZChoiceDotDesk(options: items, layout: QZChoiceDotLayout(title: q.title, options: items.map(\.text), context: c, measure: { AcceptText.width($0, $1) }), context: c)
    }
    var canAct: Bool { desk.pending == nil && desk.ring.stage == .play }
    var isWaiting: Bool { desk.pending != nil }
    mutating func tick(_ dt: Double) -> [QZEvent] { desk.tick(dt) }
    mutating func sync(_ phase: QZSession.Phase, _ question: QZQuestion, _ refusals: Int) -> [QZEvent] { desk.sync(phase: phase, refusals: refusals) }
    mutating func act(right: Bool, _ phase: QZSession.Phase) -> [QZEvent] { desk.choose(right ? 1 : 0, phase: phase) }
    mutating func undo(_ phase: QZSession.Phase) -> [QZEvent] {
        let o = desk.ring.place(1)
        return desk.down(x: o.x, y: o.y, phase: phase) + desk.move(x: o.x + 30, y: o.y + 20) + desk.up(cancelled: true)
    }
}

struct AcceptImageRig: AcceptRig {
    var desk: QZImageDesk
    init(_ q: QZQuestion, _ c: QZContext) { desk = QZImageDesk(items: AcceptText.items(q), ratios: [1.33, 0.75, 1.0], context: c, height: 844, phase: .playing) }
    var canAct: Bool { desk.board.stage == .play }
    var isWaiting: Bool { desk.board.isWaiting }
    mutating func tick(_ dt: Double) -> [QZEvent] { desk.tick(dt) }
    mutating func sync(_ phase: QZSession.Phase, _ question: QZQuestion, _ refusals: Int) -> [QZEvent] { desk.sync(phase: phase, refusals: refusals) }
    mutating func act(right: Bool, _ phase: QZSession.Phase) -> [QZEvent] { desk.choose(right ? 1 : 0) }
    /// 画了小半圈就松手。
    mutating func undo(_ phase: QZSession.Phase) -> [QZEvent] {
        let p = desk.layout.photos[1]; var out = desk.down(x: p.x - p.halfWidth, y: p.y - p.halfHeight)
        for i in 1...10 { out += desk.move(x: p.x - p.halfWidth + Double(i) * p.halfWidth / 6, y: p.y - p.halfHeight) }
        return out + desk.up()
    }
}

struct AcceptSpellRig: AcceptRig {
    var desk: QZSpellDesk
    init(_ q: QZQuestion, _ c: QZContext) { desk = QZSpellDesk(question: q, context: c)! }
    private var gap: Int { desk.layout.cells.firstIndex { $0.isGap }! }
    var canAct: Bool { !desk.board.isWaiting && (desk.board.stage == .play || desk.board.stage == .show || desk.board.stage == .refused) }
    var isWaiting: Bool { desk.board.isWaiting }
    mutating func tick(_ dt: Double) -> [QZEvent] { desk.tick(dt) }
    mutating func sync(_ phase: QZSession.Phase, _ question: QZQuestion, _ refusals: Int) -> [QZEvent] { desk.sync(phase: phase, refusals: refusals) }
    mutating func act(right: Bool, _ phase: QZSession.Phase) -> [QZEvent] {
        let put = desk.choose(tile: right ? 0 : 1, cell: gap, phase: phase)
        // 前一句已经报过「动手了」，后一句里的不再报一遍
        return put + desk.rubAll(phase: phase).filter { $0 != .touched }
    }
    mutating func undo(_ phase: QZSession.Phase) -> [QZEvent] {
        let put = desk.choose(tile: 1, cell: gap, phase: phase)
        return put + desk.take(cell: gap, phase: phase) + desk.rubAll(phase: phase)
    }
}

/// 照 `QZOrderModel`。
struct AcceptOrderRig: AcceptRig {
    var board: QZOrderBoard, phase = QZSession.Phase.playing, refusals = 0, isAnswering = false
    init(_ q: QZQuestion, _ c: QZContext) {
        var word: String?
        if case let .order(_, w) = q.body { word = w }
        let items = AcceptText.items(q), layout = QZOrderLayout(texts: items.map(\.text), word: word, context: c, measure: { AcceptText.width($0, $1) })
        board = QZOrderBoard(items: items, layout: layout, look: c.look, reduced: c.reduced)
    }
    var canAct: Bool { !isAnswering && (board.stage == .play || board.stage == .fallen) }
    var isWaiting: Bool { board.isWaiting }
    mutating func drain() -> [QZEvent] {
        var out: [QZEvent] = []
        for cue in board.takeCues() {
            switch cue {
            case let .submit(order): isAnswering = true; out.append(.submit(.order(order)))
            case .wipe: isAnswering = false
            case .refused: isAnswering = false; out.append(.feel(.wrong))
            case .right: isAnswering = false; out.append(.feel(.right))
            case .settled: out.append(.settled)
            case .grab, .moved, .cracked: break
            }
        }
        return out
    }
    mutating func tick(_ dt: Double) -> [QZEvent] { board.step(dt); return drain() }
    mutating func sync(_ next: QZSession.Phase, _ question: QZQuestion, _ count: Int) -> [QZEvent] {
        let was = phase; phase = next
        switch next {
        case let .right(v), let .wrong(v): if board.isWaiting { board.receive(v) }
        case .unsent: board.setUnsent(true)
        case .sending: board.setUnsent(false)
        case .playing: if AcceptText.wasSent(was) { board.release(); isAnswering = false }
        case .entering, .ended: break
        }
        if count != refusals { refusals = count; board.release(); isAnswering = false }
        return drain()
    }
    mutating func act(right: Bool, _ phase: QZSession.Phase) -> [QZEvent] {
        guard phase.canTouch, !isAnswering else { return [] }
        let ids = board.strips.map(\.id).sorted(), want = right ? ids : [ids[1], ids[0]] + ids.dropFirst(2)
        for (slot, id) in want.enumerated() { if let i = board.strips.firstIndex(where: { $0.id == id }) { board.place(i, at: slot) } }
        board.wipeAll()
        return (AcceptText.isWrong(phase) ? [.touched] : []) + drain()
    }
    mutating func undo(_ phase: QZSession.Phase) -> [QZEvent] { board.place(0, at: 2); board.place(0, at: 0); return drain() }
}

struct AcceptMatchRig: AcceptRig {
    var desk: QZMatchDesk
    init(_ q: QZQuestion, _ c: QZContext) {
        var l: [QZItem] = [], r: [QZItem] = []
        if case let .match(a, b) = q.body { l = a; r = b }
        desk = QZMatchDesk(question: q, layout: QZMatchLayout(left: l.map(\.text), right: r.map(\.text), context: c, measure: { AcceptText.width($0, $1) }), context: c)
    }
    var canAct: Bool { desk.isCalm && desk.board.time > 1 }
    var isWaiting: Bool { desk.pending != nil }
    mutating func tick(_ dt: Double) -> [QZEvent] { desk.tick(dt) }
    mutating func sync(_ phase: QZSession.Phase, _ question: QZQuestion, _ refusals: Int) -> [QZEvent] { desk.sync(phase: phase, confirmed: question.confirmed, refusals: refusals) }
    /// 对：第几行推第几条；错：把多出来的那条推上去。
    mutating func act(right: Bool, _ phase: QZSession.Phase) -> [QZEvent] {
        guard let k = desk.board.rows.firstIndex(where: { $0.bond == .open }) else { return [] }
        return desk.send(strip: right ? k : 3, to: k, phase: phase)
    }
    mutating func undo(_ phase: QZSession.Phase) -> [QZEvent] { desk.choose(strip: 0, phase: phase) + desk.choose(strip: 0, phase: phase) }
}

/// 照 `QZSortingModel`（两类的题：最后一轮就是第一轮）。
struct AcceptSortingRig: AcceptRig {
    var board: QZSortingBoard, phase = QZSession.Phase.playing, question: QZQuestion, refusals = 0
    init(_ q: QZQuestion, _ c: QZContext) {
        var b: [QZItem] = [], i: [QZItem] = []
        if case let .sorting(x, y) = q.body { b = x; i = y }
        question = q
        board = QZSortingBoard(bins: b, items: i, context: c, measure: { text, size, _ in AcceptText.width(text, size) })
    }
    var canAct: Bool { !board.isWaiting && (board.stage == .draw || board.stage == .pull) }
    var isWaiting: Bool { board.isWaiting }
    mutating func drain() -> [QZEvent] {
        var out: [QZEvent] = []
        for cue in board.takeCues() {
            switch cue {
            case let .submit(p): out.append(.submit(p))
            case .stuck: out.append(.feel(.wrong))
            case .parted: out.append(.feel(.right))
            case .settled: out.append(.settled)
            case .turned, .passed, .nextRound: break
            }
        }
        return out
    }
    mutating func tick(_ dt: Double) -> [QZEvent] { board.step(dt); return drain() }
    private mutating func accept(_ v: QZVerdict) { guard board.isWaiting else { return }; board.setUnsent(false); board.receive(v); board.pullApart() }
    mutating func sync(_ next: QZSession.Phase, _ q: QZQuestion, _ count: Int) -> [QZEvent] {
        let was = phase, before = question; phase = next; question = q
        switch next {
        case let .right(v): accept(v)
        case let .wrong(v): if board.isWaiting { board.setUnsent(false); board.receive(v) }
        case .unsent: board.setUnsent(true)
        case .sending: board.setUnsent(false)
        case .playing:
            if AcceptText.wasSent(was) {
                if q.rounds > before.rounds || q.confirmed != before.confirmed { accept(QZVerdict(.step)) } else { board.setUnsent(false); board.release() }
            }
        case .entering, .ended: break
        }
        if count != refusals { refusals = count; board.setUnsent(false); board.release() }
        return drain()
    }
    mutating func act(right: Bool, _ phase: QZSession.Phase) -> [QZEvent] {
        guard phase.canTouch, canAct else { return [] }
        for i in board.rows.indices {
            let want = !right || AcceptServer.sides[board.rows[i].id] == "b1" ? 1 : -1
            for _ in 0..<2 where board.rows[i].side != want { board.flip(i) }
        }
        board.pullApart()
        return (AcceptText.isWrong(phase) ? [.touched] : []) + drain()
    }
    mutating func undo(_ phase: QZSession.Phase) -> [QZEvent] { board.flip(0); board.flip(0); return drain() }
}

/// 剧情的画面还没合进来，这份接线照 `QZStoryBoard` 的注释写：下一段从题面来，走到头从 `.ended` 来。
struct AcceptStoryRig: AcceptRig {
    var board: QZStoryBoard, phase = QZSession.Phase.playing, step: String, refusals = 0
    init(_ q: QZQuestion, _ c: QZContext) {
        guard case let .story(s) = q.body else { fatalError("不是剧情题") }
        step = s.id
        board = QZStoryBoard(step: s, layout: QZStoryLayout(context: c, measure: { AcceptText.width($0, $1) }), look: c.look, reduced: c.reduced)
    }
    var canAct: Bool { board.stage == .write }
    var isWaiting: Bool { board.isWaiting }
    mutating func drain() -> [QZEvent] {
        var out: [QZEvent] = []
        for cue in board.takeCues() {
            switch cue {
            case let .submit(i): out.append(.submit(board.payload(i)))
            case .settled: out.append(.settled)
            case .press, .character, .next: break
            }
        }
        return out
    }
    mutating func tick(_ dt: Double) -> [QZEvent] { board.step(dt); return drain() }
    mutating func sync(_ next: QZSession.Phase, _ q: QZQuestion, _ count: Int) -> [QZEvent] {
        let was = phase; phase = next
        switch next {
        case let .ended(v), let .right(v): board.receive(v)
        case .unsent: board.setUnsent(true)
        case .sending: board.setUnsent(false)
        case .playing:
            if AcceptText.wasSent(was) {
                if case let .story(s) = q.body, s.id != step { step = s.id; board.receive(QZVerdict(.next(s))) } else { board.release() }
            }
        case .entering, .wrong: break
        }
        if count != refusals { refusals = count; board.release() }
        return drain()
    }
    mutating func act(right: Bool, _ phase: QZSession.Phase) -> [QZEvent] { guard phase.canTouch else { return [] }; board.write(right ? 1 : 0); return drain() }
    /// 写了一点就松手。
    mutating func undo(_ phase: QZSession.Phase) -> [QZEvent] {
        guard let r = board.option(0) else { return [] }
        let x = r.x + r.written, y = r.lines[0].y + r.lineHeight / 2
        board.down(x: x, y: y); for i in 1...6 { board.move(x: x + Double(i) * 4, y: y); board.step(1.0 / 60) }; board.up()
        return drain()
    }
}

/// 真的外壳（`QZShell`）加一种题。时间自己走。
struct AcceptHost {
    var shell: QZShell, rig: any AcceptRig, server = AcceptServer(), now = 100.0, sent: [QZSession.Request] = [], events: [QZEvent] = [], effects: [QZShell.Effect] = [], count = 0, seen: (QZSession.Phase, QZQuestion, Int)?
    let name: String

    init(_ name: String, _ question: QZQuestion, _ context: QZContext, _ make: (QZQuestion, QZContext) -> any AcceptRig) {
        self.name = name; shell = QZShell(question: question, scope: "局", entrance: false); rig = make(question, context); update()
    }
    mutating func update() {
        let next = (shell.phase, shell.question, shell.refusals)
        if let s = seen, s.0 == next.0, s.1 == next.1, s.2 == next.2 { return }
        seen = next
        take(rig.sync(next.0, next.1, next.2))
    }
    mutating func take(_ list: [QZEvent]) {
        for event in list {
            events.append(event); count += 1
            run(shell.handle(event, now: now, id: "\(name)\(count)"))
            update()
        }
    }
    mutating func run(_ list: [QZShell.Effect]) { for e in list { effects.append(e); if case let .send(r) = e { sent.append(r) } } }
    mutating func wait(_ seconds: Double, until stop: (AcceptHost) -> Bool = { _ in false }) {
        var left = seconds
        while left > 0, !stop(self) { left -= 1.0 / 30; now += 1.0 / 30; take(rig.tick(1.0 / 30)) }
    }
    /// 等到能动手，摆好，做到交出去。
    mutating func act(right: Bool) {
        wait(12) { $0.rig.canAct }
        let n = asks.count, r = shell.refusals
        take(rig.act(right: right, shell.phase))
        wait(8) { $0.asks.count > n || $0.shell.refusals > r }
    }
    mutating func answer(_ result: QZSubmitResult, for id: String? = nil) {
        guard let id = id ?? asks.last?.id else { return }
        run(shell.receive(result, for: id, now: now)); update()
    }
    /// 服务器照实说。
    mutating func judge(cooldown: Double = 0) {
        guard let last = asks.last, let v = server.verdict(last, shell.question, cooldown: cooldown) else { return }
        answer(.verdict(v), for: last.id)
    }
    /// 一路做对，做到收尾演完。
    mutating func finish() {
        for _ in 0..<4 where !shell.phase.isOver { act(right: true); judge() }
        wait(14) { $0.shell.stage == .reading }
        if let f = shell.session.final { answer(.verdict(QZVerdict(.right, reply: "成了。")), for: f.id) }
    }
    /// 作答的那几次，不算逐项全对以后补交的整份。
    var asks: [QZSession.Request] { sent.filter { !$0.id.hasSuffix("-all") } }
    func times(_ event: QZEvent) -> Int { events.filter { $0 == event }.count }
}
