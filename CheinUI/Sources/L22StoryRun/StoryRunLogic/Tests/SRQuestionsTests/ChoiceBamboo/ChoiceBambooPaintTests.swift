import SRCore
import SRSkins
import XCTest
@testable import SRQuestions

/// 期望值来自原型源码（ChoiceBambooCases，和 node 检查同一份）。
final class ChoiceBambooPaintTests: XCTestCase {
    private struct Cases: Decodable {
        struct Slat: Decodable { var top: Double, extent: Double, lines: [String], sizes: [Double] }
        struct Page: Decodable { var name: String, texts: [String], top: Double, bottom: Double, hints: Int, slats: [Slat], centered: Bool, origin: Double }
        struct Ink: Decodable { var look: Look, bg: String, ink: String, palette: Palette, sheet: [Double], glow: [Double], wire: [Double] }
        struct Glow: Decodable { var width: Int, height: Int, near: [Int], far: [Int] }
        struct Lines: Decodable { var right: [String], again: [String], wrong: [String], waitRight: Double, waitWrong: Double, spot: Spot }
        struct Spot: Decodable { var right: Double, bottom: Double }
        struct Margin: Decodable { var look: Look, margin: Double }
        struct Again: Decodable { var name: String, from: String, to: String, clears: Bool }
        var brush: [String: Double], again: [Again]
        var layouts: [Page], inks: [Ink], glow: Glow, pet: Lines, margins: [Margin]
    }
    private func cases() throws -> Cases { try JSONDecoder().decode(Cases.self, from: Data(ChoiceBambooCases.json.utf8)) }
    private let measure: QZChoiceBambooLayout.Measure = { text, font in text.reduce(0.0) { $0 + ($1.isASCII ? 0.55 : 1.0) * font.size } }
    private func texts(_ q: QZQuestion) -> [String] { if case let .choice(o) = q.body { o.map(\.text) } else { [] } }
    private func layout(_ list: [String], _ context: QZContext) -> QZChoiceBambooLayout { QZChoiceBambooLayout(texts: list, context: context, measure: measure) }
    private func color(_ hex: String) -> RGBA { RGBA(UInt32(hex.dropFirst(), radix: 16) ?? 0) }
    private func same(_ a: RGBA, _ b: [Double], _ what: String) {
        // 原型把颜色收成整数，差不超过一格
        for (x, y) in zip([a.r, a.g, a.b], b) { XCTAssertEqual(x, y, accuracy: 1.01 / 255, what) }
    }

    // MARK: 和原型一样

    func testLayoutMatchesThePrototype() throws {
        // 大字按马善政楷书的字宽（node 从包里那份 ttf 量的），小字估
        let all = try cases(), brush = all.brush
        let ruler: QZChoiceBambooLayout.Measure = { text, font in
            var sum = 0.0
            for c in text {
                let plain: Double = c.isASCII ? 0.55 : 1.0
                sum += (font.big ? (brush[String(c)] ?? plain) : plain) * font.size
            }
            return sum
        }
        XCTAssertGreaterThan(all.layouts.count, 10); XCTAssertLessThan(brush["1"] ?? 9, 0.3, "毛笔体的数字很窄")
        for page in all.layouts {
            let context = QZContext(look: .paper, width: 390, top: page.top, bottom: page.bottom), l = QZChoiceBambooLayout(texts: page.texts, context: context, hintLines: page.hints, measure: ruler)
            XCTAssertEqual(l.centered, page.centered, page.name)
            XCTAssertEqual(l.slats.count, page.slats.count)
            for (a, b) in zip(l.slats, page.slats) {
                XCTAssertEqual(a.top, b.top, accuracy: 0.01, page.name); XCTAssertEqual(a.extent, b.extent, accuracy: 0.01, page.name)
                XCTAssertEqual(a.lines.map(\.text), b.lines, page.name)
                for (x, y) in zip(a.lines, b.sizes) { XCTAssertEqual(x.font.size, y, accuracy: 0.001, page.name) }
            }
            XCTAssertEqual(QZChoiceBambooMap(layout: l, context: context).origin, page.origin, page.name)
        }
    }

