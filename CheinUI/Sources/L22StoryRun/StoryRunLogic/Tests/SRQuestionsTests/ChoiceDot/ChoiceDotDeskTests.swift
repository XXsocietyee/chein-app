import SRCore
import SRSkins
import XCTest
@testable import SRQuestions

/// 画面和外壳之间的接线。用真的 `QZSession` 走完，每份 payload 都要收得下。
final class ChoiceDotDeskTests: XCTestCase {
    /// 假外壳：事件怎么处理照 `QZShell`，只留和题有关的。
    private struct Host {
        var session: QZSession, desk: QZChoiceDotDesk, context: QZContext, events: [QZEvent] = [], accepts = true, sent: [QZSession.Request] = []

        init(_ look: Look = .stardust, long: Bool = false, reduced: Bool = false) {
            let q = long ? QZSamples.longest(.choice) : QZSamples.short(.choice)
            context = QZContext(look: look, reduced: reduced, top: 122, bottom: 804)
            session = QZSession(question: q); session.entered()
            desk = QZChoiceDotDesk(options: ChoiceDotDeskTests.options(q), layout: ChoiceDotDeskTests.layout(q, context), context: context)
            sync()
        }
        mutating func take(_ list: [QZEvent]) {
            for event in list {
                events.append(event)
                switch event {
                case .touched: session.touched(); sync()
                case let .submit(payload):
                    if accepts, let r = session.submit(payload, now: 0) { sent.append(r); sync() } else { context.refusals += 1; sync() }
                default: break
                }
            }
        }
        mutating func sync() { take(desk.sync(phase: session.phase, refusals: context.refusals)) }
        mutating func run(_ seconds: Double) { for _ in 0..<Int(seconds * 60) { take(desk.tick(1.0 / 60)) } }
        mutating func answer(_ v: QZVerdict) { guard let id = session.pending?.id else { return XCTFail("没有在等的") }; XCTAssertTrue(session.receive(v, for: id, now: 0)); sync() }
        /// 手把第 i 个圆绕到最底下，松手。
        mutating func spin(_ i: Int, share: Double = 1.02, cancelled: Bool = false) {
            let ring = desk.ring, o = ring.place(i), cx = desk.layout.width / 2, a0 = atan2(o.y - ring.ring.centerY, o.x - cx), go = ring.need(i) * share
            take(desk.down(x: o.x, y: o.y, phase: session.phase))
            for k in 1...30 { let a = a0 + go * Double(k) / 30; take(desk.move(x: cx + cos(a) * ring.ring.reach, y: ring.ring.centerY + sin(a) * ring.ring.reach)); run(1.0 / 60) }
            take(desk.up(cancelled: cancelled))
        }
        func count(_ event: QZEvent) -> Int { events.filter { $0 == event }.count }
    }
    private static func options(_ q: QZQuestion) -> [QZItem] { if case let .choice(items) = q.body { return items }; return [] }
    private static func layout(_ q: QZQuestion, _ c: QZContext) -> QZChoiceDotLayout {
        QZChoiceDotLayout(title: q.title, options: options(q).map(\.text), context: c, measure: { text, size in text.reduce(0.0) { $0 + ($1.isASCII ? 0.55 : 1.0) * size } })
    }
    private let looks: [Look] = [.stardust, .survival]

