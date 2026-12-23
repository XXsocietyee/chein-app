import SRCore
import XCTest
@testable import SRQuestions

/// 和网页并排看出来的几处差。期望值和 node/Story/cases.json 是同一份，由 check.mjs 跑原型得到。
final class StoryWebTests: XCTestCase {
    private let measure: QZStoryLayout.Measure = { t, s in Double(t.count) * 0.55 * s }
    private struct Cases: Decodable {
        struct Page: Decodable { var name: String, title: String, text: String, options: [String], previous: String, size: Double, ys: [Double], lines: [[String]] }
        struct Ink: Decodable { var at: [Int], option: [Int], hand: [Int], body: [Int] }
        var pages: [Page], ink: Ink, ticks: [String: Int]
    }
    private func cases() throws -> Cases { try JSONDecoder().decode(Cases.self, from: Data(StoryDeskCases.json.utf8)) }
    private func context(_ look: Look = .paper, reduced: Bool = false, top: Double = 122) -> QZContext { QZContext(look: look, reduced: reduced, width: 390, top: top, bottom: 800) }
    private func question(_ step: QZStoryStep, title: String = "") -> QZQuestion { QZQuestion(id: "q", title: title, body: .story(step)) }
    private func items(_ texts: [String]) -> [QZItem] { texts.enumerated().map { QZItem(id: "o\($0.offset)", text: $0.element) } }
    private func desk(_ step: QZStoryStep, _ look: Look = .paper, reduced: Bool = false, record: QZStoryRecord? = nil, scope: String = "") throws -> QZStoryDesk {
        try XCTUnwrap(QZStoryDesk(question: question(step), record: record, scope: scope, context: context(look, reduced: reduced), measure: measure))
    }
    private func run(_ desk: inout QZStoryDesk, _ seconds: Double) -> [QZEvent] {
        var out: [QZEvent] = []
        for _ in 0..<Int(seconds * 60) { out += desk.tick(1.0 / 60) }
        return out
    }

    /// 旁白替他写完，停在刚交上去那一刻（外壳半秒没接就会松开，所以不多跑）。
    private func writeAloud(_ desk: inout QZStoryDesk) -> [QZEvent] {
        var out = desk.write(0, phase: .playing)
        for _ in 0..<400 where !desk.isWaiting { out += desk.tick(1.0 / 60) }
        return out
    }

