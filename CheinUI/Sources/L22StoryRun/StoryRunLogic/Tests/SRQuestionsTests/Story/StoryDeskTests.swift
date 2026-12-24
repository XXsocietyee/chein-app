import SRCore
import SRSkins
import XCTest
@testable import SRQuestions

final class StoryDeskTests: XCTestCase {
    private let measure: QZStoryLayout.Measure = { t, s in t.reduce(0) { $0 + ($1.isASCII ? 0.55 : 1) * s } }
    private let second = QZStoryStep(id: "s2", title: "第二样", text: "它往旁边挪了半步，墨点跟着挪了半步。", options: [QZItem(id: "a", text: "“坐一会儿吧”，把椅子推过去"), QZItem(id: "b", text: "不看它，先把灯拨亮")])
    private let last = QZStoryStep(id: "e", title: "灯亮着", text: "椅子空着，灯下多了一双湿脚印。", options: [], terminal: true)

    /// 一张纸加一个真的 `QZSession`：事件照外壳那样走。
    private struct Rig {
        var session: QZSession, desk: QZStoryDesk, refusals = 0, events: [QZEvent] = [], requests: [QZSession.Request] = []
        mutating func take(_ new: [QZEvent]) {
            events += new
            for e in new {
                guard case let .submit(p) = e else { continue }
                if let r = session.submit(p, now: 0, id: "r\(requests.count)") { requests.append(r) } else { refusals += 1 }
                sync()
            }
        }
        mutating func sync() { take(desk.sync(phase: session.phase, question: session.question, refusals: refusals)) }
        mutating func run(_ s: Double) { for _ in 0..<Int(s * 60) { take(desk.tick(1 / 60)) } }
        mutating func write(_ i: Int) { take(desk.write(i, phase: session.phase)); run(7) }
        mutating func reply(_ v: QZVerdict) { session.receive(v, for: requests.last!.id, now: 0); sync() }
        var settled: Int { events.filter { $0 == .settled }.count }
        var submits: [QZPayload] { events.compactMap { if case let .submit(p) = $0 { p } else { nil } } }
    }
    private func rig(_ look: Look = .paper, long: Bool = false, reduced: Bool = false, record: QZStoryRecord? = nil, width: Double = 390) -> Rig {
        let q = long ? QZSamples.longest(.story) : QZSamples.short(.story)
        var s = QZSession(question: q); s.entered()
        return Rig(session: s, desk: QZStoryDesk(question: q, record: record, context: QZContext(look: look, reduced: reduced, width: width, top: 122, bottom: 800), measure: measure)!)
    }

    // MARK: 考题

    private struct Cases: Decodable {
        struct Stroke: Decodable {
            struct Row: Decodable {
                var char: String, x: Double, y: Double, size: Double, turn: Double
                init(from decoder: Decoder) throws { var c = try decoder.unkeyedContainer(); char = try c.decode(String.self); x = try c.decode(Double.self); y = try c.decode(Double.self); size = try c.decode(Double.self); turn = try c.decode(Double.self) }
            }
            var text: String, size: Double, list: [Row]
        }
        struct Map: Decodable { var top: Double, columns: Int, rows: Int, split: Double, printY: Int, handY: Int, width: Int, height: Int }
        struct Field: Decodable { var look: String, bytes: Int, hash: Int, cells: [[Double]] }
        var strokes: [Stroke], now: Double, spread: Double, map: Map, fields: [Field]
    }
    private func cases() throws -> Cases { try JSONDecoder().decode(Cases.self, from: Data(StoryDeskCases.json.utf8)) }
    private func layout() -> QZStoryLayout { QZStoryLayout(context: QZContext(look: .paper, top: 122, bottom: 800), measure: measure) }

