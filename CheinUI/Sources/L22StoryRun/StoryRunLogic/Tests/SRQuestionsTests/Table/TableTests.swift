import SRCore
import XCTest
@testable import SRQuestions

/// 证据表。期望值是小程序 q-table 的真代码跑出来的（TableCases.swift，由 node/Table/check.mjs --write 生成）。
final class TableTests: XCTestCase {
    private struct Rect: Decodable { var top: Double, bottom: Double, width: Double }
    private struct Face: Decodable {
        struct Row: Decodable { var id: String, cells: [[String]], y: Double, height: Double }
        struct Rule: Decodable { var key: String, lines: [String], short: String, x: Double, width: Double }
        var size: Double, lineHeight: Double, headSize: Double, headLineHeight: Double, columnX: [Double], columnWidth: [Double], head: [[String]], headHeight: Double
        var rows: [Row], rules: [Rule], ruleSize: Double, ruleLineHeight: Double, keyWidth: Double, isFolded: Bool, isChips: Bool
        var tableTop: Double, body: Double, viewHeight: Double, total: Double, most: Double
    }
    private struct Table: Decodable {
        struct Row: Decodable { var id: String, cells: [String] }
        struct Rule: Decodable { var k: String, t: String }
        var columns: [String], rows: [Row], rules: [Rule]
        var made: QZTable { QZTable(columns: columns, rows: rows.map { QZTable.Row(id: $0.id, cells: $0.cells) }, rules: rules.map { QZTable.Rule(k: $0.k, t: $0.t) }) }
    }
    private struct Page: Decodable { var table: String, width: Double, top: Double, bottom: Double, want: Face }
    private struct Shot: Decodable {
        var stage: String, selected: Int, struck: [Bool], bad: [Bool], cut: [Double], on: [Double], wrong: [Double], scroll: Double, hot: Int, open: Int
        var ruleHot: [Double], ruleOpen: [Double], shown: Double, win: Double, wait: Double, shake: Double, button: String, cues: [String]
    }
    private struct Run: Decodable { var name: String, table: String, reduced: Bool?, room: Rect, ops: [[JSONValue]], want: [Shot] }
    private struct All: Decodable { var tables: [String: Table], layouts: [Page], runs: [Run] }

    private static let all: All = {
        do { return try JSONDecoder().decode(All.self, from: Data(TableCases.json.utf8)) } catch { fatalError("\(error)") }
    }()
    private static let measure: QZTableLayout.Measure = { text, size, _ in text.reduce(0) { $0 + ($1.isASCII ? 0.55 : 1) * size } }
    private func layout(_ name: String, width: Double, top: Double, bottom: Double) throws -> QZTableLayout {
        QZTableLayout(try XCTUnwrap(Self.all.tables[name]).made, width: width, top: top, bottom: bottom, measure: Self.measure)
    }
    private func short() -> QZTableLayout { QZTableLayout(QZSamples.table().table!, context: QZContext(look: .paper, top: 155, bottom: 800), measure: Self.measure) }

    // MARK: 和小程序一样

    func testLayoutsMatchTheMiniProgram() throws {
        for c in Self.all.layouts {
            let l = try layout(c.table, width: c.width, top: c.top, bottom: c.bottom), w = c.want, at = "\(c.table) \(c.width)"
            XCTAssertEqual(l.size, w.size, at); XCTAssertEqual(l.headSize, w.headSize, at); XCTAssertEqual(l.isFolded, w.isFolded, at); XCTAssertEqual(l.isChips, w.isChips, at)
            XCTAssertEqual(l.head, w.head, at); XCTAssertEqual(l.rows.map(\.cells), w.rows.map(\.cells), at); XCTAssertEqual(l.rules.map(\.lines), w.rules.map(\.lines), at); XCTAssertEqual(l.rules.map(\.short), w.rules.map(\.short), at)
            let mine: [Double] = [l.lineHeight, l.headLineHeight, l.headHeight, l.ruleSize, l.ruleLineHeight, l.keyWidth, l.tableTop, l.body, l.viewHeight, l.total, l.most]
            let want: [Double] = [w.lineHeight, w.headLineHeight, w.headHeight, w.ruleSize, w.ruleLineHeight, w.keyWidth, w.tableTop, w.body, w.viewHeight, w.total, w.most]
            same(mine, want, at)
            same(l.columnX + l.columnWidth, w.columnX + w.columnWidth, at + " 列")
            same(l.rows.flatMap { [$0.y, $0.height] }, w.rows.flatMap { [$0.y, $0.height] }, at + " 行")
            same(l.rules.flatMap { [$0.x, $0.width] }, w.rules.flatMap { [$0.x, $0.width] }, at + " 规则")
        }
    }
    private func same(_ a: [Double], _ b: [Double], _ at: String) {
        XCTAssertEqual(a.count, b.count, at)
        for (i, (x, y)) in zip(a, b).enumerated() { XCTAssertEqual(x, y, accuracy: 0.0001, "\(at) 第 \(i) 个") }
    }

