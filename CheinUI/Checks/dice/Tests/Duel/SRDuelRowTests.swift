import XCTest
@testable import L22StoryRun

/// 加成那一排。标准答案是网页 dice.js 原样跑出来的，见 vectors/DuelRow.json；同一批条目也在 node/DuelRow.mjs 里跑。
final class SRDuelRowTests: XCTestCase {
    private func bonus(_ id: Int, _ kind: DGBonus.Kind, _ value: Int = 1) -> DGBonus { DGBonus(id: id, kind: kind, value: value, spoken: "第 \(id) 样") }
    private func card(_ natural: Int, plus: Int, need: Int, critical: Bool = false) -> DGReceipt {
        let total = critical ? natural : natural + plus
        return DGReceipt(natural: natural, total: total, passed: critical || total >= need, lucky: false, critical: critical, rerolled: false, after: DGStats(hp: 3, stamina: 5, luck: 0))
    }
    private let screens = [(375.0, 667.0), (375, 812), (390, 844), (393, 852), (402, 874), (440, 956)]

    /// 几颗心合成一样，排在最前；别的一样不少，先后照旧。
    func testHeartsMergeAndOrder() {
        let got = SRDuelPiece.merge([bonus(0, .side, 2), bonus(1, .hp), bonus(2, .clue, 2), bonus(3, .hp), bonus(4, .deed), bonus(5, .hp, 2), bonus(6, .deed, 3)])
        XCTAssertEqual(got.map(\.kind), [.hp, .deed, .deed, .clue, .side]); XCTAssertEqual(got.map(\.value), [4, 1, 3, 2, 2])
        XCTAssertEqual(got.map(\.count), [3, 1, 1, 1, 1]); XCTAssertEqual(got[0].spoken, "3 颗心，加 4"); XCTAssertEqual(got[1].spoken, "第 4 样")
        XCTAssertEqual(SRDuelPiece.merge([]), [])
    }

    func testSitsUnderTheDie() {
        let web = [530.1624, 658.3744, 688.087, 695.5103, 715.915, 791.8634]
        for (s, top) in zip(screens, web) {
            let y = SRDuelRowRule.seat(width: s.0, height: s.1)
            XCTAssertEqual(y, top, accuracy: 0.001, "\(s)"); XCTAssertLessThanOrEqual(y + SRDuelRowRule.height, s.1 - 20)
        }
        XCTAssertEqual(SRDuelRowRule.seat(centre: 590, radius: 40, height: 844), 670, "骰子再小也按 58 算")
        XCTAssertEqual(SRDuelRowRule.seat(centre: 700, radius: 90, height: 844), 752, "离屏底至少留 92")
    }

    /// 八样以内图不缩；再多也不出屏、不叠。
    func testManyPiecesStayOnScreen() {
        for (width, _) in screens { for n in 1...14 {
            let slot = SRDuelRowRule.slot(count: n, width: width), k = SRDuelRowRule.shrink(slot: slot)
            XCTAssertLessThanOrEqual(slot * Double(n), width + 1e-9); XCTAssertLessThanOrEqual(SRDuelRowRule.box * k, slot + 1e-9)
            if n <= 8 { XCTAssertEqual(k, 1, "\(width) \(n)") }
        } }
        XCTAssertEqual(SRDuelRowRule.slot(count: 3, width: 390), 58); XCTAssertEqual(SRDuelRowRule.slot(count: 8, width: 375), 46.875); XCTAssertEqual(SRDuelRowRule.slot(count: 2, width: 320), 52)
    }

    /// 掷出 7：几样、一共加几、门槛、第几毫秒交给输赢。
    func testHandoffMatchesTheWeb() {
        let web: [(count: Int, plus: Int, need: Int, ms: Double)] = [
            (0, 0, 5, 321), (0, 0, 7, 330), (0, 0, 8, 460), (0, 0, 13, 270),
            (1, 3, 5, 1304), (1, 3, 10, 1690), (1, 3, 11, 1560), (1, 3, 16, 1350),
            (3, 6, 5, 1624), (3, 6, 13, 2010), (3, 6, 14, 1880), (3, 6, 19, 1670),
            (4, 7, 5, 1724), (4, 7, 14, 2110), (4, 7, 15, 1980), (4, 7, 20, 1770),
            (8, 11, 5, 2284), (8, 11, 18, 2670), (8, 11, 19, 2540), (8, 11, 24, 2330)
        ]
        for w in web {
            let t = SRDuelRowPlan(receipt: card(7, plus: w.plus, need: w.need), count: w.count, need: w.need, kind: .mid).times(reduced: false)
            XCTAssertEqual(t.handoff * 1000, w.ms, accuracy: 0.1, "\(w)"); XCTAssertEqual(t.land.count, w.count)
        }
    }

