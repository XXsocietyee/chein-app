import SRCore
import XCTest
@testable import SRQuestions

/// A5-13：没做对就结束、最挤时不掉出去、点按区、第二轮第一笔、`done.rounds`、老服务器拒收、示范的时间。
final class SortingFeelTests: XCTestCase {
    private let measure: QZSortingLayout.Measure = { t, s, _ in t.reduce(0.0) { $0 + ($1.isASCII ? 0.55 : 1.0) * s } }
    private let items: [QZItem] = (1...4).map { QZItem(id: "i\($0)", text: "第\($0)句") }
    private func bins(_ n: Int) -> [QZItem] { (1...n).map { QZItem(id: "b\($0)", text: "第\($0)类") } }
    private func body(_ n: Int) -> QZBody { .sorting(bins: bins(n), items: items) }
    private func board(_ n: Int = 2, look: Look = .paper, reduced: Bool = false, confirmed: [String: String] = [:], rounds: Int = 0) -> QZSortingBoard {
        QZSortingBoard(bins: bins(n), items: items, confirmed: confirmed, rounds: rounds, context: QZContext(look: look, reduced: reduced), measure: measure)
    }
    @discardableResult private func run(_ b: inout QZSortingBoard, _ seconds: Double) -> [QZSortingBoard.Cue] {
        var out: [QZSortingBoard.Cue] = []
        for _ in 0..<Int((seconds * 60).rounded()) { b.step(1.0 / 60); out += b.takeCues() }
        return out
    }
    /// 归好每一句，拉开，回交上去的那一份。
    private func ask(_ b: inout QZSortingBoard, inside: Set<String>) -> QZPayload? {
        for i in b.rows.indices {
            let want = inside.contains(b.rows[i].id) ? 1 : -1
            for _ in 0..<2 where b.rows[i].side != want { b.flip(i) }
        }
        b.pullApart()
        for case let .submit(payload) in b.takeCues() + run(&b, 1) { return payload }
        return nil
    }
    private func judge(_ result: String, _ seq: Int, _ done: String) throws -> QZJudge {
        try JSONDecoder().decode(QZJudge.self, from: Data(#"{"stop":1,"kind":"sorting","seq":\#(seq),"result":"\#(result)","bad":[],"done":\#(done)}"#.utf8))
    }
    private func reopened(_ n: Int, _ judge: QZJudge) -> QZSession {
        var s = QZSession(question: QZQuestion(id: "q", title: "", body: body(n)))
        s.restore(judge, id: "again"); s.entered()
        return s
    }
    private func placed(_ s: QZSession) -> [String: String] { if case let .placement(map)? = s.question.confirmed { return map } else { return [:] } }

    // MARK: 没做对就结束

    func testEndedPlaysTheMissThenStops() {
        for look in Look.allCases { for reduced in [false, true] {
            var b = board(look: look, reduced: reduced); run(&b, 0.6)
            XCTAssertNotNil(ask(&b, inside: ["i1", "i2"]))
            b.receive(QZVerdict(.ended, wrongIDs: ["i2"]))
            let cues = run(&b, 4), name = "\(look) \(reduced)"
            XCTAssertEqual(cues.filter { $0 == .stuck }.count, 1, name); XCTAssertEqual(cues.filter { $0 == .settled }.count, 1, name)
            XCTAssertEqual(b.stage, .over, name); XCTAssertTrue(b.rows[1].scarred, name); XCTAssertEqual(b.rows.map(\.side), [1, 1, -1, -1], name + "：线不退")
            XCTAssertFalse(b.isOpen, name); XCTAssertFalse(b.step(1.0 / 60), name)
        } }
        var idle = board(); run(&idle, 1); idle.end(); XCTAssertEqual(idle.takeCues(), [.settled]); XCTAssertEqual(idle.stage, .over)
    }
    func testVoiceAddsOnlyWhatTheShellDoesNotKnow() {
        XCTAssertEqual(QZSortingVoice.wrong("夜里石狮会换位置"), "拽住的是：夜里石狮会换位置"); XCTAssertEqual(QZSortingVoice.wrong(nil), "")
    }

    // MARK: 最挤的时候

    func testTheLongestQuestionStaysOnTheSmallestPhone() {
        let line = "这一句写得很长很长，长到要在很窄的手机上折成好几行，也一个字都不能被切掉，更不能压到旁边去"
        let names = (1...4).map { "\($0)" + String(line.prefix(11)) }, long = (1...8).map { QZItem(id: "i\($0)", text: "\($0)" + String(line.prefix(37))) }
        for (width, top, bottom) in [(375.0, 226.6, 647.0), (375.0, 262.2, 768.0)] {
            let context = QZContext(look: .paper, width: width, top: top, bottom: bottom).sortingDesk
            let l = QZSortingLayout(heads: [names[0], names.dropFirst().joined(separator: "\n")], items: long, context: context, measure: measure)
            // 缩到底也不够 11 号：不缩了，按平时的大小排，比屏幕长的那截藏着；纸走到底时最后一句露全
            let s = l.seated
            XCTAssertGreaterThan(l.over, 0); XCTAssertLessThanOrEqual(s.rows[7].bottom, bottom); XCTAssertLessThanOrEqual(s.bottom, bottom); XCTAssertGreaterThanOrEqual(s.bottom, s.rows[7].bottom + 6)
            XCTAssertEqual(l.headFont, 15); XCTAssertEqual(l.fontSize, 18); XCTAssertEqual(l.rows.map { $0.lines.joined() }, long.map(\.text)); XCTAssertEqual(l.headLines[1].joined(), names.dropFirst().joined())
        }
        let roomy = QZSortingLayout(heads: ["甲", "乙"], items: items, context: QZContext(look: .paper), measure: measure)
        XCTAssertEqual(roomy.headFont, 15, "放得下就不缩")
    }

    // MARK: 点按区

    func testEverySentenceCanBeTappedWithin44Points() {
        var b = board(); run(&b, 0.6)
        for (i, r) in b.rows.enumerated() {
            let reach = max(8, (44 - (r.bottom - r.top)) / 2), middle = (r.top + r.bottom) / 2
            XCTAssertGreaterThanOrEqual(r.bottom - r.top + reach * 2, 44)
            XCTAssertEqual(b.row(at: middle), i)
            // 够得着的地方，点到的总是最近的那一句
            for y in stride(from: r.top - reach + 0.1, to: r.bottom + reach, by: 1) {
                guard let got = b.row(at: y) else { XCTFail("\(i) \(y) 点不到"); continue }
                func far(_ k: Int) -> Double { max(b.rows[k].top - y, y - b.rows[k].bottom, 0) }
                XCTAssertLessThanOrEqual(far(got), far(i))
            }
        }
        // 真的点一下字的上沿外面 9 点
        for i in b.rows.indices { b.flip(i) }
        let was = b.rows[0].side, y = b.rows[0].top - 9
        b.down(x: 100, y: y); b.up(); XCTAssertEqual(b.rows[0].side, -was)
    }

    // MARK: 第二轮第一笔

    private typealias Spot = (x: Double, y: Double)
    /// 第一轮拉开，走到第二轮。`lifts`：抬手的消息到没到。
    private func secondRound(_ hand: inout QZSortingHand, lifts: Bool) -> QZSortingBoard {
        var b = board(3); run(&b, 0.6)
        // 第一句归这一类，另外三句留给后面
        b.flip(0)
        for i in 1..<4 { b.flip(i); b.flip(i) }
        let from: Spot = (80, b.layout.top + 40)
        XCTAssertTrue(hand.touch(from: from, now: from, isOpen: true, board: &b))
        for i in 1...40 { _ = hand.touch(from: from, now: (80 - Double(i) * 8, from.y), isOpen: true, board: &b); b.step(1.0 / 60) }
        XCTAssertTrue(b.isWaiting)
        b.receive(QZVerdict(.step)); b.pullApart()
        if lifts { hand.lift(board: &b) }
        XCTAssertTrue(run(&b, 4).contains(.nextRound(1))); XCTAssertEqual(b.stage, .draw)
        return b
    }
    private func drawDown(_ hand: inout QZSortingHand, _ b: inout QZSortingBoard, from: Spot) {
        let end = b.layout.bottom + 30
        for i in 1...60 { _ = hand.touch(from: from, now: (from.x + min(120, Double(i) * 8), from.y + (end - from.y) * Double(i) / 60), isOpen: true, board: &b); b.step(1.0 / 60) }
    }
    func testTheFirstStrokeOfTheSecondRoundDrawsEvenIfTheLiftWasLost() {
        for lifts in [true, false] {
            var hand = QZSortingHand(), b = secondRound(&hand, lifts: lifts)
            // 第一轮没抬起的那根手指接着动，不算第二轮的笔
            if !lifts { _ = hand.touch(from: (80, b.layout.top + 40), now: (300, 500), isOpen: true, board: &b); XCTAssertFalse(b.isDragging) }
            let from: Spot = (b.tip.x + 1, b.tip.y)
            drawDown(&hand, &b, from: from); hand.lift(board: &b)
            XCTAssertEqual(b.stage, .pull, "抬手到了没有：\(lifts)"); XCTAssertFalse(b.rows.contains { $0.side == 0 })
        }
    }
    func testAStrokeStartedDuringTheSplitIsPickedUp() {
        var hand = QZSortingHand(), b = board(3); run(&b, 0.6)
        XCTAssertNotNil(ask(&b, inside: ["i1"])); b.receive(QZVerdict(.step)); b.pullApart(); run(&b, 0.5); XCTAssertEqual(b.stage, .parted)
        let from: Spot = (195, 300)
        XCTAssertFalse(hand.touch(from: from, now: from, isOpen: true, board: &b)); run(&b, 3); XCTAssertEqual(b.stage, .draw)
        XCTAssertTrue(hand.touch(from: from, now: (196, 301), isOpen: true, board: &b), "手还按着，换好了就接上"); XCTAssertTrue(b.isDragging)
    }
    func testALateLiftDoesNotCutTheNextStroke() {
        var hand = QZSortingHand(), b = board(); run(&b, 0.6)
        _ = hand.touch(from: (195, 200), now: (195, 200), isOpen: true, board: &b); let old = hand.stroke; hand.lift(board: &b)
        _ = hand.touch(from: (200, 210), now: (200, 210), isOpen: true, board: &b)
        hand.lift(cancelled: true, stroke: old, board: &b); XCTAssertTrue(b.isDragging); XCTAssertTrue(hand.isDown)
        hand.lift(cancelled: true, stroke: hand.stroke, board: &b); XCTAssertFalse(b.isDragging)
    }

    // MARK: 做完几类

    func testRoundsFromTheServerWinOverThePlacement() throws {
        XCTAssertEqual(try judge("step", 2, #"{"placement":{"i1":"b1"},"rounds":2}"#).verdict(for: body(4))?.rounds, 2, "第二类是空的，也算")
        XCTAssertEqual(try judge("step", 1, #"{"placement":{},"rounds":1}"#).verdict(for: body(3))?.rounds, 1, "第一类就是空的")
        XCTAssertEqual(try judge("step", 2, #"{"placement":{"i1":"b1"}}"#).verdict(for: body(4))?.rounds, 1, "没给就照归类推")
        XCTAssertEqual(try judge("step", 2, #"{"placement":{"i1":"b1"},"rounds":"2"}"#).verdict(for: body(4))?.rounds, 1, "写坏了当没有")
        XCTAssertEqual(try judge("step", 2, #"{"placement":{"i1":"b1"},"rounds":2}"#).slips(for: body(4)), 0, "空的那一类不算错过")
    }
    /// 三类，中间那一类一句都没有：做完它退出再进，从第三类接着做。
    func testReopeningAfterAnEmptyMiddleBinOfThree() throws {
        var s = reopened(3, try judge("step", 2, #"{"placement":{"i1":"b1","i2":"b1"},"rounds":2}"#))
        XCTAssertEqual(s.question.rounds, 2); XCTAssertTrue(s.firstTry)
        var b = board(3, confirmed: placed(s), rounds: s.question.rounds)
        XCTAssertEqual(b.stage, .draw); XCTAssertEqual(b.rows.map(\.id), ["i3", "i4"]); XCTAssertEqual(b.layout.headLines[0], ["第3类"])
        run(&b, 0.6)
        let sent = try XCTUnwrap(ask(&b, inside: ["i3", "i4"]))
        XCTAssertEqual(sent, .round(bin: "b3", rows: ["i3", "i4"], inside: ["i3", "i4"]))
        let r = try XCTUnwrap(s.submit(sent, now: 0)); XCTAssertEqual(r.seq, 2)
        XCTAssertTrue(s.receive(QZVerdict(.right), for: r.id, now: 0)); b.receive(QZVerdict(.right)); b.pullApart(); run(&b, 5)
        XCTAssertEqual(b.stage, .settled); XCTAssertEqual(b.placement, ["i1": "b1", "i2": "b1", "i3": "b3", "i4": "b3"])

        // 合同里最后两类一次分完：这时服务器已经说全对了，重进只补交整份
        let over = reopened(3, try judge("solved", 2, #"{"placement":{"i1":"b1","i2":"b1","i3":"b3","i4":"b3"},"rounds":2}"#))
        XCTAssertTrue(over.phase.isOver); XCTAssertEqual(over.final?.payload, .placement(["i1": "b1", "i2": "b1", "i3": "b3", "i4": "b3"]))
    }
    /// 不退出：最后两类那一次，服务器说「对，还没完」，就把剩下那一类单独再分一次，不停死。
    func testAStepOnTheLastPairGoesOnToTheLastBin() throws {
        var b = board(3, confirmed: ["i1": "b1", "i2": "b1"], rounds: 1); run(&b, 0.6)
        XCTAssertEqual(ask(&b, inside: []), .round(bin: "b2", rows: ["i3", "i4"], inside: []))
        b.receive(QZVerdict(.step)); b.pullApart()
        let cues = run(&b, 5)
        XCTAssertTrue(cues.contains(.nextRound(2))); XCTAssertFalse(cues.contains(.settled)); XCTAssertEqual(b.rows.map(\.id), ["i3", "i4"])
    }
    /// 四类，第二类是空的，老服务器不给 `rounds`：重进只能从第二类再交，服务器不收。退回原来的画面，线还在，还能改、还能再交。
    func testAnOldServerRefusingTheEmptyBinLetsGo() throws {
        var s = reopened(4, try judge("step", 2, #"{"placement":{"i1":"b1"}}"#)); XCTAssertEqual(s.question.rounds, 1)
        for reduced in [false, true] {
            var b = board(4, reduced: reduced, confirmed: placed(s), rounds: 1); run(&b, 0.6)
            for id in ["一", "二"] {
                let sent = try XCTUnwrap(ask(&b, inside: [])); XCTAssertEqual(sent, .round(bin: "b2", rows: ["i2", "i3", "i4"], inside: []))
                let r = try XCTUnwrap(s.submit(sent, now: 0, id: id + "\(reduced)"))
                s.refused(r.id); b.release(); run(&b, 2)
                XCTAssertEqual(s.phase, .playing); XCTAssertEqual(s.misses, 0); XCTAssertFalse(b.isWaiting); XCTAssertEqual(b.stage, .pull)
                XCTAssertEqual(b.rows.map(\.side), [-1, -1, -1], "线还在"); XCTAssertTrue(b.isOpen)
            }
            b.flip(1); XCTAssertEqual(b.rows[1].side, 1, "还能改")
        }
    }

    // MARK: 示范的时间

    /// 原型：打开 2.4 秒以后线才自己动（kind.js 的 demo()）；一帧隔得久也按真的钟走。
    func testTheFirstDemonstrationStartsWhenThePrototypeDoes() {
        for frame in [1.0 / 60, 0.1, 0.3] {
            var b = board(), t = 0.0, began: Double?
            while t < 3 { for dt in QZSortingPace.slices(frame) { b.step(dt) }; t += frame; if began == nil, b.isDemonstrating { began = t } }
            XCTAssertEqual(began ?? 0, 2.4, accuracy: frame + 0.06, "\(frame)")
        }
        XCTAssertEqual(QZSortingPace.slices(60).reduce(0, +), QZSortingPace.longest, accuracy: 1e-9)
    }
}
