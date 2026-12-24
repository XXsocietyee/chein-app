import SRCore
import XCTest
@testable import SRQuestions

final class SortingTests: XCTestCase {
    private let measure: QZSortingLayout.Measure = { t, s, _ in t.reduce(0) { $0 + ($1.isASCII ? 0.55 : 1) * s } }
    private func parts(_ q: QZQuestion) -> ([QZItem], [QZItem]) { if case let .sorting(b, i) = q.body { (b, i) } else { ([], []) } }
    private let bins3 = ["甲", "乙", "丙"].enumerated().map { QZItem(id: "b\($0.offset + 1)", text: $0.element) }
    private func board(_ look: Look = .paper, reduced: Bool = false, bins: [QZItem]? = nil, confirmed: [String: String] = [:], rounds: Int = 0) -> QZSortingBoard {
        let (b, i) = parts(QZSamples.short(.sorting)); return QZSortingBoard(bins: bins ?? b, items: i, confirmed: confirmed, rounds: rounds, context: QZContext(look: look, reduced: reduced), measure: measure)
    }
    @discardableResult private func run(_ b: inout QZSortingBoard, _ s: Double, _ each: (QZSortingBoard) -> Void = { _ in }) -> [QZSortingBoard.Cue] {
        var c: [QZSortingBoard.Cue] = []; for _ in 0..<Int(s * 60) { b.step(1 / 60); c += b.takeCues(); each(b) }; return c
    }
    /// 真的用手一笔画下来。sides：1 归这一类（线走右边），-1 归另一类。
    private func draw(_ b: inout QZSortingBoard, _ sides: [Int]) {
        var x = b.tip.x, y = b.tip.y; b.down(x: x, y: y)
        func go(_ nx: Double, _ ny: Double) { for i in 1...12 { b.move(x: x + (nx - x) * Double(i) / 12, y: y + (ny - y) * Double(i) / 12); b.step(1 / 60) }; x = nx; y = ny }
        for (r, s) in zip(b.rows, sides) where r.bottom > y { let tx = s > 0 ? b.layout.right - 20 : b.layout.left + 20; go(tx, max(y, r.top - 14)); go(tx, r.bottom + 6) }
        go(x, b.layout.bottom + 30); b.up()
    }
    @discardableResult private func pull(_ b: inout QZSortingBoard, _ d: Double = 300) -> [QZSortingBoard.Cue] {
        var c: [QZSortingBoard.Cue] = []; b.down(x: 80, y: b.layout.top + 40); for i in 1...30 { b.move(x: 80 - d * Double(i) / 30, y: b.layout.top + 40); c += run(&b, 1 / 60) }; b.up(); return c + b.takeCues()
    }
    private func submits(_ c: [QZSortingBoard.Cue]) -> [QZPayload] { c.compactMap { if case let .submit(p) = $0 { p } else { nil } } }

