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
        var l = layout(QZSamples.short(.match), QZContext(look: .paper)); XCTAssertEqual(QZMatchPet.petSpot(l, height: 844).scale, 0.9)
        l.top += 844 - (l.top + 4 * l.row); XCTAssertEqual(QZMatchPet.petSpot(l, height: 800).scale, 0.54)
    }

    // MARK: 和原型同一份考题

    private struct Cases: Decodable {
        struct Edge: Decodable { let look: String, row: Double, seam: [Int], across: [Int], sum: [Int] }
        struct Mark: Decodable { let look: String, kind: String, at: [[Double]] }
        struct Ink: Decodable { let look: String, ground: String, ink: String, body: String, text: String }
        struct PetCase: Decodable { let ok: [String], ok2: [String], bad: [String], wait: [Double] }
        let at: [Int], grain: [[Int]], sums: [Int], edges: [Edge], marks: [Mark], ink: [Ink], pet: PetCase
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
