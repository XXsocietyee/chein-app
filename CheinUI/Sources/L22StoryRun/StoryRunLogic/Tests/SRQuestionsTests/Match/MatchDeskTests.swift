import SRCore
import SRSkins
import XCTest
@testable import SRQuestions

/// 画面和外壳之间：真的拿一份 `QZSession` 走完，交上去的每一份都要收得下。
final class MatchDeskTests: XCTestCase {
    private let measure: QZMatchLayout.Measure = { t, s in t.reduce(0) { $0 + ($1.isASCII ? 0.55 : 1) * s } }
    private func layout(_ q: QZQuestion, _ c: QZContext) -> QZMatchLayout {
        guard case let .match(l, r) = q.body else { fatalError("不是连线") }
        return QZMatchLayout(left: l.map(\.text), right: r.map(\.text), context: c, measure: measure)
    }

    /// 桌面、会话和一个假服务器。对错由测试指定，桌面自己不知道。
    private struct Table {
        var desk: QZMatchDesk, session: QZSession, layout: QZMatchLayout, events: [QZEvent] = [], requests: [QZSession.Request] = [], dropped = 0, refusals = 0
        init(_ look: Look = .paper, reduced: Bool = false, confirmed: [QZPair] = [], layout make: (QZQuestion, QZContext) -> QZMatchLayout) {
            var q = QZSamples.short(.match); if !confirmed.isEmpty { q.confirmed = .pairs(confirmed) }
            let c = QZContext(look: look, reduced: reduced); layout = make(q, c)
            desk = QZMatchDesk(question: q, layout: layout, context: c); session = QZSession(question: q); session.entered()
        }
        mutating func take(_ list: [QZEvent]) {
            for e in list {
                events.append(e)
                if case .touched = e { session.touched() }
                if case let .submit(p) = e {
                    if let r = session.submit(p, now: 0, id: "第\(requests.count)份") { requests.append(r) } else { dropped += 1; if session.phase.canTouch { refusals += 1 } }
                    sync()
                }
            }
        }
        mutating func sync() { take(desk.sync(phase: session.phase, confirmed: session.question.confirmed, refusals: refusals)) }
        mutating func run(_ seconds: Double) { for _ in 0..<Int((seconds * 60).rounded()) { take(desk.tick(1 / 60)) } }
        mutating func push(_ i: Int, to k: Int) {
            let h = layout.row, y0 = desk.board.strips[i].y + h / 2, x = layout.seam + 100
            take(desk.down(x: x, y: y0, phase: session.phase))
            for n in 1...20 { take(desk.move(x: x, y: y0 + (Double(k) * h + h / 2 - y0) * Double(n) / 20)); run(1.0 / 60) }
            for n in 1...15 { take(desk.move(x: x - 34 * Double(n) / 15, y: Double(k) * h + h / 2)); run(1.0 / 60) }
            run(0.4); take(desk.up())
        }
        mutating func reply(_ v: QZVerdict, now: Double = 0) { session.receive(v, for: requests.last!.id, now: now); sync() }
        func count(_ e: QZEvent) -> Int { events.filter { $0 == e }.count }
    }
    private func table(_ look: Look = .paper, reduced: Bool = false, confirmed: [QZPair] = []) -> Table {
        var t = Table(look, reduced: reduced, confirmed: confirmed, layout: layout); t.run(1.8); return t
    }

