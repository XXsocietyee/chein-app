import SRCore
import XCTest
@testable import SRQuestions

final class ChoiceBambooTests: XCTestCase {
    /// 估字宽：汉字一个字号，半角半个。
    private let measure: QZChoiceBambooLayout.Measure = { text, font in
        text.reduce(0) { $0 + ($1.isASCII ? 0.55 : 1) * font.size }
    }
    private func layout(_ texts: [String], _ context: QZContext = QZContext(look: .paper)) -> QZChoiceBambooLayout {
        QZChoiceBambooLayout(texts: texts, context: context, measure: measure)
    }
    private func texts(_ q: QZQuestion) -> [String] { if case let .choice(o) = q.body { o.map(\.text) } else { [] } }
    private func stack(_ look: Look = .paper, reduced: Bool = false, _ list: [String]? = nil) -> QZChoiceBambooStack {
        QZChoiceBambooStack(layout: layout(list ?? texts(QZSamples.short(.choice)), QZContext(look: look)), look: look, reduced: reduced)
    }
    @discardableResult private func run(_ s: inout QZChoiceBambooStack, _ seconds: Double, until stop: (QZChoiceBambooStack) -> Bool = { _ in false }) -> [QZChoiceBambooStack.Cue] {
        var cues: [QZChoiceBambooStack.Cue] = []
        for _ in 0..<Int(seconds * 60) { s.step(1 / 60); cues += s.takeCues(); if stop(s) { break } }
        return cues
    }
    /// 推一头：从缝外面按下，慢慢走 distance，松手。
    private func push(_ s: inout QZChoiceBambooStack, upper: Bool, _ distance: Double, release: Bool = true, id: Int = 1) {
        let y = upper ? s.jaws.upper - 6 : s.jaws.lower + 6, sign = upper ? 1.0 : -1.0
        s.down(id, y: y)
        for i in 1...20 { s.move(id, y: y + sign * distance * Double(i) / 20) }
        if release { s.up(id) }
    }
    private func ready(_ look: Look = .paper) -> QZChoiceBambooStack { var s = stack(look); run(&s, 6, until: { $0.stage == .free }); return s }

    // MARK: 排字

    func testEverySlatStaysInsideTheRoom() {
        for q in [QZSamples.short(.choice), QZSamples.longest(.choice)] {
            for width in [375.0, 390, 430] {
                for bottom in [600.0, 700, 800] {
                    let c = QZContext(look: .paper, width: width, top: 150, bottom: bottom), l = layout(texts(q), c)
                    XCTAssertGreaterThanOrEqual(l.slats[0].top, c.top + 28 + QZChoiceBambooLayout.cap - 0.01, "从题面底下 28 点起")
                    XCTAssertLessThanOrEqual(l.slats.last!.top + l.slats.last!.extent, bottom + 8 - QZChoiceBambooLayout.cap + 0.01, "到屏底上 36 点止")
                    for (a, b) in zip(l.slats, l.slats.dropFirst()) { XCTAssertEqual(a.top + a.extent, b.top, accuracy: 0.001) }
                    for s in l.slats { XCTAssertLessThanOrEqual(s.width, width - 92 + 20) }
                }
            }
        }
    }
    func testNoCharacterIsLost() {
        for q in [QZSamples.short(.choice), QZSamples.longest(.choice)] {
            let l = layout(texts(q)); XCTAssertEqual(l.slats.map { $0.lines.map(\.text).joined() }, texts(q))
        }
    }
    func testLongestTextFitsItsOwnSlat() {
        for bottom in [700.0, 800] {
            for s in layout(texts(QZSamples.longest(.choice)), QZContext(look: .paper, bottom: bottom)).slats { XCTAssertLessThanOrEqual(s.height, s.extent) }
        }
    }
    func testShortTextIsBigAndCentred() {
        let l = layout(["左", "右"]); XCTAssertTrue(l.centered); XCTAssertEqual(l.slats[0].lines[0].font, .init(size: 50, big: true))
    }
    func testLineBreaking() {
        func w(_ s: String) -> Double { Double(s.count) }
        XCTAssertEqual(QZText.wrap("一二三四，五六", 4, w), ["一二三四，", "五六"], "逗号不能在行首")
        XCTAssertEqual(QZText.wrap("一二三「四五", 4, w), ["一二三", "「四五"], "左引号不能在行尾")
        XCTAssertEqual(QZText.tokens("在12:30——走"), ["在", "12:30", "——", "走"])
        XCTAssertEqual(QZChoiceBambooLayout.split("守门人（老周）").1, "（老周）")
        XCTAssertEqual(QZChoiceBambooLayout.split("守门人——那位").0, "守门人")
        XCTAssertEqual(QZChoiceBambooLayout.split("守门人").1, "")
    }

