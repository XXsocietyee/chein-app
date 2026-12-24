import XCTest
@testable import L22StoryRun

/// 界面用的几何和颜色。同一批条目也在 node/Duel.mjs 里跑。
final class SRDuelLayoutTests: XCTestCase {
    private let sizes = [(375.0, 667.0), (375, 812), (393, 852), (402, 874), (440, 956)]
    private var cameras: [DGCamera] { sizes.map { DGCamera(width: $0.0, height: $0.1) } }
    private let radius = SRDieGeometry.radius

    private func die(_ c: DGCamera, x: Double = 0) -> DGGround { DGGround(distance: c.distance(atScreenY: c.line(0.93)), x: x) }

    func testScreenToGroundRoundTrip() {
        for var c in cameras { for push in [-9.0, 0, 0.5] { for pan in [-1.5, 0] {
            c.push = push; c.pan = pan
            let spot = DGGround(distance: 16, x: 1.2), h = SRDieGeometry.inner * radius, p = c.project(spot, height: h)
            let back = SRDuelLayout.ground(x: p.x, y: p.y, height: h, camera: c)
            XCTAssertEqual(back.distance, 16, accuracy: 1e-6); XCTAssertEqual(back.x, 1.2, accuracy: 1e-6)
        } } }
    }

    /// 横杠和纸条出来以后，骰子整颗露在上面。
    func testCameraBacksOffUntilTheDieIsClear() {
        for c in cameras { for top in [c.height - 300, c.height - 220] {
            let d = die(c).distance, back = SRDuelLayout.pullBack(camera: c, dieDistance: d, dieRadius: radius, top: top)
            let bottom = c.horizon + (DGCamera.eye + radius * 0.35) * c.focal / (d + back)
            XCTAssertTrue(bottom <= top - 14 || back >= 18, "\(c.width)×\(c.height)")
        } }
    }

    func testPetNeverStandsInFrontOfItsDie() {
        for c in cameras {
            let d = c.distance(atScreenY: c.line(0.40)) - 5, rival = DGGround(distance: d, x: c.width * d / c.focal * 0.25), home = SRDuelLayout.home(c)
            XCTAssertEqual(SRDuelLayout.clear(home, rival: rival, rivalRadius: radius * 1.34, camera: c), home, "平常站的地方不用让")
            for closer in stride(from: 5.0, through: 14, by: 0.5) {
                let spot = SRDuelLayout.clear(DGGround(distance: home.distance - closer, x: home.x), rival: rival, rivalRadius: radius * 1.34, camera: c)
                guard spot.distance <= rival.distance else { continue }
                XCTAssertLessThan(c.project(spot).x, c.project(rival).x - radius * 1.34 * c.scale(at: rival.distance), "\(c.width) \(closer)")
            }
        }
    }

    /// 纸条从宠物脚前推到手里：不压骰子，最后正好立在中间，不出画。
    func testCluePaper() {
        for c in cameras { for x in [-1.8, 0, 1.8] { for paper in [(width: min(334, c.width - 48), height: 80.0), (width: min(334, c.width - 48), height: 190.0)] {
            let home = SRDuelLayout.home(c), endY = c.height - 106 - paper.height / 2
            let path = SRDuelCluePath(camera: c, home: home, from: home, die: die(c, x: x), dieRadius: radius, paper: paper, endY: endY)
            var now = c; now.push = -path.back; now.pan = path.pan
            XCTAssertLessThanOrEqual(path.pan, 0)
            let laid = path.pose(pet: path.second, push: 0, camera: now), d = now.project(die(c, x: x))
            let dieLeft = d.x - radius * d.scale, paperRight = laid.x + laid.scale * paper.width / 2
            XCTAssertLessThanOrEqual(paperRight, dieLeft + 1, "\(c.width)×\(c.height) x=\(x)")
            XCTAssertGreaterThan(laid.x - laid.scale * paper.width / 2, -20)
            let held = path.pose(pet: path.second, push: 1, camera: now)
            XCTAssertEqual(held.x, c.width / 2, accuracy: 1e-9); XCTAssertEqual(held.y, endY, accuracy: 1e-9)
            XCTAssertEqual(held.scale, 1, accuracy: 1e-9); XCTAssertEqual(held.tilt, 0, accuracy: 1e-9); XCTAssertEqual(held.degrees, -1.2, accuracy: 1e-9)
        } } }
    }

