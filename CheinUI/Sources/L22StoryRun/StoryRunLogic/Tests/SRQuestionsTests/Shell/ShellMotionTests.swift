import Foundation
import SRCore
import XCTest
@testable import SRQuestions

/// 进场、停放、站位、台词、时间：期望值由 node 直接跑原型源码得到（ShellCases.json）。
final class QuestionShellMotionTests: XCTestCase {
    private struct Cases: Decodable {
        struct Stroke: Decodable { var n: Int, w: Double, a: Double, p: [[Double]] }
        struct Frame: Decodable { var t: Double, stage: Int, n: Int, glyphs: [[Double]], strokes: [Stroke], bars: [[Double]], hole: [Double]?, lens: [Double?]? }
        struct Gait: Decodable { var look: String, t: [Double], blink: Bool, shake: Bool }
        struct Reading: Decodable { var item: [Double], reply: Double, x: Double, y: Double, k: Double, top: Double? }
        struct Spot: Decodable { var reply: Double?, scale: Double, aside: Bool }
        struct Cue: Decodable { var ok: [String], ok2: [String], bad: [String], waitOK: Double, waitOK2: Double, waitBad: Double }
        var questionBottom: Double, avoid: String, lines: [String]
        var enter: [String: [Frame]], gait: [Gait], reading: [Reading], pet: [Spot], cues: [String: Cue], time: [String: Double]
    }

    private var cases: Cases!
    override func setUpWithError() throws { cases = try JSONDecoder().decode(Cases.self, from: Data(ShellCases.json.utf8)) }

    private func glyphs() -> [QZGlyph] {
        var out: [QZGlyph] = []
        for (line, text) in cases.lines.enumerated() {
            for (j, c) in text.enumerated() {
                let top = 400 + Double(line) * 34
                out.append(QZGlyph(char: String(c), x: 28 + Double(j) * 18, y: top + 16, top: top, width: 18, height: 24, size: 18, line: line))
            }
        }
        return out
    }
    private func pick<T>(_ a: [T], _ n: Int) -> [T] {
        guard a.count > n else { return a }
        return (0..<n).map { i in a[Int((Double(i * (a.count - 1)) / Double(n - 1)).rounded())] }
    }
    private func near(_ a: Double, _ b: Double, _ what: String) { XCTAssertEqual(a, b, accuracy: 0.002, what) }

    func testEntranceMatchesPrototype() throws {
        XCTAssertEqual(cases.enter.count, QZKind.allCases.count)
        for kind in QZKind.allCases {
            let enter = QZEnter(kind: kind, glyphs: glyphs(), questionBottom: cases.questionBottom, width: 390, height: 844, avoid: [cases.avoid])
            for want in try XCTUnwrap(cases.enter[kind.rawValue]) {
                let got = enter.frame(at: want.t), tag = "\(kind) t=\(want.t)"
                XCTAssertEqual(got.stage.rawValue, want.stage, tag)
                let marks = got.glyphs.filter { $0.alpha > 0.005 }.sorted { $0.index < $1.index }
                XCTAssertEqual(marks.count, want.n, tag)
                let some = pick(marks, 6)
                guard some.count == want.glyphs.count else { XCTFail(tag); continue }
                for (g, w) in zip(some, want.glyphs) {
                    XCTAssertEqual(g.index, Int(w[0]), tag)
                    near(g.x, w[1], tag + " x"); near(g.y, w[2], tag + " y"); near(g.scaleX, w[3], tag + " sx"); near(g.scaleY, w[4], tag + " sy")
                    near(g.angle, w[5], tag + " r"); near(g.alpha, w[6], tag + " a")
                }
                XCTAssertEqual(got.strokes.count, want.strokes.count, tag)
                for (s, w) in zip(got.strokes, want.strokes) {
                    XCTAssertEqual(s.points.count, w.n, tag); near(s.width, w.w, tag); near(s.alpha, w.a, tag)
                    for (p, q) in zip(pick(s.points, 5), w.p) { near(p.x, q[0], tag + " 线"); near(p.y, q[1], tag + " 线") }
                }
                XCTAssertEqual(got.bars.count, want.bars.count, tag)
                for (b, w) in zip(got.bars, want.bars) { check(b, w, tag + " 条") }
                if let w = want.hole { check(try XCTUnwrap(got.hole), w, tag + " 空格") }
                if let w = want.lens {
                    let lens = try XCTUnwrap(got.lens)
                    near(lens.x, try XCTUnwrap(w[0]), tag); near(lens.y, try XCTUnwrap(w[1]), tag); near(lens.radius, try XCTUnwrap(w[2]), tag)
                    if let zoom = w[3] { near(lens.zoom, zoom, tag) }
                    near(lens.alpha, try XCTUnwrap(w[4]), tag)
                }
            }
        }
    }
    private func check(_ b: QZEnterFrame.Bar, _ w: [Double], _ tag: String) {
        near(b.rect.x, w[0], tag); near(b.rect.y, w[1], tag); near(b.rect.width, w[2], tag); near(b.rect.height, w[3], tag); near(b.alpha, w[4], tag)
    }