    func testHintsPushTheStackDown() {
        XCTAssertEqual((0...3).map { QZChoiceBambooLayout.gap(hintLines: $0) }, [28, 44, 66, 88])
        XCTAssertEqual(QZChoiceBambooLayout.hintLines("看看灯下面。", width: 390, measure: measure), 1)
        XCTAssertEqual(QZChoiceBambooLayout.hintLines(String(repeating: "看看灯下面", count: 6), width: 390, measure: measure), 2)
        for (width, y0, bottom) in [(375.0, 262.0, 768.0), (393, 271, 808), (402, 274, 830), (440, 274, 912)] {
            for lines in 0...2 {
                let l = QZChoiceBambooLayout(texts: texts(QZSamples.longest(.choice)), context: QZContext(look: .paper, width: width, top: y0, bottom: bottom), hintLines: lines, measure: measure), first = l.slats[0]
                XCTAssertGreaterThanOrEqual(first.top - QZChoiceBambooLayout.cap, y0 + QZChoiceBambooLayout.gap(hintLines: lines) - 0.01)
                if lines > 0 { XCTAssertGreaterThanOrEqual(first.top + (first.extent - first.height) / 2, y0 + 10 + 20 * Double(lines), "提示不压第一句") }
                for s in l.slats { XCTAssertLessThanOrEqual(s.height, s.extent + 0.01); XCTAssertGreaterThanOrEqual(s.extent, 44) }
            }
        }
    }

    // MARK: 压