    /// 坏掉的几句要不要复原：和小程序 machine.js 跑出来的一样。
    func testBrokenOnesComeBackOnlyWhenItStartsOver() throws {
        let wrong = QZVerdict(.wrong, reply: "不是"), end = QZVerdict(.ended, reply: "不是"), q = QZSamples.short(.choice)
        let phases: [String: [QZSession.Phase]] = ["play": [.playing], "read": [.ended(end)], "enter": [.entering, .playing]]
        for c in try cases().again {
            let to = try XCTUnwrap(phases[c.to], c.name)
            if c.name == "换了一道题" {
                var other = q; other.id = "另一道"
                XCTAssertEqual(QZChoiceAgain.isAnother(q, other), c.clears, c.name)
                var hinted = q; hinted.canHint.toggle(); XCTAssertFalse(QZChoiceAgain.isAnother(q, hinted), "提示用掉了不算换题")
                continue
            }
            let from: QZSession.Phase = c.from == "read" ? .ended(end) : .wrong(wrong)
            for phase in to { XCTAssertEqual(QZChoiceAgain.clears(from: from, to: phase), c.clears, c.name) }
        }
        XCTAssertFalse(QZChoiceAgain.clears(from: nil, to: .entering)); XCTAssertFalse(QZChoiceAgain.clears(from: .ended(end), to: .right(end)))
    }
    func testEndedKeepsTheReplyOnScreen() {
        var r = rig(); r.run(4); r.stack.choose(1); r.run(2); r.stack.receive(QZVerdict(.ended, reply: "他早走了。")); r.run(5)
        XCTAssertEqual(r.stack.stage, .over); XCTAssertEqual(r.frame.spread, 0, "没做对，不灌金"); XCTAssertEqual(r.frame.burst, 0); XCTAssertGreaterThan(r.frame.replyOpacity(1, r.stack), 0.95)
        XCTAssertEqual(QZChoiceBambooVoice.state(1, r.stack, isUnsent: false), "不对，不能再选。他早走了。")
        XCTAssertLessThanOrEqual(r.values[14], 1)
    }

    func testColoursMatchThePrototype() throws {
        for c in try cases().inks {
            var skin = Skin.of(c.look, c.palette)
            skin.ground = color(c.bg); skin.ink = color(c.ink)
            skin.isLight = skin.ground.r * 0.3 + skin.ground.g * 0.59 + skin.ground.b * 0.11 > 0.5
            let ink = QZChoiceBambooInk(skin), what = "\(c.look) \(c.bg)"
            same(ink.sheet, c.sheet, what); same(ink.glow, c.glow, what); same(ink.wire, c.wire, what)
        }
    }

    func testGlowMatchesThePrototype() throws {
        let c = try cases().glow, w = c.width, h = c.height
        var ink = [UInt8](repeating: 0, count: w * h)
        for y in 11..<30 { for x in 21..<44 where (x * 7 + y * 3) % 5 != 0 { ink[y * w + x] = 255 } }
        let g = QZChoiceBambooMap.glows(ink, width: w, height: h)
        XCTAssertEqual(g.near.count, c.near.count)
        for (a, b) in zip(g.near, c.near) { XCTAssertEqual(Double(a), Double(b), accuracy: 1) }
        for (a, b) in zip(g.far, c.far) { XCTAssertEqual(Double(a), Double(b), accuracy: 1) }
    }

