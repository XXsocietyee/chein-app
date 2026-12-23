import SRCore
import XCTest
@testable import SRQuestions

final class StoryChoiceTests: XCTestCase {
    private let measure: QZStoryLayout.Measure = { t, s in t.reduce(0) { $0 + ($1.isASCII ? 0.55 : 1) * s } }
    private func step(_ long: Bool) -> QZStoryStep { guard case let .story(s) = (long ? QZSamples.longest(.story) : QZSamples.short(.story)).body else { fatalError() }; return s }
    private func board(_ look: Look = .paper, long: Bool = false, reduced: Bool = false, _ c: QZContext? = nil, earlier: [QZStorySaid] = []) -> QZStoryBoard { QZStoryBoard(step: step(long), earlier: earlier, layout: QZStoryLayout(context: c ?? QZContext(look: look), measure: measure), look: look, reduced: reduced) }
    @discardableResult private func run(_ b: inout QZStoryBoard, _ s: Double, _ each: (QZStoryBoard) -> Void = { _ in }) -> [QZStoryBoard.Cue] { var c: [QZStoryBoard.Cue] = []; for _ in 0..<Int(s * 60) { b.step(1 / 60); c += b.takeCues(); each(b) }; return c }
    private func ready(_ look: Look = .paper, long: Bool = false) -> QZStoryBoard { var b = board(look, long: long); run(&b, 3); XCTAssertEqual(b.stage, .write); return b }
    /// 手指一行一行顺着写，share 写到几成；speed 点每秒；pause 在正中间停几秒。
    @discardableResult private func trace(_ b: inout QZStoryBoard, _ i: Int, share: Double = 1, speed: Double = 240, pause: Double = 0, lift: Bool = true) -> [QZStoryBoard.Cue] {
        let r = b.option(i)!, x0 = r.x + r.written, goal = r.length * share; var c: [QZStoryBoard.Cue] = [], at = r.written, y = r.lines[0].y + r.lineHeight / 2, waited = false, x = x0
        b.down(x: x0, y: y)
        while at < goal, b.stage == .write {
            at = min(goal, at + speed / 60); if !waited, pause > 0, at > r.length / 2 { waited = true; c += run(&b, pause) }
            let l = r.lines.last { at >= $0.start }!; y = l.y + r.lineHeight / 2; x = r.x + at - l.start; b.move(x: x, y: y); c += run(&b, 1 / 60)
        }
        for _ in 0..<60 where share == 1 && b.stage == .write { x += 0.8; b.move(x: x, y: y); c += run(&b, 1 / 60) }
        if lift { b.up() }; return c + b.takeCues()
    }
    private func submits(_ c: [QZStoryBoard.Cue]) -> [Int] { c.compactMap { if case let .submit(i) = $0 { i } else { nil } } }
    private func plain(_ s: String) -> String { s.filter { !$0.isWhitespace } }
    private let second = QZStoryStep(id: "s2", title: "第二样", text: "它往旁边挪了半步，墨点跟着挪了半步。", options: [QZItem(id: "a", text: "“坐一会儿吧”，把椅子推过去"), QZItem(id: "b", text: "不看它，先把灯拨亮")])