    func testIntroOpensThenDemonstrates() {
        var s = stack(); XCTAssertEqual(s.stage, .intro)
        run(&s, 6, until: { $0.stage == .free }); XCTAssertEqual(s.stage, .free)
        var moved = false; run(&s, 1.5) { moved = moved || $0.slats[0].squash > 0.05; return false }
        XCTAssertTrue(moved, "开场要自己让一下，示范怎么玩"); XCTAssertNil(s.chosen)
    }
    func testDemonstratesAgainAfterFiveIdleSeconds() {
        var s = ready(); run(&s, 2)
        var moved = false; run(&s, 2.5) { moved = moved || $0.slats[0].squash > 0.05; return false }; XCTAssertFalse(moved)
        run(&s, 4) { moved = moved || $0.slats[0].squash > 0.05; return false }; XCTAssertTrue(moved)
    }
    func testPushingLeavesOneAndSubmitsItOnce() {
        for look in Look.allCases {
            var s = ready(look)
            push(&s, upper: true, s.slats[0].extent + s.slats[1].extent)
            let cues = run(&s, 3); XCTAssertEqual(s.chosen, 2, "\(look)"); XCTAssertEqual(s.stage, .hold)
            XCTAssertEqual(cues.filter { $0 == .submit(2) }.count, 1)
            XCTAssertEqual(s.standing, 2)
        }
    }
    func testTwoHandsPinchTheMiddle() {
        var s = ready()
        push(&s, upper: true, s.slats[0].extent, release: false, id: 1); push(&s, upper: false, s.slats[2].extent, release: false, id: 2)
        s.up(1); XCTAssertNil(s.chosen, "还有一只手没放开，不算选"); s.up(2)
        run(&s, 2); XCTAssertEqual(s.chosen, 1)
    }
    func testAHalfPushSpringsBackAndACancelledTouchNeverChooses() {
        var s = ready(); push(&s, upper: true, 30); run(&s, 2); XCTAssertEqual(s.slats[0].squash, 0, accuracy: 0.01); XCTAssertNil(s.chosen)
        push(&s, upper: true, 400, release: false); s.up(1, cancelled: true); run(&s, 2)
        XCTAssertNil(s.chosen); XCTAssertEqual(s.slats[0].squash, 0, accuracy: 0.01)
    }
    func testTapOnlyLeans() { var s = ready(); s.down(1, y: s.slats[1].top + 10); s.up(1); let c = run(&s, 2); XCTAssertNil(s.chosen); XCTAssertFalse(c.contains(.submit(1))) }
    /// 点了一句、不知道要把别的压掉：两秒没动示范一次，压的是它上下的；一共最多两次，手一碰就收。四种宽都一样。
    func testATapThenTwoStillSecondsShowsHowToPressTheOthers() {
        for width in [320.0, 375, 390, 430] {
            for look in Look.allCases {
                var s = QZChoiceBambooStack(layout: layout(texts(QZSamples.short(.choice)), QZContext(look: look, width: width)), look: look, reduced: false)
                s.isDice = true
                run(&s, 6, until: { $0.stage == .free }); run(&s, 1.5)   // 开场那一次演完
                s.down(1, y: s.slats[0].top + 10); s.up(1); run(&s, 1.6)
                XCTAssertEqual(s.slats[2].squash, 0, accuracy: 0.01, "\(look) \(width) 还没到两秒")
                var top = 0.0, low = 0.0; run(&s, 1.2) { top = max(top, $0.slats[0].squash); low = max(low, $0.slats[2].squash); return false }
                XCTAssertGreaterThan(low, 0.05, "\(look) \(width) 该示范了"); XCTAssertEqual(top, 0, accuracy: 0.01, "点的那句不压")
                XCTAssertNil(s.chosen)
                s.down(1, y: s.slats[0].top + 10); s.up(1); run(&s, 1.2)
                low = 0; run(&s, 8) { low = max(low, $0.slats[2].squash); return false }
                XCTAssertEqual(low, 0, accuracy: 0.01, "开场一次、点了以后一次，不再有第三次")
            }
        }
    }
    func testTheDemonstrationAfterATapStopsAsSoonAsAHandComesDown() {
        var s = ready(); s.isDice = true; run(&s, 1.5); s.down(1, y: s.slats[0].top + 10); s.up(1); run(&s, 2.25)
        XCTAssertGreaterThan(s.below.nudge, 0); s.down(1, y: s.slats[1].top + 10); XCTAssertEqual(s.below.nudge, 0)
        run(&s, 4); XCTAssertEqual(s.slats[2].squash, 0, accuracy: 0.01, "手还按着，不示范")
    }
    /// 没开掷骰的主题用的是同一套题，照旧：点一下只靠一靠，之后不再示范。
    func testWithoutDiceATapStillOnlyLeans() {
        XCTAssertFalse(QZContext(look: .paper).isDice)
        for look in Look.allCases {
            var s = ready(look); run(&s, 1.5); s.down(1, y: s.slats[0].top + 10); s.up(1); run(&s, 1)
            var low = 0.0; run(&s, 10) { low = max(low, $0.slats[2].squash); return false }; XCTAssertEqual(low, 0, accuracy: 0.01, "\(look)")
        }
    }
    func testCannotCrushEverything() {
        var s = ready(); push(&s, upper: true, 2000, release: false)
        XCTAssertEqual(s.above.target, 2); XCTAssertGreaterThan(s.count(true, 5000), 1)
    }

    // MARK: 揭晓只听服务器

    private func held(_ index: Int = 0, _ look: Look = .paper) -> QZChoiceBambooStack { var s = ready(look); s.choose(index); run(&s, 2); return s }