    func testSpinSubmitsOnceAndTheSessionTakesIt() {
        for look in looks { for i in 0..<3 {
            var h = Host(look); h.run(2.2); h.spin(i)
            XCTAssertEqual(h.sent.map(\.payload), [.pick(index: i, optionID: "o\(i + 1)")]); XCTAssertEqual(h.session.phase, .sending)
            XCTAssertEqual(h.count(.dragging(true)), 1); XCTAssertEqual(h.count(.dragging(false)), 1); XCTAssertEqual(h.count(.touched), 0)
            h.run(6); XCTAssertEqual(h.desk.pending, i); XCTAssertEqual(h.sent.count, 1, "等多久都只交一次"); h.spin(0); XCTAssertEqual(h.sent.count, 1, "等的时候不能再选")
        } }
    }
    func testLettingGoEarlyDoesNothing() {
        var h = Host(); h.run(2.2); h.spin(1, share: 0.6); h.run(1); h.spin(1, cancelled: true); h.run(1)
        XCTAssertTrue(h.sent.isEmpty); XCTAssertNil(h.desk.pending); XCTAssertEqual(h.count(.dragging(false)), 2); XCTAssertEqual(h.session.phase, .playing)
    }
    func testRightPlaysOutAndSettlesOnce() {
        for look in looks { for reduced in [false, true] {
            var h = Host(look, reduced: reduced); h.run(2.2); h.take(h.desk.choose(2, phase: h.session.phase)); h.run(1); h.answer(QZVerdict(.right)); h.run(6)
            XCTAssertEqual(h.count(.settled), 1); XCTAssertEqual(h.count(.feel(.right)), 1); XCTAssertEqual(h.count(.feel(.wrong)), 0); XCTAssertNotNil(h.desk.poster); XCTAssertNotNil(h.desk.seal); XCTAssertTrue(h.desk.misses.isEmpty)
        } }
    }
    /// 次数用完、没做对：照答错瘪下去，停住，报一次收尾；不胀破。
    func testEndedDeflatesThenStops() {
        for look in looks { for reduced in [false, true] { for reply in ["他早走了。", ""] {
            var h = Host(look, reduced: reduced); h.run(2.2); h.take(h.desk.choose(2, phase: h.session.phase)); h.run(1); h.answer(QZVerdict(.ended, reply: reply)); h.run(6)
            XCTAssertEqual(h.count(.settled), 1); XCTAssertEqual(h.count(.feel(.wrong)), 1); XCTAssertEqual(h.count(.feel(.right)), 0); XCTAssertEqual(h.desk.ring.stage, .over); XCTAssertTrue(h.desk.isStopped); XCTAssertFalse(h.desk.isOver, "不是海报、不是成品")
            XCTAssertEqual(h.desk.misses, [.init(index: 2, reply: reply.isEmpty ? QZChoiceDotDesk.plainReply : reply)]); XCTAssertEqual(h.desk.ring.headTilt, 0); XCTAssertTrue(h.desk.choose(0, phase: h.session.phase).isEmpty)
        } } }
    }
    /// 答错以后接着做，坏掉的留着；结束以后「重新来过」，全部复原、从开场再来。
    func testStartingOverBringsEveryCircleBack() {
        for look in looks {
            var h = Host(look); h.run(2.2); h.spin(0); h.answer(QZVerdict(.wrong, reply: "不是。")); h.run(3); h.take(h.desk.sync(phase: .playing, refusals: 0)); XCTAssertEqual(h.desk.ring.alive, [1, 2])
            h.spin(1); h.answer(QZVerdict(.ended, reply: "不是。")); h.run(5); XCTAssertEqual(h.desk.misses.count, 2)
            let events = h.desk.sync(phase: .entering, refusals: 0); XCTAssertTrue(events.isEmpty); XCTAssertEqual(h.desk.ring.alive, [0, 1, 2]); XCTAssertTrue(h.desk.misses.isEmpty); XCTAssertEqual(h.desk.ring.stage, .enter); XCTAssertNil(h.desk.ring.head.note)
            for _ in 0..<150 { _ = h.desk.tick(1.0 / 60) }; _ = h.desk.sync(phase: .playing, refusals: 0); XCTAssertEqual(h.desk.ring.stage, .play); XCTAssertFalse(h.desk.choose(0, phase: .playing).isEmpty)
        }
    }
    func testWrongStaysBrokenAndCanGoAgain() {
        for look in looks { for reduced in [false, true] {
            var h = Host(look, reduced: reduced); h.run(2.2); h.spin(0); h.answer(QZVerdict(.wrong, reply: "他那天不在。")); h.run(3)
            XCTAssertEqual(h.desk.misses, [.init(index: 0, reply: "他那天不在。")]); XCTAssertEqual(h.count(.feel(.wrong)), 1); XCTAssertEqual(h.count(.touched), 0); XCTAssertNotNil(h.desk.labels[0], "坏掉的那个还要画字")
            XCTAssertTrue(h.desk.choose(0, phase: h.session.phase).isEmpty, "错过的不能再选")
            h.spin(1); XCTAssertEqual(h.count(.touched), 1); XCTAssertEqual(h.sent.last?.payload, .pick(index: 1, optionID: "o2")); h.answer(QZVerdict(.right)); h.run(6); XCTAssertEqual(h.count(.settled), 1)
        } }
    }
    func testWrongTwiceWithTheSameReply() {
        var h = Host(long: true); h.run(2.2); let same = QZVerdict(.wrong, reply: "不是。")
        for i in [3, 0] { h.take(h.desk.choose(i, phase: h.session.phase)); h.answer(same); h.run(3) }
        XCTAssertEqual(h.desk.misses.map(\.index), [3, 0]); XCTAssertEqual(h.desk.ring.alive, [1, 2, 4, 5])
    }
    func testNoReplyStillHasSomewhereToLand() {
        var h = Host(); h.run(2.2); h.spin(0); h.answer(QZVerdict(.wrong)); h.run(3)
        XCTAssertEqual(h.desk.misses.first?.reply, QZChoiceDotDesk.plainReply); XCTAssertGreaterThan(h.desk.ring.head.dot?.r ?? 0, 0)
    }
    func testTheBrokenCircleDoesNotJump() {
        var h = Host(); h.run(2.2); h.spin(1); h.run(3); h.answer(QZVerdict(.wrong, reply: "不是这个。")); var last = h.desk.spot(1), most = 0.0
        for _ in 0..<90 { h.run(1.0 / 60); let o = h.desk.spot(1); if h.desk.ring.stageTime < 0.4 { most = max(most, hypot(o.x - last.x, o.y - last.y)) }; last = o }
        XCTAssertLessThan(most, 16, "瘪下去的头几帧不跳")
    }
    func testUnsentKeepsTheChoiceAndResendsTheSameOne() {
        var h = Host(.survival); h.run(2.2); h.spin(2); let first = h.sent[0]; h.session.offline(first.id); h.sync(); h.run(4)
        XCTAssertTrue(h.desk.isUnsent); XCTAssertEqual(h.desk.pending, 2); XCTAssertTrue(h.desk.isQuiet); XCTAssertEqual(h.desk.ring.circles[2].swell, 1, accuracy: 0.05)
        XCTAssertEqual(h.session.resend(), first); h.sync(); XCTAssertFalse(h.desk.isUnsent); h.answer(QZVerdict(.right)); h.run(6); XCTAssertEqual(h.count(.settled), 1)
    }
    func testRefusedLetsGoWithoutAMiss() {
        var h = Host(); h.run(2.2); h.spin(0); h.session.refused(h.sent[0].id); h.sync(); h.run(1); XCTAssertNil(h.desk.pending); XCTAssertEqual(h.desk.ring.stage, .play); XCTAssertTrue(h.desk.misses.isEmpty)
        h.accepts = false; h.spin(1); h.run(1); XCTAssertNil(h.desk.pending, "外壳当场不收"); h.accepts = true; h.spin(1); XCTAssertEqual(h.sent.count, 2)
    }
    func testIgnoredSubmitDoesNotHang() {
        var h = Host(); h.run(2.2); _ = h.desk.choose(0, phase: .playing); for _ in 0..<90 { _ = h.desk.tick(1.0 / 60) }; XCTAssertNil(h.desk.pending); XCTAssertEqual(h.desk.ring.stage, .play)
    }
    func testRefitKeepsBrokenOnes() {
        for reduced in [false, true] {
            var h = Host(long: true, reduced: reduced); h.run(2.2); h.spin(4); XCTAssertFalse(h.desk.isCalm); h.answer(QZVerdict(.wrong, reply: "不在这。")); h.run(3); XCTAssertTrue(h.desk.isCalm)
            var c = h.context; c.width = 440; c.top = 180; let q = h.session.question; h.desk.refit(Self.layout(q, c), context: c)
            XCTAssertEqual(h.desk.ring.alive, [0, 1, 2, 3, 5]); XCTAssertEqual(h.desk.layout.width, 440); XCTAssertEqual(h.desk.ring.stage, .play); XCTAssertEqual(h.desk.ring.head.note?.lines.joined(), "不在这"); XCTAssertTrue(h.desk.tick(0.016).isEmpty, "重排不能报出震动或再交一次"); XCTAssertEqual(h.desk.misses.count, 1)
        }
        var h = Host(); h.run(1); var c = h.context; c.top = 150; h.desk.refit(Self.layout(h.session.question, c), context: c); XCTAssertEqual(h.desk.ring.stage, .enter); XCTAssertEqual(h.desk.ring.time, 1, accuracy: 0.05, "进场接着走")
    }
    func testHintWaitsForTheEntrance() {
        var h = Host(); h.desk.say("看看灯下面"); h.run(1); XCTAssertNil(h.desk.ring.head.note); h.run(1.5); XCTAssertEqual(h.desk.ring.head.note?.lines.joined(), "看看灯下面"); h.desk.say(""); h.run(0.1); XCTAssertNotNil(h.desk.ring.head.note, "收回提示时上一句留着")
    }
    func testVoicesCanFinishTheQuestion() {
        var h = Host(long: true); h.run(2.2); let items = Self.options(h.session.question)
        func voices(_ h: Host) -> [QZChoiceDotVoice] { QZChoiceDotVoice.all(h.desk, options: items, phase: h.session.phase) }
        XCTAssertEqual(voices(h).count, 7); for v in voices(h) where v.option != nil { XCTAssertGreaterThanOrEqual(v.rect.width, 44); XCTAssertGreaterThanOrEqual(v.rect.height, 44); XCTAssertTrue(v.canChoose); XCTAssertEqual(v.value, "") }
        h.take(h.desk.choose(1, phase: h.session.phase)); XCTAssertEqual(voices(h)[2].value, "选了，等结果"); XCTAssertFalse(voices(h).contains { $0.canChoose })
        h.session.offline(h.sent[0].id); h.sync(); XCTAssertEqual(voices(h)[2].value, "选了，没送到"); _ = h.session.resend(); h.sync(); h.answer(QZVerdict(.wrong, reply: "不是。")); h.run(3)
        XCTAssertEqual(voices(h).filter(\.canChoose).count, 5); XCTAssertEqual(voices(h)[2].value, "选过了，不对。不是。"); XCTAssertFalse(voices(h)[2].canChoose)
    }
    func testQuietOnlyWhenNothingMoves() { var h = Host(); h.run(1); XCTAssertFalse(h.desk.isQuiet); h.run(3); XCTAssertTrue(h.desk.isQuiet, "示范开始以前停着"); h.run(2.5); XCTAssertFalse(h.desk.isQuiet, "正在示范"); h.spin(0, share: 0.3); XCTAssertFalse(h.desk.isQuiet) }
    func testReopenedIsAlreadyDone() {
        let q = QZSamples.short(.choice), c = QZContext(look: .stardust, top: 122); let desk = QZChoiceDotDesk(options: Self.options(q), confirmed: 1, layout: Self.layout(q, c), context: c); XCTAssertTrue(desk.isOver); XCTAssertNotNil(desk.seal)
    }
    func testKeepsakeSitsWhereTheAnswerLands() {
        for w in [375.0, 393, 402, 440] { for q in [QZSamples.short(.choice), QZSamples.longest(.choice)] { let l = Self.layout(q, QZContext(look: .survival, width: w, top: 122, bottom: 804))
            for i in l.options.indices { let s = l.seal(i); XCTAssertGreaterThanOrEqual(s.text.y, l.keepsakeTop); XCTAssertLessThanOrEqual(s.text.y + s.text.height, l.keepsakeTop + QZChoiceDotLayout.keepsakeHeight); XCTAssertEqual(s.stop.y, l.keepsakeTop + QZChoiceDotLayout.keepsakeHeight / 2, accuracy: 0.001) } } }
    }
}

