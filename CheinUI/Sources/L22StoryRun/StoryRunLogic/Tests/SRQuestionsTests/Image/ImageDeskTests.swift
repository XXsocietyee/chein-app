import SRCore
import SRSkins
import XCTest
@testable import SRQuestions

/// 选图：场、着色器的数、成品和整套流程。期望值在 ImageCases.swift，由 node 从原型跑出来。
final class ImageDeskTests: XCTestCase {
    private struct Cases: Decodable {
        struct Cells: Decodable { let n: Int, at: [[Int]] }
        struct Ring: Decodable { let look: Look, n: Int, at: [[Int]] }
        struct Seen: Decodable { struct Step: Decodable { let steps: Int, at: [[Int]] }; let look: Look, out: [Step] }
        struct Broken: Decodable { struct Step: Decodable { let t: Double, n: Int, at: [[Int]] }; let look: Look, out: [Step] }
        struct Tone: Decodable { let k: Int, out: [Double] }
        struct Pet: Decodable { let ok: [String], ok2: [String], bad: [String], waitBad: Double }
        let ratios: [Double], top: Double, bottom: Double, grain: [[Int]], ring: [Ring], seen: [Seen], drips: [[Double]], shards: [[Double]], broken: [Broken], tone: [Tone], pens: [[String]], pet: Pet
    }
    private func cases() throws -> Cases { try JSONDecoder().decode(Cases.self, from: Data(ImageCases.json.utf8)) }
    private func path(_ c: Cases, _ look: Look) -> [QZLoop.Dot] {
        var photo = QZImageLayout(ratios: c.ratios, context: QZContext(look: look, top: c.top, bottom: c.bottom)).photos[1]
        photo.tilt = 0
        return QZLoop.around(photo, 1, look: look)
    }
    private func field(_ look: Look) -> QZImageField { QZImageField(width: 390, height: 844, look: look, reduced: false) }
    private func close(_ a: Int, _ b: UInt8, _ tag: String) { XCTAssertLessThanOrEqual(abs(a - Int(b)), 1, tag) }

    // MARK: 和原型一个数

