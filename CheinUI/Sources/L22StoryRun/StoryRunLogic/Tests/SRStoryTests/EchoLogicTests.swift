import XCTest
import SRCore
@testable import SRStory

final class StoryEchoAnswerTests: XCTestCase {
    private typealias A = StoryEchoAnswer
    func testEveryPuzzle() {
        let url = URL(string: "sample://radio")!
        XCTAssertEqual(A.answer(.image(url), result: "圈对了 · 第三张"), .image(url))
        XCTAssertEqual(A.answer(.image(nil), result: ""), .none)
        XCTAssertEqual(A.answer(.spell(answer: "渡口"), result: "已完成"), .text("渡口"))
        XCTAssertEqual(A.answer(.order(word: "末班船", items: ["甲", "乙"]), result: ""), .text("末班船"))
        XCTAssertEqual(A.answer(.order(word: "", items: ["按了录音", "送到这儿。"]), result: ""), .text("送到这儿"))
        XCTAssertEqual(A.answer(.match(pairs: [.init("安静", "收音机"), .init("看书", "台灯")]), result: ""), .text("收音机、台灯"))
        XCTAssertEqual(A.answer(.sorting(items: [.init("课本", bin: 0), .init("硬币", bin: 1), .init("手帕", bin: 0)]), result: ""), .text("课本、手帕"))
        XCTAssertEqual(A.answer(.choice(right: "她以为带子没送到"), result: "已完成"), .text("她以为带子没送到"))
        XCTAssertEqual(A.answer(.choice(right: "不该用这个"), result: "选了 · 带子里的那句话；"), .text("带子里的那句话"))
        XCTAssertEqual(A.answer(.other, result: "答对 · 十一年"), .text("十一年"))
        for empty in ["", "已完成", "已跳过", "对"] { XCTAssertEqual(A.answer(.other, result: empty), .none) }
    }
    func testJoinStopsAtThirtyButKeepsFirst() {
        let ten = String(repeating: "字", count: 10), long = String(repeating: "长", count: 40)
        XCTAssertEqual(A.join([ten, ten, ten, ten]), "\(ten)、\(ten)")
        XCTAssertEqual(A.join([long, ten]), long)
        XCTAssertEqual(A.join([]), "")
    }
    func testStripOnlyTakesTheVerb() {
        XCTAssertEqual(A.strip("选择·把门留着"), "把门留着")
        XCTAssertEqual(A.strip("选了这一件"), "选了这一件")
    }
}

final class StoryEchoScriptTests: XCTestCase {
    static let last = StoryEchoScript(start: "go", scenes: [
        "go": .init(title: "还有十分钟", options: [.init("把门留着，等她自己来拿", to: "e1"), .init("抱上录音机，给她送过河去", to: "e2")]),
        "e1": .init(title: "结局 · 她自己来拿", body: "你没有锁门。", isEnd: true),
        "e2": .init(title: "结局 · 你送过了河", body: "桥要绕三公里。", isEnd: true)])
    static let umbrella = StoryEchoScript(start: "a", scenes: [
        "a": .init(options: [.init("接过伞", to: "same"), .init("陪她等", to: "rain")]),
        "same": .init(title: "同一站", body: "车灯拐过街角。", options: [.init("坐她旁边", to: "sit"), .init("说我还要等人", to: "rain")]),
        "sit": .init(title: "坐下", body: "伞一路滴水。", isEnd: true), "rain": .init(title: "雨停", body: "走回去的。", isEnd: true)])

