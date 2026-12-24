import SRCore
import SRSkins
import XCTest
@testable import SRQuestions

/// A5-13：什么时候交、没做对就结束、露字的写法、字宽、减弱动态、示范的时间。原型怎么做的见 node/Order/live.mjs。
final class OrderFeelTests: XCTestCase {
    private let measure: QZOrderLayout.Measure = { t, s in t.reduce(0.0) { $0 + ($1.isASCII ? 0.55 : 1.0) * s } }
    private let items: [QZItem] = ["a", "b", "c", "d"].map { QZItem(id: $0, text: "第 \($0) 件事") }

    private func board(_ look: Look = .paper, reduced: Bool = false) -> QZOrderBoard {
        let layout = QZOrderLayout(texts: items.map(\.text), word: nil, context: QZContext(look: look, reduced: reduced), measure: measure)
        return QZOrderBoard(items: items, layout: layout, look: look, reduced: reduced)
    }
    @discardableResult private func run(_ b: inout QZOrderBoard, _ seconds: Double) -> [QZOrderBoard.Cue] {
        var out: [QZOrderBoard.Cue] = []
        for _ in 0..<Int((seconds * 60).rounded()) { b.step(1.0 / 60); out += b.takeCues() }
        return out
    }
    /// 拿着工具往下捋到 `y`，停一下，松手。
    @discardableResult private func wipe(_ b: inout QZOrderBoard, to y: Double) -> [QZOrderBoard.Cue] {
        let x = b.toolX, from = b.toolY
        var out: [QZOrderBoard.Cue] = []
        b.down(x: x, y: from)
        for i in 1...40 { b.move(x: x, y: from + (y - from) * Double(i) / 40); out += run(&b, 1.0 / 60) }
        out += run(&b, 0.6)
        b.up()
        return out + b.takeCues()
    }
    private func bottom(_ b: QZOrderBoard) -> Double { b.layout.top + b.layout.height + 40 }
    private func asks(_ cues: [QZOrderBoard.Cue]) -> Int { cues.filter { if case .submit = $0 { return true } else { return false } }.count }

    // MARK: 什么时候交

    func testLettingGoHalfwayStopsThereAndAsksNothing() {
        for look in Look.allCases { for reduced in [false, true] {
            var b = board(look, reduced: reduced); run(&b, 2.6)
            let half = b.layout.top + b.layout.height / 2, name = "\(look) \(reduced)"
            var cues = wipe(&b, to: half)
            let at = b.toolY, front = b.front
            XCTAssertEqual(at, half, accuracy: 4, name)
            cues += run(&b, 12)
            XCTAssertEqual(asks(cues), 0, name); XCTAssertEqual(b.stage, .play, name); XCTAssertFalse(b.isLocked, name)
            XCTAssertEqual(b.toolY, at, accuracy: 0.01, name + "：工具要停在原处"); XCTAssertEqual(b.front, front, accuracy: 1, name)
            // 接着捋到底，只交一次
            XCTAssertEqual(asks(wipe(&b, to: bottom(b)) + run(&b, 5)), 1, name); XCTAssertTrue(b.isWaiting, name)
        } }
    }
    func testMovingAStripAfterHalfAWipeAsksNothing() {
        var b = board(); run(&b, 2.6)
        var cues = wipe(&b, to: b.layout.top + b.layout.height / 2)
        b.place(0, at: 2); cues += run(&b, 2)
        XCTAssertEqual(asks(cues), 0); XCTAssertLessThan(b.front, b.layout.top, "痕迹散掉，从头再来")
    }
    func testAStripCanBeMovedAsSoonAsASeamOpensAndNothingIsAskedTwice() {
        for look in Look.allCases {
            var b = board(look); run(&b, 2.6)
            var cues = wipe(&b, to: bottom(b))
            b.receive(QZVerdict(.wrong, wrongIDs: ["b", "d"]))
            for _ in 0..<120 where b.cracks.isEmpty { b.step(1.0 / 60) }
            XCTAssertEqual(b.stage, .fallen, "\(look)"); XCTAssertEqual(b.cracks.keys.sorted(), [1, 3], "\(look) 错的缝一起裂"); XCTAssertEqual(Set(b.cracks.values).count, 1, "\(look) 同一刻")
            b.down(x: 60, y: b.strips[0].y + 5)
            XCTAssertTrue(b.isDragging, "\(look)"); XCTAssertTrue(b.cracks.isEmpty)
            b.up(); cues += run(&b, 3)
            XCTAssertEqual(asks(cues), 1, "\(look)")
        }
    }

