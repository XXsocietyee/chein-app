import SRCore
import SRSkins
import XCTest
@testable import SRQuestions

/// 期望值来自原型源码（SortingCases，和 node 检查同一份）。
final class SortingPictureTests: XCTestCase {
    private struct Cases: Decodable {
        struct PetLines: Decodable { var right: [String], again: [String], wrong: [String], waitRight: Double, waitWrong: Double }
        struct Spot: Decodable { var bottom: Double, want: Double }
        struct Ink: Decodable { var look: Look, bg: String, ink: String, sheet: [Double], text: [Double], warm: [Double]?, wash: [Double]?, boost: Double? }
        struct Strip: Decodable {
            var look: Look, bins: [String], items: [String], at: [Int], traces: [[Double]]
            var top: Double, bottom: Double, size: Double, rows: [[Double]], lines: [[[Double]]]
        }
        struct Trace: Decodable { var top: Double, bottom: Double, path: [[Double]], want: [Double] }
        var pet: PetLines, spots: [Spot], room: Double, inks: [Ink], strips: [Strip], sig: Trace
    }
    private func cases() throws -> Cases { try JSONDecoder().decode(Cases.self, from: Data(SortingCases.json.utf8)) }
    private let measure: QZSortingLayout.Measure = { t, s, _ in t.reduce(0.0) { $0 + ($1.isASCII ? 0.55 : 1.0) * s } }
    private func parts(_ q: QZQuestion) -> ([QZItem], [QZItem]) { if case let .sorting(b, i) = q.body { (b, i) } else { ([], []) } }
    private func color(_ hex: String) -> RGBA { RGBA(UInt32(hex.dropFirst(), radix: 16) ?? 0) }
    private func same(_ a: RGBA, _ b: [Double]?, _ what: String) {
        guard let b else { return }
        // 原型每混一次就把颜色收成整数，差不超过两格
        for (x, y) in zip([a.r, a.g, a.b], b) { XCTAssertEqual(x, y, accuracy: 2.01 / 255, what) }
    }
    private func question(_ count: Int) -> QZQuestion {
        var q = QZSamples.short(.sorting)
        let names = ["甲", "乙", "丙", "丁"].prefix(count).enumerated().map { QZItem(id: "b\($0.offset + 1)", text: $0.element) }
        q.body = .sorting(bins: names, items: parts(q).1)
        return q
    }

    func testPetAndColorsMatchThePrototype() throws {
        let c = try cases()
        XCTAssertEqual(QZSortingPet.cue, QZPetCue(right: c.pet.right, rightAfterMiss: c.pet.again, wrong: c.pet.wrong, waitRight: c.pet.waitRight, waitWrong: c.pet.waitWrong))
        for s in c.spots { XCTAssertEqual(QZSortingPet.spot(bottom: s.bottom, screen: 844).bottom, s.want, accuracy: 1e-6) }
        XCTAssertEqual(QZContext(look: .paper, top: 150).sortingDesk.top, 150 + c.room, accuracy: 1e-6)
        for i in c.inks {
            var skin = Skin.of(i.look, .standard)
            skin.ground = color(i.bg); skin.ink = color(i.ink)
            skin.isLight = skin.ground.r * 0.3 + skin.ground.g * 0.59 + skin.ground.b * 0.11 > 0.5
            let k = QZSortingInk(skin), name = "\(i.look) \(i.bg)"
            same(k.sheet, i.sheet, name); same(k.text, i.text, name); same(k.warm, i.warm, name); same(k.wash, i.wash, name)
            if let boost = i.boost { XCTAssertEqual(k.boost, boost, accuracy: 1e-6) }
        }
    }

    func testTraceMatchesThePrototype() throws {
        let c = try cases().sig
        let path = c.path.map { QZSortingBoard.Point(x: $0[0], y: $0[1], time: 0, along: 0) }
        let got = QZSortingStrips.trace(path, top: c.top, bottom: c.bottom)
        XCTAssertEqual(got.count, c.want.count)
        for (a, b) in zip(got, c.want) { XCTAssertEqual(a, b, accuracy: 0.02) }
    }