    func testGaitPerLook() throws {
        for want in cases.gait {
            let look = try XCTUnwrap(Look(rawValue: want.look))
            for (t, w) in zip([0.1, 0.31, 0.5], want.t) { near(QZGait.time(t, look), w, want.look) }
            XCTAssertEqual(QZGait.glows(look), want.blink)
            XCTAssertEqual(QZGait.shake(0.3, look) > 0, want.shake)
            XCTAssertEqual(QZGait.shake(0.6, look), 0)
        }
    }

    func testEntranceStaysOpenAtEveryWidth() {
        for width in [375.0, 393, 402, 440] {
            for kind in QZKind.allCases {
                let enter = QZEnter(kind: kind, glyphs: glyphs(), questionBottom: 200, width: width, height: 844), times = QZEnter.times(kind)
                XCTAssertEqual(enter.frame(at: times.done + 0.01).stage, .done)
                XCTAssertEqual(enter.frame(at: times.open + 0.01).stage, .open)
                XCTAssertLessThan(times.open, times.done)
            }
        }
    }

    func testPickedGlyphNeverSpoilsTheAnswer() {
        guard case let .spell(_, pool) = QZSamples.short(.spell).body else { return XCTFail() }
        let line = (pool + ["灯"]).enumerated().map { QZGlyph(char: $0.element, x: Double($0.offset) * 20, y: 400, top: 380, width: 20, height: 24, size: 18, line: 0) }
        XCTAssertEqual(line[QZEnter(kind: .spell, glyphs: line, questionBottom: 200, width: 390, height: 844, avoid: Set(pool)).picked].char, "灯")
    }

    func testNoGlyphsUnfoldsFromTheEndOfTheSentence() {
        XCTAssertFalse(QZEnter.plays(.order, .paper, glyphs: [], reduced: false))
        XCTAssertFalse(QZEnter.plays(.order, .paper, glyphs: glyphs(), reduced: true))
        XCTAssertFalse(QZEnter.plays(.choice, .stardust, glyphs: glyphs(), reduced: false), "圆形句号自己有开场")
        XCTAssertTrue(QZEnter.plays(.choice, .paper, glyphs: glyphs(), reduced: false))
        let p = QZPoint(300, 520)
        XCTAssertEqual(QZEnter.unfold(0, from: p, width: 390, height: 844), 0)
        XCTAssertGreaterThanOrEqual(QZEnter.unfold(QZEnter.unfoldTime, from: p, width: 390, height: 844), hypot(300, 520), "展开完盖住最远的角")
    }

    func testCollectSkipsSpacesAndCountsLines() {
        let out = QZGlyph.collect(["甲 乙", "丙"], size: 18, top: 96, bottom: 840) { p, i in
            QZRect(x: Double(i) * 20, y: 200 + Double(p) * 30, width: 18, height: 24)
        }
        XCTAssertEqual(out.map(\.char), ["甲", "乙", "丙"]); XCTAssertEqual(out.map(\.line), [0, 0, 1])
        XCTAssertTrue(QZGlyph.collect(["甲"], size: 18, top: 96, bottom: 840) { _, _ in QZRect(x: 0, y: 20, width: 18, height: 24) }.isEmpty)
    }

    func testReadingMatchesPrototype() {
        let layout = QZShellLayout()
        for want in cases.reading {
            let item = QZRect(x: want.item[0], y: want.item[1], width: want.item[2], height: want.item[3])
            let got = layout.reading(item: item, replyHeight: want.reply)
            near(got.x, want.x, "x"); near(got.y, want.y, "y"); near(got.scale, want.k, "k")
            if let top = want.top { near(got.replyTop, top, "top") }
        }
    }

    /// 成品画出来多宽就按多宽缩：排序 366 正好不缩，连线 380 缩一点，都还在正中。
    func testReadingScalesByTheArtItself() {
        let layout = QZShellLayout(), item = QZRect(x: 0, y: 200, width: 390, height: 300)
        let order = layout.reading(item: item, replyHeight: 40, art: 366), match = layout.reading(item: item, replyHeight: 40, art: 380)
        near(order.scale, 1, "排序"); near(order.x, 0, "排序"); near(match.scale, 366.0 / 380, "连线"); near(match.x, (390 - 390 * 366.0 / 380) / 2, "连线")
        near(layout.reading(item: item, replyHeight: 40).scale, 366.0 / 390, "不给就按整张")
    }

    func testReadingFitsEveryPhone() {
        let phones: [(Double, Double, Double, Double)] = [(375, 667, 20, 0), (375, 812, 44, 34), (393, 852, 59, 34), (402, 874, 62, 34), (440, 956, 62, 34)]
        for (w, h, top, bottom) in phones {
            let layout = QZShellLayout(width: w, height: h, safeTop: top, safeBottom: bottom)
            for item in [QZRect(x: 0, y: 0, width: w, height: 560), QZRect(x: 0, y: 0, width: 200, height: 120)] {
                let r = layout.reading(item: item, replyHeight: 60)
                XCTAssertGreaterThanOrEqual(r.x, 0); XCTAssertLessThanOrEqual(r.x + item.width * r.scale, w + 0.001)
                XCTAssertGreaterThan(r.y, top)
                if r.scale > 0.5 { XCTAssertLessThanOrEqual(r.replyTop + 60, layout.buttonTop) }
            }
            XCTAssertGreaterThanOrEqual(QZShellLayout.buttonHeight, 44)
            XCTAssertLessThan(layout.questionTop + layout.questionMaxHeight + QZShellLayout.messageGap + QZShellLayout.messageHeight, layout.bodyBottom)
        }
    }