    // 1 标点
    func testEveryDrawnCharacterSaysItIsSimplifiedChinese() throws {
        XCTAssertEqual(QZStoryPlate.language, "zh-Hans")
        // 界面这个目标编译不到，读源码：说了字体的地方都要说语言
        var root = URL(fileURLWithPath: #filePath); for _ in 0..<5 { root.deleteLastPathComponent() }
        let source = try String(contentsOf: root.appendingPathComponent("Questions/Story/QZStoryArt.swift"), encoding: .utf8)
        let fonts = source.components(separatedBy: "kCTFontAttributeName").count - 1
        XCTAssertGreaterThan(fonts, 0)
        XCTAssertEqual(source.components(separatedBy: "kCTLanguageAttributeName as String): QZStoryPlate.language").count - 1, fonts)
    }

    // 2 行高和间距
    func testPagesSitWhereTheWebPutsThem() throws {
        for p in try cases().pages {
            let step = QZStoryStep(id: "s", title: p.title, text: p.text, options: items(p.options)), l = QZStoryLayout(context: context(), measure: measure)
            let z = l.fit(step, previous: p.previous.isEmpty ? nil : p.previous)
            let rows = l.arrange(previous: p.previous.isEmpty ? nil : l.option(p.previous, 0, z), title: l.title(p.title, z), body: l.body(p.text, z), hint: nil, options: p.options.enumerated().map { l.option($0.element, $0.offset, z) })
            XCTAssertEqual(z.option, p.size, p.name); XCTAssertEqual(rows.count, p.ys.count, p.name)
            for (a, b) in zip(rows, p.ys) { XCTAssertEqual(a.y, b, accuracy: 0.001, p.name) }
            XCTAssertEqual(rows.map { $0.lines.map(\.text) }, p.lines, p.name)
        }
    }
    /// 小标题由外壳当题面画的时候，正文和选项也落在网页的位置。
    func testUnderTheShellsTitleTheBodyStillLandsOnTheWebsLine() throws {
        let p = try XCTUnwrap(try cases().pages.first), step = QZStoryStep(id: "s", text: p.text, options: items(p.options))
        let shell = QZShellLayout(), top = shell.questionBottom(box: QZShellType.title.line())
        let d = try XCTUnwrap(QZStoryDesk(question: question(step, title: p.title), record: nil, context: context(top: top), measure: measure))
        XCTAssertEqual(d.board.runs.map(\.y).count, p.ys.count - 1)
        for (a, b) in zip(d.board.runs, p.ys.dropFirst()) { XCTAssertEqual(a.y, b, accuracy: 0.001) }
    }

    // 3 选项的深浅
    func testInkIsLiftedLikeTheWeb() throws {
        let ink = try cases().ink
        for (k, i) in ink.at.enumerated() {
            XCTAssertEqual(Double(QZStoryInk.option[i]), Double(ink.option[k]), accuracy: 1); XCTAssertEqual(Double(QZStoryInk.hand[i]), Double(ink.hand[k]), accuracy: 1)
            XCTAssertEqual(Double(QZStoryInk.body[i]), Double(ink.body[k]), accuracy: 1)
        }
        // 拼进那张图：正文那几行用正文的，选项那几行用选项的
        let l = QZStoryLayout(context: context(), measure: measure); var b = l.run(.body, "灯灭了", 16, 1.68, even: false), o = l.run(.option(0), "再等一等", 20.5, 1.42, even: true)
        _ = b.place(122); _ = o.place(200)
        let map = QZStoryMap([b, o], width: 390), flat = [UInt8](repeating: 128, count: map.printWidth * map.printHeight), plate = QZStoryPlate.gray(map, print: flat, hands: [], look: .paper)
        func at(_ y: Double) -> UInt8 { plate[(map.printY + Int((y - map.top) * Double(QZStoryMap.printScale))) * map.width + 60] }
        XCTAssertEqual(at(130), QZStoryInk.body[128]); XCTAssertEqual(at(210), QZStoryInk.option[128])
    }

    // 4 只有一个选项
    func testOneOptionCanBeWrittenAllTheWayToTheEnd() throws {
        for look in Look.allCases { for reduced in [false, true] { for aloud in [false, true] {
            let first = QZStoryStep(id: "a", title: "还有十分钟", text: "灯灭了。", options: [QZItem(id: "x", text: "把门留着")]), second = QZStoryStep(id: "b", text: "门响了。", options: [QZItem(id: "y", text: "走过去开门")])
            let end = QZStoryStep(id: "c", text: "天亮了。", options: [], terminal: true), tag = "\(look) \(reduced) \(aloud)"
            var s = QZSession(question: question(first)), d = try desk(first, look, reduced: reduced), sent: [QZPayload] = [], settled = 0
            s.entered()
            for next in [second, end] {
                _ = run(&d, 4); XCTAssertEqual(d.voices.filter(\.isButton).count, 1, tag)
                var events: [QZEvent] = []
                if aloud { events += writeAloud(&d) } else {
                    let r = try XCTUnwrap(d.board.option(0)), y = r.y + r.lineHeight / 2; var x = r.x + r.written
                    events += d.down(x: x, y: y, phase: s.phase)
                    for _ in 0..<400 where !d.isWaiting { x += 2; events += d.move(x: x, y: y); events += d.tick(1.0 / 60) }
                    events += d.up()
                }
                let mine = events.compactMap { e -> QZPayload? in if case let .submit(p) = e { p } else { nil } }
                XCTAssertEqual(mine.count, 1, tag); sent += mine
                let payload = try XCTUnwrap(mine.first), made = s.submit(payload, now: 0, id: "r\(sent.count)"), ask = try XCTUnwrap(made, tag)
                _ = d.sync(phase: s.phase, question: s.question, refusals: 0)
                s.receive(QZVerdict(.next(next)), for: ask.id, now: 0)
                settled += (d.sync(phase: s.phase, question: s.question, refusals: 0) + run(&d, 6)).filter { $0 == .settled }.count
            }
            XCTAssertEqual(sent, [.branch(index: 0, optionID: "x"), .branch(index: 0, optionID: "y")], tag)
            XCTAssertEqual(settled, 1, tag); XCTAssertTrue(d.isSettled, tag); XCTAssertEqual(d.record.said.map(\.text), ["把门留着", "走过去开门"], tag)
        } } }
    }

    // 5 字迹归到哪个范围
    func testRecordsAreKeptApartByScope() throws {
        XCTAssertEqual(QZStoryRecord.key("q"), "q", "没有范围照旧"); XCTAssertEqual(QZStoryRecord().scope, "")
        XCTAssertNotEqual(QZStoryRecord.key("q", scope: "一"), QZStoryRecord.key("q", scope: "二"))
        let step = QZStoryStep(id: "a", text: "灯灭了。", options: [QZItem(id: "x", text: "把门留着")])
        var d = try desk(step, scope: "一"); XCTAssertEqual(d.record.scope, "一"); _ = run(&d, 4); _ = writeAloud(&d); XCTAssertNotNil(d.record.pending)
        let back = try JSONDecoder().decode(QZStoryRecord.self, from: JSONEncoder().encode(d.record)); XCTAssertEqual(back, d.record)
        XCTAssertEqual(back.entering(QZStoryStep(id: "b", text: "门响了。", options: step.options)).scope, "一")
        // 以前存下的没有这一格
        let old = #"{"step":"a","said":[],"scale":1.36,"title":"","text":"","isDone":false}"#
        let read = try JSONDecoder().decode(QZStoryRecord.self, from: Data(old.utf8)); XCTAssertEqual(read.scope, ""); XCTAssertEqual(read.step, "a"); XCTAssertNil(read.pending); XCTAssertNil(read.top)
    }

    // 6 别的字退得多少、什么时候接下一段：照 kind.js 的 settle()
    func testTurningThePageKeepsTheWebsTiming() throws {
        let step = QZStoryStep(id: "a", title: "还有十分钟", text: "灯灭了。", options: items(["把门留着", "抱起来就走"])); var d = try desk(step)
        _ = run(&d, 4); _ = writeAloud(&d); XCTAssertEqual(d.board.stage, .asking)
        var b = d.board; b.receive(QZVerdict(.next(QZStoryStep(id: "b", text: "门响了。", options: items(["走过去"])))))
        func go(_ s: Double) { for _ in 0..<Int((s * 60).rounded()) { b.step(1.0 / 60) } }
        go(0.5); XCTAssertEqual(b.runs.first { $0.kind == .title }?.gone ?? 1, 0, accuracy: 0.001, "0.55 秒以前正文不动"); XCTAssertEqual(b.scroll, 0)
        go(0.35); XCTAssertEqual(b.option(1)?.gone ?? 0, 1, accuracy: 0.001, "0.8 秒另一句退完"); XCTAssertEqual(b.scroll, 0, "0.95 秒以前纸不动")
        go(0.8); XCTAssertEqual(b.stage, .turn); XCTAssertGreaterThan(b.scroll, 0); go(0.15); XCTAssertEqual(b.stage, .enter, "1.72 秒接上"); XCTAssertEqual(b.runs.first?.kind, .previous)
    }

    // 写一个字震一下
    func testEveryCharacterTicksOnStoneAndNeonOnly() throws {
        let text = "在墨点旁边写上一个名字", want = try cases().ticks
        for look in Look.allCases {
            var d = try desk(QZStoryStep(id: "a", text: "灯灭了。", options: [QZItem(id: "x", text: text)]), look); _ = run(&d, 4)
            let r = try XCTUnwrap(d.board.option(0)), y = r.y + r.lineHeight / 2, done = r.lines[0].cells.filter { $0.x + $0.width / 2 <= r.written }.count; var x = r.x + r.written, events = d.down(x: r.x + r.written, y: y, phase: .playing)
            for _ in 0..<400 where !d.isWaiting { x += 2; events += d.move(x: x, y: y); let now = d.tick(1.0 / 60); XCTAssertLessThanOrEqual(now.filter { $0 == .feel(.tick) }.count, 1); events += now }
            let ticks = events.filter { $0 == .feel(.tick) }.count, all = want[look.rawValue] ?? -1
            XCTAssertEqual(ticks, all == 0 ? 0 : all - done, "\(look)：起好的那个头不算"); XCTAssertTrue(events.contains(.feel(.snap)), "写完那一下四套都有")
        }
        // 减弱动态替他一口气写完，也只震一下
        var quick = try desk(QZStoryStep(id: "a", text: "灯灭了。", options: [QZItem(id: "x", text: text)]), .survival, reduced: true); _ = run(&quick, 1)
        let events = quick.write(0, phase: .playing) + run(&quick, 1); XCTAssertEqual(events.filter { $0 == .feel(.tick) }.count, 1)
    }
}