    func testBar() {
        for c in cameras { for points in 6...20 {
            let bar = SRDuelBar(points: points, available: c.width - 48)
            XCTAssertLessThanOrEqual(bar.left * 2 + bar.unit * Double(points) + SRDuelBar.gap * 2, bar.width + 1e-9); XCTAssertGreaterThanOrEqual(bar.left, -1e-9)
            for hp in 1...5 { for stamina in 1...10 where (0...5).contains(points - hp - stamina) {
                let s = DGStats(hp: hp, stamina: stamina, luck: points - hp - stamina), h = bar.handles(s), tags = bar.tags(s)
                XCTAssertGreaterThanOrEqual(h.second - h.first, 44, "两个把手各占 44，不叠"); XCTAssertGreaterThanOrEqual(h.first, 22); XCTAssertLessThanOrEqual(h.second, bar.width - 20)
                XCTAssertEqual(bar.value(at: h.first, handle: 0), hp); XCTAssertEqual(bar.value(at: h.second, handle: 1), hp + stamina)
                XCTAssertEqual(bar.nearest(to: h.first, stats: s), 0); XCTAssertEqual(bar.nearest(to: h.second, stats: s), 1)
                XCTAssertGreaterThan(tags[1] - tags[0], 80); XCTAssertGreaterThan(tags[2] - tags[1], 80); XCTAssertGreaterThanOrEqual(tags[0], 33); XCTAssertLessThanOrEqual(tags[2], bar.width - 33)
                // 图形不压在把手的柱子上。
                for i in 0..<points { for x in [h.first, h.second] { XCTAssertGreaterThan(abs(bar.center(i, s).x - x), 21) } }
            } }
        } }
        XCTAssertEqual(SRDuelBar.sway(0), 0); XCTAssertEqual(SRDuelBar.sway(0.5), 0, accuracy: 1e-9); XCTAssertEqual(SRDuelBar.sway(3), 0)
        XCTAssertGreaterThan(SRDuelBar.sway(0.5 + 1.3 * 0.35), 5)
    }

    /// 骰子碎开到全部落定不超过一秒半；三个数加起来一直等于落下来几点；拨了以后光点流到新的位置。
    func testGrains() {
        let square = SRDuelGlyph.points(46) { (8..<40).contains($0) && (8..<40).contains($1) }
        XCTAssertEqual(square.count, 46); XCTAssertTrue(square.allSatisfy { abs($0.x) <= 0.5 && abs($0.y) <= 0.5 })
        let shapes = [DGStat.hp: square, .stamina: square, .luck: square]
        for points in [6, 9, 13, 20] {
            let stats = SRDeal.initial(points: points), bar = SRDuelBar(points: points, available: 342)
            var g = SRDuelGrains(bar: bar, stats: stats, isLight: false, shapes: shapes, seed: 5), t = 0.0, formed = 0
            g.origin = (24, 640)
            XCTAssertEqual(g.step(0.1), 0, "没碎以前不动")
            g.burst(x: 195, y: 560, radius: 66)
            while !g.isLive, t < 3 {
                formed += g.step(1.0 / 120); t += 1.0 / 120
                XCTAssertEqual(g.counted.hp + g.counted.stamina + g.counted.luck, formed)
            }
            XCTAssertLessThan(t, 1.5); XCTAssertGreaterThan(t, 0.6); XCTAssertEqual(g.counted, stats); XCTAssertEqual(formed, points)
            for _ in 0..<240 { _ = g.step(1.0 / 120) }
            let next = SRDeal.move(handle: 0, to: stats.hp + 1, stats: stats, points: points)
            g.touch(); g.deal(next, isStill: false)
            for _ in 0..<240 { _ = g.step(1.0 / 120) }
            for grain in g.grains { let to = g.home(grain); XCTAssertEqual(grain.x, to.x, accuracy: 0.5); XCTAssertEqual(grain.y, to.y, accuracy: 0.5); XCTAssertEqual(grain.stat, SRDuelBar.stat(grain.point, next)) }
            g.leave(isStill: false); for _ in 0..<40 { _ = g.step(1.0 / 120) }
            XCTAssertEqual(g.gone, 1); g.comeBack(); XCTAssertEqual(g.gone, 0)
        }
    }