    func testLandingCoversTheSlot() {
        let item = QZRect(x: 20, y: 112, width: 300, height: 150), slot = QZRect(x: 28, y: 156, width: 150, height: 75)
        let r = QZShellLayout.landing(item: item, slot: slot)
        XCTAssertEqual(r.scale, 0.5); XCTAssertEqual(r.x, 28); XCTAssertEqual(r.y, 156); XCTAssertEqual(item.height * r.scale, slot.height)
    }

    func testTimesMatchPrototype() throws {
        let mine: [String: Double] = [
            "lift": QZShellTime.lift, "replyFade": QZShellTime.replyFade, "buttonFade": QZShellTime.buttonFade, "buttonDelay": QZShellTime.buttonDelay,
            "endFade": QZShellTime.endFade, "fade": QZShellTime.fade, "fadeDelay": QZShellTime.fadeDelay, "reply0": QZShellTime.replyDelay(0),
            "replyStep": QZShellTime.replyDelay(1) - QZShellTime.replyDelay(0), "wrong": QZShellTime.wrongReplyDelay,
            "landed": QZShellTime.landed, "leave": QZShellTime.leave,
        ]
        XCTAssertEqual(Set(mine.keys), Set(cases.time.keys))
        for (key, value) in mine { near(value, try XCTUnwrap(cases.time[key]), key) }
    }

    // MARK: 宠物

    static func cue(_ kind: QZKind) -> QZPetCue {
        switch kind {
        case .choice: QZChoiceBambooPet.cue
        case .image: QZImagePet.cue
        case .spell: QZSpellPet.cue
        case .order: QZOrderPet.cue
        case .match: QZMatchPet.cue
        case .sorting: QZSortingPet.cue
        case .story: QZStoryPet.cue
        }
    }

    func testPetLinesAndWaitsMatchPrototype() throws {
        for (name, want) in cases.cues {
            let kind = try XCTUnwrap(QZKind(rawValue: name)), cue = QuestionShellMotionTests.cue(kind)
            XCTAssertEqual(cue.right, want.ok, name); XCTAssertEqual(cue.rightAfterMiss, want.ok2, name); XCTAssertEqual(cue.wrong, want.bad, name)
            near(cue.waitWrong, want.waitBad, name)
            near(QZShellPet.right(kind, cue, pet: .peng, first: true, replyBottom: nil, layout: .init(), turn: 0).sayAt, want.waitOK, name)
            near(QZShellPet.right(kind, cue, pet: .peng, first: false, replyBottom: nil, layout: .init(), turn: 0).sayAt, want.waitOK2, name)
        }
    }

    func testPetStandsAsideWhenTheReplyIsLong() {
        for want in cases.pet {
            let v = QZShellPet.right(.order, QZOrderPet.cue, pet: .gudu, first: true, replyBottom: want.reply, layout: .init(), turn: 0)
            near(v.spot.scale, want.scale, "\(String(describing: want.reply))"); XCTAssertEqual(v.asideButton, want.aside)
        }
    }

    func testWrongVisit() throws {
        let cue = QZMatchPet.cue, spot = QZPetSpot()
        XCTAssertNil(QZShellPet.wrong(cue, spot: spot, pet: .peng, hearts: 0, misses: 1, canHint: true, turn: 0), "一颗都不剩：恢复球那一场里见")
        XCTAssertEqual(QZShellPet.wrong(cue, spot: spot, pet: .peng, hearts: 1, misses: 1, canHint: true, turn: 0)?.line, QZShellPet.lastHeartLine)
        let again = try XCTUnwrap(QZShellPet.wrong(cue, spot: spot, pet: .peng, hearts: 1, misses: 2, canHint: true, turn: 0))
        XCTAssertTrue(again.offersHint); XCTAssertEqual(again.leaveAt, 7)
        XCTAssertGreaterThanOrEqual(QZShellPet.reading("嗯"), 2.6)
        XCTAssertEqual(QZShellPet.reading(String(repeating: "字", count: 20)), 3.5, accuracy: 1e-9, "长的多停一会儿")
        XCTAssertEqual(QZShellPet.wrong(cue, spot: spot, pet: .peng, hearts: nil, misses: 2, canHint: false, turn: 4)?.line, cue.wrong[1])
        let named = QZPetCue(right: [], rightAfterMiss: [], wrong: ["{pet}在这儿"])
        for pet in Pet.allCases {
            XCTAssertEqual(QZShellPet.wrong(named, spot: spot, pet: pet, hearts: 3, misses: 1, canHint: false, turn: 0)?.line, pet.name + "在这儿")
        }
    }
}