    // MARK: 没做对就结束

    func testEndedPlaysTheMissThenStops() {
        for look in Look.allCases { for reduced in [false, true] {
            var b = board(look, reduced: reduced); run(&b, 2.6); wipe(&b, to: bottom(b))
            b.receive(QZVerdict(.ended, wrongIDs: ["c"]))
            let cues = run(&b, 4), name = "\(look) \(reduced)"
            XCTAssertEqual(cues.filter { $0 == .cracked(2) }.count, 1, name); XCTAssertEqual(cues.filter { $0 == .refused }.count, 1, name)
            XCTAssertEqual(cues.filter { $0 == .settled }.count, 1, name); XCTAssertEqual(b.stage, .over, name); XCTAssertTrue(b.isDone, name)
            b.down(x: 60, y: b.strips[0].y + 5); XCTAssertFalse(b.isDragging, name); b.place(0, at: 2); XCTAssertEqual(b.order, ["a", "b", "c", "d"], name)
            XCTAssertFalse(b.step(1.0 / 60), name)
        } }
    }
    func testEndedWithoutAskingAlsoSettles() {
        var b = board(); run(&b, 2.6); b.end()
        XCTAssertEqual(run(&b, 3).filter { $0 == .settled }.count, 1); XCTAssertTrue(b.cracks.isEmpty)
    }

    // MARK: 旁白

    func testVoiceAddsOnlyWhatTheShellDoesNotKnow() {
        XCTAssertEqual(QZOrderVoice.wrong([2, 1]), "第 2、3 条和上面一条接不上"); XCTAssertEqual(QZOrderVoice.wrong([]), "")
        XCTAssertEqual(QZOrderVoice.spelled("开门"), "捋出来的词是：开门"); XCTAssertEqual(QZOrderVoice.spelled(nil), ""); XCTAssertEqual(QZOrderVoice.spelled(" "), "")
    }

    // MARK: 露字：`at` 只写每一截的头一条