    func testStripsMatchThePrototype() throws {
        for c in try cases().strips {
            let bins = c.bins.enumerated().map { QZItem(id: "b\($0.offset)", text: $0.element) }
            let items = c.items.enumerated().map { QZItem(id: "i\($0.offset)", text: $0.element) }
            var placement: [String: String] = [:]
            for (i, k) in c.at.enumerated() { placement["i\(i)"] = "b\(k)" }
            let p = QZSortingStrips.picture(bins: bins, items: items, placement: placement, traces: c.traces, context: QZContext(look: c.look, top: c.top - 18), measure: measure)
            XCTAssertEqual(p.bottom, c.bottom, accuracy: 0.01)
            XCTAssertEqual(p.labels.first { !$0.isHead }?.size ?? 0, c.size, accuracy: 1e-6)
            XCTAssertEqual(p.labels.first { !$0.isHead }?.y ?? 0, c.rows[0][0] + c.size * 0.7, accuracy: 0.01)
            XCTAssertEqual(p.lines.count, c.lines.count)
            for (line, want) in zip(p.lines, c.lines) {
                XCTAssertEqual(line.count, 61)
                for w in want { XCTAssertEqual(line[Int(w[0])].x, w[1], accuracy: 0.01); XCTAssertEqual(line[Int(w[0])].y, w[2], accuracy: 0.01) }
            }
        }
    }

    func testEverythingFitsAtEveryWidth() {
        for q in [QZSamples.short(.sorting), QZSamples.longest(.sorting), question(3), question(4)] {
            for look in Look.allCases { for width in [375.0, 393, 402, 440] {
                let (bins, items) = parts(q), long = q.id.hasSuffix("long")
                let context = QZContext(look: look, width: width, top: long ? 220 : 150, bottom: 800).sortingDesk, name = "\(q.id) \(look) \(width)"
                let board = QZSortingBoard(bins: bins, items: items, context: context, measure: measure)
                XCTAssertLessThanOrEqual(board.rows.last?.bottom ?? 0, 800, name)
                for (a, b) in zip(board.rows, board.rows.dropFirst()) { XCTAssertLessThan(a.bottom, b.top, name); XCTAssertGreaterThanOrEqual(b.top - a.top, 44, name) }
                guard case let .placement(map) = QZSamples.answer(q.body) else { return XCTFail(name) }
                let made = QZSortingStrips.replay(bins: bins, items: items, placement: map, context: context, measure: measure)
                XCTAssertEqual(made.traces.count, bins.count - 1, name)
                let p = QZSortingStrips.picture(bins: bins, items: items, placement: map, traces: made.traces, context: context, measure: measure)
                XCTAssertLessThanOrEqual(p.bottom, 800, name)
                XCTAssertEqual(p.labels.filter { !$0.isHead }.map(\.text).joined().count, items.map(\.text).joined().count, "字一个不少 " + name)
                for l in p.labels { XCTAssertLessThan(l.x + measure(l.text, l.size, l.isHead), p.right - 6, name) }
                for (a, b) in zip(p.labels, p.labels.dropFirst()) { XCTAssertGreaterThanOrEqual(b.y - a.y, (a.size + b.size) / 2, name) }
            } }
        }
    }

    func testPackedNumbersFollowTheShaderLayout() {
        let (bins, items) = parts(QZSamples.short(.sorting))
        for look in Look.allCases {
            var b = QZSortingBoard(bins: bins, items: items, context: QZContext(look: look), measure: measure)
            for _ in 0..<60 { b.step(1 / 60) }
            for i in b.rows.indices { b.flip(i); if i % 2 == 1 { b.flip(i) } }
            for _ in 0..<120 { b.step(1 / 60) }
            let d = QZSortingPicture(b, dot: 8).packed(), points = b.path.count
            XCTAssertEqual(d.count, 32 + 8 * 4 + points * 4)
            XCTAssertTrue(d.allSatisfy { $0.isFinite })
            XCTAssertEqual(d[21], 4); XCTAssertEqual(d[22], 1); XCTAssertEqual(d[24], 0); XCTAssertEqual(Int(d[25]), points)
            // 着色器靠「从上往下不回头」二分查找
            var last = -Float.infinity
            for k in 0..<points { let y = d[64 + k * 4 + 1]; XCTAssertGreaterThanOrEqual(y, last - 0.01); last = y }
        }
    }