/// 数字考题：期望值由 node 从原型源码跑出来（`ChoiceDotCases.swift`）。
final class ChoiceDotPaintTests: XCTestCase {
    private struct Bars: Decodable { var x: Double, y: Double, r: Double, off: Double, count: Int, rects: [[Double]] }
    private struct Story: Decodable { var chars: String, spots: [[Double]] }
    private struct Moment: Decodable { var t: Double, flood: [Double], marks: [[Double]], discs: [[Double]], title: Double, stop: Double }
    private struct PetLines: Decodable { var right: [String], again: [String], wrong: [String], wait: [Double], spot: [Double] }
    private struct Center: Decodable {
        var text: String, shift: Double
        init(from decoder: Decoder) throws { var c = try decoder.unkeyedContainer(); text = try c.decode(String.self); shift = try c.decode(Double.self) }
    }
    private struct Lines: Decodable { var lines: [String], widths: [Double], size: Double }
    private struct Circles: Decodable { var count: Int, centerY: Double, r: Double, headBottom: Double, angles: [Double], labels: [Lines], title: Lines, small: Lines, note: Lines, noteY: Double, dot: [Double] }
    private struct End: Decodable { var title: Lines, answer: Lines, stopY: Double, seal: Lines }
    private struct Sheet: Decodable { var name: String, title: String, options: [String], reply: String, rings: [Circles], ends: [End] }
    private struct Pages: Decodable { var look: Look, palette: Palette, first: [[Double]], second: [[Double]] }
    private struct Cases: Decodable {
        var layouts: [Sheet], demo: [[Double]], pages: [Pages]
        var pace: [[Double]], rise: [[Double]], bars: [Bars], center: [Center], story: Story, enter: [Moment], chips: [[Int]], chipCount: [Int], scratches: [[Double]], scratchCount: Int, pet: PetLines
    }
    private func cases() throws -> Cases { try JSONDecoder().decode(Cases.self, from: Data(ChoiceDotCases.json.utf8)) }