    func testFits() {
        let u = Self.umbrella
        XCTAssertTrue(u.fits([.init(text: "接过伞"), .init(text: "坐她旁边")]))
        XCTAssertFalse(u.fits([.init(text: "坐她旁边")]), "跳过开头")
        XCTAssertFalse(u.fits([.init(text: "陪她等"), .init(text: "坐她旁边")]), "结束以后还有")
        XCTAssertFalse(u.fits([.init(text: "接过雨伞")]), "改过字")
        XCTAssertFalse(u.fits([]))
    }
    func testGuess() {
        XCTAssertEqual(Self.last.guess(result: "选择 · 她自己来拿")?.map(\.text), ["把门留着，等她自己来拿"])
        XCTAssertEqual(Self.last.guess(result: "选择 · 结局 · 你送过了河")?.first?.after, "桥要绕三公里。")
        XCTAssertEqual(Self.umbrella.guess(result: "选择 · 坐下")?.map(\.text), ["接过伞", "坐她旁边"])
        XCTAssertNil(Self.umbrella.guess(result: "选择 · 雨停"), "两条路都到雨停，分不出就不编")
        XCTAssertNil(Self.last.guess(result: "")); XCTAssertNil(Self.last.guess(result: "已完成"))
    }
    func testGuessByLastWordsWhenEndHasNoTitle() {
        let s = StoryEchoScript(start: "a", scenes: ["a": .init(options: [.init("写上名字", to: "x"), .init("问一句", to: "y")]), "x": .init(isEnd: true)])
        XCTAssertEqual(s.guess(result: "选择 · 问一句")?.map(\.text), ["问一句"])
    }
    func testLongestTitleWinsAndLoopsStop() {
        let s = StoryEchoScript(start: "a", scenes: ["a": .init(options: [.init("一", to: "x"), .init("二", to: "y"), .init("再想想", to: "a")]),
                                                     "x": .init(title: "雨", isEnd: true), "y": .init(title: "雨停", isEnd: true)])
        XCTAssertNil(s.guess(result: "雨停"), "绕圈也能到，走法不止一条")
        XCTAssertTrue(s.paths(result: "雨停").allSatisfy { $0.last?.text == "二" })
    }
    func testResolveOrder() {
        let keep = StorySaid(text: "把门留着，等她自己来拿", after: "旧的正文", fontSize: 26, lines: ["把门留着，", "等她自己来拿"], dwell: [9])
        let bad = StorySaid(text: "已经删掉的一句")
        let got = Self.last.resolve(memory: [bad], stored: [keep], result: "选择 · 她自己来拿")
        XCTAssertEqual(got?.first?.dwell, [9]); XCTAssertEqual(got?.first?.after, "你没有锁门。", "正文以现在为准")
        XCTAssertEqual(Self.last.resolve(stored: [keep], result: "选择 · 你送过了河")?.first?.text, "抱上录音机，给她送过河去", "和结果矛盾的不用")
        XCTAssertNil(Self.last.resolve(stored: [bad], result: "已完成"))
    }
    func testWrittenClampsDwell() { XCTAssertEqual(StorySaid.written("好", after: "", fontSize: 26, lines: ["好"], dwell: [-1, 0.5, 2, .nan]).dwell, [0, 5, 9, 0]) }
}

final class StoryEchoStoreTests: XCTestCase {
    private final class Memory: StoryEchoStorage {
        var all: [String: Data] = [:]
        func storyEchoData(for key: String) -> Data? { all[key] }
        func setStoryEchoData(_ data: Data?, for key: String) { all[key] = data }
    }
    private let one = [StorySaid(text: "把门留着，等她自己来拿")]
    func testAccountsAndRunsStayApart() {
        let m = Memory()
        StoryEchoStore(account: "a", run: "1", storage: m).put(one, at: .stop(8))
        XCTAssertEqual(StoryEchoStore(account: "a", run: "1", storage: m).said(at: .stop(8)), one)
        XCTAssertNil(StoryEchoStore(account: "b", run: "1", storage: m).said(at: .stop(8)))
        XCTAssertNil(StoryEchoStore(account: "a", run: "2", storage: m).said(at: .stop(8)))
        XCTAssertNil(StoryEchoStore(account: "a", run: "1", storage: m).said(at: .side("8")))
        StoryEchoStore(account: "a-1", run: "2", storage: m).put(one, at: .stop(1))
        XCTAssertNil(StoryEchoStore(account: "a", run: "1-2", storage: m).said(at: .stop(1)), "拼出来的键不能撞")
    }
    func testNoAccountKeepsNothing() {
        let m = Memory(); StoryEchoStore(account: "", run: "1", storage: m).put(one, at: .stop(1)); XCTAssertTrue(m.all.isEmpty)
    }
    func testStaleRecordIsDropped() {
        let m = Memory(), s = StoryEchoStore(account: "a", run: "1", storage: m)
        s.put([.init(text: "旧剧情里的话")], at: .stop(8)); s.put(one, at: .side("n"))
        XCTAssertEqual(s.answer(at: .stop(8), script: StoryEchoScriptTests.last, result: "已完成"), .none)
        XCTAssertNil(s.said(at: .stop(8))); XCTAssertEqual(s.said(at: .side("n")), one)
    }
    func testBrokenDataAndClear() {
        let m = Memory(), s = StoryEchoStore(account: "a", run: "1", storage: m)
        s.put(one, at: .stop(1)); for k in m.all.keys { m.all[k] = Data("坏了".utf8) }
        XCTAssertNil(s.said(at: .stop(1))); s.put(one, at: .stop(1)); XCTAssertNotNil(s.said(at: .stop(1)))
        s.clear(); XCTAssertTrue(m.all.isEmpty)
    }
    func testLastSaid() {
        let a = StorySaid(text: "一"), b = StorySaid(text: "二")
        XCTAssertEqual([StoryAnswer.said([a, b]), .text("渡口"), .none].storyLastSaid, b)
        XCTAssertNil([StoryAnswer.text("渡口")].storyLastSaid)
    }
}

