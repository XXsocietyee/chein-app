import SRCore
import XCTest
@testable import SRQuestions

final class ChoiceDotTests: XCTestCase {
    private let measure: QZChoiceDotLayout.Measure = { t, s in t.reduce(0) { $0 + ($1.isASCII ? 0.55 : 1) * s } }
    private func layout(_ q: QZQuestion, _ c: QZContext) -> QZChoiceDotLayout { guard case let .choice(o) = q.body else { fatalError() }; return QZChoiceDotLayout(title: q.title, options: o.map(\.text), context: c, measure: measure) }
    private func board(_ look: Look = .stardust, reduced: Bool = false, long: Bool = false, confirmed: Int? = nil) -> QZChoiceDotRing {
        let l = layout(long ? QZSamples.longest(.choice) : QZSamples.short(.choice), QZContext(look: look, top: 122)); return QZChoiceDotRing(options: l.options.count, confirmed: confirmed, layout: l, look: look, reduced: reduced)
    }
    @discardableResult private func run(_ b: inout QZChoiceDotRing, _ s: Double, _ each: (QZChoiceDotRing) -> Void = { _ in }) -> [QZChoiceDotRing.Cue] { var c: [QZChoiceDotRing.Cue] = []; for _ in 0..<Int(s * 60) { b.step(1 / 60); c += b.takeCues(); each(b) }; return c }
    private func ready(_ look: Look = .stardust, long: Bool = false) -> QZChoiceDotRing { var b = board(look, long: long); run(&b, 2.2); return b }
    /// 手把第 i 个圆绕到最底下（share 走多少），松手。
    @discardableResult private func spin(_ b: inout QZChoiceDotRing, _ i: Int, share: Double = 1.02, other: Bool = false, cancel: Bool = false) -> [QZChoiceDotRing.Cue] {
        let o = b.place(i), cx = b.layout.width / 2, a0 = atan2(o.y - b.ring.centerY, o.x - cx), n = b.need(i), go = other ? n - (n > 0 ? 1 : -1) * .pi * 2 : n; var c: [QZChoiceDotRing.Cue] = []
        b.down(x: o.x, y: o.y); for k in 1...40 { let a = a0 + go * share * Double(k) / 40; b.move(x: cx + cos(a) * b.ring.reach, y: b.ring.centerY + sin(a) * b.ring.reach); c += run(&b, 1 / 60) }; b.up(cancelled: cancel); return c + b.takeCues()
    }
    private func submits(_ c: [QZChoiceDotRing.Cue]) -> [Int] { c.compactMap { if case let .submit(i) = $0 { i } else { nil } } }