    /// 字跟着屏幕的倍数，晕和材料的坐标不跟：三倍屏只是字更细，不变粗也不挪位。
    func testOnlyTheLettersFollowTheScreen() {
        let context = QZContext(look: .paper, width: 393, top: 150, bottom: 800), l = layout(texts(QZSamples.short(.choice)), context)
        let two = QZChoiceBambooMap(layout: l, context: context), three = QZChoiceBambooMap(layout: l, context: context, density: 3)
        XCTAssertEqual(QZChoiceBambooMap(layout: l, context: context, density: 2), two); XCTAssertEqual([two.inkWidth, two.inkHeight], [two.pageWidth, two.pageHeight])
        XCTAssertEqual([three.inkWidth, three.inkHeight], [1179, Int(three.height) * 3]); XCTAssertEqual(three.lines, two.lines)
        XCTAssertEqual([three.pageWidth, three.pageHeight, three.glowWidth, three.glowHeight], [two.pageWidth, two.pageHeight, two.glowWidth, two.glowHeight])
        // 着色器从这两个数看出字是几倍
        XCTAssertEqual(Double(three.glowY - three.inkY - 1) / Double(three.pageHeight), 1.5, accuracy: 1e-9)
        let stack = QZChoiceBambooStack.finished(0, layout: l, look: .paper), frame = QZChoiceBambooFrame(stack: stack)
        let a = frame.values(stack, layout: l, map: two, light: true), b = frame.values(stack, layout: l, map: three, light: true)
        XCTAssertEqual(Array(a[0..<18]), Array(b[0..<18])); XCTAssertEqual(Array(a[22...]), Array(b[22...]))
        func block(_ d: Int) -> [UInt8] { (0..<40 * d * 40 * d).map { i in let x = i % (40 * d) / d, y = i / (40 * d) / d; return (12..<28).contains(x) && (16..<24).contains(y) ? 255 : 0 } }
        let g = QZChoiceBambooMap.glows(block(2), width: 80, height: 80), h = QZChoiceBambooMap.glows(block(3), width: 120, height: 120, density: 3)
        XCTAssertEqual(g.near, h.near); XCTAssertEqual(g.far, h.far)
    }

    func testPetAndMargins() throws {
        let c = try cases()
        XCTAssertEqual(QZChoiceBambooPet.cue, QZPetCue(right: c.pet.right, rightAfterMiss: c.pet.again, wrong: c.pet.wrong, waitRight: c.pet.waitRight, waitWrong: c.pet.waitWrong))
        XCTAssertEqual(QZChoiceBambooPet.spot.right, c.pet.spot.right); XCTAssertEqual(QZChoiceBambooPet.spot.bottom, c.pet.spot.bottom)
        for m in c.margins { XCTAssertEqual(QZChoiceBambooCrop.margin(m.look), m.margin, "\(m.look)") }
    }

    // MARK: 四个宽度

    func testNothingLeavesTheScreenAtEveryWidth() {
        for (q, top) in [(QZSamples.short(.choice), 150.0), (QZSamples.longest(.choice), 220.0)] {
            for width in [375.0, 393, 402, 440] {
                let context = QZContext(look: .paper, width: width, top: top, bottom: 800), l = layout(texts(q), context), map = QZChoiceBambooMap(layout: l, context: context)
                XCTAssertGreaterThanOrEqual(l.slats[0].top - QZChoiceBambooLayout.cap, top + 28 - 0.01)
                XCTAssertLessThanOrEqual(l.slats[l.slats.count - 1].top + l.slats[l.slats.count - 1].extent + QZChoiceBambooLayout.cap, 808.01)
                for s in l.slats { XCTAssertGreaterThanOrEqual(s.extent, 44); XCTAssertLessThanOrEqual(s.height, s.extent + 0.01) }
                for line in map.lines {
                    XCTAssertGreaterThanOrEqual(line.x, 40); XCTAssertLessThanOrEqual(line.x + measure(line.text, line.font), width - 26)
                    XCTAssertGreaterThan(line.baseline, 0); XCTAssertLessThan(line.baseline, map.height)
                }
                // 三块互不压着
                XCTAssertGreaterThan(map.inkY, QZChoiceBambooMap.grain + 2); XCTAssertGreaterThan(map.glowY, map.inkY + map.inkHeight)
                XCTAssertLessThanOrEqual(map.glowWidth * 2, map.imageWidth); XCTAssertEqual(map.glowY + map.glowHeight, map.imageHeight)
            }
        }
    }

    // MARK: 每一帧的数

    private struct Rig {
        var stack: QZChoiceBambooStack, frame: QZChoiceBambooFrame, session: QZSession, unsent = false
        let layout: QZChoiceBambooLayout, map: QZChoiceBambooMap, items: [QZItem]
        var cues: [QZChoiceBambooStack.Cue] = []
        var request: QZSession.Request?

