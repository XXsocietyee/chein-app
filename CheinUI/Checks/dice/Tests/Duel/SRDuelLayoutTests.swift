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
            XCTAssertLessThanOrEqual(bar.left * 2 + bar.unit * Double(points), bar.width + 1e-9); XCTAssertGreaterThanOrEqual(bar.left, 0)
            for hp in 1...5 { for stamina in 1...10 where (0...5).contains(points - hp - stamina) {
                let s = DGStats(hp: hp, stamina: stamina, luck: points - hp - stamina), h = bar.handles(s)
                XCTAssertGreaterThanOrEqual(h.second - h.first, 26 - 1e-9); XCTAssertGreaterThanOrEqual(h.first, 0); XCTAssertLessThanOrEqual(h.second, bar.width)
                XCTAssertEqual(bar.value(at: bar.left + Double(hp) * bar.unit), hp)
                XCTAssertEqual(bar.nearest(to: h.first - 1, stats: s), 0); XCTAssertEqual(bar.nearest(to: h.second + 1, stats: s), 1)
                XCTAssertEqual(SRDuelBar.counted(points, s), s)
                for n in 0...points { let k = SRDuelBar.counted(n, s); XCTAssertEqual(k.hp + k.stamina + k.luck, n) }
            } }
            XCTAssertEqual(bar.landed(at: 0), 0); XCTAssertEqual(bar.landed(at: bar.pourTime), points)
            XCTAssertLessThan(bar.pourTime, 0.96)
            for i in 0..<points {
                XCTAssertNil(bar.pose(i, at: bar.leaves(i) - 0.001, dx: 40, dy: -200))
                let first = bar.pose(i, at: bar.leaves(i), dx: 40, dy: -200)!, last = bar.pose(i, at: .infinity, dx: 40, dy: -200)!
                XCTAssertEqual(first.x, 40, accuracy: 1e-9); XCTAssertEqual(first.y, -200, accuracy: 1e-9)
                XCTAssertEqual(last.x, 0); XCTAssertEqual(last.y, 0); XCTAssertEqual(last.scaleX, 1); XCTAssertEqual(last.scaleY, 1)
            }
        } }
    }

    func testLeadAndFlights() {
        XCTAssertEqual(SRDuelLead.pose(at: -1).opacity, 0); XCTAssertEqual(SRDuelLead.pose(at: .infinity).opacity, 1)
        XCTAssertEqual(SRDuelLead.pose(at: 0.96).y, 0, accuracy: 1e-9); XCTAssertEqual(SRDuelLead.pose(at: 0.96 * 0.58).y, -0.09, accuracy: 1e-6)
        XCTAssertEqual(SRDuelLead.delay(line: 1, index: 2), 0.45 + 7 * 0.042, accuracy: 1e-9)
        for x in stride(from: 0.0, through: 1, by: 0.05) { XCTAssertLessThanOrEqual(SRDuelLead.curve(x), SRDuelLead.curve(min(1, x + 0.05)) + 1e-9) }
        let a = SRDuelLayout.arrive(1, from: (300, 400, 34), to: (190, 660)); XCTAssertEqual(a.x, 190); XCTAssertEqual(a.y, 660, accuracy: 1e-9); XCTAssertEqual(a.scale, 1, accuracy: 1e-9)
        let b = SRDuelLayout.depart(1, from: (190, 660, 66), to: (300, 400, 34)); XCTAssertEqual(b.x, 300); XCTAssertEqual(b.y, 400, accuracy: 1e-9); XCTAssertEqual(b.scale, 34.0 / 140, accuracy: 1e-9)
        XCTAssertEqual(SRDuelLayout.hintSlide(0), 0); XCTAssertEqual(SRDuelLayout.hintSlide(SRDuelLayout.hintLength), 0, accuracy: 1e-9)
    }

    /// 按钮上的字 ≥ 4.5，掷完那颗小骰子上的数字 ≥ 3，五色乘四套全过。
    func testContrast() {
        for look in DGLook.allCases { for palette in DGPalette.allCases {
            let ink = SRDuelInk.make(look: look, palette: palette)
            XCTAssertGreaterThanOrEqual(SRDieSkin.contrast(ink.ink, ink.bg), 4.5, "\(look) \(palette)")
            XCTAssertGreaterThanOrEqual(SRDieSkin.contrast(ink.ink, ink.panel), 4.5, "\(look) \(palette)")
            for outcome in [DGDieLight.passed, .failed, .lucky] { let c = ink.die.result(outcome); XCTAssertGreaterThanOrEqual(SRDieSkin.contrast(c.number, outcome == .lucky ? c.facet : c.body), 3, "\(look) \(palette) \(outcome)") }
        } }
        XCTAssertGreaterThanOrEqual(SRDieSkin.contrast(SRDuelInk.paper, SRDuelInk.paperInk), 4.5)
    }
}