    func testLeadAndFlights() {
        XCTAssertEqual(SRDuelLead.pose(at: -1).opacity, 0); XCTAssertEqual(SRDuelLead.pose(at: .infinity).opacity, 1)
        XCTAssertEqual(SRDuelLead.pose(at: 0.96).y, 0, accuracy: 1e-9); XCTAssertEqual(SRDuelLead.pose(at: 0.96 * 0.58).y, -0.09, accuracy: 1e-6)
        XCTAssertEqual(SRDuelLead.delay(line: 1, index: 2), 0.45 + 7 * 0.042, accuracy: 1e-9)
        for x in stride(from: 0.0, through: 1, by: 0.05) { XCTAssertLessThanOrEqual(SRDuelLead.curve(x), SRDuelLead.curve(min(1, x + 0.05)) + 1e-9) }
        let a = SRDuelLayout.arrive(1, from: (300, 400, 34), to: (190, 660)); XCTAssertEqual(a.x, 190); XCTAssertEqual(a.y, 660, accuracy: 1e-9); XCTAssertEqual(a.scale, 1, accuracy: 1e-9)
        let b = SRDuelLayout.depart(1, from: (190, 660, 66), to: (300, 400, 34)); XCTAssertEqual(b.x, 300); XCTAssertEqual(b.y, 400, accuracy: 1e-9); XCTAssertEqual(b.scale, 34.0 / 140, accuracy: 1e-9)
    }

    func testStrayDieIsBroughtBack() {
        XCTAssertEqual(SRDuelLayout.astray(x: 200, width: 390), 0)
        XCTAssertEqual(SRDuelLayout.astray(x: 340, width: 390), 80, accuracy: 1e-9)
        XCTAssertEqual(SRDuelLayout.astray(x: 60, width: 390), -70, accuracy: 1e-9)
    }

    /// 没掷完按返回：从骰子现在的位置和大小起，正好缩进故事里那个字后面。
    func testRetreatIsTheArrivalBackwards() {
        let die = (x: 190.0, y: 660.0, radius: 90.0), home = (x: 300.0, y: 400.0, width: 34.0)
        let a = SRDuelLayout.retreat(0, from: die, to: home), b = SRDuelLayout.retreat(1, from: die, to: home)
        XCTAssertEqual(a.x, 190, accuracy: 1e-9); XCTAssertEqual(a.y, 660, accuracy: 1e-9); XCTAssertEqual(a.scale, 90 / 66, accuracy: 1e-9)
        XCTAssertEqual(b.x, 300, accuracy: 1e-9); XCTAssertEqual(b.y, 400, accuracy: 1e-9); XCTAssertEqual(b.scale, 34 / 140, accuracy: 1e-9); XCTAssertEqual(b.degrees, 0, accuracy: 1e-9)
    }

    /// 结尾输了，它那颗被推到哪：网页 win.js 的 nudge 跑出来的，见 vectors/Duel.json。
    func testPushedDieStopsWhereTheWebDoes() {
        let web: [(w: Double, h: Double, right: Bool, die: DGGround, to: DGGround)] = [
            (390, 844, true, DGGround(distance: 17.92766703628252, x: -2.5), DGGround(distance: 25.994198, x: 2.703666)),
            (390, 844, true, DGGround(distance: 17.92766703628252, x: 2.5), DGGround(distance: 30.511455, x: 5.373719)),
            (390, 844, false, DGGround(distance: 17.92766703628252, x: 0), DGGround(distance: 25.994198, x: -3.953666)),
            (440, 956, true, DGGround(distance: 16.783569802025028, x: 2.5), DGGround(distance: 28.495989, x: 4.984733))]
        for p in web {
            let c = DGCamera(width: p.w, height: p.h), d = c.distance(atScreenY: c.line(0.40)) - 5
            let rival = DGGround(distance: d, x: (p.right ? 1 : -1) * p.w * d / c.focal * 0.25)
            guard let to = SRDuelLayout.pushed(rival: rival, rivalRadius: radius * 1.34, isRight: p.right, die: p.die, dieRadius: radius, camera: c) else { XCTFail("推不动"); continue }
            XCTAssertEqual(to.distance, p.to.distance, accuracy: 1e-5); XCTAssertEqual(to.x, p.to.x, accuracy: 1e-5)
        }
        let c = DGCamera(width: 390, height: 844), here = DGGround(distance: 20, x: 0)
        XCTAssertNil(SRDuelLayout.pushed(rival: here, rivalRadius: radius * 1.34, isRight: true, die: here, dieRadius: radius, camera: c), "已经挨着就不推")
    }