    func testHoldsUntilTheServerAnswers() { var s = held(); run(&s, 20); XCTAssertEqual(s.stage, .hold); XCTAssertEqual(s.slats[0].win, 0); XCTAssertEqual(s.slats[0].fail, 0) }
    func testAnEarlyAnswerWaitsForTheWeightToLand() {
        var s = ready(); s.choose(0); s.receive(QZVerdict(.right)); XCTAssertEqual(s.stage, .fall)
        let c = run(&s, 6); XCTAssertEqual(s.stage, .done); XCTAssertEqual(c.filter { $0 == .settled }.count, 1)
    }
    func testRightStandsAndStops() {
        for look in Look.allCases {
            var s = held(1, look); s.receive(QZVerdict(.right)); let c = run(&s, 3)
            XCTAssertEqual(s.stage, .done); XCTAssertEqual(s.slats[1].win, 1); XCTAssertTrue(c.contains(.won)); XCTAssertFalse(s.step(1 / 60))
        }
    }
    func testWrongCrushesShowsTheServerReplyAndReopens() {
        var s = held(0); s.receive(QZVerdict(.wrong, reply: "他那晚没上楼")); run(&s, 4)
        XCTAssertEqual(s.stage, .free); XCTAssertTrue(s.slats[0].isBroken); XCTAssertEqual(s.slats[0].reply, "他那晚没上楼"); XCTAssertNil(s.chosen)
        XCTAssertEqual(s.slats[1].squash, 0, accuracy: 0.01)
        s.choose(0); run(&s, 1); XCTAssertNil(s.chosen, "坏过的不能再选")
        push(&s, upper: false, 2000); run(&s, 2); XCTAssertNil(s.chosen, "压到只剩坏的那句就弹开"); XCTAssertEqual(s.stage, .free)
        s.choose(1); run(&s, 2); XCTAssertEqual(s.chosen, 1)
    }
    /// 次数用完、没做对：照答错塌下去，坏在原地写着回应，停住，报一次收尾。
    func testEndedBreaksThenStops() {
        for look in Look.allCases {
            for reduced in [false, true] {
                var s = stack(look, reduced: reduced); run(&s, 6, until: { $0.stage == .free }); s.choose(1); run(&s, 2)
                s.receive(QZVerdict(.ended, reply: "他早走了。")); let c = run(&s, 5)
                XCTAssertEqual(s.stage, .over, "\(look) \(reduced)"); XCTAssertTrue(s.isStopped); XCTAssertFalse(s.step(1 / 60))
                XCTAssertTrue(s.slats[1].isBroken); XCTAssertEqual(s.slats[1].reply, "他早走了。"); XCTAssertEqual(s.slats[1].win, 0); XCTAssertEqual(s.slats[0].squash, 0, accuracy: 0.01)
                XCTAssertEqual(c.filter { $0 == .crushed }.count, 1); XCTAssertEqual(c.filter { $0 == .settled }.count, 1); XCTAssertFalse(c.contains(.won))
                s.choose(0); XCTAssertNil(s.chosen, "结束了，不能再选")
            }
        }
    }
    func testRefusedOpensWithoutBreaking() { var s = held(0); s.release(); run(&s, 2); XCTAssertEqual(s.stage, .free); XCTAssertFalse(s.slats[0].isBroken); XCTAssertEqual(s.slats[0].squash, 0, accuracy: 0.01) }
    func testUnsentStaysPressedAndStillAcceptsTheLateAnswer() { var s = held(0); s.setUnsent(true); run(&s, 3); XCTAssertEqual(s.stage, .hold); s.receive(QZVerdict(.right)); run(&s, 3); XCTAssertEqual(s.stage, .done) }
    func testReducedMotionHasNoIntroNoDemoNoTremble() {
        var s = stack(reduced: true); XCTAssertEqual(s.stage, .free); run(&s, 12); XCTAssertEqual(s.slats[0].squash, 0)
        s.choose(2); run(&s, 1); let a = s.slats[2].height; run(&s, 0.5); XCTAssertEqual(s.slats[2].height, a, accuracy: 0.0001)
        s.receive(QZVerdict(.right)); run(&s, 1); XCTAssertEqual(s.stage, .done)
    }
    func testSlatsNeverOverlapWhileMoving() {
        for look in Look.allCases {
            var s = ready(look); s.choose(1)
            run(&s, 3) { t in for (a, b) in zip(t.slats, t.slats.dropFirst()) { XCTAssertEqual(a.top + a.height, b.top, accuracy: 0.001) }; return false }
        }
    }
}