    func testHandsMatchTheMiniProgramStepByStep() throws {
        for run in Self.all.runs {
            let l = try layout(run.table, width: run.room.width, top: run.room.top, bottom: run.room.bottom)
            var b = QZTableBoard(l, isReduced: run.reduced ?? false), y0 = 0.0
            if run.reduced != true { b.step(0) }
            for (i, op) in run.ops.enumerated() {
                func n(_ k: Int) -> Double { if op.indices.contains(k), case let .number(v) = op[k] { return v }; return 0 }
                let a = Int(n(1))
                switch op[0].text ?? "" {
                case "step": for _ in 0..<a { b.step(1.0 / 60) }
                case "down":
                    let r = l.rows[Int(n(2))]
                    y0 = l.body + r.y - b.scroll + min(r.height, 60) / 2
                    b.down(x: n(1), y: y0)
                case "move": b.move(x: n(1), y: y0 + n(3))
                case "up": b.up()
                case "cancel": b.up(cancelled: true)
                case "choose":
                    b.choose(a)
                    // 小程序的读屏按钮不滚；期望值里已经滚到位，这里也直接到位
                    b.jump()
                case "strike": b.strike(a)
                case "rule": b.toggle(a)
                case "all": b.restoreAll()
                case "submit": b.submit()
                case "right": b.receive(.win, pick: a)
                case "wrong": b.receive(.wrong(rule: Int(n(2)), isOver: op.count > 3 && op[3].flag == true), pick: a)
                case "back": b.receive(.back, pick: b.selected)
                default: XCTFail("不认识 \(op)")
                }
                let w = run.want[i], at = "\(run.name) 第 \(i + 1) 步"
                XCTAssertEqual("\(b.stage)", w.stage, at); XCTAssertEqual(b.selected ?? -1, w.selected, at); XCTAssertEqual(b.rows.map(\.isStruck), w.struck, at); XCTAssertEqual(b.rows.map(\.isBad), w.bad, at)
                XCTAssertEqual(b.hot, w.hot, at); XCTAssertEqual(b.open ?? -1, w.open, at); XCTAssertEqual(b.button ?? "", w.button, at)
                same(b.rows.map(\.cut) + b.rows.map(\.on) + b.rows.map(\.wrong), w.cut + w.on + w.wrong, at)
                same(b.rules.map(\.hot) + b.rules.map(\.open), w.ruleHot + w.ruleOpen, at)
                same([b.scroll, b.shown, b.win, b.wait, b.shake], [w.scroll, w.shown, w.win, w.wait, w.shake], at)
                XCTAssertEqual(b.takeCues().map(said), w.cues, at)
            }
        }
    }
    private func said(_ cue: QZTableBoard.Cue) -> String {
        switch cue {
        case .feel(.grab): "touch"
        case let .feel(f): f.rawValue
        case let .submit(i): "answer \(i)"
        case .settled: "settle"
        }
    }

    // MARK: 和外壳之间

    private func desk(_ phase: QZSession.Phase = .playing, record: QZTableRecord = QZTableRecord(), lastPick: Int? = nil, wrongID: String? = nil) -> QZTableDesk {
        var t = QZSamples.table().table!, c = QZContext(look: .paper, top: 155, bottom: 800)
        t.wrongID = wrongID; c.lastPick = lastPick
        return QZTableDesk(t, record: record, layout: short(), phase: phase, context: c)
    }
    @discardableResult private func run(_ d: inout QZTableDesk, _ seconds: Double) -> [QZEvent] { (0..<Int(seconds * 60)).flatMap { _ in d.tick(1.0 / 60) } }