    private func same(_ b: QZChoiceDotLayout.Block, _ w: Lines, _ what: String) {
        XCTAssertEqual(b.lines, w.lines, what); XCTAssertEqual(b.size, w.size, accuracy: 0.01, what)
        for (x, y) in zip(b.widths, w.widths) { XCTAssertEqual(x, y, accuracy: 0.01, what) }
    }
    private func sheet(_ c: Sheet, _ context: QZContext) -> QZChoiceDotLayout {
        QZChoiceDotLayout(title: c.title, options: c.options, context: context, measure: { text, size in text.reduce(0.0) { $0 + ($1.isASCII ? 0.55 : 1.0) * size } })
    }
    /// 标题、圆里的字、回应、海报、收尾，断行和字号都和原型一样。四个圆从左下起顺着题里的次序转。
    func testEveryBlockOfTypeMatchesThePrototype() throws {
        for c in try cases().layouts {
            let l = sheet(c, QZContext(look: .stardust, width: 390, top: 122, bottom: 804))
            for w in c.rings {
                let ring = l.ring(Array(0..<w.count)), what = "\(c.name) \(w.count) 个圆"
                XCTAssertEqual(ring.centerY, w.centerY, accuracy: 0.01, what); XCTAssertEqual(ring.r, w.r, accuracy: 0.01, what); XCTAssertEqual(ring.headBottom, w.headBottom, accuracy: 0.01, what)
                for i in 0..<w.count { XCTAssertEqual(ring.angles[i] ?? 0, w.angles[i], accuracy: 0.001, what); 
                    // 原型小过 11 号的，这边照弦长另排，不和它比
                    if w.labels[i].size >= QZChoiceDotLayout.leastLabel, let b = ring.labels[i] { same(b, w.labels[i], what + " 第 \(i + 1) 个") }
                }
                same(l.head(ring).title, w.title, what + " 题目")
                let said = l.head(ring, note: c.reply, stop: true); same(said.title, w.small, what + " 小题目")
                // 原型的句号顶出屏幕时，这边字小一点
                guard w.dot[0] + w.dot[2] <= 386, let note = said.note, let dot = said.dot else { continue }
                same(note, w.note, what + " 回应"); XCTAssertEqual(note.y, w.noteY, accuracy: 0.01, what)
                XCTAssertEqual(dot.x, w.dot[0], accuracy: 0.01, what); XCTAssertEqual(dot.y, w.dot[1], accuracy: 0.01, what); XCTAssertEqual(dot.r, w.dot[2], accuracy: 0.01, what)
            }
            for (i, w) in c.ends.enumerated() { let p = l.poster(i), what = "\(c.name) 收尾 \(i + 1)"; same(p.title, w.title, what); same(p.answer, w.answer, what); XCTAssertEqual(p.stop.y, w.stopY, accuracy: 0.01, what); same(l.seal(i).text, w.seal, what) }
        }
    }
    /// 四种宽度、最长题：标题、回应、海报每一行都在版心里；圆里的字不小于 11，一个字不少；照弦长排的，每一行的四个角都在圆里。
    func testNoLineLeavesTheColumn() throws {
        for c in try cases().layouts { for (w, top, bottom) in [(375.0, 95.0, 647.0), (375, 125, 768), (390, 122, 804), (393, 134, 808), (402, 137, 830), (440, 137, 912)] {
            let l = sheet(c, QZContext(look: .stardust, width: w, top: top, bottom: bottom)), what = "\(c.name) \(w)x\(bottom)"
            func inside(_ b: QZChoiceDotLayout.Block) {
                for i in b.lines.indices {
                    // 收在右括号上的，括号空着的半格可以挂到版心外面
                    let isClosed = "」』）".contains(b.lines[i].last ?? " "), room: Double = w - 24 + (isClosed ? b.size * 0.5 : 0)
                    XCTAssertLessThanOrEqual(24 - b.hang(i) + b.widths[i], room + 0.01, what + " " + b.lines[i])
                }
            }
            for n in 1...c.options.count {
                let ring = l.ring(Array(0..<n)), head = l.head(ring), said = l.head(ring, note: c.reply, stop: true)
                inside(head.title); if let note = said.note { inside(note) }; if let dot = said.dot { XCTAssertLessThanOrEqual(dot.x + dot.r, w, what) }
                for (i, b) in ring.labels {
                    XCTAssertGreaterThanOrEqual(b.size, QZChoiceDotLayout.leastLabel, what)
                    XCTAssertEqual(b.lines.joined().filter { !$0.isWhitespace }, c.options[i].filter { !$0.isWhitespace }, what)
                    let half = Double(b.lines.count) / 2, isBoxed = hypot(b.width, b.height) / 2 <= ring.r * 1.03
                    var far = 0.0
                    for (j, wide) in b.widths.enumerated() {
                        let y: Double = max(abs(Double(j) - half), abs(Double(j) + 1 - half)) * b.lineHeight
                        far = max(far, hypot(wide / 2, y))
                    }
                    let isRound = far <= ring.r * QZChoiceDotLayout.edge + 0.01
                    XCTAssertTrue(isBoxed || isRound, what + " 字出圆")
                }
            }
            for i in c.options.indices { inside(l.poster(i).answer) }
        } }
    }
    /// 刚打开：四个圆整整齐齐停 3.4 秒，再示范，之后每 5.2 秒一轮。
    func testStandsStillBeforeTheFirstDemo() throws {
        for v in try cases().demo { XCTAssertEqual(QZChoiceDotRing.demo(idle: v[0]) ?? 0, v[1], accuracy: 0.001, "\(v[0])") }
        let c = try XCTUnwrap(try cases().layouts.first), l = sheet(c, QZContext(look: .stardust, top: 122, bottom: 804))
        var ring = QZChoiceDotRing(options: 4, layout: l, look: .stardust, reduced: false)
        for _ in 0..<324 { ring.step(1.0 / 60); XCTAssertEqual(ring.turn, 0, "\(ring.time)"); XCTAssertNil(ring.demo) }
        let at = (0..<4).map { ring.place($0) }
        XCTAssertEqual(at[0].x, at[1].x, accuracy: 0.01); XCTAssertEqual(at[2].x, at[3].x, accuracy: 0.01); XCTAssertEqual(at[1].y, at[2].y, accuracy: 0.01); XCTAssertEqual(at[0].y, at[3].y, accuracy: 0.01)
        XCTAssertLessThan(at[0].x, at[3].x); XCTAssertLessThan(at[1].y, at[0].y, "第一个在左下，第二个在左上")
        var most = 0.0; for _ in 0..<110 { ring.step(1.0 / 60); most = max(most, abs(ring.turn)) }; XCTAssertGreaterThan(most, 0.2)
    }
    func testColoursMatchThePrototype() throws {
        let all = try cases().pages; XCTAssertEqual(all.count, 10)
        func same(_ a: RGBA, _ b: [Double], _ what: String) { for (x, y) in zip([a.r, a.g, a.b], b) { XCTAssertEqual(x * 255, y, accuracy: 1.01, what) } }
        for c in all {
            let skin = Skin.of(c.look, c.palette), a = QZChoiceDotPage.of(skin, 0), b = QZChoiceDotPage.of(skin, 1), what = "\(c.look) \(c.palette)"
            same(a.ground, c.first[0], what); same(a.ink, c.first[1], what); same(b.ground, c.second[0], what); same(b.ink, c.second[1], what); XCTAssertEqual(QZChoiceDotPage.stop(skin), a.ground, what)
        }
    }