    func testWholeQuestionThroughTheSession() {
        for look in Look.allCases { for reduced in [false, true] {
            var t = table(look, reduced: reduced)
            t.push(2, to: 0); XCTAssertEqual(t.session.phase, .sending); t.reply(QZVerdict(.step)); t.run(1)
            XCTAssertEqual(t.desk.board.rows[0].bond, .right)
            t.push(3, to: 1); t.reply(QZVerdict(.wrong)); t.run(4)
            XCTAssertEqual(t.desk.board.rows[1].bond, .open); XCTAssertEqual(t.count(.feel(.wrong)), 1)
            t.push(3, to: 1); XCTAssertEqual(t.count(.touched), 1, "答错以后一动手就说"); t.reply(QZVerdict(.step)); t.run(1)
            t.push(1, to: 2); t.reply(QZVerdict(.right)); t.run(4)
            let asked = [QZPair(left: "l1", right: "r3"), QZPair(left: "l2", right: "r4"), QZPair(left: "l2", right: "r4"), QZPair(left: "l3", right: "r2")]
            XCTAssertEqual(t.requests.map(\.payload), asked.map { QZPayload.pairs([$0]) }, "\(look)")
            XCTAssertEqual(t.dropped, 0); XCTAssertEqual(t.count(.settled), 1); XCTAssertEqual(t.count(.feel(.right)), 1); XCTAssertEqual(t.count(.feel(.snap)), 3)
            XCTAssertEqual(t.events.filter { $0 == .dragging(true) }.count, t.events.filter { $0 == .dragging(false) }.count)
            XCTAssertTrue(t.session.phase.isOver)
        } }
    }
    func testUnsentKeepsThePairAndResendsTheSameOne() {
        var t = table(); t.push(0, to: 0); let first = t.requests[0]
        t.session.offline(first.id); t.sync(); t.run(8)
        XCTAssertTrue(t.desk.isUnsent); XCTAssertEqual(t.desk.board.rows[0].bond, .waiting); XCTAssertEqual(t.requests.count, 1, "不自动重发"); XCTAssertTrue(t.desk.isQuiet)
        XCTAssertEqual(t.desk.down(x: 300, y: 200, phase: t.session.phase), [], "没送到时别的动不了")
        XCTAssertEqual(t.session.resend(), first); t.sync(); XCTAssertFalse(t.desk.isUnsent)
        t.reply(QZVerdict(.step)); t.run(1); XCTAssertEqual(t.desk.board.rows[0].bond, .right)
    }
    func testRefusedLetsGoWithoutCallingItWrong() {
        var t = table(); t.push(0, to: 0); t.session.refused(t.requests[0].id); t.refusals += 1; t.sync(); t.run(2)
        XCTAssertNil(t.desk.pending); XCTAssertEqual(t.desk.board.rows[0].bond, .open); XCTAssertEqual(t.count(.feel(.wrong)), 0)
        t.push(0, to: 0); XCTAssertEqual(t.requests.count, 2)
    }
    func testCooldownLetsGoOfTheQueuedPair() {
        var t = table(); t.push(0, to: 0); t.push(3, to: 1); XCTAssertEqual(t.requests.count, 1, "一次只问一对")
        t.reply(QZVerdict(.wrong, cooldown: 5)); t.run(5)
        XCTAssertEqual(t.dropped, 1); XCTAssertNil(t.desk.pending); XCTAssertEqual(t.desk.board.rows.map(\.bond), [.open, .open, .open])
    }
    func testQueuedPairIsAskedAfterTheFirstAnswer() {
        var t = table(); t.push(2, to: 0); t.push(3, to: 1); t.reply(QZVerdict(.step))
        XCTAssertEqual(t.requests.map(\.payload), [.pairs([QZPair(left: "l1", right: "r3")]), .pairs([QZPair(left: "l2", right: "r4")])])
        XCTAssertEqual(t.session.phase, .sending); t.reply(QZVerdict(.step)); t.run(1); XCTAssertEqual(t.desk.board.rows.map(\.bond), [.right, .right, .open])
    }
    func testNobodyListeningLetsGoByItself() {
        let q = QZSamples.short(.match), c = QZContext(look: .paper), l = layout(q, c); var d = QZMatchDesk(question: q, layout: l, context: c), asked = 0
        func ticks(_ s: Double) { for _ in 0..<Int(s * 60) { for e in d.tick(1 / 60) { if case .submit = e { asked += 1 } } } }
        ticks(2); _ = d.send(strip: 0, to: 0, phase: .playing); ticks(3); XCTAssertEqual(asked, 1); XCTAssertNil(d.pending); XCTAssertEqual(d.board.rows[0].bond, .open)
    }
    func testVoiceOverPathSubmitsTheSamePayload() {
        var t = table(.cyber, reduced: true); t.take(t.desk.send(strip: 1, to: 2, phase: t.session.phase)); t.run(0.5)
        XCTAssertEqual(t.requests.map(\.payload), [.pairs([QZPair(left: "l3", right: "r2")])])
        var u = table(); u.take(u.desk.choose(strip: 1, phase: .playing)); XCTAssertEqual(u.desk.board.selected, 1); u.take(u.desk.choose(strip: 1, phase: .playing)); XCTAssertNil(u.desk.board.selected, "再点一下放回去")
        u.take(u.desk.choose(row: 0, phase: .playing)); u.run(1); XCTAssertTrue(u.requests.isEmpty)
    }
    func testReopenedPairsAreNotAskedAgain() {
        var t = table(confirmed: [QZPair(left: "l1", right: "r3")]); XCTAssertEqual(t.desk.board.rows[0].bond, .right)
        t.push(2, to: 1); XCTAssertTrue(t.requests.isEmpty); t.push(3, to: 1); XCTAssertEqual(t.requests.count, 1)
    }
    func testReducedShowsAStillHintAndFullMotionDoesNot() {
        var t = table(reduced: true); XCTAssertEqual(t.desk.hintStrip, 0); t.take(t.desk.choose(strip: 2, phase: .playing)); XCTAssertNil(t.desk.hintStrip)
        XCTAssertNil(table().desk.hintStrip)
    }
    func testWaitingNeverTellsWhichPairItIs() {
        for look in Look.allCases {
            var a = table(look), b = table(look); a.push(2, to: 0); b.push(0, to: 0); a.run(2); b.run(2)
            XCTAssertEqual(a.desk.strain(0), b.desk.strain(0), accuracy: 1e-9); XCTAssertEqual(a.desk.board.mark(0).near, b.desk.board.mark(0).near)
        }
    }