    func testSmallTimings() {
        var at = 0.0
        let beats = (0..<7).map { n -> [Double] in let b = SRDuelLayout.creepBeat(n); at += b.wait; return [(at * 10).rounded() / 10, Double(b.step)] }
        XCTAssertEqual(beats, [[0.7, 1], [1.4, 2], [2.1, 3], [2.8, 4], [3.5, 5], [5, 5], [6.5, 5]])
        XCTAssertEqual(SRDuelLayout.farewell(since: nil, now: 9), 0.26)
        XCTAssertEqual(SRDuelLayout.farewell(since: 9, now: 9.1), 0.16, accuracy: 1e-9)
        XCTAssertEqual(SRDuelLayout.farewell(since: 9, now: 12), 0)
        XCTAssertEqual(SRDuelLayout.heldHeat(charge: 0), 0.14); XCTAssertEqual(SRDuelLayout.heldHeat(charge: 1.1), 0.84, accuracy: 1e-9)
        XCTAssertEqual(SRDuelLayout.pace(5, distance: 3), 20)
        XCTAssertEqual(SRDuelLead.back(0), 0); XCTAssertEqual(SRDuelLead.back(1), 1)
        XCTAssertLessThan(SRDuelLead.back(0.2), SRDuelLead.curve(0.2))
    }

    /// 加成排不下时每格收多窄：网页在浏览器里量的，见 vectors/Duel.json 的 rows。
    func testCrowdedRowShrinksLikeTheWeb() {
        func widths(_ hearts: Int, _ deeds: Int, _ width: Double) -> [Double] {
            let kinds = Array(repeating: DGBonus.Kind.hp, count: hearts) + Array(repeating: .deed, count: deeds) + [.clue], n = kinds.count
            return SRDuelLayout.rowWidths(kinds.map { SRDuelType.rowPiece($0, count: n, hasSlip: true) }, gap: SRDuelType.rowGap(n), available: width - 48)
        }
        XCTAssertEqual(widths(4, 1, 390), [28, 28, 28, 28, 42, 46], "放得下就不动")
        let web: [(Int, Int, Double, Double, Double)] = [(3, 4, 390, 41.02, 44.92), (5, 4, 390, 34.86, 44.55), (5, 5, 390, 28.98, 37.05), (4, 3, 375, 40.53, 44.39), (5, 4, 375, 32.02, 40.92), (5, 5, 375, 28, 28)]
        for (hearts, deeds, width, deed, clue) in web {
            let got = widths(hearts, deeds, width)
            XCTAssertEqual(got[0], 28); XCTAssertEqual(got[hearts], deed, accuracy: 0.05, "\(width) \(hearts) \(deeds)"); XCTAssertEqual(got[hearts + deeds], clue, accuracy: 0.05, "\(width) \(hearts) \(deeds)")
        }
        XCTAssertEqual(SRDuelLayout.rowWidths([], gap: 7, available: 342), [])
    }

    /// 刚进来那半秒：东西先低一截、宠物小一半，收好以后一点不剩。
    func testEntrySettles() {
        XCTAssertEqual(SRDuelLayout.entry(0), 1); XCTAssertEqual(SRDuelLayout.entry(0.06), 1); XCTAssertEqual(SRDuelLayout.entry(0.84), 0.0299, accuracy: 0.0001); XCTAssertEqual(SRDuelLayout.entry(2), 0)
        XCTAssertEqual(SRDuelLayout.entryDrop(1, height: 844), 49.4, accuracy: 1e-9)
        let camera = DGCamera(width: 390, height: 844), tall = 186 / camera.scale(at: SRDuelLayout.home(camera).distance)
        XCTAssertEqual(SRDuelLayout.entryScale(1, height: 844, tall: tall), 0.4737, accuracy: 0.001); XCTAssertEqual(SRDuelLayout.entryScale(0, height: 844, tall: tall), 1)
        // 网页量到脚低 22 点那一帧，身高是 139.3。
        XCTAssertEqual(SRDuelLayout.entryScale(22 / 49.4, height: 844, tall: tall) * 186 * 0.98, 139.3, accuracy: 1)
    }

    /// 按钮上的字 ≥ 4.5，五色乘四套全过。
    func testContrast() {
        for look in DGLook.allCases { for palette in DGPalette.allCases {
            let ink = SRDuelInk.make(look: look, palette: palette)
            XCTAssertGreaterThanOrEqual(SRDieSkin.contrast(ink.ink, ink.bg), 4.5, "\(look) \(palette)")
            XCTAssertGreaterThanOrEqual(SRDieSkin.contrast(ink.ink, ink.panel), 4.5, "\(look) \(palette)")
        } }
        XCTAssertGreaterThanOrEqual(SRDieSkin.contrast(SRDuelInk.paper, SRDuelInk.paperInk), 4.5)
    }
}