    func testGrainIsThePrototypes() throws {
        for q in try cases().grain { close(q[1], QZImageGrain.shared.cloud[q[0]], "云 \(q[0])"); close(q[2], QZImageGrain.shared.speck[q[0]], "颗粒 \(q[0])") }
    }
    func testClosedLoopFieldIsThePrototypes() throws {
        let c = try cases()
        for r in c.ring {
            var f = field(r.look); f.close(path(c, r.look))
            for q in r.at { let v = f.cell(q[0], q[1]); close(q[2], v.stroke, "\(r.look) \(q)"); close(q[3], v.along, "\(r.look) \(q)") }
        }
    }
    func testSeenPlacesFadeLikeThePrototypes() throws {
        for s in try cases().seen {
            var f = field(s.look), done = 0; let r: Double = s.look == .paper ? 27 : 25
            f.wet(120, 300, r, 1); f.wet(141.5, 306.25, r, 1)
            for step in s.out { while done < step.steps { f.dry(1.0 / 60); done += 1 }; for q in step.at { close(q[2], f.cell(q[0], q[1]).seen, "\(s.look) \(step.steps) \(q)") } }
            if s.look == .cyber { XCTAssertFalse(f.isWet, "灯走了就暗") }
        }
    }
    func testBrokenLoopIsThePrototypes() throws {
        let c = try cases()
        for b in c.broken {
            let Q = path(c, b.look); var f = field(b.look)
            for i in 1..<Q.count { f.line(Q[i - 1], Q[i], 0.5, 0.5) }
            // 从哪几处淌是一串伪随机数，两边的 sin 差一点点就全不同，所以用原型的那几道
            if b.look == .paper { f.drips = c.drips.map { .init(x: $0[0], y: $0[1], start: $0[1], length: $0[2], width: $0[3], delay: $0[4], speed: $0[5], phase: $0[6]) } }
            for step in b.out {
                if b.look == .paper { f.run(step.t) } else { f.crumble(Q, step.t) }
                for q in step.at { close(q[2], f.cell(q[0], q[1]).stroke, "\(b.look) \(step.t) \(q)") }
            }
        }
        let made = QZImageField.shards(path(c, .survival)); XCTAssertEqual(made.count, c.shards.count)
        for (a, b) in zip(made, c.shards) { for (x, y) in zip([a.x, a.y, Double(a.dots.count), a.delay, a.drift, a.spin, a.gravity], b) { XCTAssertEqual(x, y, accuracy: 0.001) } }
    }
    func testDripsStartOnTheLoopAndKeepApart() throws {
        let Q = path(try cases(), .paper), made = QZImageField.drips(Q)
        XCTAssertFalse(made.isEmpty); XCTAssertLessThanOrEqual(made.count, 11)
        for (i, d) in made.enumerated() {
            XCTAssertTrue(Q.contains { $0.x == d.x && $0.y == d.y }); XCTAssertTrue((14...76).contains(d.length)); XCTAssertTrue((1...2.5).contains(d.width))
            for e in made[(i + 1)...] { XCTAssertGreaterThanOrEqual(abs(d.x - e.x), 9) }
        }
        XCTAssertTrue(QZImageField.drips([]).isEmpty); XCTAssertTrue(QZImageField.shards([]).isEmpty)
    }
    func testToneAndPenAndPet() throws {
        let c = try cases(), lights: [(Int) -> Int] = [{ $0 % 256 }, { 30 + $0 % 20 }, { 200 + $0 % 9 }, { ($0 * 37) % 97 }, { $0 < 40 ? 250 : 12 }]
        for t in c.tone { let a = QZImageTone(lights: (0..<2304).map { Double(lights[t.k]($0)) / 255 }); XCTAssertEqual(a.low, t.out[0], accuracy: 0.001); XCTAssertEqual(a.high, t.out[1], accuracy: 0.001); XCTAssertEqual(a.gamma, t.out[2], accuracy: 0.002) }
        func rgba(_ s: String) -> RGBA { RGBA(UInt32(s.dropFirst(), radix: 16) ?? 0) }
        for p in c.pens {
            var skin = Skin.of(try XCTUnwrap(Look(rawValue: p[0])), .standard); skin.ground = rgba(p[1]); skin.accent = rgba(p[2])
            skin.isLight = skin.ground.r > 0.5
            XCTAssertEqual(QZImageScene.pen(skin), rgba(p[3]), p.joined(separator: " "))
        }
        XCTAssertEqual(QZImageScene.pen(.of(.cyber, .blue)), Skin.of(.cyber, .blue).neon)
        XCTAssertEqual(QZImagePet.cue.right, c.pet.ok); XCTAssertEqual(QZImagePet.cue.rightAfterMiss, c.pet.ok2); XCTAssertEqual(QZImagePet.cue.wrong, c.pet.bad); XCTAssertEqual(QZImagePet.cue.waitWrong, c.pet.waitBad)
    }
    func testAtlasKeepsEveryPhotoApart() {
        for n in 1...8 { for side in [1100, 2048] {
            let ratios = (0..<n).map { [1.5, 0.45, 2.2, 1, 0.7][$0 % 5] }, m = QZImageAtlasMap(ratios: ratios, side: side)
            for (i, r) in m.photos.enumerated() {
                XCTAssertEqual(r.width / r.height, ratios[i], accuracy: 0.001); XCTAssertGreaterThanOrEqual(r.x, 11.9); XCTAssertGreaterThanOrEqual(r.y, 11.9)
                XCTAssertLessThanOrEqual(r.x + r.width, Double(m.width) - 11.9); XCTAssertLessThanOrEqual(r.y + r.height, Double(m.noiseY) - 11.9)
                for q in m.photos[(i + 1)...] { XCTAssertTrue(r.x + r.width + 20 <= q.x || r.y + r.height + 20 <= q.y || q.x + q.width + 20 <= r.x, "\(n) 张") }
            }
            XCTAssertGreaterThanOrEqual(m.width, 1028); XCTAssertEqual(m.height - m.noiseY, 514)
        } }
    }