    // MARK: 几何

    func testEverythingStaysOnTheSheetAtEveryWidth() {
        for q in [QZSamples.short(.match), QZSamples.longest(.match)] { for look in Look.allCases { for w in [375.0, 393, 402, 440] { for bottom in [640.0, 800] {
            let c = QZContext(look: look, width: w, bottom: bottom), l = layout(q, c), map = QZMatchMap(l, look), half = l.seam - l.left, name = "\(look) \(w) \(bottom)"
            XCTAssertGreaterThanOrEqual(l.row, 44, name); XCTAssertLessThanOrEqual(l.left + l.sheet + 9, w, name)
            XCTAssertLessThanOrEqual(map.width, 2048, name); XCTAssertLessThanOrEqual(map.height, 4096, name)
            let n = l.leftCells.reduce(0) { $0 + $1.lines.count }
            for (i, line) in map.lines.enumerated() {
                let end = line.x + measure(line.text, l.fontSize), isLeft = i < n
                XCTAssertGreaterThanOrEqual(line.x, isLeft ? 0 : half, name); XCTAssertLessThanOrEqual(end, isLeft ? half : half * 2, name)
                XCTAssertGreaterThan(line.baseline - l.fontSize, 0, name); XCTAssertLessThan(line.baseline, Double(map.coverHeight) / QZMatchMap.coverScale, name)
            }
            // 字往茬口走到头也不越过茬口
            let pad: Double = look == .paper ? 25 : look == .cyber ? 20 : 16
            for (cell, slide) in zip(l.leftCells, map.leftSlide) { XCTAssertLessThanOrEqual(pad + cell.width + slide / 2, half, name) }
            var d = QZMatchDesk(question: q, layout: l, context: c); for _ in 0..<120 { _ = d.tick(1 / 60) }
            let all = QZMatchPiece.all(d, map: map, skin: .of(look, .standard), screen: w)
            XCTAssertEqual(all.count, d.board.strips.count + 1, name); XCTAssertEqual(all.first?.id, -1)
            for p in all { XCTAssertEqual(p.values.count, QZMatchPiece.count); XCTAssertTrue(p.values.allSatisfy(\.isFinite)); XCTAssertGreaterThan(p.frame.width, 0) }
        } } } }
    }
    func testAllSeamsHaveTheSameShape() {
        // 交给着色器的撕口只有一份，每一行用的都是它；没碰的时候每条的数字除了位置都一样
        let q = QZSamples.short(.match), c = QZContext(look: .cyber), l = layout(q, c); var d = QZMatchDesk(question: q, layout: l, context: c); for _ in 0..<120 { _ = d.tick(1 / 60) }
        let strips = QZMatchPiece.all(d, map: QZMatchMap(l, .cyber), skin: .of(.cyber, .standard), screen: 390).filter { $0.id >= 0 }
        XCTAssertEqual(Set(strips.map { Array($0.values[40..<48]) }).count, 1)
    }
    func testPetShrinksWhenTheLastLineIsNearTheBottom() {
        XCTAssertEqual(QZMatchPet.petSpot(layout(QZSamples.short(.match), QZContext(look: .paper)), height: 844).scale, 0.9)
        XCTAssertEqual(QZMatchPet.petSpot(layout(QZSamples.longest(.match), QZContext(look: .paper, width: 375, top: 160.2, bottom: 647)), height: 667).scale, 0.54)
    }

