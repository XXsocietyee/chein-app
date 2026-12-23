import SRCore
import SRSkins
import XCTest
@testable import SRQuestions

/// 期望值来自原型源码（OrderCases，和 node 检查同一份）。
final class OrderMaterialTests: XCTestCase {
    private struct Cases: Decodable {
        struct Edge: Decodable { var look: Look, x: Double, y: Double }
        struct Material: Decodable { var look: Look, spread: Double, jitter: Double }
        struct Word: Decodable { var word: String, text: String, sideways: Bool }
        struct PetLines: Decodable { var right: [String], again: [String], wrong: [String], waitRight: Double, waitWrong: Double }
        struct Spot: Decodable { var top: Double, height: Double, count: Int, sag: Double, reduced: Bool, right: Double, bottom: Double }
        struct Ink: Decodable {
            var look: Look, bg: String, ink: String, acc: String, sheet: [Double], text: [Double]
            var wash: [Double]?, wet: [Double]?, fiber: [Double]?, tube: [Double]?, rim: [Double]?
        }
        var soft: [[Double]], white: [[Double]], edge: [Edge], material: [Material], words: [Word], pet: PetLines, spots: [Spot], inks: [Ink]
    }
    private func cases() throws -> Cases { try JSONDecoder().decode(Cases.self, from: Data(OrderCases.json.utf8)) }
    private let measure: QZOrderLayout.Measure = { t, s in t.reduce(0.0) { $0 + ($1.isASCII ? 0.55 : 1.0) * s } }
    private func items(_ q: QZQuestion) -> [QZItem] { if case let .order(o, _) = q.body { o } else { [] } }
    private func layout(_ q: QZQuestion, _ look: Look, width: Double = 390, top: Double = 150) -> QZOrderLayout {
        var word: String?
        if case let .order(_, w) = q.body { word = w }
        return QZOrderLayout(texts: items(q).map(\.text), word: word, context: QZContext(look: look, width: width, top: top), measure: measure)
    }
    private func color(_ hex: String) -> RGBA { RGBA(UInt32(hex.dropFirst(), radix: 16) ?? 0) }
    private func same(_ a: RGBA, _ b: [Double]?, _ what: String) {
        guard let b else { return }
        // 原型把颜色收成整数，差不超过一格
        for (x, y) in zip([a.r, a.g, a.b], b) { XCTAssertEqual(x, y, accuracy: 1.01 / 255, what) }
    }