    // MARK: 整套流程

    /// 题的画面加外壳那一半：把事件喂给 `QZSession`，和真的外壳一样。
    private struct Table {
        var desk: QZImageDesk, session: QZSession, context: QZContext, now = 0.0, events: [QZEvent] = [], sent: [QZSession.Request] = []
        init(_ look: Look = .paper, reduced: Bool = false, question: QZQuestion = QZSamples.short(.image), width: Double = 390, ratios: [Double] = [1.5, 0.75, 1]) {
            session = QZSession(question: question); session.entered()
            context = QZContext(look: look, reduced: reduced, width: width)
            guard case let .image(items) = question.body else { fatalError("不是选图") }
            desk = QZImageDesk(items: items, ratios: items.indices.map { ratios[$0 % ratios.count] }, context: context, height: 844, phase: session.phase)
        }
        mutating func hear(_ list: [QZEvent]) {
            events += list
            for event in list {
                switch event {
                case .touched: session.touched()
                case let .submit(p): if let r = session.submit(p, now: now) { sent.append(r) } else { context.refusals += 1 }
                default: break
                }
            }
            if !list.isEmpty { let more = desk.sync(phase: session.phase, refusals: context.refusals); events += more }
        }
        mutating func run(_ s: Double) { for _ in 0..<Int(s * 60) { now += 1.0 / 60; hear(desk.tick(1.0 / 60)) } }
        mutating func circle(_ i: Int, share: Double = 1.05) {
            let r = desk.layout.photos[i], n = 80
            func at(_ k: Int) -> QZPoint { let a = -1.9 + Double(k) / Double(n) * share * .pi * 2, m = max(abs(cos(a)), abs(sin(a))), f = 0.9 + 0.1 / m; return r.world(cos(a) / m * f * (1 + 11 / r.halfWidth), sin(a) / m * f * (1 + 11 / r.halfHeight)) }
            hear(desk.down(x: at(0).x, y: at(0).y)); for k in 1...n { hear(desk.move(x: at(k).x, y: at(k).y)); run(1.0 / 60) }; hear(desk.up())
        }
        mutating func answer(_ v: QZVerdict) { if let r = sent.last { session.receive(v, for: r.id, now: now) }; events += desk.sync(phase: session.phase, refusals: context.refusals) }
        func count(_ e: QZEvent) -> Int { events.filter { $0 == e }.count }
        var scene: [Float] { desk.scene(tones: [], map: QZImageAtlasMap(ratios: desk.layout.photos.map { $0.halfWidth / $0.halfHeight }), height: 844, pixel: 1.0 / 3).values }
    }