    // MARK: 没做对就结束

    func testEndedPlaysWrongThenStops() {
        for look in Look.allCases { for reduced in [false, true] {
            let name = "\(look) \(reduced)"; var t = table(look, reduced: reduced); t.push(2, to: 0); t.reply(QZVerdict(.ended, reply: "就到这里"))
            guard case .ended = t.session.phase else { return XCTFail(name) }
            t.run(1); XCTAssertEqual(t.count(.feel(.wrong)), 1, name); XCTAssertEqual(t.count(.settled), 0, name + " 还没弹开")
            t.run(4); XCTAssertEqual(t.count(.settled), 1, name); XCTAssertEqual(t.count(.feel(.right)), 0, name); XCTAssertEqual(t.count(.feel(.snap)), 0, name)
            XCTAssertTrue(t.desk.board.isSettled && t.desk.board.isEnded, name); XCTAssertEqual(t.desk.board.rows.map(\.bond), [.open, .open, .open], name)
            XCTAssertGreaterThan(t.desk.board.strips[2].x, 10, name)
            // 停住以后条都还在，不像做对了那样把多出来的淡掉
            let pieces = QZMatchPiece.all(t.desk, map: QZMatchMap(t.layout, look), skin: .of(look, .standard), screen: 390)
            XCTAssertEqual(pieces.count, 5, name); XCTAssertTrue(pieces.allSatisfy { $0.values[11] == 1 }, name)
            XCTAssertTrue(t.desk.down(x: 300, y: 60, phase: t.session.phase).isEmpty, name); t.run(8); XCTAssertEqual(t.count(.settled), 1, name); XCTAssertEqual(t.requests.count, 1, name)
        } }
    }
    func testEndedDropsTheHandAndTheQueue() {
        var t = table(); t.push(2, to: 0); t.push(3, to: 1)
        t.take(t.desk.down(x: t.layout.seam + 100, y: t.desk.board.strips[1].y + 20, phase: t.session.phase)); XCTAssertTrue(t.desk.board.isDragging)
        t.reply(QZVerdict(.ended)); XCTAssertFalse(t.desk.board.isDragging); XCTAssertEqual(t.events.last, .dragging(false))
        t.take(t.desk.move(x: 100, y: 60)); t.take(t.desk.up()); t.run(5)
        XCTAssertEqual(t.requests.count, 1, "排着队的不再问"); XCTAssertEqual(t.count(.settled), 1)
    }
    func testEndedKeepsThePairsAlreadyJoined() {
        var t = table(confirmed: [QZPair(left: "l1", right: "r3")]); t.push(3, to: 1); t.reply(QZVerdict(.ended)); t.run(5)
        XCTAssertEqual(t.desk.board.rows.map(\.bond), [.right, .open, .open]); XCTAssertEqual(t.count(.settled), 1); XCTAssertEqual(t.desk.board.strips[2].x, 0, accuracy: 0.2)
    }

    // MARK: 整张往下让