    /// 答错时作者写的那一句，掷骰的局和别的局都要到画面上；没写就没有。
    func testAuthorsLineForAWrongAnswer() throws {
        func judge(_ text: String) throws -> RunJudge { try JSONDecoder().decode(RunJudge.self, from: Data(#"{"stop":5,"kind":"order","seq":1,"result":"wrong","bad":["a"],"done":{"order":[]}\#(text)}"#.utf8)) }
        XCTAssertEqual(QZJudge(try judge(#","text":"船还没开。""#)).text, "船还没开。")
        XCTAssertNil(QZJudge(try judge("")).text)
        let node = try JSONDecoder().decode(NodeJudge.self, from: Data(#"{"kind":"order","seq":1,"result":"wrong","text":"船还没开。"}"#.utf8))
        XCTAssertEqual(node.judge.text, "船还没开。")
    }

    func testPeekNamesOnlyTheHeadOfEachRun() throws {
        let text = #"{"stop":5,"kind":"order","seq":1,"result":"wrong","bad":["a"],"done":{"order":[]},"peek":{"text":"末班船","at":{"c":2,"a":0}}}"#
        let judge = try JSONDecoder().decode(QZJudge.self, from: Data(text.utf8)), sent = ["c", "d", "a", "b"]
        let v = try XCTUnwrap(judge.verdict(for: .order(items, word: nil), tried: sent))
        XCTAssertEqual(v.peek, QZPeek(text: "末班船", at: ["a": 0, "b": 1, "c": 2, "d": 3]))
        var b = board(); run(&b, 2.6)
        for (slot, id) in sent.enumerated() { b.place(try XCTUnwrap(b.strips.firstIndex { $0.id == id }), at: slot) }
        run(&b, 1); wipe(&b, to: bottom(b)); b.receive(v)
        XCTAssertEqual(b.word, "末班船"); XCTAssertEqual(b.peek, v.peek)
        for (place, id) in ["a", "b", "c", "d"].enumerated() {
            XCTAssertEqual(b.shift(try XCTUnwrap(b.strips.first { $0.id == id })), Double(place) * b.layout.row, id)
        }
    }

    // MARK: 字宽、颜色

    func testTenCharactersAreAsWideAsOnTheWeb() {
        let line = "姑娘坐下来，按了录音", pieces = QZOrderLayout.pieces(line) { measure($0, 21) }
        XCTAssertEqual(pieces.map(\.text).joined(), line); XCTAssertEqual(pieces.count, 10)
        for (i, p) in pieces.enumerated() { XCTAssertEqual(p.x, Double(i) * 21, accuracy: 1e-9) }
        // 英文、数字整段画，后面的字接在量出来的宽度后面
        let mixed = QZOrderLayout.pieces("第12站", { measure($0, 20) })
        XCTAssertEqual(mixed.map(\.text), ["第", "12", "站"]); XCTAssertEqual(mixed[2].x, 20 + 22, accuracy: 1e-9)
    }
    func testDevelopedWordsUseThePrototypeTone() {
        let want = RGBA(0xe6e6e2), c = QZOrderInk.developed
        XCTAssertEqual(c.r, want.r, accuracy: 0.003); XCTAssertEqual(c.g, want.g, accuracy: 0.003); XCTAssertEqual(c.b, want.b, accuracy: 0.003)
    }

    // MARK: 减弱动态、时间

    func testReducedMotionOpensWithEveryStripInPlace() {
        for look in Look.allCases {
            var b = board(look, reduced: true)
            func neat(_ when: String) {
                for s in b.strips {
                    XCTAssertEqual(s.y, b.layout.top + Double(s.slot) * b.layout.row, accuracy: 1e-9, "\(look) \(when)")
                    XCTAssertEqual([s.x, s.turn, s.lift, s.dropX, s.dropY, b.hop(s)], [0, 0, 0, 0, 0, 0], "\(look) \(when)"); XCTAssertEqual(s.alpha, 1)
                }
            }
            neat("打开那一刻"); for _ in 0..<600 { b.step(1.0 / 60) }; neat("十秒以后")
            // 拿起来再放下，也是一放就齐
            b.down(x: 60, y: b.strips[0].y + 5); b.move(x: 90, y: b.strips[0].y + 25); b.step(1.0 / 60); b.up(); b.step(1.0 / 60); neat("放下以后")
        }
        var moving = board(); run(&moving, 1.35); XCTAssertEqual(moving.stage, .show); XCTAssertGreaterThan(moving.hop(moving.strips[1]), 5, "平时第二条会自己抬一下")
    }
    /// 原型：进场 0.75 秒，示范 0.95 秒，痕迹再散 0.32 秒。打开 2.5 秒时工具已经回到右上角，没有痕迹。
    func testTheFirstDemonstrationKeepsTheClockEvenOnSlowFrames() {
        for frame in [1.0 / 60, 0.1, 0.25] {
            var b = board(.stardust), t = 0.0
            while t < 2.5 - 1e-9 { for dt in QZOrderPace.slices(frame) { b.step(dt) }; t += frame }
            XCTAssertEqual(b.time, 2.5, accuracy: 0.02, "\(frame)"); XCTAssertEqual(b.stage, .play, "\(frame)")
            XCTAssertEqual(b.toolY, b.layout.top + 30, accuracy: 0.5, "\(frame)"); XCTAssertLessThan(b.front, b.layout.top, "\(frame)")
        }
        XCTAssertEqual(QZOrderPace.slices(60).reduce(0, +), QZOrderPace.longest, accuracy: 1e-9); XCTAssertEqual(QZOrderPace.slices(1.0 / 60).count, 1)
    }
}