    func testCirclingSubmitsAPayloadTheSessionTakes() {
        for look in Look.allCases { for reduced in [false, true] {
            var t = Table(look, reduced: reduced); t.run(0.3); t.circle(1)
            XCTAssertEqual(t.sent.map(\.payload), [.pick(index: 1, optionID: "o2")], "\(look)"); XCTAssertEqual(t.session.phase, .sending)
            XCTAssertEqual(t.count(.dragging(true)), 1); XCTAssertEqual(t.count(.dragging(false)), 1); XCTAssertEqual(t.count(.feel(.snap)), 1)
            XCTAssertEqual(t.desk.voices[1].value, "圈着，等结果")
            t.run(3); XCTAssertEqual(t.count(.feel(.right)) + t.count(.feel(.wrong)), 0, "等的时候看不出对错"); XCTAssertEqual(t.scene[2], 0); XCTAssertEqual(t.scene[3], 0)
            t.answer(QZVerdict(.right)); t.run(3)
            XCTAssertEqual(t.count(.settled), 1); XCTAssertEqual(t.count(.feel(.right)), 1); XCTAssertTrue(t.desk.isSettled); XCTAssertEqual(t.desk.loop?.optionID, "o2"); XCTAssertEqual(t.desk.voices[1].value, "圈对了")
        } }
    }
    func testNotClosingTakesItBack() { var t = Table(); t.circle(0, share: 0.5); t.run(1); XCTAssertTrue(t.sent.isEmpty); XCTAssertTrue(t.desk.board.stroke.isEmpty); XCTAssertEqual(t.desk.field.cell(200, 400).stroke, 0); XCTAssertEqual(t.count(.dragging(false)), 1) }
    func testWrongThenAgain() {
        for look in Look.allCases {
            var t = Table(look); t.circle(0); t.answer(QZVerdict(.wrong)); XCTAssertEqual(t.count(.feel(.wrong)), 1); t.run(0.3); XCTAssertGreaterThan(t.scene[3], 0)
            t.run(2); XCTAssertEqual(t.desk.voices[0].value, "圈过，不是这张"); XCTAssertEqual(t.count(.touched), 0); XCTAssertFalse(t.desk.canRefit, "圈过就不再重排")
            t.circle(2); XCTAssertEqual(t.count(.touched), 1); XCTAssertEqual(t.sent.map(\.payload), [.pick(index: 0, optionID: "o1"), .pick(index: 2, optionID: "o3")], "\(look)")
        }
    }
    func testEndedIsPlayedAsWrong() {
        for look in Look.allCases {
            var t = Table(look); t.circle(1); t.answer(QZVerdict(.ended, reply: "就到这里")); XCTAssertEqual(t.count(.feel(.wrong)), 1); t.run(0.3); XCTAssertGreaterThan(t.scene[3], 0); XCTAssertEqual(t.count(.settled), 0)
            XCTAssertTrue(t.desk.choose(0).isEmpty); t.run(3)
            XCTAssertEqual(t.count(.settled), 1, "\(look)"); XCTAssertEqual(t.count(.feel(.right)), 0); XCTAssertTrue(t.desk.isSettled); XCTAssertNil(t.desk.loop); XCTAssertEqual(t.scene[2], 0)
            XCTAssertEqual(t.desk.voices[1].value, "圈过，不是这张"); XCTAssertEqual(t.sent.count, 1)
        }
    }
    func testBlankFollowsTheSkin() {
        for look in Look.allCases { for palette in Palette.allCases {
            let s = Skin.of(look, palette), b = QZImageScene.blank(s)
            for (v, a, z) in [(b.r, s.ground.r, s.ink.r), (b.g, s.ground.g, s.ink.g), (b.b, s.ground.b, s.ink.b)] { XCTAssertEqual(v, a + (z - a) * 0.47, accuracy: 1e-9) }
            XCTAssertNotEqual(b, s.ground); XCTAssertNotEqual(b, s.ink)
        } }
    }
    func testReducedDemoIsQuietAndStays() { var t = Table(.paper, reduced: true); t.run(10); XCTAssertEqual(t.desk.board.stroke.count, 66); XCTAssertTrue(t.desk.isQuiet); XCTAssertTrue(t.sent.isEmpty); t.circle(1); XCTAssertEqual(t.sent.count, 1) }
    func testOfflineKeepsTheLoopAndResendsTheSame() {
        var t = Table(); t.circle(1); let first = t.sent[0], loop = t.desk.board.stroke
        t.session.offline(first.id); t.events += t.desk.sync(phase: t.session.phase, refusals: 0); t.run(4)
        XCTAssertEqual(t.desk.board.stroke, loop); XCTAssertEqual(t.desk.ink, 0.42); XCTAssertEqual(t.desk.voices[1].value, "圈着，没送到"); XCTAssertTrue(t.desk.isQuiet)
        XCTAssertTrue(t.desk.down(x: 200, y: 400).isEmpty, "没送到时不能再画")
        XCTAssertEqual(t.session.resend(), first); t.events += t.desk.sync(phase: t.session.phase, refusals: 0); XCTAssertGreaterThan(t.desk.ink, 0.6)
        t.answer(QZVerdict(.right)); t.run(3); XCTAssertEqual(t.count(.settled), 1); XCTAssertEqual(t.sent.count, 1)
    }
    func testRefusedLetsGoWithoutAMark() {
        var t = Table(); t.circle(1); t.session.refused(t.sent[0].id, retryAt: t.now + 1); t.context.refusals += 1
        t.events += t.desk.sync(phase: t.session.phase, refusals: t.context.refusals); t.run(0.6); XCTAssertTrue(t.desk.board.stroke.isEmpty); XCTAssertEqual(t.desk.board.spoiled, [0, 0, 0])
        // 冷却没完又圈了一次：外壳没收，也放开
        var again = t; again.now = 0; again.hear(again.desk.choose(0)); XCTAssertEqual(again.sent.count, 1); XCTAssertFalse(again.desk.board.isWaiting)
        t.run(1.5); t.circle(1); XCTAssertEqual(t.sent.count, 2); XCTAssertEqual(t.count(.feel(.wrong)), 0)
    }
    func testVoiceOverCanDoItAll() {
        var t = Table(); XCTAssertEqual(t.desk.voices.map(\.label), ["第 1 张，门口", "第 2 张，窗台", "第 3 张，楼梯"]); XCTAssertEqual(Set(t.desk.voices.map(\.value)), [""])
        t.hear(t.desk.choose(0)); t.answer(QZVerdict(.wrong)); t.hear(t.desk.choose(1)); XCTAssertEqual(t.count(.touched), 1); XCTAssertEqual(t.sent.count, 2); t.answer(QZVerdict(.right)); t.run(3); XCTAssertEqual(t.count(.settled), 1)
    }
    func testSystemTakingTheHandAwayIsNotAnAnswer() { var t = Table(); let p = t.desk.layout.photos[0]; t.hear(t.desk.down(x: p.x - p.halfWidth - 10, y: p.y)); for k in 1...20 { t.hear(t.desk.move(x: p.x - p.halfWidth - 10, y: p.y - Double(k) * 3)) }; t.hear(t.desk.up(cancelled: true)); t.run(1); XCTAssertTrue(t.sent.isEmpty); XCTAssertTrue(t.desk.board.stroke.isEmpty); XCTAssertEqual(t.count(.dragging(false)), 1) }
    func testNothingMovesUntilTheShellSaysGo() { var d = QZImageDesk(items: [QZItem(id: "a", text: ""), QZItem(id: "b", text: "")], ratios: [1, 1], context: QZContext(look: .paper), height: 844, phase: .entering); for _ in 0..<60 { XCTAssertTrue(d.tick(1.0 / 60).isEmpty) }; XCTAssertEqual(d.board.time, 0); XCTAssertTrue(d.down(x: 200, y: 400).isEmpty); XCTAssertTrue(d.choose(0).isEmpty) }