    func testTheSheetMovesOutOfTheWayOfAReplyAndComesBack() {
        for reduced in [false, true] {
            let q = QZSamples.longest(.match), c = QZContext(look: .paper, reduced: reduced, width: 375, top: 160.2, bottom: 647), l = layout(q, c); var d = QZMatchDesk(question: q, layout: l, context: c)
            func run(_ s: Double) { for _ in 0..<Int(s * 60) { _ = d.tick(1 / 60) } }
            run(2); XCTAssertEqual(d.given, QZMatchYield())
            d.make(room: 44, layout: l, screen: 667, after: 0.7); run(0.6); XCTAssertEqual(d.given, QZMatchYield(), "话还没出来"); run(1.5)
            XCTAssertEqual(d.given, d.goal); XCTAssertGreaterThan(d.given.y, 20)
            let y = d.given, lines = Double(max(l.leftCells[0].lines.count, l.rightCells[0].lines.count))
            XCTAssertGreaterThan(l.top + y.y + (l.row - lines * l.lineHeight) / 2 * y.scale, 160.2 + 10 + 44, "两行回应不压第一行")
            XCTAssertLessThanOrEqual(l.top + y.y + 8 * l.row * y.scale, 649.001)
            // 让开以后手点到的还是眼睛看到的那条
            _ = d.down(x: 187.5 + (l.seam + 100 - 187.5) * y.scale, y: y.y + 5.5 * l.row * y.scale, phase: .playing); _ = d.up(); XCTAssertEqual(d.board.selected, 5)
            d.make(room: 0, layout: l, screen: 667); run(1.5); XCTAssertEqual(d.given, QZMatchYield())
        }
    }
    func testReplyHeightIsOneOrTwoLines() {
        XCTAssertEqual(QZMatchYield.height("", width: 390, measure: measure), 0); XCTAssertEqual(QZMatchYield.height("这两半不是一张。", width: 390, measure: measure), 22)
        XCTAssertEqual(QZMatchYield.height(String(repeating: "很长", count: 60), width: 375, measure: measure), 44)
    }
    func testYieldMatchesThePrototype() throws {
        for v in try cases().yields {
            let n = Int(v[1]), texts = Array(repeating: "字", count: n), l = QZMatchLayout(left: texts, right: texts, context: QZContext(look: .paper, top: v[0], bottom: 812), measure: measure), name = "\(v)"
            XCTAssertEqual(l.row, v[2], name); XCTAssertEqual(l.top, v[3], name)
            let to = QZMatchYield.target(l, message: v[4], screen: 844); XCTAssertEqual(to.y, v[5], accuracy: 0.001, name); XCTAssertEqual(to.scale, v[6], accuracy: 0.002, name)
            var now = QZMatchYield(); for _ in 0..<3 { now.step(1.0 / 60, to: to, reduced: false) }
            XCTAssertEqual(now.y, v[7], accuracy: 0.001, name); XCTAssertEqual(now.scale, v[8], accuracy: 0.001, name)
        }
    }

    // MARK: 和原型同一份考题

    /// 四套主题、四种宽，断行都和网页一样；390 宽时字号也一样。最长题在 375 上字已经最小，不比。
    func testLinesBreakLikeThePrototype() throws {
        for b in try cases().breaks { for w in [375.0, 390, 393, 402, 440] where w > 375 || b.name != "最长题" {
            let look = try XCTUnwrap(Look(rawValue: b.look)), l = QZMatchLayout(left: b.left, right: b.right, context: QZContext(look: look, width: w, top: b.asked, bottom: 812), measure: measure), name = "\(b.look) \(b.name) \(w)"
            XCTAssertEqual((l.leftCells + l.rightCells).map(\.lines), b.lines, name); XCTAssertEqual(l.row, b.row, name); XCTAssertEqual(l.top, b.top, name)
            if w >= 390 { XCTAssertEqual(l.fontSize, b.size, accuracy: 0.001, name) }
        } }
    }
    /// 系统字自己带负字距：方块字仍旧一个占一个字号，英文按字体自己的宽。
    func testWideCharactersTakeOneEm() {
        let tight: QZMatchLayout.Measure = { t, s in Double(t.count) * s * 0.5 }, ruler = QZMatchType.measure(natural: tight)
        XCTAssertEqual(ruler("信写好了，寄不出去", 16), 144); XCTAssertEqual(ruler("第AB3行", 10), 35)
        XCTAssertEqual(QZMatchType.runs("第AB3行", 10, natural: tight), [.init(text: "第", x: 0, isWide: true), .init(text: "AB3", x: 10, isWide: false), .init(text: "行", x: 25, isWide: true)])
    }

    private struct Cases: Decodable {
        struct Edge: Decodable { let look: String, row: Double, seam: [Int], across: [Int], sum: [Int] }
        struct Mark: Decodable { let look: String, kind: String, at: [[Double]] }
        struct Ink: Decodable { let look: String, ground: String, ink: String, body: String, text: String }
        struct PetCase: Decodable { let ok: [String], ok2: [String], bad: [String], wait: [Double] }
        struct Break: Decodable { let look: String, name: String, asked: Double, left: [String], right: [String], row: Double, top: Double, size: Double, lines: [[String]] }
        let at: [Int], grain: [[Int]], sums: [Int], edges: [Edge], marks: [Mark], ink: [Ink], pet: PetCase, breaks: [Break], yields: [[Double]]
    }
    private func cases() throws -> Cases { try JSONDecoder().decode(Cases.self, from: Data(MatchCases.json.utf8)) }