        /// 照界面那样接：到交的时候真的交给 `QZSession`。
        mutating func run(_ seconds: Double) {
            for _ in 0..<Int((seconds * 60).rounded()) {
                stack.step(1.0 / 60)
                frame.follow(stack, dt: 1.0 / 60, isUnsent: unsent)
                for cue in stack.takeCues() {
                    cues.append(cue)
                    if case let .submit(i) = cue { request = session.submit(.pick(index: i, optionID: items[i].id), now: 0) }
                }
            }
        }
        var values: [Float] { frame.values(stack, layout: layout, map: map, light: true) }
    }
    private func rig(_ look: Look = .paper, reduced: Bool = false, _ question: QZQuestion = QZSamples.short(.choice)) -> Rig {
        let context = QZContext(look: look, reduced: reduced), l = layout(texts(question), context)
        let stack = QZChoiceBambooStack(layout: l, look: look, reduced: reduced)
        var session = QZSession(question: question)
        session.entered()
        var items: [QZItem] = []
        if case let .choice(all) = question.body { items = all }
        return Rig(stack: stack, frame: QZChoiceBambooFrame(stack: stack), session: session, layout: l, map: QZChoiceBambooMap(layout: l, context: context), items: items)
    }

    func testValuesDescribeAnOpenStack() {
        var r = rig(); r.run(3.9)
        let u = r.values, first = r.stack.slats[0]
        XCTAssertEqual(u.count, QZChoiceBambooFrame.count)
        XCTAssertEqual(Double(u[24]), (first.home - r.map.origin) * 2, accuracy: 0.01)
        XCTAssertEqual(Double(u[27]), first.extent * 2, accuracy: 0.01)
        XCTAssertEqual(u[24 + 3 * 4 + 1], u[24], "上面那层废的紧贴第一句"); XCTAssertEqual(u[56 + 3 * 4], 2); XCTAssertEqual(u[56 + 4 * 4], 2)
        XCTAssertEqual(u[9], 1); XCTAssertEqual(u[12], 0); XCTAssertEqual(u[13], 0, accuracy: 0.001)
    }
    func testEverySizeAndLookGivesFiniteNumbers() {
        for look in Look.allCases {
            for count in 2...6 {
                let q = QZQuestion(id: "q", title: "", body: .choice((0..<count).map { QZItem(id: "o\($0)", text: "第\($0)句") }))
                var r = rig(look, reduced: false, q); r.frame.ripple(x: 100, y: 300, strength: 1)
                r.run(0.3); XCTAssertTrue(r.values.allSatisfy(\.isFinite))
                r.run(3); r.stack.choose(count - 1); r.run(2)
                XCTAssertTrue(r.values.allSatisfy(\.isFinite)); XCTAssertNotNil(r.request, "\(look) \(count)")
            }
        }
    }

    // MARK: 选、撤、交、等、对、错、再来、没送到重交