    func testLayoutFitsAndNothingIsCut() {
        for q in [QZSamples.short(.sorting), QZSamples.longest(.sorting)] { for w in [375.0, 390, 430] { for bottom in [560.0, 680, 800] {
            let (b, i) = parts(q), l = QZSortingLayout(heads: [b[0].text, b.dropFirst().map(\.text).joined(separator: "\n")], items: i, context: QZContext(look: .paper, width: w, bottom: bottom), measure: measure)
            XCTAssertEqual(l.rows.map { $0.lines.joined() }, i.map(\.text)); XCTAssertLessThanOrEqual(l.seated.rows.last!.bottom, bottom, "\(w) \(bottom) \(l.fontSize)")
            for (a, c) in zip(l.rows, l.rows.dropFirst()) { XCTAssertLessThan(a.bottom, c.top) }
            for r in l.rows { XCTAssertLessThan(r.width, l.right - l.left - 60) }
        } } }
    }
    func testDrawingDecidesEverySentence() {
        for look in Look.allCases {
            var b = board(look); run(&b, 0.6); draw(&b, [1, -1, 1, -1]); XCTAssertEqual(b.rows.map(\.side), [1, -1, 1, -1], "\(look)"); XCTAssertEqual(b.stage, .pull)
            XCTAssertEqual(submits(b.takeCues()), [], "画线不交")
        }
    }
    func testTheLineCanBeTakenBackBeforePulling() {
        var b = board(); run(&b, 0.6); draw(&b, [1, 1, 1, 1]); run(&b, 0.5)
        b.down(x: b.tip.x, y: min(b.tip.y, b.layout.bottom)); for i in 1...30 { b.move(x: b.tip.x, y: b.layout.bottom - Double(i) * 12); b.step(1 / 60) }; b.up()
        XCTAssertEqual(b.stage, .draw); XCTAssertEqual(b.rows[3].side, 0); draw(&b, [1, 1, -1, -1]); XCTAssertEqual(b.rows[3].side, -1)
    }
    func testPullingAsksOnceAndHoldsAtTheFirstSentence() {
        for look in Look.allCases {
            var b = board(look); run(&b, 0.6); draw(&b, [1, -1, 1, -1]); let c = pull(&b) + run(&b, 10)
            XCTAssertEqual(submits(c), [.round(bin: "b1", rows: ["i1", "i2", "i3", "i4"], inside: ["i1", "i3"])]); XCTAssertTrue(b.isWaiting); XCTAssertEqual(b.stage, .pull)
            XCTAssertFalse(c.contains(.passed(0)), "没回来之前不裂过第一句"); XCTAssertEqual(b.rows.map(\.heat).max(), 0, "也不露出哪句有问题")
            b.flip(2); XCTAssertEqual(b.rows[2].side, 1, "交了就不能再改")
        }
    }
    func testRightAnswerFinishesThePullTheHandAlreadyMade() {
        for look in Look.allCases { for reduced in [false, true] {
            var b = board(look, reduced: reduced); run(&b, 0.6); draw(&b, [1, -1, 1, -1]); pull(&b); b.receive(QZVerdict(.right)); let c = run(&b, 5)
            XCTAssertEqual(b.stage, .settled, "\(look) \(reduced)"); XCTAssertEqual(c.filter { $0 == .settled }.count, 1); XCTAssertEqual(b.placement, ["i1": "b1", "i3": "b1", "i2": "b2", "i4": "b2"])
        } }
    }
    func testWrongSentenceHoldsItBackAndOnlyTheRestIsRedrawn() {
        for look in Look.allCases {
            var b = board(look); run(&b, 0.6); draw(&b, [1, -1, -1, -1]); pull(&b, 60); b.receive(QZVerdict(.wrong, wrongIDs: ["i3"])); let c = run(&b, 3)
            XCTAssertTrue(c.contains(.passed(0)) && c.contains(.passed(1)), "\(look)"); XCTAssertFalse(c.contains(.passed(2))); XCTAssertTrue(c.contains(.stuck)); XCTAssertFalse(c.contains(.parted))
            XCTAssertEqual(b.stage, .draw); XCTAssertEqual(b.rows.map(\.side), [1, -1, 0, 0]); XCTAssertTrue(b.rows[2].scarred); XCTAssertFalse(b.rows[0].scarred)
            draw(&b, [1, -1, 1, -1]); XCTAssertEqual(submits(pull(&b)), [.round(bin: "b1", rows: ["i1", "i2", "i3", "i4"], inside: ["i1", "i3"])]); b.receive(QZVerdict(.right)); run(&b, 5); XCTAssertEqual(b.stage, .settled)
        }
    }
    /// 分错以后，那句以上撕开的口子还开着，从拽住的那句接着拉。
    func testWhatWasTornStaysTorn() {
        for look in Look.allCases {
            var b = board(look); run(&b, 0.6); draw(&b, [1, -1, -1, -1]); pull(&b, 60); b.receive(QZVerdict(.wrong, wrongIDs: ["i3"])); run(&b, 3)
            XCTAssertEqual(b.stage, .draw, "\(look)"); XCTAssertGreaterThan(b.front, 40, "\(look)")
            XCTAssertGreaterThan(b.frontY, b.rows[1].top, "\(look)"); XCTAssertLessThan(b.frontY, b.rows[2].bottom, "\(look)")
            var c = board(look); run(&c, 0.6); draw(&c, [1, 1, 1, 1]); pull(&c); c.receive(QZVerdict(.wrong)); run(&c, 2); XCTAssertEqual(c.front, 0, "\(look) 没说是哪句就全合上")
        }
    }
    func testWrongWithoutANameBlamesNobody() { var b = board(); run(&b, 0.6); draw(&b, [1, 1, 1, 1]); pull(&b); b.receive(QZVerdict(.wrong)); run(&b, 2); XCTAssertEqual(b.stage, .draw); XCTAssertFalse(b.rows.contains { $0.scarred }); XCTAssertEqual(b.rows[0].side, 0) }
    func testThreeBinsTakeTwoRounds() {
        var b = board(bins: bins3); run(&b, 0.6); draw(&b, [1, -1, -1, -1]); pull(&b); b.receive(QZVerdict(.step)); let c = run(&b, 3)
        XCTAssertTrue(c.contains(.nextRound(1))); XCTAssertEqual(b.rows.map(\.id), ["i2", "i3", "i4"]); draw(&b, [1, -1, -1])
        XCTAssertEqual(submits(pull(&b)), [.round(bin: "b2", rows: ["i2", "i3", "i4"], inside: ["i2"])]); b.receive(QZVerdict(.right)); run(&b, 4)
        XCTAssertEqual(b.stage, .settled); XCTAssertEqual(b.placement, ["i1": "b1", "i2": "b2", "i3": "b3", "i4": "b3"])
    }
    func testReopeningStartsAtTheRightRound() {
        let b = board(bins: bins3, confirmed: ["i1": "b1"], rounds: 1); XCTAssertEqual(b.rows.map(\.id), ["i2", "i3", "i4"]); XCTAssertEqual(b.round, 1)
        XCTAssertEqual(board(bins: bins3, rounds: 1).rows.count, 4, "第一类是空的，也算做完一轮"); XCTAssertEqual(board(confirmed: ["i1": "b1", "i2": "b2", "i3": "b1", "i4": "b2"], rounds: 1).stage, .settled)
    }
    func testVoiceOverPathWorks() {
        var b = board(); run(&b, 0.6); b.flip(0); b.flip(1); b.flip(1); b.flip(2); b.flip(3); b.flip(3); XCTAssertEqual(b.rows.map(\.side), [1, -1, 1, -1]); XCTAssertEqual(b.stage, .pull)
        b.pullApart(); XCTAssertEqual(submits(b.takeCues()).count, 1); b.receive(QZVerdict(.right)); run(&b, 5); XCTAssertEqual(b.stage, .settled)
    }
    func testRefusedAndOfflineKeepTheLine() {
        var b = board(); run(&b, 0.6); draw(&b, [1, -1, 1, -1]); pull(&b); b.setUnsent(true); run(&b, 5); XCTAssertTrue(b.isWaiting)
        b.release(); run(&b, 1); XCTAssertEqual(b.stage, .pull); XCTAssertEqual(b.rows.map(\.side), [1, -1, 1, -1]); XCTAssertEqual(submits(pull(&b)).count, 1)
    }
    func testDemonstratesThenAgainAfterFiveSeconds() {
        var b = board(); var starts = 0, was = false; run(&b, 16) { if $0.isDemonstrating, !was { starts += 1 }; was = $0.isDemonstrating }; XCTAssertEqual(starts, 2)
        b.down(x: 195, y: 300); XCTAssertFalse(b.isDemonstrating); b.up(); XCTAssertEqual(b.rows.map(\.side), [0, 0, 0, 0])
        var r = board(reduced: true); run(&r, 12) { XCTAssertFalse($0.isDemonstrating) }
    }
    func testThePathIsAlwaysFiniteAndGoesDown() {
        var b = board(); run(&b, 0.6); draw(&b, [-1, 1, 1, -1])
        for (p, q) in zip(b.path, b.path.dropFirst()) { XCTAssertTrue(q.x.isFinite && q.y.isFinite); XCTAssertGreaterThanOrEqual(q.along, p.along); XCTAssertGreaterThanOrEqual(q.y, p.y - 0.01) }
        for r in b.rows { let clear = b.path.filter { $0.y > r.top && $0.y < r.bottom }; for p in clear { XCTAssertGreaterThan(abs(p.x - (b.layout.middle + (r.side < 0 ? 1 : -1) * min(62, 171 - 17 - r.width / 2))), r.width / 2, "线压到字上") } }
    }