    // MARK: 给画面的

    func testSceneHasEveryPhotoInPlace() {
        for look in Look.allCases { for w in [375.0, 393, 402, 440] { for q in [QZSamples.short(.image), QZSamples.longest(.image)] {
            let t = Table(look, question: q, width: w), v = t.scene, photos = t.desk.layout.photos
            XCTAssertEqual(v.count, QZImageScene.first + photos.count * QZImageScene.each); XCTAssertTrue(v.allSatisfy(\.isFinite)); XCTAssertEqual(Int(v[32]), photos.count); XCTAssertEqual(v[24], Float(w)); XCTAssertEqual(v[26], Float(w / 2))
            for (i, p) in photos.enumerated() { let k = QZImageScene.first + i * QZImageScene.each; XCTAssertEqual(v[k], Float(p.x)); XCTAssertEqual(v[k + 3], Float(p.halfHeight)); XCTAssertEqual(v[k + 8], Float(p.tilt)) }
            for voice in t.desk.voices { XCTAssertGreaterThanOrEqual(voice.frame.x, 4); XCTAssertLessThanOrEqual(voice.frame.x + voice.frame.width, w - 4) }
        } } }
    }
    /// 做题时停下的样子和外壳接着摆的成品，图落在同一处。
    func testKeepsakeTakesOverWithoutAJump() throws {
        for look in Look.allCases { for w in [375.0, 393, 440] { for i in 0..<3 { for reply in ["", "带子走到头，又自己倒了回去。\n里面有人说了一句。"] {
            var t = Table(look, width: w); t.circle(i); t.answer(QZVerdict(.right, reply: reply)); t.run(3); let loop = try XCTUnwrap(t.desk.loop), still = QZImageStill(loop, context: t.context), v = t.scene, place = QZImageStill.place(loop, context: t.context), top = place.y
            let s = still.scene(tone: QZImageTone(), map: QZImageAtlasMap(ratios: [1], side: 1100), skin: t.context.skin, pixel: 1.0 / 3).values, tag = "\(look) \(w) 第 \(i) 张"
            XCTAssertEqual(v[12], s[12], accuracy: 0.01, tag); XCTAssertEqual(v[10], s[10], accuracy: 0.5, tag); XCTAssertEqual(v[11], s[11] + Float(top), accuracy: 0.5, tag)
            XCTAssertEqual(s[2], 3); XCTAssertEqual(s[4], 0); XCTAssertEqual(Int(s[32]), i + 1); XCTAssertEqual(Int(s[19]), i); XCTAssertLessThanOrEqual(still.height, 484.01, tag); XCTAssertGreaterThanOrEqual(still.inset, 0)
            XCTAssertTrue(loop.isSound); XCTAssertEqual(try JSONDecoder().decode(QZImageLoop.self, from: JSONEncoder().encode(loop)), loop)
            XCTAssertEqual(place.height, still.height, accuracy: 0.001)
            if !reply.isEmpty { XCTAssertEqual(place.y, max(100, t.context.bottom - 694) - 12, accuracy: 0.001, tag + " 有回应就贴着上沿") }
        } } } }
    }
    func testWaitingBreathesAndUnsentHolds() {
        var t = Table(.stardust); t.circle(0); var seen: [Double] = []; for _ in 0..<150 { t.run(1.0 / 60 + 0.001); seen.append(t.desk.ink) }; XCTAssertLessThan(seen.min() ?? 1, 0.7); XCTAssertGreaterThan(seen.max() ?? 0, 0.95)
        var r = Table(.stardust, reduced: true); r.circle(0); r.run(1); XCTAssertEqual(r.desk.ink, 0.72); XCTAssertTrue(r.desk.isQuiet)
        var c = Table(.cyber); c.circle(0); c.run(0.2); let a = c.scene[16]; c.run(0.4); XCTAssertNotEqual(a, c.scene[16], "光沿着灯管走")
    }
    func testQuietOnlyWhenNothingMoves() { var t = Table(.paper); XCTAssertFalse(t.desk.isQuiet, "先示范"); var quiet = false; for _ in 0..<900 where !quiet { t.run(1.0 / 60 + 0.001); quiet = t.desk.isQuiet }; XCTAssertTrue(quiet); let p = t.desk.layout.photos[0]; t.hear(t.desk.down(x: p.x, y: p.y)); XCTAssertFalse(t.desk.isQuiet) }
    func testPetStaysUnderThePhotos() {
        for n in 2...6 { for look in Look.allCases { let l = QZImageLayout(ratios: Array(repeating: 1.33, count: n), context: QZContext(look: look)), s = QZImagePet.petSpot(l); XCTAssertEqual(s.scale, 0.72); XCTAssertTrue((0...50).contains(s.sink)); XCTAssertEqual(s.right, 8) } }
        var full = QZImageLayout(ratios: [1, 1], context: QZContext(look: .paper)); full.photos[1].y = full.bottom - full.photos[1].halfHeight; XCTAssertEqual(QZImagePet.petSpot(full).sink, 50, accuracy: 0.001)
        // 有底部横条的屏不变；没有的只剩 20 点，往下多藏 24 ÷ 0.72
        let foot = full.bottom; XCTAssertEqual(QZImagePet.petSpot(full, screen: foot + 44).sink, 50, accuracy: 0.001); XCTAssertEqual(QZImagePet.petSpot(full, screen: foot + 20).sink, 50 + 24 / 0.72, accuracy: 0.001)
    }
}