    func testWrongThenRight() {
        var d = desk()
        run(&d, 3)
        _ = d.choose(1, phase: .playing)
        XCTAssertEqual(d.submit(phase: .playing).last, .submit(.pick(index: 1, optionID: "r2")))
        XCTAssertTrue(d.choose(2, phase: .playing).isEmpty, "交了就锁住")
        _ = d.sync(phase: .sending, refusals: 0)
        var v = QZVerdict(.wrong, reply: "那天没有船。"); v.rule = 2
        _ = d.sync(phase: .wrong(v), refusals: 0)
        XCTAssertTrue(run(&d, 3).contains(.feel(.wrong)))
        XCTAssertEqual(d.record, QZTableRecord(wrong: ["r2"], rule: 2))
        XCTAssertEqual(d.choose(3, phase: .wrong(v)).first, .touched)
        _ = d.submit(phase: .playing); _ = d.sync(phase: .sending, refusals: 0); _ = d.sync(phase: .right(QZVerdict(.right)), refusals: 0)
        let events = run(&d, 3)
        XCTAssertTrue(events.contains(.feel(.right))); XCTAssertEqual(events.filter { $0 == .settled }.count, 1)
        XCTAssertEqual(d.board.selected, 3); XCTAssertEqual(d.board.win, 1)
    }
    func testUnsentKeepsTheRowAndResendsIt() {
        var d = desk()
        _ = d.choose(2, phase: .playing); _ = d.submit(phase: .playing); _ = d.sync(phase: .sending, refusals: 0)
        _ = d.sync(phase: .unsent, refusals: 0); run(&d, 1)
        XCTAssertEqual(d.board.selected, 2); XCTAssertEqual(d.board.button, "重试"); XCTAssertEqual(QZTableVoice.state(2, d.board), "已选，没送到")
        _ = d.sync(phase: .sending, refusals: 0)
        XCTAssertEqual(d.board.stage, .hold); XCTAssertNil(d.board.button)
        _ = d.sync(phase: .right(QZVerdict(.right)), refusals: 0)
        XCTAssertTrue(run(&d, 3).contains(.settled))
    }
    func testRefusedLetsGoAndIsNotAMiss() {
        var d = desk()
        _ = d.choose(2, phase: .playing); _ = d.submit(phase: .playing)
        _ = d.sync(phase: .playing, refusals: 1)
        XCTAssertEqual(d.board.stage, .play); XCTAssertEqual(d.board.selected, 2); XCTAssertEqual(d.board.button, "确认"); XCTAssertFalse(d.isWaiting)
    }
    func testComingBackKeepsEverything() {
        var d = desk(record: QZTableRecord(struck: ["r1"], wrong: ["r2"], rule: 2, selected: "r4"), wrongID: "r2")
        XCTAssertTrue(d.board.rows[0].isStruck); XCTAssertTrue(d.board.rows[1].isBad); XCTAssertEqual(d.board.hot, 2); XCTAssertEqual(d.board.selected, 3)
        // 「重新来过」：服务器没有错过的记录，选错过的就不算了
        d = desk(record: QZTableRecord(struck: ["r1"], wrong: ["r2"], rule: 2))
        XCTAssertFalse(d.board.rows[1].isBad); XCTAssertTrue(d.board.rows[0].isStruck)
        // 交过、没送到就被杀掉
        d = desk(.unsent, lastPick: 3)
        XCTAssertEqual(d.board.selected, 3); XCTAssertEqual(d.board.button, "重试")
    }
    func testOutOfTriesSettlesWithoutAWin() {
        var d = desk()
        _ = d.choose(0, phase: .playing); _ = d.submit(phase: .playing); _ = d.sync(phase: .sending, refusals: 0); _ = d.sync(phase: .ended(QZVerdict(.ended)), refusals: 0)
        let events = run(&d, 3)
        XCTAssertFalse(events.contains(.feel(.right))); XCTAssertEqual(events.filter { $0 == .settled }.count, 1); XCTAssertNil(d.board.selected)
    }

    // MARK: 题面和外壳

    func testTableQuestionsAreStillChoicesButNotCovered() {
        for q in [QZSamples.table(), QZSamples.table(long: true)] {
            XCTAssertEqual(q.body.kind, .choice)
            for look in Look.allCases { XCTAssertTrue(QZShell.canStart(q, look: look)); XCTAssertFalse(QZShell.isCovered(q, look)) }
        }
        XCTAssertTrue(QZShell.isCovered(QZSamples.short(.choice), .stardust))
    }
    /// 选错的那句话写在题面底下，等那一行演完再出来。
    func testWrongReplyIsWrittenByTheShell() {
        var s = QZShell(question: QZSamples.table(), scope: "局", entrance: false)
        _ = s.handle(.submit(.pick(index: 1, optionID: "r2")), now: 0, id: "a")
        _ = s.receive(.verdict(QZVerdict(.wrong, reply: "那天没有船。")), for: "a", now: 1)
        XCTAssertEqual(s.feedback(1.5), ""); XCTAssertEqual(s.feedback(1 + QZTableBoard.wrongTime), "那天没有船。")
    }
    func testKeepsakeIsTheHeadAndOneRow() {
        let l = short(), box = QZTableBoxes(QZTableBoard.finished(3, l))
        XCTAssertEqual(box.height, l.headHeight + l.rows[3].height + 8 + 6, accuracy: 0.001)
        XCTAssertEqual(box.rows.map(\.height).filter { $0 > 0 }.count, 1)
        XCTAssertEqual(box.keepsake(width: 390).height, box.height + 42, accuracy: 0.001)
    }
}