final class StoryInkTests: XCTestCase {
    private let longest = String(repeating: "把那盘带子放回她手里，", count: 4).prefix(40).description
    func testKeepsOldLinesUnlessTooNarrow() {
        let keep = ["把门留着，等", "她自己来拿"], text = keep.joined()
        XCTAssertEqual(StoryInkLayout(text: text, fontSize: 26, width: 330, keep: keep).lines.map(\.text), keep)
        XCTAssertNotEqual(StoryInkLayout(text: text, fontSize: 60, width: 330, keep: keep).lines.map(\.text), keep)
        XCTAssertEqual(StoryInkLayout(text: text, fontSize: 26, width: 330, keep: ["别的话"]).lines.map(\.text).joined(), text)
    }
    func testBreaksAfterCommaAndNeverStartsWithMark() {
        XCTAssertEqual(StoryInkLayout(text: "把门留着，等她自己来拿", fontSize: 40, width: 316).lines.map(\.text), ["把门留着，", "等她自己来拿"])
        for width in stride(from: 90.0, through: 340, by: 10) {
            let made = StoryInkLayout(text: longest, fontSize: 28, width: width)
            XCTAssertEqual(made.lines.map(\.text).joined(), longest)
            for line in made.lines { XCTAssertLessThanOrEqual(line.width, width + 0.5); XCTAssertFalse(StoryInkLayout.noHead.contains(line.text.first!)) }
        }
    }
    func testLongestSentenceFits() {
        XCTAssertEqual(longest.count, 40)
        let size = StoryInkLayout.fit(longest, width: 316, height: 330, from: 50, to: 24)
        XCTAssertGreaterThan(size, 24)
        XCTAssertLessThanOrEqual(StoryInkLayout(text: longest, fontSize: size, width: 316).height, 330)
        XCTAssertEqual(StoryInkLayout.fit("好", width: 316, height: 330, from: 50, to: 24), 50)
        XCTAssertEqual(StoryInkLayout.fit(longest, width: 60, height: 20, from: 50, to: 24), 24)
        XCTAssertEqual(StoryInkLayout.fit("好", width: 316, height: 330, from: 16, to: 24), 16, "不会比上限还大")
    }
    func testRowsLeaveRoomForWhatFollows() {
        let text = "她每天都把它擦一遍。" // 10 个字
        XCTAssertEqual(StoryInkLayout.rows(text, fontSize: 20, width: 210), [text])
        let rows = StoryInkLayout.rows(text, fontSize: 20, width: 210, trailing: 40)
        XCTAssertEqual(rows.joined(), text); XCTAssertEqual(rows.count, 2)
        XCTAssertLessThanOrEqual(Double(rows.last!.count) * 20 + 40, 210)
    }
    func testEdgeInputs() {
        XCTAssertTrue(StoryInkLayout(text: "", fontSize: 26, width: 300).lines.isEmpty)
        XCTAssertEqual(StoryInkLayout(text: "好的", fontSize: 26, width: 10).lines.count, 2)
        XCTAssertEqual(StoryInkLayout(text: "好的", fontSize: 26, width: 0).lines.count, 1)
    }
    func testHandIsUnevenButRepeatable() {
        let a = StoryInkLayout(text: longest, fontSize: 26, width: 330), g = a.lines.flatMap(\.glyphs)
        XCTAssertEqual(a, StoryInkLayout(text: longest, fontSize: 26, width: 330))
        XCTAssertGreaterThan(Set(g.map(\.turn)).count, 10)
        for one in g { XCTAssertLessThanOrEqual(abs(one.dy), 1.1); XCTAssertLessThanOrEqual(abs(one.turn), 0.035); XCTAssertTrue((1...1.22).contains(one.scale)) }
    }
    func testCutStopsBetweenGlyphsNotAtMarks() {
        for text in ["把门留着，等她自己来拿", "带它走。", "好", longest] {
            let made = StoryInkLayout(text: text, fontSize: 30, width: 316), cut = made.cutAt
            XCTAssertGreaterThan(cut, 0); XCTAssertLessThan(cut, made.length)
            guard text.count > 1 else { continue }
            let hit = made.lines.flatMap { l in l.glyphs.filter { abs(l.start + $0.x - cut) < 0.01 } }
            XCTAssertEqual(hit.count, 1); XCTAssertFalse("，。".contains(hit[0].text))
        }
    }
    func testTotalTimeStaysBetween() {
        for (count, want) in [(1, 1.5), (7, 1.5), (12, 2.28), (40, 5.2)] {
            for cut in [nil, Double(count) * 20] {
                let t = StoryInkTimeline(length: Double(count) * 26, count: count, dwell: [0, 9, 3], cut: cut)
                if cut == nil { XCTAssertEqual(t.duration, want, accuracy: 0.001) } else { XCTAssertLessThan(t.duration, want * 0.9); XCTAssertGreaterThan(t.duration, want * 0.6) }
                XCTAssertEqual(t.front(at: t.duration), t.end); XCTAssertLessThan(t.front(at: t.duration * 0.95), t.end)
            }
        }
    }
    func testFrontNeverGoesBackAndTimeIsItsInverse() {
        let t = StoryInkTimeline(length: 313, count: 12, dwell: [0, 9, 0, 0, 5], cut: 231)
        var last = -1.0
        for i in 0...400 { let x = t.front(at: Double(i) / 100); XCTAssertGreaterThanOrEqual(x, last); last = x }
        for place in stride(from: 1.0, through: 231, by: 5) { XCTAssertEqual(t.front(at: t.time(at: place)!), place, accuracy: 0.01) }
        XCTAssertNil(t.time(at: 240)); XCTAssertEqual(t.front(at: -1), 0)
    }
    func testPausedPlaceTakesLonger() {
        let t = StoryInkTimeline(length: 300, count: 12, dwell: [0, 9, 0])
        let first = t.time(at: 95)!, middle = t.time(at: 195)! - t.time(at: 105)!
        XCTAssertGreaterThan(middle, first * 3); XCTAssertEqual(t.pause(at: 150), 1)
    }
    func testNoRecordWritesEvenly() {
        let t = StoryInkTimeline(length: 300, count: 12, dwell: [])
        XCTAssertEqual(t.front(at: t.duration / 2), 150, accuracy: 4)
        XCTAssertFalse(t.isDry(at: t.duration)); XCTAssertTrue(t.isDry(at: t.duration + 1.8))
        XCTAssertEqual(StoryInkTimeline(length: 0, count: 0, dwell: []).front(at: 9), 0)
    }
    func testFourMaterialsDiffer() {
        let fresh = Look.allCases.map { StoryInkLook($0, age: 0.05, pause: 0.6) }
        for i in fresh.indices { for j in fresh.indices where j > i { XCTAssertNotEqual(fresh[i], fresh[j]) } }
        for look in Look.allCases { XCTAssertEqual(StoryInkLook(look, age: nil, pause: 0).body, 1); XCTAssertEqual(StoryInkLook(look, age: nil, pause: 0).wet, 0) }
        XCTAssertLessThan(StoryInkLook(.stardust, age: 0, pause: 0).body, 0.1)
    }
    func testMarksFollowTheRun() {
        XCTAssertEqual(StoryEchoMarks(first: 0, wrong: 0, questions: 7), .none)
        XCTAssertEqual(StoryEchoMarks(first: 3, wrong: 2, questions: 6), StoryEchoMarks(ring: 0.5, nicks: 2))
        XCTAssertEqual(StoryEchoMarks(first: 7, wrong: 30, questions: 7), StoryEchoMarks(ring: 1, nicks: 9))
        XCTAssertEqual(StoryEchoMarks(first: 8, wrong: 0, questions: 7).ring, 1, "数对不上也不画过头")
        XCTAssertEqual(StoryEchoMarks(first: 1, wrong: 0, questions: 0).ring, 0)
    }
    func testSideDemoTwiceThenQuiet() {
        XCTAssertEqual(StorySideDemo.frame(at: nil), .rest)
        XCTAssertGreaterThan(StorySideDemo.frame(at: 0.6).arrow, 4); XCTAssertEqual(StorySideDemo.frame(at: 3), .rest)
        XCTAssertGreaterThan(StorySideDemo.frame(at: 6.8).arrow, 4); XCTAssertEqual(StorySideDemo.frame(at: 20), .rest)
        XCTAssertFalse(StorySideDemo.isOver(at: 7)); XCTAssertTrue(StorySideDemo.isOver(at: 7.5))
    }
}