    func testHandwritingLooksLikeThePrototype() throws {
        for c in try cases().strokes {
            // 原型考题里，西文和引号一律按 0.55 个字高量
            let l = QZStoryLayout(context: QZContext(look: .paper, top: 122, bottom: 800), measure: { t, s in Double(t.count) * 0.55 * s }); let made = QZStoryStroke.all(l.run(.option(0), c.text, c.size, 1.42, even: true))
            XCTAssertEqual(made.map(\.char), c.list.map(\.char))
            for (a, b) in zip(made, c.list) { XCTAssertEqual(a.x, b.x, accuracy: 0.001); XCTAssertEqual(a.y, b.y, accuracy: 0.001); XCTAssertEqual(a.size, b.size, accuracy: 0.001); XCTAssertEqual(a.turn, b.turn, accuracy: 0.0001) }
        }
    }
    private func page() -> [QZStoryRun] {
        let l = layout()
        var b = l.run(.body, "前两样是一把椅子\n一盏灯", 16, 1.68, even: false), o = l.run(.option(0), "在墨点旁边写上\n一个名字", 20.5, 1.42, even: true), n = l.run(.option(1), "蹲下来，问它想不想留下", 20.5, 1.42, even: true)
        _ = b.place(122); _ = o.place(230.5); _ = n.place(310.25); b.written = 100; o.written = 170; n.written = 24; n.gone = 0.625
        var all = [b, o, n]
        for k in all.indices { for i in all[k].dwell.indices { all[k].dwell[i] = Double(i % 9) / 8; all[k].inkedAt[i] = Double(i % 13) / 4 } }
        return all
    }
    func testFieldIsWhatThePrototypeDraws() throws {
        let c = try cases(), runs = page(), map = QZStoryMap(runs, width: 390)
        XCTAssertEqual([map.top, map.split], [c.map.top, c.map.split]); XCTAssertEqual([map.columns, map.rows, map.printY, map.handY, map.width, map.height], [c.map.columns, c.map.rows, c.map.printY, c.map.handY, c.map.width, c.map.handY + c.map.rows * 2 * QZStoryMap.handScale]) // 原型的手写体是两倍，App 按屏幕真倍数画三倍
        for f in c.fields {
            let made = QZStoryField(runs, tones: runs.map { QZStoryTone(written: $0.written, gone: $0.gone) }, map: map, look: Look(rawValue: f.look)!, now: c.now, flicker: true, spread: c.spread)
            XCTAssertEqual(made.bytes.count, f.bytes, f.look)
            XCTAssertEqual(made.bytes.enumerated().reduce(0) { ($0 + Int($1.element) * ($1.offset % 251 + 1)) % 1_000_000_007 }, f.hash, f.look)
            for cell in f.cells { for (a, b) in zip(value(made, Int(cell[0]), Int(cell[1])), cell.dropFirst(2)) { XCTAssertEqual(a, b, accuracy: 1.6, "\(f.look) \(cell)") } }
        }
    }
    /// 着色器里的 qzStCell。
    private func value(_ f: QZStoryField, _ x: Int, _ y: Int) -> [Double] {
        for s in 0..<2 {
            let a = y * 6 + s * 3, n = Int(f.bytes[a]); if n == 0 { break }
            let l = f.rows * 6 + (n - 1) * 4; if x < Int(f.bytes[l]) || x >= Int(f.bytes[l + 1]) { continue }
            let c = f.rows * 6 + f.lines * 4 + ((n - 1) * f.columns + x) * 3
            return [Double(f.bytes[c]) * Double(f.bytes[a + 1]) / 255, f.bytes[l + 2] > 0 ? 10 + Double(f.bytes[c + 1]) * Double(f.bytes[a + 2]) / 255 : 0, Double(f.bytes[c + 2]), Double(f.bytes[l + 3])]
        }
        return [0, 0, 0, 0]
    }

    // MARK: 走一遍