    func testReplayDrawsTheConfirmedSides() {
        let (bins, items) = parts(QZSamples.short(.sorting)), context = QZContext(look: .paper)
        let map = ["i1": "b1", "i2": "b2", "i3": "b1", "i4": "b2"]
        let p = QZSortingStrips.replay(bins: bins, items: items, placement: map, context: context, measure: measure).last
        XCTAssertEqual(p?.bands.map { $0.shift < 0 }, [true, false, true, false], "归左边的往左挪")
        XCTAssertEqual(p?.win, 1); XCTAssertEqual(p?.half.left, -9); XCTAssertEqual(p?.dot, 0)
        // 没送到时只有一轮：线画着，还没分开
        let one = QZSortingStrips.round(0, bins: bins, items: items, done: [:], inside: ["i1"], context: context, measure: measure)
        XCTAssertEqual(one?.picture.win, 0); XCTAssertEqual(one?.trace.count, 61)
        XCTAssertNil(QZSortingStrips.round(1, bins: bins, items: items, done: [:], inside: [], context: context, measure: measure))
    }

    // MARK: 和 QZSession 走一整遍

    private func run(_ b: inout QZSortingBoard, _ seconds: Double) -> [QZSortingBoard.Cue] {
        var out: [QZSortingBoard.Cue] = []
        for _ in 0..<Int(seconds * 60) { b.step(1 / 60); out += b.takeCues() }
        return out
    }
    private func submit(_ b: inout QZSortingBoard, inside: Set<String>) -> QZPayload? {
        for i in b.rows.indices { for _ in 0..<2 where b.rows[i].side != (inside.contains(b.rows[i].id) ? 1 : -1) { b.flip(i) } }
        b.pullApart()
        for case let .submit(p) in b.takeCues() + run(&b, 1) { return p }
        return nil
    }

    func testWholeQuestionWithTheSession() throws {
        for look in Look.allCases { for reduced in [false, true] {
            let q = question(3), (bins, items) = parts(q), name = "\(look) \(reduced)"
            var s = QZSession(question: q), b = QZSortingBoard(bins: bins, items: items, context: QZContext(look: look, reduced: reduced), measure: measure)
            s.entered(); _ = run(&b, 1)
            // 错一次：拽住那句，上面的不用重画
            var r = try XCTUnwrap(s.submit(try XCTUnwrap(submit(&b, inside: ["i1", "i2"])), now: 0), name)
            let wrong = QZVerdict(.wrong, wrongIDs: ["i2"])
            XCTAssertTrue(s.receive(wrong, for: r.id, now: 0)); b.receive(wrong); let stuck = run(&b, 4)
            XCTAssertTrue(stuck.contains(.stuck), name); XCTAssertEqual(b.stage, .draw, name); XCTAssertEqual(b.rows[0].side, 1, name)
            s.touched()
            // 没送到：线还在，重交的是同一份
            r = try XCTUnwrap(s.submit(try XCTUnwrap(submit(&b, inside: ["i1"])), now: 0), name)
            s.offline(r.id); b.setUnsent(true); _ = run(&b, 2)
            XCTAssertTrue(b.isWaiting, name); XCTAssertEqual(s.resend(), r, name); b.setUnsent(false)
            // 这一轮对：断开，进下一轮
            XCTAssertTrue(s.receive(QZVerdict(.step), for: r.id, now: 0)); b.receive(QZVerdict(.step)); b.pullApart()
            XCTAssertTrue(run(&b, 5).contains(.nextRound(1)), name); XCTAssertEqual(s.question.rounds, 1, name)
            r = try XCTUnwrap(s.submit(try XCTUnwrap(submit(&b, inside: ["i3"])), now: 0), name)
            XCTAssertTrue(s.receive(QZVerdict(.right), for: r.id, now: 0)); b.receive(QZVerdict(.right)); b.pullApart()
            XCTAssertTrue(run(&b, 5).contains(.settled), name); XCTAssertTrue(s.phase.isOver, name)
            XCTAssertEqual(b.placement, ["i1": "b1", "i3": "b2", "i2": "b3", "i4": "b3"], name)
        } }
    }

    func testVoiceNeverSaysMoreThanThePlayerDid() {
        let (bins, _) = parts(question(3))
        XCTAssertEqual(QZSortingVoice.side(0, bins: bins, round: 0), "还没分")
        XCTAssertEqual(QZSortingVoice.side(1, bins: bins, round: 0), "甲"); XCTAssertEqual(QZSortingVoice.side(-1, bins: bins, round: 0), "乙、丙")
        XCTAssertEqual(QZSortingVoice.progress(1, 3), "第 2 次，共 2 次"); XCTAssertEqual(QZSortingVoice.progress(0, 2), "")
    }
}