    func testTwentyFirstAndBare() {
        let twenty = SRDuelRowPlan(receipt: card(20, plus: 5, need: 22, critical: true), count: 4, need: 22, kind: .end)
        XCTAssertEqual(twenty.course, .twenty); XCTAssertFalse(twenty.crosses); XCTAssertEqual(twenty.times(reduced: false).handoff, 0.26, accuracy: 1e-9); XCTAssertTrue(twenty.times(reduced: false).go.isEmpty)
        XCTAssertEqual(SRDuelRowPlan(receipt: card(20, plus: 0, need: 22, critical: true), count: 0, need: 22, kind: .end).times(reduced: false).handoff, 0.424, accuracy: 1e-9)
        XCTAssertEqual(SRDuelRowPlan(receipt: card(9, plus: 0, need: 11), count: 0, need: 11, kind: .first).times(reduced: false).handoff, 0.18, accuracy: 1e-9)
    }

    /// 越过门槛的那一下多停一口气；减弱动态一步不少，只是不等。
    func testBreathAndReducedMotion() {
        let near = SRDuelRowPlan(receipt: card(7, plus: 5, need: 12), count: 4, need: 12, kind: .mid), t = near.times(reduced: false)
        XCTAssertTrue(near.crosses); XCTAssertEqual(t.merge! - t.land.last!, 0.46, accuracy: 1e-9)
        let sure = SRDuelRowPlan(receipt: card(7, plus: 5, need: 5), count: 4, need: 5, kind: .mid), s = sure.times(reduced: false)
        XCTAssertFalse(sure.crosses); XCTAssertEqual(s.merge! - s.land.last!, 0.2, accuracy: 1e-9)
        let r = near.times(reduced: true)
        XCTAssertEqual(r.go, r.land); XCTAssertEqual(r.land.count, 4); XCTAssertEqual(r.merge, r.total); XCTAssertEqual(r.handoff, 0.63, accuracy: 1e-9)
    }

    func testPlusHangsOnTheShoulderAndDivesIn() {
        let die = (x: 195.0, y: 590.0, radius: 76.0), p = SRDuelRowRule.dock(die, width: 390)
        XCTAssertEqual(p.x, 272.52, accuracy: 1e-9); XCTAssertEqual(p.y, 520.08, accuracy: 1e-9)
        XCTAssertEqual(SRDuelRowRule.target(die, width: 390).x, 286.52, accuracy: 1e-9)
        XCTAssertEqual(SRDuelRowRule.dock((x: 380, y: 590, radius: 76), width: 390).x, 350, "靠边也不出屏"); XCTAssertEqual(SRDuelRowRule.target((x: 380, y: 590, radius: 76), width: 390).x, 360)
        let end = SRDuelRowRule.merge(1), into = SRDuelRowRule.plus(die, width: 390, inward: end.inward)
        XCTAssertEqual(into.x, 195, accuracy: 1e-9); XCTAssertEqual(into.y, 590, accuracy: 1e-9); XCTAssertEqual(end.scale, 0.45, accuracy: 1e-9); XCTAssertEqual(end.opacity, 0, accuracy: 1e-9)
        XCTAssertEqual(SRDuelRowRule.pop(0.5), 1.28, accuracy: 1e-9); XCTAssertEqual(SRDuelRowRule.pop(1), 1, accuracy: 1e-9)
    }

    func testFourWaysToFly() {
        let web: [(look: DGLook, dx: Double, dy: Double, u: Double, x: Double, y: Double, scale: Double, opacity: Double)] = [
            (.stardust, 120, -160, 0.3, 34.5561, -9.6225, 1.1631, 1),
            (.stardust, 120, -160, 0.7, 117.767, -106.588, 0.9893, 1),
            (.stardust, -90, -200, 0.3, -16.1998, -6.8414, 1.1631, 1),
            (.stardust, -90, -200, 0.7, -88.0348, -97.8285, 0.9893, 1),
            (.paper, 120, -160, 0.3, 83.037, -45.1791, 1.1631, 1),
            (.paper, 120, -160, 0.7, 119.576, -148.322, 0.9893, 1),
            (.paper, -90, -200, 0.3, -73.5809, -53.1189, 1.1631, 1),
            (.paper, -90, -200, 0.7, -88.3611, -176.989, 0.9893, 1),
            (.survival, 120, -160, 0.3, 80, -62.8337, 1.1631, 1),
            (.survival, 120, -160, 0.7, 120, -106.667, 0.9893, 1),
            (.survival, -90, -200, 0.3, -60, -74.9507, 1.1631, 1),
            (.survival, -90, -200, 0.7, -90, -133.333, 0.9893, 1),
            (.cyber, 120, -160, 0.3, 45.6746, -23.566, 1.1631, 1),
            (.cyber, 120, -160, 0.7, 120, -88, 0.9893, 1),
            (.cyber, -90, -200, 0.3, -28.4487, -24.4077, 1.1631, 1),
            (.cyber, -90, -200, 0.7, -90, -110, 0.9893, 1)
        ]
        for w in web {
            let p = SRDuelRowRule.flight(w.look, w.u, dx: w.dx, dy: w.dy)
            XCTAssertEqual(p.x, w.x, accuracy: 0.001, "\(w)"); XCTAssertEqual(p.y, w.y, accuracy: 0.001, "\(w)"); XCTAssertEqual(p.scale, w.scale, accuracy: 0.001); XCTAssertEqual(p.opacity, w.opacity, accuracy: 0.001)
        }
    }
}
