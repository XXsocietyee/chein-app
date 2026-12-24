import SRCore
import XCTest
@testable import SRQuestions

/// 错过一次以后露出来的错位大字，排对以后的大词（早到、晚到、没有）。考题和 node 检查同一份。
final class OrderPeekTests: XCTestCase {
    private struct Cases: Decodable {
        struct Cut: Decodable { var look: Look, row: Double, place: Int, shift: Double }
        struct Given: Decodable { var name: String, peek: JSONValue?, good: Bool }
        var cuts: [Cut], peeks: [Given]
    }
    private func cases() throws -> Cases { try JSONDecoder().decode(Cases.self, from: Data(OrderCases.json.utf8)) }
    private let measure: QZOrderLayout.Measure = { t, s in t.reduce(0.0) { $0 + ($1.isASCII ? 0.55 : 1.0) * s } }
    private let peek = QZPeek(text: "开门", at: ["s1": 3, "s2": 1, "s3": 0, "s4": 2])
    private let missed = ["s2", "s3", "s4"]

    /// 服务器下发的题面：打开时没有词。
    private func question(_ peek: QZPeek? = nil) -> QZQuestion {
        var q = QZSamples.short(.order)
        if case let .order(items, _) = q.body { q.body = .order(items, word: nil) }
        q.peek = peek
        return q
    }
    private func items(_ q: QZQuestion) -> [QZItem] { if case let .order(o, _) = q.body { return o } else { return [] } }
    private func word(_ q: QZQuestion) -> String? { if case let .order(_, w) = q.body { return w } else { return nil } }
    private func board(_ look: Look = .paper, peek: QZPeek? = nil, reduced: Bool = false) -> QZOrderBoard {
        let o = items(question()), c = QZContext(look: look, reduced: reduced)
        let l = QZOrderLayout(texts: o.map(\.text), word: nil, context: c, measure: measure)
        var b = QZOrderBoard(items: o, peek: peek, layout: l, look: look, reduced: reduced)
        run(&b, 2.6)
        return b
    }
    @discardableResult private func run(_ b: inout QZOrderBoard, _ seconds: Double) -> [QZOrderBoard.Cue] {
        var c: [QZOrderBoard.Cue] = []
        for _ in 0..<Int((seconds * 60).rounded()) { b.step(1.0 / 60); c += b.takeCues() }
        return c
    }
    private func ask(_ b: inout QZOrderBoard) { b.wipeAll(); run(&b, 2); XCTAssertTrue(b.isWaiting) }
    private func strip(_ b: QZOrderBoard, _ id: String) throws -> QZOrderBoard.Strip { try XCTUnwrap(b.strips.first { $0.id == id }) }
    private func judge(_ result: String, peek: JSONValue? = nil) -> QZJudge {
        QZJudge(stop: 6, kind: .order, seq: 1, result: result, bad: result == "wrong" ? missed.map(JSONValue.string) : [], done: .null, peek: peek)
    }
    private var sent: JSONValue {
        .object(["text": .string("开门"), "at": .object(["s1": .number(3), "s2": .number(1), "s3": .number(0), "s4": .number(2)])])
    }

    // MARK: 合同