    func testNothingTellsRightFromWrongBeforeTheServerDoes() {
        // 每一句压住以后给着色器的数，除了位置都一样：谁对谁错画面上看不出来
        var seen: [[Float]] = []
        for i in 0..<3 {
            var r = rig(); r.run(4); r.stack.choose(i); r.run(6)
            XCTAssertEqual(r.stack.stage, .hold); XCTAssertEqual(r.frame.spread, 0); XCTAssertEqual(r.frame.burst, 0)
            seen.append(Array(r.values[(56 + i * 4)..<(59 + i * 4)]))
        }
        XCTAssertEqual(seen[0], seen[1]); XCTAssertEqual(seen[1], seen[2])
    }
    func testWaitingBreathesAndUnsentHoldsStill() {
        var r = rig(); r.run(4); r.stack.choose(1); r.run(2)
        var low = 9.0, high = 0.0
        for _ in 0..<180 { r.run(1.0 / 60); low = min(low, r.frame.pulse); high = max(high, r.frame.pulse) }
        XCTAssertLessThan(low, 0.2); XCTAssertGreaterThan(high, 0.8)
        // 压得更重的时候层与层还是挨着的
        while r.frame.pulse < 0.5 { r.run(1.0 / 60) }
        let u = r.values
        for i in 0..<2 { XCTAssertEqual(u[24 + i * 4 + 1], u[24 + (i + 1) * 4], accuracy: 0.01) }
        XCTAssertEqual(u[24 + 3 * 4 + 1], u[24], accuracy: 0.01); XCTAssertEqual(u[24 + 4 * 4], u[24 + 2 * 4 + 1], accuracy: 0.01)
        XCTAssertEqual(r.session.phase, .sending)
        r.session.offline(r.request!.id); r.unsent = true; r.stack.setUnsent(true); r.run(2)
        XCTAssertEqual(r.frame.pulse, 0, accuracy: 0.01); XCTAssertEqual(r.stack.chosen, 1, "摆好的原样留着")
        XCTAssertEqual(r.session.resend()?.payload, .pick(index: 1, optionID: "o2")); r.unsent = false; r.stack.setUnsent(false)
        XCTAssertTrue(r.session.receive(QZVerdict(.right), for: r.request!.id, now: 1)); r.stack.receive(QZVerdict(.right)); r.run(3)
        XCTAssertEqual(r.stack.stage, .done); XCTAssertEqual(r.frame.spread, 1); XCTAssertEqual(r.cues.filter { $0 == .settled }.count, 1)
    }
    func testWrongThenAnotherTry() {
        var r = rig(); r.run(4); r.stack.choose(0); r.run(2)
        let v = QZVerdict(.wrong, reply: "他那晚没上楼")
        XCTAssertTrue(r.session.receive(v, for: r.request!.id, now: 0)); r.stack.receive(v)
        r.run(0.3); XCTAssertGreaterThan(r.frame.burst, 0.9); r.run(5)
        XCTAssertEqual(r.frame.burst, 0); XCTAssertEqual(r.frame.replyOpacity(0, r.stack), 1, accuracy: 0.01); XCTAssertEqual(r.frame.replyOpacity(1, r.stack), 0)
        XCTAssertEqual(QZChoiceBambooVoice.state(0, r.stack, isUnsent: false), "不对，不能再选。他那晚没上楼")
        r.session.touched(); r.request = nil; r.stack.choose(2); r.run(2)
        XCTAssertEqual(r.request?.payload, .pick(index: 2, optionID: "o3"))
        XCTAssertEqual(QZChoiceBambooVoice.state(2, r.stack, isUnsent: false), "选了这句，等结果"); XCTAssertEqual(QZChoiceBambooVoice.state(2, r.stack, isUnsent: true), "没送到，还压着")
        XCTAssertEqual(r.frame.replyOpacity(0, r.stack), 0, accuracy: 0.01, "压扁了就不写")
    }
    func testABrokenOneStaysBrokenAfterTheScreenChanges() {
        for look in Look.allCases {
            var s = rig(look).stack
            s.restore(broken: [(index: 1, reply: "不是"), (index: 0, reply: "")])
            XCTAssertEqual(s.stage, .free, "\(look)"); XCTAssertEqual(s.slats.map(\.isBroken), [true, true, false]); XCTAssertEqual(s.slats[1].reply, "不是")
            XCTAssertNil(s.chosen); XCTAssertTrue(s.takeCues().isEmpty)
        }
    }
    func testReducedMotionShowsTheResultAtOnce() {
        var r = rig(reduced: true); XCTAssertEqual(r.frame.shown, 1)
        r.stack.choose(1); r.run(2); XCTAssertEqual(r.frame.pulse, 0.5, "等结果：压深一点，不起伏"); XCTAssertEqual(r.values[8], 0)
        r.stack.receive(QZVerdict(.right)); r.run(1); XCTAssertEqual(r.frame.spread, 1)
    }
    func testKeepsakeIsTheFinishedStack() {
        for look in Look.allCases {
            let r = rig(look), s = QZChoiceBambooStack.finished(1, layout: r.layout, look: look)
            XCTAssertEqual(s.stage, .done); XCTAssertEqual(s.chosen, 1); XCTAssertEqual(s.slats[1].win, 1)
            var live = rig(look); live.run(4); live.stack.choose(1); live.run(2); live.stack.receive(QZVerdict(.right)); live.run(3)
            XCTAssertEqual(live.stack.top, s.top, accuracy: 0.01, "飞回去的那张从原地接过来，不跳"); XCTAssertEqual(live.stack.bottom, s.bottom, accuracy: 0.01)
        }
    }
}