    func testLongestPageFitsEverywhere() {
        for long in [false, true] { for w in [375.0, 393, 402, 440] { for (top, bottom) in [(95.0, 637.0), (122, 804), (134, 880)] { for prev in [nil, step(true).options[0].text] { for head in ["", "雨停以前"] { for hint in ["", "再看看墨点的边上，那里还有半个字没干"] {
            let c = QZContext(look: .paper, width: w, top: top, bottom: bottom), l = QZStoryLayout(context: c, measure: measure), s = { var s = step(long); s.title = head; return s }(), z = l.fit(s, previous: prev), tag = "\(long) \(w) \(bottom) \(prev != nil) \(hint.isEmpty)"
            let rows = l.arrange(previous: prev.map { var r = l.option($0, 0, z); r.kind = .previous; return r }, title: l.title(s.title, z), body: l.body(s.text, z), hint: l.hint(hint, z), options: s.options.enumerated().map { l.option($1.text, $0, z) }); var y = top - 0.01
            for r in rows { XCTAssertGreaterThanOrEqual(r.y, y, tag); y = r.y + r.height; XCTAssertEqual(plain(r.lines.map(\.text).joined()), plain(r.text), tag); for q in r.lines { XCTAssertLessThanOrEqual(q.width, w - 56 + r.size, tag); XCTAssertFalse("，。？！".contains(q.text.first!), tag) } }
            XCTAssertLessThanOrEqual(y, bottom + 1, tag); XCTAssertEqual(rows.filter { if case .option = $0.kind { true } else { false } }.count, s.options.count); XCTAssertGreaterThanOrEqual(z.option, 11, tag)
        } } } } } }
    }
    func testEveryLineCanBeWritten() { for look in Look.allCases { for long in [false, true] { for i in step(long).options.indices { var b = ready(look, long: long); let c = trace(&b, i); XCTAssertEqual(submits(c), [i], "\(look) \(long) \(i)"); XCTAssertTrue(b.isWaiting); XCTAssertEqual(c.filter { $0 == .character(i) }.count, b.option(i)!.text.count, accuracy: 2) } } } }
    func testHoldingStillNeverFinishesIt() {
        var b = ready(); let r = b.option(0)!; b.down(x: r.x + r.lines[0].width - 2, y: r.y + 8); XCTAssertEqual(submits(run(&b, 6)), []); XCTAssertLessThan(b.progress(0), 0.3)
        b = ready(); b.down(x: 0, y: b.option(1)!.y + 5); XCTAssertEqual(b.current, 1); b.up(); b.down(x: 100, y: 20); XCTAssertFalse(b.isDragging, "离得远不算")
    }
    func testLetGoThenGoOnOrSwitch() {
        var b = ready(); trace(&b, 0, share: 0.6); let p = b.progress(0); XCTAssertGreaterThan(p, 0.3); XCTAssertGreaterThan(b.option(1)!.gone, 0.1); run(&b, 0.5); XCTAssertEqual(b.progress(0), p, accuracy: 0.001, "松手先等一等"); XCTAssertEqual(submits(trace(&b, 0)), [0])
        b = ready(); trace(&b, 0, share: 0.6); run(&b, 4); XCTAssertEqual(b.progress(0), 0); XCTAssertNil(b.current); XCTAssertEqual(b.option(1)!.gone, 0, accuracy: 0.02)
        b = ready(); trace(&b, 0, share: 0.5); XCTAssertEqual(submits(trace(&b, 1)), [1])
    }
    func testPausesLeaveMarks() {
        var a = ready(), b = ready(); trace(&a, 0); trace(&b, 0, pause: 1.2); let x = a.option(0)!, y = b.option(0)!, m = Int(y.length / 2 / QZStoryRun.bin); XCTAssertGreaterThan(y.dwell[(m - 6)...(m + 6)].max()!, x.dwell[(m - 6)...(m + 6)].max()! + 0.4)
        b.receive(QZVerdict(.next(second))); let s = b.said[0]; XCTAssertEqual(s.lines.joined(), s.text); XCTAssertEqual(s.after, second.text); XCTAssertEqual(s.dwell.count, y.dwell.count); XCTAssertTrue(s.dwell.allSatisfy { (0...9).contains($0) }); XCTAssertGreaterThanOrEqual(s.dwell.max()!, 5); XCTAssertEqual(s.fontSize, y.size)
    }
    func testWaitingKeepsTheInk() { for look in Look.allCases { var b = ready(look); trace(&b, 1); let r = b.option(1)!, y = b.runs.map(\.y); b.setUnsent(true); XCTAssertEqual(submits(run(&b, 8)), []); XCTAssertEqual(b.option(1), r); XCTAssertEqual(b.runs.map(\.y), y); XCTAssertTrue(b.isUnsent); b.down(x: 60, y: b.option(0)!.y + 5); XCTAssertFalse(b.isDragging) } }
    func testNextStepGrowsFromTheLine() {
        for look in Look.allCases { for reduced in [false, true] { for long in [false, true] {
            var b = board(look, long: long, reduced: reduced); run(&b, 3); let z = b.sizes.option; b.write(1); run(&b, 8); XCTAssertTrue(b.isWaiting); let line = b.option(1)!; b.receive(QZVerdict(.next(second))); let c = run(&b, 5)
            XCTAssertTrue(c.contains(.next("s2"))); XCTAssertEqual(b.stage, .write); XCTAssertEqual(b.runs[0].kind, .previous); XCTAssertEqual(b.runs[1].kind, .title); XCTAssertEqual(b.runs[1].written, b.runs[1].length); XCTAssertEqual(b.runs[0].text, line.text); XCTAssertEqual(b.runs[0].y, b.layout.top, accuracy: 0.01); XCTAssertEqual(b.scroll, 0); XCTAssertLessThanOrEqual(b.sizes.option, z); XCTAssertEqual(submits(trace(&b, 0)), [0]); XCTAssertEqual(b.payload(0), .branch(index: 0, optionID: "a"))
        } } }
    }
    func testEndingGathersEveryLine() {
        for reduced in [false, true] { for terminal in [false, true] {
            var b = board(reduced: reduced); run(&b, 3); b.write(0); run(&b, 6); b.receive(QZVerdict(.next(second))); run(&b, 5); b.write(1); run(&b, 6); b.receive(terminal ? QZVerdict(.next(QZStoryStep(id: "e", text: "灯亮着。", options: [], terminal: true))) : QZVerdict(.ended, reply: "灯亮着。")); let c = run(&b, 5)
            XCTAssertEqual(b.stage, .settled); XCTAssertEqual(c.filter { $0 == .settled }.count, 1); XCTAssertEqual(b.runs.map(\.text), b.said.map(\.text)); XCTAssertEqual(b.said.last?.after, "灯亮着。"); XCTAssertEqual(b.scroll, 0); for (p, q) in zip(b.runs, b.runs.dropFirst()) { XCTAssertGreaterThanOrEqual(q.y, p.y + p.height) }; XCTAssertFalse(b.step(1 / 60))
        } }
        var one = ready(); trace(&one, 0); one.receive(QZVerdict(.ended)); run(&one, 4); XCTAssertEqual(one.stage, .settled); XCTAssertEqual(one.said.count, 1)
    }
    func testManyLongLinesStayInside() { var b = board(long: true, reduced: true); for n in 0..<8 { b.write(n % 4); run(&b, 3); XCTAssertTrue(b.isWaiting); b.receive(n == 7 ? QZVerdict(.ended) : QZVerdict(.next(QZStoryStep(id: "s\(n)", text: "嗯。", options: step(true).options)))); run(&b, 2) }; XCTAssertEqual(b.stage, .settled); XCTAssertEqual(b.said.count, 8); XCTAssertLessThanOrEqual(b.runs.last!.y + b.runs.last!.height, b.layout.bottom + 1) }
    func testNotAcceptedGivesTheLineBack() { var b = ready(); trace(&b, 0); b.release(); XCTAssertEqual(b.stage, .write); XCTAssertEqual(submits(trace(&b, 0)), [0]); b.release(); run(&b, 4); XCTAssertEqual(b.progress(0), 0); XCTAssertEqual(submits(trace(&b, 1)), [1]); XCTAssertEqual(b.said, []) }
    func testLeadsByPeekingThenAgainAfterFiveSeconds() {
        var b = ready(); var seen = Set<Int>(); run(&b, 7) { q in for i in 0..<2 where q.progress(i) > 0.05 { seen.insert(i) } }; XCTAssertEqual(seen, [0, 1]); XCTAssertEqual(submits(b.takeCues()), [])
        trace(&b, 0, share: 0.4); var first = 99.0, t = 0.0; run(&b, 8) { t += 1 / 60; if $0.progress(1) > 0.02 || (t > 4 && $0.progress(0) > 0.02) { first = min(first, t) } }; XCTAssertEqual(first, 5.1, accuracy: 0.6)
        var r = board(reduced: true); run(&r, 8) { XCTAssertEqual($0.progress(0), 0) }
    }
    func testHintGoesBetweenAndLeavesWhenWriting() { var b = ready(); b.say("看看墨点"); XCTAssertEqual(b.runs.map(\.kind), [.body, .hint, .option(0), .option(1)]); XCTAssertEqual(b.progress(0), 0); XCTAssertEqual(b.option(0)!.written, b.option(0)!.head); XCTAssertEqual(submits(trace(&b, 1)), [1]); XCTAssertFalse(b.runs.contains { $0.kind == .hint }) }
    func testComingBackLater() { let e = [QZStorySaid(text: "在墨点旁边写上一个名字", after: "", fontSize: 20, lines: ["在墨点旁边写上一个名字"], dwell: [0, 9, 3])]; var b = board(earlier: e); run(&b, 3); XCTAssertEqual(b.runs[0].kind, .previous); XCTAssertEqual(b.runs[0].dwell.max(), 1); XCTAssertEqual(submits(trace(&b, 0)), [0]) }
    func testTapTargets() { let b = ready(); for i in 0..<2 { XCTAssertGreaterThanOrEqual(b.frame(i).height, 44) } }
}