    func testNothingIsCutAndCirclesNeverOverlap() {
        for q in [QZSamples.short(.choice), QZSamples.longest(.choice)] { for look in [Look.stardust, .survival] { for w in [375.0, 393, 402, 440] { for (top, bottom) in [(95.0, 637.0), (122, 804), (134, 880)] {
            let l = layout(q, QZContext(look: look, width: w, top: top, bottom: bottom)), tag = "\(look) \(w) \(bottom)"
            func plain(_ s: String) -> String { s.filter { !$0.isWhitespace } }
            for n in 1...l.options.count {
                let live = Array(0..<n), r = l.ring(live), h = l.head(r); XCTAssertEqual(plain(h.title.lines.joined()), plain(q.title), tag); XCTAssertLessThanOrEqual(h.title.y + h.title.height, r.headBottom + 1, tag); XCTAssertLessThanOrEqual(r.centerY + r.reach + r.r, bottom + 31, tag)
                var at: [(Double, Double)] = []
                for i in live { let b = r.labels[i]!, a = r.angles[i]!, x = w / 2 + cos(a) * r.reach; at.append((x, r.centerY + sin(a) * r.reach)); XCTAssertEqual(plain(b.lines.joined()), plain(l.options[i]), tag); for (k, wide) in b.widths.enumerated() { let y = max(abs(Double(k) * b.lineHeight - b.height / 2), abs(Double(k + 1) * b.lineHeight - b.height / 2)); XCTAssertLessThanOrEqual(hypot(wide / 2, y), r.r * 1.03, tag + " 每一行的四角都在圆里") }; XCTAssertGreaterThanOrEqual(x - b.width / 2, 0, tag); XCTAssertLessThanOrEqual(x + b.width / 2, w, tag) }
                for i in 0..<n { for j in (i + 1)..<max(n, i + 1) { XCTAssertGreaterThanOrEqual(hypot(at[i].0 - at[j].0, at[i].1 - at[j].1), r.r * 2 - 2, tag) } }
                for note in ["不是这个。", String(repeating: "再往前翻两页，灯下面压着的那张纸，", count: 3) + "你还没看。"] { let m = l.head(r, note: note, stop: true); XCTAssertLessThanOrEqual(m.note!.y + m.note!.height, r.headBottom + 1, tag); XCTAssertLessThanOrEqual(m.dot!.x + m.dot!.r, w, tag); XCTAssertEqual(plain(m.note!.lines.joined()) + "。", note, tag) }
            }
            for i in l.options.indices { let p = l.poster(i), s = l.seal(i); XCTAssertEqual(plain(p.answer.lines.joined()), plain(l.options[i])); XCTAssertLessThanOrEqual(p.answer.y + p.answer.height, bottom, tag); XCTAssertLessThanOrEqual(p.stop.y + p.stop.r, bottom + 20, tag); XCTAssertEqual(plain(s.text.lines.joined()), plain(l.options[i])); XCTAssertLessThanOrEqual(24 + s.text.width, s.stop.x - s.stop.r + s.text.size, tag); XCTAssertLessThanOrEqual(s.text.height, s.height, tag) }
        } } } }
    }
    func testEveryCircleCanBeSpunFromEitherSide() {
        for look in [Look.stardust, .survival] { for long in [false, true] { for other in [false, true] { for i in board(long: long).circles.indices {
            var b = ready(look, long: long); XCTAssertEqual(submits(spin(&b, i, other: other)), [i], "\(look) \(i) \(other)"); XCTAssertTrue(b.isWaiting)
        } } } }
    }
    func testNotFarEnoughOrCancelledSpringsBack() { var b = ready(); XCTAssertEqual(submits(spin(&b, 0, share: 0.6) + run(&b, 2)), []); XCTAssertEqual(b.turn, 0, accuracy: 0.03); XCTAssertEqual(submits(spin(&b, 0, cancel: true)), []); XCTAssertEqual(b.stage, .play) }
    func testWaitingLooksTheSameForAsLongAsItTakes() {
        var b = ready(); spin(&b, 1); run(&b, 8); XCTAssertEqual(b.stage, .swell); XCTAssertEqual(b.circles[1].swell, 1, accuracy: 0.05); let o = b.place(0); b.down(x: o.x, y: o.y); XCTAssertFalse(b.isDragging)
        for i in b.alive where i != 1 { let p = b.place(i), q = b.place(1); XCTAssertGreaterThanOrEqual(hypot(p.x - q.x, p.y - q.y), p.r + q.r, "挤开不压住"); XCTAssertGreaterThanOrEqual(p.y - p.r, b.ring.headBottom - 1) }
    }
    func testRightBurstsThenSettles() {
        for look in [Look.stardust, .survival] { for reduced in [false, true] { for early in [false, true] {
            var b = board(look, reduced: reduced); run(&b, 2.2); b.choose(0); if !early { run(&b, 2) }; b.receive(QZVerdict(.right)); let c = run(&b, 6); XCTAssertEqual(b.stage, .settled); XCTAssertEqual(c.filter { $0 == .settled }.count, 1); XCTAssertEqual(c.filter { $0 == .burst }.count, 1); XCTAssertNotNil(b.burstFrom); XCTAssertEqual(b.picked, 0); XCTAssertFalse(b.step(1 / 60))
        } } }
    }
    func testWrongBecomesThePeriodAndTheRestGrow() {
        for look in [Look.stardust, .survival] {
            var b = ready(look, long: true); let r0 = b.ring.r, n = b.alive.count; spin(&b, 2); run(&b, 1.5); b.receive(QZVerdict(.wrong, reply: "它昨天就搬走了。")); let c = run(&b, 2.5)
            XCTAssertTrue(c.contains(.refused)); XCTAssertEqual(b.stage, .play); XCTAssertEqual(b.alive.count, n - 1); XCTAssertGreaterThan(b.ring.r, r0); let d = b.head.dot!, p = b.place(2); XCTAssertEqual(p.x, d.x, accuracy: 0.5); XCTAssertEqual(p.y, d.y, accuracy: 0.5); XCTAssertEqual(p.r, d.r, accuracy: 0.5); XCTAssertEqual(b.head.note?.lines.joined(), "它昨天就搬走了")
            b.choose(2); XCTAssertEqual(b.stage, .play, "错过的不能再选"); XCTAssertEqual(submits(spin(&b, 0)), [0])
        }
    }
    func testDownToTheLastOne() { var b = ready(long: true); while b.alive.count > 1 { b.choose(b.alive[0]); b.receive(QZVerdict(.wrong)); run(&b, 4) }; XCTAssertEqual(submits(spin(&b, b.alive[0])).count, 1); b.receive(QZVerdict(.right)); run(&b, 6); XCTAssertEqual(b.stage, .settled) }
    func testRefusedAndOffline() { var b = ready(); spin(&b, 0); b.setUnsent(true); run(&b, 3); XCTAssertTrue(b.isUnsent); XCTAssertTrue(b.isWaiting); b.release(); run(&b, 1); XCTAssertEqual(b.stage, .play); XCTAssertEqual(b.alive.count, b.circles.count); XCTAssertEqual(submits(spin(&b, 0)), [0]) }
    func testHintTakesTheTitlePlace() { var b = ready(); b.say("看看灯下面"); XCTAssertEqual(b.head.note?.lines.joined(), "看看灯下面"); XCTAssertNil(b.head.dot); b.say(""); XCTAssertNil(b.head.note) }
    func testDemoComesBackAfterFiveSeconds() { var b = board(); var starts = 0, was = false; run(&b, 11) { if $0.demo != nil, !was { starts += 1 }; was = $0.demo != nil }; XCTAssertEqual(starts, 2); var r = board(reduced: true); run(&r, 8) { XCTAssertNil($0.demo); XCTAssertEqual($0.turn, 0) } }
    /// 点了一个圆没拨：两秒没动往底下带一次，一共最多两次，手一碰就收；拨过的不算。
    func testATapThenTwoStillSecondsShowsTheTurn() {
        for width in [320.0, 375, 390, 430] { for look in [Look.stardust, .survival] {
            let l = layout(QZSamples.short(.choice), QZContext(look: look, width: width, top: 122)); var b = QZChoiceDotRing(options: l.options.count, layout: l, look: look, reduced: false); b.isDice = true; run(&b, 2.2)
            func tap(_ i: Int) { let o = b.place(i); b.down(x: o.x, y: o.y); b.up() }
            tap(1); var early = 0; run(&b, 1.9) { if $0.demo != nil { early += 1 } }; XCTAssertEqual(early, 0, "\(look) \(width)")
            run(&b, 0.6); XCTAssertNotNil(b.demo); XCTAssertGreaterThan(b.turn * (b.need(1) < 0 ? -1 : 1), 0.02, "往点的那个该去的方向带")
            tap(1); XCTAssertNil(b.demo, "手一碰就收"); run(&b, 2.5); XCTAssertNotNil(b.demo); run(&b, 2)
            tap(1); var third = 0; run(&b, 9) { if $0.demo != nil { third += 1 } }; XCTAssertEqual(third, 0, "最多两次"); XCTAssertNil(b.picked)
        } }
        var b = ready(); b.isDice = true; spin(&b, 1, share: 0.5); var after = 0; run(&b, 9) { if $0.demo != nil { after += 1 } }; XCTAssertEqual(after, 0, "会拨了就不用示范")
        var off = ready(); let o = off.place(1); off.down(x: o.x, y: o.y); off.up(); after = 0; run(&off, 9) { if $0.demo != nil { after += 1 } }; XCTAssertEqual(after, 0, "没开掷骰照旧")
    }
    func testReopening() { let b = board(confirmed: 1); XCTAssertEqual(b.stage, .settled); XCTAssertEqual(b.picked, 1) }
}