    func testPeekIsTakenOnlyWhenItIsWhole() throws {
        for c in try cases().peeks {
            let v = try XCTUnwrap(judge("wrong", peek: c.peek).verdict(for: question().body), c.name)
            XCTAssertEqual(v.peek, c.good ? peek : nil, c.name)
            XCTAssertEqual(v.wrongIDs, missed, "露字写坏了，别的照样认")
        }
        XCTAssertNil(judge("wrong", peek: sent).verdict(for: QZSamples.short(.match).body))
    }
    func testJudgeDecodesWithAndWithoutPeek() throws {
        func read(_ more: String) throws -> QZJudge {
            try JSONDecoder().decode(QZJudge.self, from: Data(#"{"stop":6,"kind":"order","seq":1,"result":"wrong","bad":["s2","s3","s4"],"done":{}\#(more)}"#.utf8))
        }
        XCTAssertNil(try read("").peek); XCTAssertNil(try read(#","peek":null"#).verdict(for: question().body)?.peek)
        XCTAssertNil(try read(#","peek":[1]"#).verdict(for: question().body)?.peek)
        XCTAssertEqual(try read(#","peek":{"text":"开门","at":{"s1":3,"s2":1,"s3":0,"s4":2}}"#).verdict(for: question().body)?.peek, peek)
    }
    func testWordComesOnlyWithSolved() {
        XCTAssertEqual(judge("solved").verdict(for: question().body, word: "开门")?.word, "开门")
        XCTAssertNil(judge("solved").verdict(for: question().body)?.word)
        XCTAssertNil(judge("wrong").verdict(for: question().body, word: "开门")?.word, "没排对，词不带出去")
    }

    // MARK: 一局里

    func testSessionKeepsPeekAcrossReopeningAndThePayloadIsUnchanged() throws {
        var s = QZSession(question: question()); s.entered()
        let one = try XCTUnwrap(s.submit(.order(["s1", "s2", "s3", "s4"]), now: 0, id: "一"))
        s.receive(try XCTUnwrap(judge("wrong", peek: sent).verdict(for: s.question.body)), for: "一", now: 0)
        XCTAssertEqual(s.question.peek, peek); XCTAssertNil(word(s.question), "露的字不算词")

        var again = QZSession(question: question())
        again.restore(judge("wrong", peek: sent)); again.entered()
        XCTAssertEqual(again.question.peek, peek, "杀掉重进还在"); XCTAssertFalse(again.firstTry)
        let two = try XCTUnwrap(again.submit(.order(["s3", "s2", "s4", "s1"]), now: 0, id: "二"))
        let list = JSONValue.array(["s3", "s2", "s4", "s1"].map(JSONValue.string))
        XCTAssertEqual(two.payload.check(for: again.question.body), .object(["order": list]))
        XCTAssertEqual(one.payload.json.keys.sorted(), ["order"])

        // 后来的回执没带，已经给过的不收回
        again.receive(QZVerdict(.wrong, wrongIDs: ["s2"]), for: "二", now: 0)
        XCTAssertEqual(again.question.peek, peek)
    }
    func testWordIsKeptWheneverItArrives() throws {
        var s = QZSession(question: question()); s.entered()
        _ = s.submit(.order(["s3", "s2", "s4", "s1"]), now: 0, id: "一")
        s.receive(QZVerdict(.right, word: "开门"), for: "一", now: 0)
        XCTAssertEqual(word(s.question), "开门")

        var t = QZSession(question: question()); t.entered()
        _ = t.submit(.order(["s3", "s2", "s4", "s1"]), now: 0, id: "一")
        t.receive(QZVerdict(.right), for: "一", now: 0); XCTAssertNil(word(t.question))
        let whole = try XCTUnwrap(t.final); XCTAssertEqual(whole.payload, .order(["s3", "s2", "s4", "s1"]))
        t.finalAccepted(whole.id, reply: "她下楼了。", word: "开门")
        XCTAssertEqual(word(t.question), "开门"); XCTAssertTrue(t.canContinue)
        guard case let .right(v) = t.phase else { return XCTFail("应该是对的") }
        XCTAssertEqual(v.word, "开门"); XCTAssertEqual(v.reply, "她下楼了。")
    }

    // MARK: 画面

    func testEachStripShowsThePieceThePrototypeCuts() throws {
        for c in try cases().cuts {
            var b = board(c.look, peek: peek)
            let s = try XCTUnwrap(b.strips.first { peek.at[$0.id] == c.place })
            XCTAssertEqual(b.shift(s) / b.layout.row, c.shift / c.row, accuracy: 1e-9, "\(c.look) \(c.place)")
            b.place(s.index, at: (s.slot + 1) % 4)
            XCTAssertEqual(b.shift(try strip(b, s.id)) / b.layout.row, c.shift / c.row, accuracy: 1e-9, "挪了位置，字还是那一截")
        }
    }
    func testPeekFollowsTheFinger() throws {
        for look in Look.allCases {
            var b = board(look, peek: peek)
            let before = b.shift(b.strips[0]), y = b.strips[0].y + b.layout.row / 2, goal = b.layout.top + b.layout.row * 3.5
            b.down(x: 60, y: y)
            for i in 1...20 {
                b.move(x: 60, y: y + (goal - y) * Double(i) / 20); run(&b, 1.0 / 60)
                XCTAssertEqual(b.shift(b.strips[0]), before, "\(look)")
            }
            b.up(); run(&b, 1.5)
            XCTAssertEqual(b.strips[0].slot, 3); XCTAssertEqual(b.shift(b.strips[0]), Double(b.strips[0].slot) * b.layout.row, "\(look) 放对了，字就接上了")
        }
    }
    func testFirstMissWaitsForTheLettersBeforeTheSeam() {
        for look in Look.allCases {
            var b = board(look); ask(&b)
            XCTAssertLessThan(b.wordAt, 0, "没判之前一个字都没有")
            b.receive(QZVerdict(.wrong, wrongIDs: missed, peek: peek))
            XCTAssertGreaterThanOrEqual(b.wordAt, 0); XCTAssertEqual(b.word, "开门")
            run(&b, 0.4)
            XCTAssertTrue(b.cracks.isEmpty, "\(look) 字还没浮出来就裂了")
            run(&b, 3)
            XCTAssertEqual(b.stage, .fallen); XCTAssertEqual(b.cracks.keys.sorted(), [1, 2, 3])
            // 再来一次：字已经在了，不用等
            b.wipeAll(); run(&b, 3); XCTAssertTrue(b.isWaiting); XCTAssertGreaterThanOrEqual(b.wordAt, 0)
            b.receive(QZVerdict(.wrong, wrongIDs: missed, peek: peek)); run(&b, 0.4)
            XCTAssertFalse(b.cracks.isEmpty, "\(look)")
        }
    }
    func testWithoutPeekNothingChanges() {
        let none: [QZPeek?] = [nil, QZPeek(text: "开门", at: ["s1": 3]), QZPeek(text: " ", at: peek.at), QZPeek(text: "开门", at: ["s1": 4, "s2": 1, "s3": 0, "s4": 2])]
        for bad in none {
            var b = board(peek: bad); XCTAssertLessThan(b.wordAt, 0); ask(&b)
            b.receive(QZVerdict(.wrong, wrongIDs: missed, peek: bad)); run(&b, 4)
            XCTAssertEqual(b.stage, .fallen); XCTAssertNil(b.peek); XCTAssertNil(b.word); XCTAssertLessThan(b.wordAt, 0)
        }
    }
    func testReducedMotionStillShowsPeek() {
        var b = board(.survival, reduced: true); ask(&b)
        b.receive(QZVerdict(.wrong, wrongIDs: missed, peek: peek)); run(&b, 3)
        XCTAssertEqual(b.stage, .fallen); XCTAssertEqual(b.word, "开门"); XCTAssertGreaterThanOrEqual(b.wordAt, 0)
    }

    func testWordWithTheVerdict() {
        for look in Look.allCases {
            var b = board(look); ask(&b)
            let at = b.time
            b.receive(QZVerdict(.right, word: "开门")); XCTAssertEqual(b.wordAt, at); XCTAssertEqual(b.word, "开门")
            run(&b, 7); XCTAssertEqual(b.stage, .settled, "\(look)")
        }
    }
    func testLateWordStillPlays() {
        for look in Look.allCases { for reduced in [false, true] {
            var b = board(look, reduced: reduced); ask(&b)
            b.receive(QZVerdict(.right)); let c = run(&b, 1.1)
            XCTAssertLessThan(b.wordAt, 0); XCTAssertTrue(b.stage == .play || b.stage == .right, "\(look) 词没到，不能先长合")
            b.supply("  "); XCTAssertLessThan(b.wordAt, 0, "空的不算")
            b.supply("开门"); XCTAssertEqual(b.word, "开门"); XCTAssertEqual(b.wordAt, b.time)
            let d = run(&b, 7)
            XCTAssertEqual(b.stage, .settled, "\(look) \(reduced)"); XCTAssertEqual(b.word, "开门")
            XCTAssertEqual((c + d).filter { $0 == .right }.count, 1); XCTAssertEqual((c + d).filter { $0 == .settled }.count, 1)
        } }
    }
    func testNoWordAtAllPlaysLikeThePrototypeWithoutOne() {
        for look in Look.allCases {
            var b = board(look); ask(&b)
            b.receive(QZVerdict(.right)); run(&b, 1.3)
            XCTAssertGreaterThanOrEqual(b.wordAt, 0); XCTAssertNil(b.word); XCTAssertEqual(QZOrderWord(b.word).text, "先后")
            b.supply("开门"); XCTAssertNil(b.word, "已经照没有词的演了，不半路换")
            run(&b, 7); XCTAssertEqual(b.stage, .settled, "\(look)")
        }
    }
    func testAfterAMissTheWordIsAlreadyKnown() {
        var b = board(peek: peek)
        b.place(0, at: 3); b.place(1, at: 1); XCTAssertEqual(b.order, ["s3", "s2", "s4", "s1"])
        run(&b, 1); ask(&b)
        let pieces = b.strips.map { b.shift($0) }
        b.receive(QZVerdict(.right)); XCTAssertEqual(b.word, "开门", "露过的就是它，不用等")
        XCTAssertEqual(b.strips.map { b.shift($0) }, pieces); run(&b, 7); XCTAssertEqual(b.stage, .settled)
    }

    /// 作者没填大词：不留那一栏，字更宽；排对了也不等词，接着长合。
    func testWithoutAWordTheTextTakesTheRoom() throws {
        let texts = ["姑娘坐下来，按了录音", "船笛响了，她跑下船去", "座位空了，带子还在转", "有人捡起它，送到这儿"], items = texts.enumerated().map { QZItem(id: "s\($0.offset)", text: $0.element) }
        for look in Look.allCases {
            let c = QZContext(look: look, width: 390, top: 190, bottom: 804), wide = QZOrderLayout(texts: texts, word: nil, hasWord: false, context: c, measure: measure), narrow = QZOrderLayout(texts: texts, word: nil, context: c, measure: measure)
            XCTAssertFalse(wide.hasWord); XCTAssertTrue(narrow.hasWord); XCTAssertLessThan(wide.column, narrow.column); XCTAssertGreaterThanOrEqual(wide.fontSize, narrow.fontSize, "\(look)")
            XCTAssertEqual(wide.lines.map { $0.joined() }, texts)
            for (word, waits) in [(false, false), (true, true)] {
                var b = QZOrderBoard(items: items, layout: word ? narrow : wide, look: look, reduced: true)
                run(&b, 0.3); ask(&b)
                b.receive(QZVerdict(.right))
                XCTAssertEqual(b.wordAt < 0, waits, "\(look) 没填就不等词")
                XCTAssertNil(b.word)
            }
        }
    }
    func testTheServerSaysWhetherThereIsAWord() throws {
        func kit(_ extra: String) throws -> QZKit? { QZKit("sort", config: try JSONDecoder().decode(JSONValue.self, from: Data((#"{"prompt":"先后","items":[{"id":"a","label":"甲"},{"id":"b","label":"乙"}]"# + extra + "}").utf8)), id: "1") }
        XCTAssertEqual(try kit(#","hasWord":true"#)?.question.hasWord, true); XCTAssertEqual(try kit("")?.question.hasWord, false, "没有这个字段就是没填")
    }
}