    /// 三类以上，每做完一轮就退出再进（K7）：服务器只给 `placement`。
    /// 重进要从下一类接着画，交得上去；全做完了要带着整份补交。
    func testLeavingAfterEachRoundContinuesWithTheNextBin() throws {
        for count in 3...4 {
            let bins = (1...count).map { QZItem(id: "b\($0)", text: "第\($0)类") }
            let items = (1...count * 2).map { QZItem(id: "i\($0)", text: "第\($0)句") }
            // 交错着放：i1 归 b1，i2 归 b2……
            let answer = Dictionary(uniqueKeysWithValues: items.indices.map { (items[$0].id, bins[$0 % count].id) })
            func reopened(_ done: Int) -> QZSession {
                // 手机一轮判一类，最后一轮剩下的都归末一类：做完 count - 1 轮就全对
                let solved = done == count - 1, shown = bins.prefix(solved ? count : done).map(\.id)
                let placement = answer.filter { shown.contains($0.value) }.mapValues(JSONValue.string)
                var s = QZSession(question: QZQuestion(id: "q", title: "", body: .sorting(bins: bins, items: items)))
                s.restore(QZJudge(stop: 1, kind: .sorting, seq: done, result: solved ? "solved" : "step", done: .object(["placement": .object(placement)])), id: "again")
                s.entered(); return s
            }
            for done in 1..<(count - 1) {
                var s = reopened(done)
                XCTAssertEqual(s.question.rounds, done, "\(count) 类，做完 \(done) 轮")
                guard case let .placement(map)? = s.question.confirmed else { XCTFail("没接上已判对的"); continue }
                var b = QZSortingBoard(bins: bins, items: items, confirmed: map, rounds: s.question.rounds, context: QZContext(look: .paper), measure: measure)
                let left = items.map(\.id).filter { map[$0] == nil }, bin = bins[done].id
                XCTAssertEqual(b.rows.map(\.id), left); XCTAssertEqual(b.stage, .draw)
                for (i, id) in left.enumerated() { b.flip(i); if answer[id] != bin { b.flip(i) } }
                b.pullApart()
                let sent = submits(b.takeCues())
                XCTAssertEqual(sent, [.round(bin: bin, rows: left, inside: left.filter { answer[$0] == bin })])
                guard let payload = sent.first else { continue }
                XCTAssertEqual(s.submit(payload, now: 0, id: "next")?.seq, done, "\(count) 类，第 \(done + 1) 轮要交得上")
            }
            let over = reopened(count - 1)
            XCTAssertEqual(over.final?.payload, .placement(answer)); XCTAssertFalse(over.canContinue, "整份还没补交")
        }
    }
}