    func testNoiseAndTornEdgeMatchThePrototype() throws {
        let c = try cases()
        for v in c.soft { XCTAssertEqual(QZOrderNoise.soft(v[0], v[1]), v[2], accuracy: 1e-4) }
        for v in c.white { XCTAssertEqual(QZOrderNoise.white(v[0], v[1]), v[2], accuracy: 1e-4) }
        for e in c.edge { XCTAssertEqual(QZOrderEdge.y(e.x, e.look), e.y, accuracy: 2e-3, "\(e.look) \(e.x)") }
    }
    func testMaterialsWordsAndPet() throws {
        let c = try cases()
        for m in c.material { XCTAssertEqual(QZOrderMaterial.of(m.look), QZOrderMaterial(spread: m.spread, jitter: m.jitter)) }
        for w in c.words { let q = QZOrderWord(w.word); XCTAssertEqual(q.text, w.text); XCTAssertEqual(q.isSideways, w.sideways, w.word) }
        XCTAssertEqual(QZOrderWord(nil).text, "先后")
        XCTAssertEqual(QZOrderPet.cue, QZPetCue(right: c.pet.right, rightAfterMiss: c.pet.again, wrong: c.pet.wrong, waitRight: c.pet.waitRight, waitWrong: c.pet.waitWrong))
        for s in c.spots {
            var l = layout(QZSamples.short(.order), .paper)
            l.top = s.top; l.row = s.height / Double(s.count); l.lines = Array(repeating: ["一"], count: s.count)
            let p = QZOrderPet.spot(layout: l, sag: s.sag, screen: 844, reduced: s.reduced)
            XCTAssertEqual(p.right, s.right, accuracy: 1e-6); XCTAssertEqual(p.bottom, s.bottom, accuracy: 1e-6)
        }
    }
    func testInksMatchThePrototype() throws {
        for c in try cases().inks {
            var skin = Skin.of(c.look, .standard)
            skin.ground = color(c.bg); skin.ink = color(c.ink); skin.accent = color(c.acc)
            skin.isLight = skin.ground.r * 0.3 + skin.ground.g * 0.59 + skin.ground.b * 0.11 > 0.5
            let k = QZOrderInk(skin), name = "\(c.look) \(c.bg) \(c.acc)"
            same(k.sheet, c.sheet, name); same(k.text, c.text, name); same(k.wash, c.wash, name); same(k.wet, c.wet, name)
            same(k.fiber, c.fiber, name); same(k.tube, c.tube, name); same(k.rim, c.rim, name)
        }
    }
    func testFourWidthsFit() {
        for (q, top) in [(QZSamples.short(.order), 150.0), (QZSamples.longest(.order), 220.0)] { for look in Look.allCases { for w in [375.0, 393, 402, 440] {
            let l = layout(q, look, width: w, top: top)
            XCTAssertLessThanOrEqual(l.top + l.height, 800); XCTAssertGreaterThanOrEqual(l.row, 44); XCTAssertGreaterThanOrEqual(l.column + 20, 44)
            XCTAssertGreaterThan(l.revealX, 0); XCTAssertLessThanOrEqual(l.columnX + l.column / 2, l.width); XCTAssertGreaterThanOrEqual(l.top - 40, top)
            XCTAssertEqual(l.lines.map { $0.joined() }, items(q).map(\.text))
        } } }
    }
    func testTraceStaysWithTheStripAndNeverRunsPastTheFront() {
        for look in Look.allCases {
            let q = QZSamples.short(.order), l = layout(q, look)
            var b = QZOrderBoard(items: items(q), layout: l, look: look, reduced: false), t = QZOrderTrace(strips: 4, row: l.row)
            for _ in 0..<160 { b.step(1.0 / 60); _ = b.takeCues() }
            b.down(x: b.toolX, y: b.toolY); b.move(x: b.toolX, y: l.top + l.height + 40)
            for _ in 0..<120 {
                let from = b.front
                b.step(1.0 / 60); _ = b.takeCues()
                if b.front > from { t.advance(from: from, to: b.front, toolX: b.toolX, time: b.time, strips: b.strips, layout: l, look: look) }
            }
            XCTAssertTrue(b.isWaiting, "\(look)")
            XCTAssertLessThan(t.rows[0][5], QZOrderTrace.never)
            XCTAssertTrue(t.rows[2].allSatisfy { $0 >= QZOrderTrace.never }, "没等到回执，后面的条不能有痕迹")
            XCTAssertEqual(t.dabs.contains { !$0.isEmpty }, look == .survival)
            XCTAssertEqual(t.packed(0).count, t.rows[0].count + t.dabs[0].count * 3)
            t.reset()
            XCTAssertTrue(t.rows.allSatisfy { $0.allSatisfy { $0 >= QZOrderTrace.never } }); XCTAssertTrue(t.dabs.allSatisfy(\.isEmpty))
        }
    }
    func testBitsDieOut() {
        var b = QZOrderBits(), t = 0.0
        b.dust(x: 10, y: 10, count: 30, width: 40); b.spark(x: 10, y: 10, count: 20); b.ring(x: 0, y: 0, strength: 1, time: 0)
        XCTAssertEqual(b.bits.count, 50)
        for _ in 0..<100 { t += 1.0 / 60; b.step(1.0 / 60, time: t) }
        XCTAssertTrue(b.isEmpty)
    }
    func testVoiceNamesOnlyWhatTheServerSaid() {
        XCTAssertEqual(QZOrderVoice.wrong([]), "没排对，再换换")
        XCTAssertEqual(QZOrderVoice.wrong([3, 1]), "没排对，第 2、4 条和上面一条接不上")
        XCTAssertFalse(QZOrderVoice.right(nil).contains("词")); XCTAssertTrue(QZOrderVoice.right("开门").contains("开门"))
    }

    /// 挪、交、错、再来、没送到、重交、对，和 `QZSession` 从头走到尾。
    func testWholeRoundWithTheSession() throws {
        let q = QZSamples.short(.order), l = layout(q, .paper)
        var s = QZSession(question: q), b = QZOrderBoard(items: items(q), layout: l, look: .paper, reduced: false)
        s.entered()
        func run(_ seconds: Double) -> [[String]] {
            var out: [[String]] = []
            for _ in 0..<Int(seconds * 60) { b.step(1.0 / 60); for c in b.takeCues() { if case let .submit(o) = c { out.append(o) } } }
            return out
        }
        _ = run(2.6)
        b.place(0, at: 2); b.place(0, at: 0)
        XCTAssertEqual(b.order, items(q).map(\.id), "挪过去再挪回来")
        b.wipeAll()
        let first = try XCTUnwrap(run(2).first), one = try XCTUnwrap(s.submit(.order(first), now: 0, id: "一"))
        XCTAssertEqual(s.phase, .sending)
        XCTAssertNil(s.submit(.order(first), now: 0), "等回执时不能再交")
        let wrong = QZVerdict(.wrong, wrongIDs: [first[1]])
        XCTAssertTrue(s.receive(wrong, for: one.id, now: 1)); b.receive(wrong); _ = run(3)
        XCTAssertEqual(b.stage, .fallen); XCTAssertEqual(Array(b.cracks.keys), [1])
        s.touched(); XCTAssertEqual(s.phase, .playing)
        b.place(b.strips.first { $0.slot == 1 }!.index, at: 0); _ = run(1)
        b.wipeAll()
        let second = try XCTUnwrap(run(2).first), two = try XCTUnwrap(s.submit(.order(second), now: 2, id: "二"))
        XCTAssertNotEqual(first, second)
        s.offline(two.id); b.setUnsent(true); XCTAssertEqual(run(3), []); XCTAssertEqual(b.order, second, "没送到，摆好的还在")
        let again = try XCTUnwrap(s.resend()); XCTAssertEqual(again, two); b.setUnsent(false)
        XCTAssertTrue(s.receive(QZVerdict(.right), for: again.id, now: 3)); b.receive(QZVerdict(.right)); _ = run(7)
        XCTAssertEqual(b.stage, .settled); XCTAssertTrue(s.phase.isOver); XCTAssertEqual(s.question.confirmed, .order(second))
    }
}
