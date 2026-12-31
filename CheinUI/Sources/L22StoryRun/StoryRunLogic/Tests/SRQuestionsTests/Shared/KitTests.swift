import XCTest
@testable import SRQuestions
import SRCore

/// 现有玩法的配置转成新题面，再转回现有接口。样例都是虚构的。
final class KitTests: XCTestCase {
    private func json(_ s: String) -> JSONValue { try! JSONDecoder().decode(JSONValue.self, from: Data(s.utf8)) }
    private func kit(_ name: String, _ s: String, title: String = "") -> QZKit? { QZKit(name, config: json(s), id: "3", title: title) }
    private func str(_ a: [String]) -> JSONValue { .array(a.map(JSONValue.string)) }

    func testChoiceAndImage() throws {
        let k = try XCTUnwrap(kit("qa", #"{"mode":"PICK","title":"谁拿走了伞","options":[{"id":"a","label":"店主"},{"id":"b","label":"邮差"}]}"#))
        XCTAssertEqual(k.question.title, "谁拿走了伞"); XCTAssertEqual(k.question.body, .choice([QZItem(id: "a", text: "店主"), QZItem(id: "b", text: "邮差")]))
        XCTAssertEqual(k.whole(.pick(index: 1, optionID: "b")), .init(action: "SUBMIT_QA", payload: ["optionId": .string("b")]))
        XCTAssertNil(k.whole(.pick(index: 0, optionID: "b"))); XCTAssertNil(k.passed); XCTAssertFalse(k.missedBefore)
        let p = try XCTUnwrap(kit("qa", #"{"mode":"pick","options":[{"id":"a","label":"","img":"https://x.test/a.jpg"},{"id":"b","img":"https://x.test/b.jpg"}]}"#))
        XCTAssertEqual(p.question.body.kind, .image)
    }

    func testWhatIsNotOneOfTheSevenGoesToTheOldScreen() throws {
        let two = #""options":[{"id":"a","label":"甲"},{"id":"b","label":"乙"}]"#
        for more in [#""audioUrl":"https://x.test/a.mp3""#, #""imageUrl":"https://x.test/a.jpg""#] { XCTAssertNil(kit("qa", "{\"mode\":\"PICK\",\(two),\(more)}"), more) }
        XCTAssertNotNil(kit("qa", "{\"mode\":\"PICK\",\(two),\"multi\":false,\"table\":null,\"audioUrl\":\"\"}"))
        // 表和选项对不上，当普通选择题；对得上才带着表
        XCTAssertNil(try XCTUnwrap(kit("qa", "{\"mode\":\"PICK\",\(two),\"table\":{\"rows\":[1]}}")).question.table)
        XCTAssertNotNil(kit("qa", "{\"mode\":\"PICK\",\(two),\"table\":{\"columns\":[\"人\",\"哪天\"],\"rows\":[{\"id\":\"a\",\"cells\":[\"甲\",\"周一\"]},{\"id\":\"b\",\"cells\":[]}]}}")?.question.table)
        XCTAssertNil(kit("qa", #"{"mode":"PICK","options":[{"id":"a","label":"甲","img":"https://x.test/a.jpg"},{"id":"b","label":"乙"}]}"#), "只有一半有图")
        XCTAssertNil(kit("qa", #"{"mode":"PICK","options":[{"id":"a","label":"甲"},{"id":"a","label":"乙"}]}"#), "编号重了")
        XCTAssertNil(kit("qa", #"{"mode":"PICK","options":[{"id":"1","label":"1"},{"id":"2","label":"2"},{"id":"3","label":"3"},{"id":"4","label":"4"},{"id":"5","label":"5"},{"id":"6","label":"6"},{"id":"7","label":"7"}]}"#), "竹简画不下七句")
        XCTAssertNil(kit("qa", #"{"mode":"SHOT"}"#)); XCTAssertNil(kit("qa", #"{"mode":"TYPE"}"#), "打字题没有候选字")
        XCTAssertNil(kit("hangman", #"{"inputMode":"keyboard","pool":["甲"],"slots":[{"i":0,"kind":"BLANK"}]}"#))
        XCTAssertNil(kit("sort", #"{"items":[{"id":"a","label":"甲"}]}"#)); XCTAssertNil(kit("sort", #"{"items":[{"id":"a","img":"https://x.test/a.jpg"},{"id":"b","label":"乙"}]}"#))
        XCTAssertNil(kit("match", #"{"left":[{"id":"a"},{"id":"b"}],"right":[{"id":"1"}]}"#)); XCTAssertNil(kit("photo", "{}")); XCTAssertNil(kit("qa", "null"))
    }

    /// 多选：交 optionIds，按选项的顺序；不判对错的照旧当单选；选图多选也按选项顺序交。
    func testMulti() throws {
        let two = #""options":[{"id":"a","label":"甲"},{"id":"b","label":"乙"},{"id":"c","label":"丙"}]"#
        let k = try XCTUnwrap(kit("qa", "{\"mode\":\"PICK\",\"multi\":true,\(two)}"))
        XCTAssertTrue(k.question.isMulti); XCTAssertEqual(k.question.body.kind, .choice)
        XCTAssertEqual(k.whole(.picks(["c", "a"])), .init(action: "SUBMIT_QA", payload: ["optionIds": str(["a", "c"])]))
        XCTAssertNil(k.whole(.picks([]))); XCTAssertNil(k.whole(.picks(["a", "a"]))); XCTAssertNil(k.whole(.picks(["x"]))); XCTAssertNil(k.whole(.pick(index: 0, optionID: "a")), "多选不收单个")
        let single = try XCTUnwrap(kit("qa", "{\"mode\":\"PICK\",\"multi\":true,\"judge\":false,\(two)}"))
        XCTAssertFalse(single.question.isMulti); XCTAssertNil(single.whole(.picks(["a"])), "单选不收几个")
        let images = try XCTUnwrap(kit("qa", #"{"mode":"PICK","multi":true,"options":[{"id":"a","img":"https://x.test/a.jpg"},{"id":"b","img":"https://x.test/b.jpg"}]}"#))
        XCTAssertEqual(images.question.body.kind, .image)
        XCTAssertNil(images.whole(.pick(index: 0, optionID: "a")))
        XCTAssertEqual(images.whole(.picks(["b", "a"])), .init(action: "SUBMIT_QA", payload: ["optionIds": str(["a", "b"])]))
        let done = try XCTUnwrap(kit("qa", "{\"mode\":\"PICK\",\"multi\":true,\"attempts\":1,\"passed\":true,\"lastOptionIds\":[\"c\",\"a\"],\(two)}"))
        XCTAssertEqual(done.passed?.outcome, .right); XCTAssertEqual(done.answer, .picks(["a", "c"]))
    }

    /// 又多选又有表格：当多选，不当表格（小程序 contract.js 的 tableOf）；不判对错的也不当表格。
    func testMultiWithTableIsMulti() throws {
        let both = #""mode":"PICK","multi":true,"options":[{"id":"a","label":"甲"},{"id":"b","label":"乙"}],"table":{"columns":["人","哪天"],"rows":[{"id":"a","cells":["甲","周一"]},{"id":"b","cells":["乙","周二"]}]}"#
        let k = try XCTUnwrap(kit("qa", "{\(both)}"))
        XCTAssertNil(k.question.table); XCTAssertTrue(k.question.isMulti); XCTAssertEqual(k.question.body.kind, .choice)
        let single = try XCTUnwrap(kit("qa", "{\(both),\"judge\":false}"))
        XCTAssertNil(single.question.table); XCTAssertFalse(single.question.isMulti)
    }

    func testSpellFromBothKits() throws {
        let h = try XCTUnwrap(kit("hangman", #"{"inputMode":"pool","pool":["军","将","奖"],"slots":[{"i":4,"kind":"PREFILLED","ch":"振"},{"i":5,"kind":"SEPARATOR","ch":"·"},{"i":6,"kind":"BLANK","ch":"漏"},{"i":7,"kind":"FILLED","ch":"军"}]}"#, title: "匾上缺了什么"))
        guard case let .spell(slots, pool) = h.question.body else { return XCTFail() }
        XCTAssertEqual(slots.map(\.char), ["振", "·", "", "军"], "空格不带字，带了也不收"); XCTAssertEqual(pool, ["军", "将", "奖"]); XCTAssertEqual(h.question.title, "匾上缺了什么")
        XCTAssertEqual(h.whole(.slots([6: "将", 7: "军"])), .init(action: "SUBMIT_HANGMAN", payload: ["slots": .object(["6": .string("将"), "7": .string("军")])]))
        XCTAssertNil(h.whole(.slots([6: "将"])), "没填满")
        let q = try XCTUnwrap(kit("qa", #"{"mode":"TYPE","title":"口令","letterPool":{"chars":["芝","麻","开"],"answerLength":2}}"#))
        XCTAssertEqual(q.whole(.slots([1: "麻", 0: "芝"])), .init(action: "SUBMIT_QA", payload: ["input": .string("芝麻")]))
        XCTAssertNil(kit("qa", #"{"mode":"TYPE","letterPool":{"chars":["芝"],"answerLength":2}}"#), "候选字不够填")
    }

    func testOrderMatchAndSorting() throws {
        let o = try XCTUnwrap(kit("sort", #"{"prompt":"先后","items":[{"id":"a","label":"甲"},{"id":"b","label":"乙"}]}"#))
        XCTAssertEqual(o.whole(.order(["b", "a"])), .init(action: "SUBMIT_SORT", payload: ["order": str(["b", "a"])])); XCTAssertNil(o.whole(.order(["b"])))
        let m = try XCTUnwrap(kit("match", #"{"left":[{"id":"a","label":"甲"},{"id":"b","label":"乙"}],"right":[{"id":1,"label":"一"},{"id":2,"label":"二"},{"id":3,"label":"多的"}]}"#))
        XCTAssertEqual(m.whole(.pairs([QZPair(left: "a", right: "2"), QZPair(left: "b", right: "1")])), .init(action: "SUBMIT_MATCH", payload: ["pairs": .array([str(["a", "2"]), str(["b", "1"])])]))
        XCTAssertNil(m.whole(.pairs([QZPair(left: "a", right: "2")])), "还差一对")
        let c = try XCTUnwrap(kit("classify", #"{"bins":[{"id":"x","label":"真"},{"id":"y","label":"假"}],"items":[{"id":"a","label":"甲"},{"id":"b","label":"乙"}]}"#))
        XCTAssertEqual(c.whole(.placement(["a": "x", "b": "y"])), .init(action: "SUBMIT_CLASSIFY", payload: ["placement": .object(["a": .string("x"), "b": .string("y")])])); XCTAssertNil(c.whole(.placement(["a": "x"])))
    }

    func testStoryStepsAndTheEnd() throws {
        let one = #"{"id":"s1","title":"门口","body":"灯还亮着。","options":[{"id":"in","label":"进去"},{"id":"out","label":"走开"}]}"#
        for text in ["{\"currentStep\":\(one)}", "{\"steps\":[\(one)]}"] {
            let k = try XCTUnwrap(kit("branch", text)); guard case let .story(s) = k.question.body else { return XCTFail() }
            XCTAssertEqual(s.title, "门口"); XCTAssertEqual(s.text, "灯还亮着。"); XCTAssertEqual(k.whole(.branch(index: 1, optionID: "out")), .init(action: "CHOOSE", payload: ["optionId": .string("out")]))
        }
        XCTAssertEqual(QZKit.next(json("{\"currentStep\":\(one)}"))?.outcome, .next(QZStoryStep(id: "s1", title: "门口", text: "灯还亮着。", options: [QZItem(id: "in", text: "进去"), QZItem(id: "out", text: "走开")])))
        let end = #"{"currentStep":{"id":"z","body":"门关上了。","terminal":true}}"#
        XCTAssertEqual(QZKit.next(json(end)), QZVerdict(.ended, reply: "门关上了。")); XCTAssertEqual(kit("branch", end)?.passed, QZVerdict(.ended, reply: "门关上了。")); XCTAssertNil(QZKit.next(json("{}")))
    }

    func testReceiptsAndReopening() throws {
        let q = #""mode":"PICK","options":[{"id":"a","label":"甲"},{"id":"b","label":"乙"}]"#
        let done = try XCTUnwrap(kit("qa", "{\(q),\"attempts\":2,\"finished\":true,\"passed\":true,\"lastOptionId\":\"b\",\"lastFeedback\":\"[手写] 对了\"}"))
        XCTAssertEqual(done.passed, QZVerdict(.right, reply: "对了")); XCTAssertEqual(done.answer, .pick(index: 1, optionID: "b")); XCTAssertFalse(done.missedBefore)
        let out = try XCTUnwrap(kit("qa", "{\(q),\"attempts\":3,\"finished\":true,\"passed\":false,\"lastOptionId\":\"a\",\"answerId\":\"b\"}"))
        XCTAssertEqual(out.passed?.outcome, .ended); XCTAssertEqual(out.answer, .pick(index: 0, optionID: "a"), "摆玩家自己选的，不摆答案")
        let mid = try XCTUnwrap(kit("qa", "{\(q),\"attempts\":1,\"lastFeedback\":\"再看看\"}")); XCTAssertNil(mid.passed); XCTAssertTrue(mid.missedBefore)
        XCTAssertEqual(QZKit.verdict(json(#"{"attempts":1,"lastFeedback":"再看看","mistakeCooldownSec":90}"#)), QZVerdict(.wrong, reply: "再看看", cooldown: 30)); XCTAssertNil(QZKit.verdict(json(#"{"attempts":0}"#)))
    }

    /// 结局：标题自己一行，下面是正文；没写标题就只有正文。
    func testEndingKeepsItsTitle() {
        let end = #"{"currentStep":{"id":"z","title":"结局 · 灯灭了","body":"门关上了。","terminal":true}}"#
        XCTAssertEqual(QZKit.next(json(end)), QZVerdict(.ended, reply: "结局 · 灯灭了\n门关上了。")); XCTAssertEqual(kit("branch", end)?.passed?.reply, "结局 · 灯灭了\n门关上了。")
    }

    func testLimitComesWithTheKit() {
        let q = #""mode":"PICK","options":[{"id":"a","label":"甲"},{"id":"b","label":"乙"}]"#
        XCTAssertEqual(kit("qa", "{\(q),\"limitSeconds\":45}")?.question.limit, 45)
        XCTAssertNil(kit("qa", "{\(q),\"limitSeconds\":0}")?.question.limit); XCTAssertNil(kit("qa", "{\(q)}")?.question.limit)
    }

    /// 前面几类把句子分完了，后面那一轮是空的，也走得到底。
    func testSortingWithNothingLeftForTheLastClasses() throws {
        let bins = ["b1", "b2", "b3"].map { QZItem(id: $0, text: $0) }, items = ["i1", "i2"].map { QZItem(id: $0, text: $0) }
        let q = QZQuestion(id: "q", title: "", body: .sorting(bins: bins, items: items)); var s = QZSession(question: q); s.entered()
        var b = QZSortingBoard(bins: bins, items: items, context: QZContext(look: .paper), measure: { t, s, _ in Double(t.count) * s })
        var asked: [QZPayload] = [], n = 0
        for i in 0..<2 { for _ in 0..<2 where b.rows[i].side != 1 { b.flip(i) } }
        b.pullApart()
        for _ in 0..<1200 where b.stage != .settled {
            b.step(1.0 / 60)
            for cue in b.takeCues() {
                guard case let .submit(p) = cue else { continue }
                asked.append(p); n += 1
                XCTAssertNotNil(s.submit(p, now: 0, id: "\(n)"), "\(p)")
                let v = QZVerdict(n == 2 ? .right : .step, seq: n, confirmed: .placement(["i1": "b1", "i2": "b1"]), rounds: n)
                s.receive(v, for: "\(n)", now: 0); b.receive(v); b.pullApart()
            }
        }
        XCTAssertEqual(b.stage, .settled)
        XCTAssertEqual(asked, [.round(bin: "b1", rows: ["i1", "i2"], inside: ["i1", "i2"]), .round(bin: "b2", rows: [], inside: [])])
        XCTAssertEqual(s.final?.payload, .placement(["i1": "b1", "i2": "b1"]))
    }
}