    func testWriteWaitNextEnd() {
        for look in Look.allCases { for reduced in [false, true] {
            var r = rig(look, reduced: reduced); r.run(3); r.write(1)
            XCTAssertEqual(r.submits, [.branch(index: 1, optionID: "o2")]); XCTAssertEqual(r.session.phase, .sending); XCTAssertTrue(r.desk.isWaiting)
            XCTAssertNotNil(r.desk.record.pending); XCTAssertFalse(r.events.contains(.feel(.right))); XCTAssertFalse(r.events.contains(.feel(.wrong)))
            let ink = r.desk.board.option(1); r.run(6); XCTAssertEqual(r.desk.board.option(1), ink, "等多久字迹都在")
            r.reply(QZVerdict(.next(second))); XCTAssertNil(r.desk.record.pending); XCTAssertEqual(r.desk.record.said.count, 1); XCTAssertEqual(r.desk.record.step, "s2")
            r.run(6); XCTAssertEqual(r.desk.board.scene, second); XCTAssertEqual(r.desk.spoken, "第二样。" + second.text); XCTAssertEqual(r.settled, 0)
            r.write(0); r.reply(QZVerdict(.ended, reply: "灯亮着。")); r.run(5)
            XCTAssertEqual(r.settled, 1); XCTAssertTrue(r.desk.isSettled); XCTAssertTrue(r.desk.record.isDone); XCTAssertEqual(r.desk.record.text, "", "有回应的由外壳说"); XCTAssertEqual(r.desk.final.count, 2)
            r.run(1); XCTAssertEqual(r.settled, 1)
        } }
    }
    func testLastWordsAreShownWhenNobodySaysThem() {
        for look in Look.allCases { for reduced in [false, true] { for long in [false, true] { for lines in [1, 3, 8] {
            var r = rig(look, long: long, reduced: reduced); r.run(3); let options = r.desk.board.scene.options
            for n in 1..<lines { r.write(n % 2); r.reply(QZVerdict(.next(QZStoryStep(id: "m\(n)", text: "嗯。", options: options)))); r.run(5) }
            var end = last; if long { end.text = String(repeating: end.text, count: 8) }
            r.write(0); r.reply(QZVerdict(.next(end))); r.run(8)
            let tag = "\(look) \(reduced) \(long) \(lines)", page = r.desk.final
            XCTAssertEqual(r.settled, 1, tag); XCTAssertEqual(page.suffix(2).map(\.text), [end.title, end.text], tag); XCTAssertEqual(page.dropLast(2).last?.kind, .previous, tag)
            XCTAssertTrue(page.suffix(2).allSatisfy { $0.written == $0.length && $0.gone == 0 }, tag); XCTAssertEqual(r.desk.record.text, end.text, tag); XCTAssertEqual(r.desk.scene.scroll, 0, accuracy: 0.01, tag)
            var y = r.desk.layout.top - 0.01; for row in page { XCTAssertGreaterThanOrEqual(row.y, y, tag); y = row.y + row.height }
            XCTAssertLessThanOrEqual(y, r.desk.layout.bottom + 1, tag)
            // 成品就是这一页
            let keep = QZStoryKeep(final: r.desk); XCTAssertEqual(keep.top, r.desk.record.top! - QZStoryKeep.margin, accuracy: 0.001, tag); XCTAssertTrue(keep.label.contains(end.text), tag)
        } } } }
    }
    func testAReplyMeansTheShellSaysIt() { var r = rig(); r.run(3); r.write(0); r.reply(QZVerdict(.next(last), reply: "灯亮着。")); r.run(6); XCTAssertEqual(r.settled, 1); XCTAssertFalse(r.desk.final.contains { $0.kind == .body }) }
    func testNotDeliveredKeepsEverythingThenSendsTheSameOne() {
        var r = rig(); r.run(3); r.write(0); let ink = r.desk.board.option(0); r.session.offline("r0"); r.sync(); r.run(4)
        XCTAssertTrue(r.desk.isUnsent); XCTAssertEqual(r.desk.board.option(0), ink); XCTAssertTrue(r.desk.voices.contains { $0.value == "写好了，没送到" && !$0.isButton })
        r.take(r.desk.down(x: 60, y: r.desk.board.option(1)!.y + 5, phase: r.session.phase)); XCTAssertFalse(r.desk.board.isDragging)
        let again = r.session.resend(); r.sync(); XCTAssertEqual(again, r.requests[0]); XCTAssertFalse(r.desk.isUnsent)
        r.reply(QZVerdict(.next(second))); r.run(5); XCTAssertEqual(r.desk.board.scene, second); XCTAssertEqual(r.submits.count, 1)
    }
    func testRefusedGivesItBack() {
        var r = rig(); r.run(3); r.write(0); r.session.refused("r0"); r.refusals += 1; r.sync()
        XCTAssertFalse(r.desk.isWaiting); XCTAssertNil(r.desk.record.pending); XCTAssertEqual(r.desk.board.stage, .write); r.run(4); r.write(1); XCTAssertEqual(r.submits.count, 2); XCTAssertEqual(r.session.phase, .sending)
    }
    func testNobodyTookItSoItLetsGo() { var d = rig().desk; for _ in 0..<200 { _ = d.tick(1 / 60) }; _ = d.write(0, phase: .playing); for _ in 0..<600 { _ = d.tick(1 / 60) }; XCTAssertFalse(d.isWaiting) }
    func testFingerLocksTheBackEdge() {
        var r = rig(); r.run(3); let o = r.desk.board.option(0)!
        r.take(r.desk.down(x: 60, y: o.y + 8, phase: .playing)); r.take(r.desk.move(x: 90, y: o.y + 8)); r.take(r.desk.up())
        XCTAssertEqual(r.events.filter { if case .dragging = $0 { true } else { false } }, [.dragging(true), .dragging(false)])
        XCTAssertEqual(r.desk.down(x: 60, y: o.y + 8, phase: .sending), [])
    }

    // MARK: 存着的