    func testGrainAndEdgesMatchThePrototype() throws {
        let c = try cases(), g = QZMatchGrain.shared
        for v in c.grain { XCTAssertEqual(Int(g.cloud[v[1] * 512 + v[0]] * 255), v[2]); XCTAssertEqual(Int(g.speck[v[1] * 512 + v[0]] * 255), v[3]) }
        XCTAssertEqual(g.cloud.reduce(0) { $0 + Int($1 * 255) }, c.sums[0], accuracy: 300); XCTAssertEqual(g.speck.reduce(0) { $0 + Int($1 * 255) }, c.sums[1], accuracy: 300)
        for e in c.edges {
            let made = g.edges(try XCTUnwrap(Look(rawValue: e.look)), row: e.row, width: 390)
            for (i, x) in c.at.enumerated() { XCTAssertEqual(Int(made.seam[x]), e.seam[i], accuracy: 1, "\(e.look) \(x)"); XCTAssertEqual(Int(made.across[x]), e.across[i], accuracy: 1, "\(e.look) \(x)") }
            XCTAssertEqual(made.seam.reduce(0) { $0 + Int($1) }, e.sum[0], accuracy: 20); XCTAssertEqual(made.across.reduce(0) { $0 + Int($1) }, e.sum[1], accuracy: 20)
        }
    }
    func testInkAndPetMatchThePrototype() throws {
        let c = try cases()
        func hex(_ s: String) -> RGBA { RGBA(UInt32(s.dropFirst(), radix: 16)!) }
        for e in c.ink {
            var skin = Skin.of(try XCTUnwrap(Look(rawValue: e.look)), .standard); skin.ground = hex(e.ground); skin.ink = hex(e.ink)
            skin.isLight = skin.ground.r * 0.3 + skin.ground.g * 0.59 + skin.ground.b * 0.11 > 0.5
            let made = QZMatchInk(skin)
            for (a, b) in [(made.body, hex(e.body)), (made.text, hex(e.text))] { XCTAssertEqual(a.r, b.r, accuracy: 0.004, e.look); XCTAssertEqual(a.g, b.g, accuracy: 0.004, e.look); XCTAssertEqual(a.b, b.b, accuracy: 0.004, e.look) }
        }
        XCTAssertEqual(QZMatchPet.cue, QZPetCue(right: c.pet.ok, rightAfterMiss: c.pet.ok2, wrong: c.pet.bad, waitRight: c.pet.wait[0], waitWrong: c.pet.wait[1]))
    }
    /// 揭晓以后每一刻的样子：牌面走到那一刻，和原型的 look() 比。时间对到一帧以内，所以允许差一帧能变的量。
    func testMarksFollowThePrototypeTimeline() throws {
        for m in try cases().marks {
            let look = try XCTUnwrap(Look(rawValue: m.look)); var t = table(look); t.push(2, to: 0)
            if m.kind == "waiting" {
                // 等得再久也停在揭晓前那一刻的样子
                for _ in 0..<90 { t.take(t.desk.tick(1.0 / 60)) }
                let last = try XCTUnwrap(m.at.last), a = t.desk.board.mark(0)
                XCTAssertEqual(a.near, 1); XCTAssertEqual(a.wet, last[4], accuracy: 0.5, "\(look)"); XCTAssertEqual(a.grow, last[1]); XCTAssertEqual(a.bad, last[3]); XCTAssertEqual(a.text, last[5]); XCTAssertEqual(a.mode, last[7])
                continue
            }
            let right = m.kind == "right"; t.reply(QZVerdict(right ? .step : .wrong))
            let step = 1.0 / 480, bond: QZMatchBoard.Bond = right ? .right : .wrong; var n = 0; while t.desk.board.rows[0].bond != bond, n < 2000 { t.take(t.desk.tick(step)); n += 1 }
            let start = t.desk.board.time; var speed = 0.0
            for v in m.at {
                while t.desk.board.time - start < v[0] - 1e-9 { t.take(t.desk.tick(step)) }
                let a = t.desk.board.mark(0), late = t.desk.board.time - start - v[0]; speed = max(speed, v[1] / v[0])
                XCTAssertEqual(a.grow, v[1], accuracy: speed * (late + step) + 0.01, "\(look) \(v[0])"); XCTAssertEqual(a.near, v[2], accuracy: 0.02, "\(look) \(v[0])")
                XCTAssertEqual(a.bad, v[3], accuracy: 0.03); XCTAssertEqual(a.wet, v[4], accuracy: 1.5, "\(look) \(v[0])"); XCTAssertEqual(a.text, v[5], accuracy: 0.03, "\(look) \(v[0])"); XCTAssertEqual(a.mode, v[7])
            }
        }
    }
}