    func testPace() throws {
        let c = try cases()
        for v in c.pace { XCTAssertEqual(QZChoiceDotPace.ease(v[0]), v[1], accuracy: 1e-3); XCTAssertEqual(QZChoiceDotPace.out(v[0]), v[2], accuracy: 1e-3); XCTAssertEqual(QZChoiceDotPace.back(v[0]), v[3], accuracy: 1e-3) }
        for v in c.rise { XCTAssertEqual(QZChoiceDotPace.rise(v[0], line: Int(v[1]), of: Int(v[2])), v[3], accuracy: 1e-3) }
    }
    func testBarsAndCenter() throws {
        let c = try cases()
        for b in c.bars { let got = QZChoiceDotShape.bars(x: b.x, y: b.y, r: b.r, off: b.off, count: b.count); XCTAssertEqual(got.count, b.rects.count)
            for (g, w) in zip(got, b.rects) { XCTAssertEqual(g.x, w[0], accuracy: 0.01); XCTAssertEqual(g.y, w[1], accuracy: 0.01); XCTAssertEqual(g.width, w[2], accuracy: 0.01); XCTAssertEqual(g.height, w[3], accuracy: 0.01) } }
        for v in c.center { XCTAssertEqual(QZChoiceDotShape.center(v.text, 40), v.shift, accuracy: 1e-3, v.text) }
    }
    func testEntrance() throws {
        let c = try cases(), spots = c.story.spots.map { QZChoiceDotLayout.Disc(x: $0[0], y: $0[1], r: $0[2]) }
        let glyphs = c.story.chars.enumerated().map { i, ch in QZGlyph(char: String(ch), x: 30 + Double(i % 11) * 28, y: 560 + Double(i / 11) * 40, top: 545, width: 18, height: 22, size: 18, line: i / 11) }
        let enter = QZChoiceDotEnter(glyphs: glyphs, end: nil, width: 390, height: 844); XCTAssertEqual(enter.stop, 9)
        for m in c.enter {
            XCTAssertEqual(enter.x, m.flood[0], accuracy: 0.01); XCTAssertEqual(enter.y, m.flood[1], accuracy: 0.01); XCTAssertEqual(enter.radius(m.t, width: 390, height: 844), m.flood[2], accuracy: 0.05, "\(m.t)"); XCTAssertEqual(enter.swell(m.t), m.flood[3], accuracy: 1e-3)
            for v in m.marks { let j = Int(v[0]), g = enter.mark(j, to: spots[j % 3], at: m.t); XCTAssertEqual(g.x, v[1], accuracy: 0.05); XCTAssertEqual(g.y, v[2], accuracy: 0.05); XCTAssertEqual(g.scaleX, v[3], accuracy: 1e-3); XCTAssertEqual(g.angle, v[4], accuracy: 1e-3); XCTAssertEqual(g.alpha, v[5], accuracy: 2e-3) }
            let grown = spots.indices.map { QZChoiceDotEnter.grow($0, m.t) }.filter { $0 > 0 }; XCTAssertEqual(grown.count, m.discs.count)
            for (i, d) in m.discs.enumerated() { let v = QZChoiceDotEnter.grow(i, m.t), e = QZChoiceDotPace.ease(v); XCTAssertEqual(spots[i].r * e, d[0], accuracy: 0.05); XCTAssertEqual(v < 1 ? 30 * (1 - e) : 0, d[1], accuracy: 0.02) }
            XCTAssertEqual(QZChoiceDotPace.part(m.t, 1.38, 2), m.title, accuracy: 1e-3)
        }
        let bare = QZChoiceDotEnter(glyphs: [], end: nil, width: 400, height: 800); XCTAssertEqual(bare.x, 200); XCTAssertEqual(bare.y, 480); XCTAssertNil(bare.stop)
        XCTAssertEqual(QZChoiceDotEnter(glyphs: [], end: QZPoint(77, 300), width: 400, height: 800).x, 77)
    }
    func testWear() throws {
        let c = try cases(); for v in c.chips { XCTAssertEqual(Int(QZChoiceDotWear.chip(v[0], v[1])), v[2], "\(v)") }
        let all = QZChoiceDotWear.chips(); XCTAssertEqual(Double(all.filter { $0 == 235 }.count), Double(c.chipCount[0]), accuracy: 30); XCTAssertEqual(Double(all.filter { $0 == 170 }.count), Double(c.chipCount[1]), accuracy: 30)
        let lines = QZChoiceDotWear.scratches(); XCTAssertEqual(lines.count, c.scratchCount)
        for (s, w) in zip(Array(lines.prefix(5)) + lines.suffix(1), c.scratches) { for (a, b) in zip([s.x, s.y, s.x + s.dx, s.y + s.dy, s.width, s.alpha] + s.dash, w) { XCTAssertEqual(a, b, accuracy: 1e-3) } }
    }
    func testPagesFlipAndCanBeRead() {
        for look in Look.allCases { for palette in Palette.allCases { let skin = Skin.of(look, palette), a = QZChoiceDotPage.of(skin, 0), b = QZChoiceDotPage.of(skin, 1)
            XCTAssertNotEqual(a.ground, b.ground); XCTAssertEqual(QZChoiceDotPage.of(skin, 2), a)
            guard look.choiceStyle == .dot else { continue }
            XCTAssertGreaterThan(QZChoiceDotPage.contrast(a.ground, a.ink), 4, "\(look) \(palette)"); XCTAssertGreaterThan(QZChoiceDotPage.contrast(b.ground, b.ink), 4.5, "\(look) \(palette)") } }
    }
    func testPetWords() throws {
        let p = try cases().pet, cue = QZChoiceDotPet.cue; XCTAssertEqual(cue.right, p.right); XCTAssertEqual(cue.rightAfterMiss, p.again); XCTAssertEqual(cue.wrong, p.wrong); XCTAssertEqual([cue.waitRight, cue.waitWrong], p.wait); XCTAssertEqual([QZChoiceDotPet.spot.right, QZChoiceDotPet.spot.bottom], p.spot)
    }
}