    func testComingBackAfterBeingKilled() throws {
        var r = rig(); r.run(3); r.write(1); let saved = try JSONDecoder().decode(QZStoryRecord.self, from: JSONEncoder().encode(r.desk.record))
        // 写完就被杀掉：服务器已经走到下一段，那一句补回来
        let after = saved.entering(second); XCTAssertEqual(after.said.map(\.text), ["蹲下来，问它想不想留下"]); XCTAssertEqual(after.said[0].after, second.text); XCTAssertEqual(after.entering(second), after)
        // 还在原来那一段：那一句当没交
        if case let .story(first) = r.session.question.body { XCTAssertEqual(saved.entering(first).said, []) }
        var done = after; done.isDone = true; XCTAssertEqual(done.entering(second).said, [], "从头再来不带上次的")
        let q = QZQuestion(id: "story", title: "", body: .story(second)), d = QZStoryDesk(question: q, record: saved, context: QZContext(look: .paper, top: 122), measure: measure)!
        XCTAssertEqual(d.board.runs[0].kind, .previous); XCTAssertEqual(d.board.runs[0].text, "蹲下来，问它想不想留下")
        // 外壳把没送到的那一句先摆出来
        let keep = QZStoryKeep(question: QZSamples.short(.story), answer: .branch(index: 1, optionID: "o2"), record: saved, context: QZContext(look: .paper), measure: measure)!
        XCTAssertEqual(keep.scene.runs.map(\.text), ["蹲下来，问它想不想留下"])
    }
    func testKeepsakeFromTheRecordMatchesTheLastPage() {
        for terminal in [false, true] {
            var r = rig(); r.run(3); r.write(0); r.reply(QZVerdict(.next(second))); r.run(5); let asked = r.session.question; r.write(1)
            r.reply(terminal ? QZVerdict(.next(last)) : QZVerdict(.ended, reply: "好。")); r.run(6)
            let keep = QZStoryKeep(question: asked, answer: .branch(index: 1, optionID: "b"), record: r.desk.record, context: QZContext(look: .paper, top: 122), measure: measure)!, page = QZStoryKeep(final: r.desk)
            XCTAssertEqual(keep.scene.runs.map(\.text), page.scene.runs.map(\.text)); XCTAssertEqual(keep.height, page.height, accuracy: 0.01); for (a, b) in zip(keep.scene.runs, page.scene.runs) { XCTAssertEqual(a.y, b.y, accuracy: 0.01) }
        }
        let bare = QZStoryKeep(question: QZSamples.short(.story), answer: .branch(index: 0, optionID: "o1"), record: nil, context: QZContext(look: .cyber), measure: measure)!
        XCTAssertEqual(bare.scene.runs.map(\.text), ["在墨点旁边写上一个名字"])
    }

    // MARK: 图和旁白

    func testEverythingFitsInThePictureAtEveryWidth() {
        for width in [375.0, 393, 402, 440] { for long in [false, true] {
            var r = rig(long: long, width: width); r.run(4); let s = r.desk.scene, map = QZStoryMap(s.runs, width: width)
            XCTAssertLessThanOrEqual(3 * (map.columns + 2), map.width); XCTAssertLessThan(map.height, 8192); XCTAssertLessThan(s.runs.reduce(0) { $0 + $1.lines.count }, 255)
            for run in s.runs { XCTAssertGreaterThanOrEqual(run.y - 20, map.top); XCTAssertLessThanOrEqual(run.y + run.height + 20, map.top + Double(map.rows * 2)); if case .option = run.kind { XCTAssertGreaterThan(run.y, map.split) } else { XCTAssertLessThan(run.y, map.split) } }
            for v in r.desk.voices { XCTAssertGreaterThanOrEqual(v.frame.x, 0); XCTAssertLessThanOrEqual(v.frame.x + v.frame.width, width); if v.isButton { XCTAssertGreaterThanOrEqual(v.frame.height, 44) } }
            XCTAssertEqual(r.desk.voices.filter(\.isButton).count, long ? 4 : 2); XCTAssertEqual(QZStoryPlate.uniforms(s, map: map, isLight: true, offset: 0).count, QZStoryPlate.count)
        } }
    }
    func testReducedShowsOneStillExample() { var r = rig(reduced: true); r.run(3); let s = r.desk.scene, a = s.runs.firstIndex { $0.kind == .option(0) }!, b = s.runs.firstIndex { $0.kind == .option(1) }!; XCTAssertGreaterThan(s.tones[a].written, s.runs[a].head + 20); XCTAssertEqual(s.tones[b].written, s.runs[b].head); XCTAssertEqual(r.submits, []) }
    func testPetFindsRoomOrStaysAway() {
        let none = QZStoryPet.floor(lines: [], width: 390, height: 844, button: 748)!; XCTAssertEqual(none.bottom, 96, accuracy: 0.01); XCTAssertEqual(none.scale, 0.86, accuracy: 0.001)
        XCTAssertNil(QZStoryPet.floor(lines: (0..<30).map { QZRect(x: 28, y: 90 + Double($0) * 24, width: 334, height: 22) }, width: 390, height: 844, button: 748))
        XCTAssertTrue(QZStoryPet.cue.right.isEmpty && QZStoryPet.cue.wrong.isEmpty)
    }
}
