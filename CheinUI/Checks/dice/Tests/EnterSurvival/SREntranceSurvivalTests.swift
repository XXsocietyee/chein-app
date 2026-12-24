// check.sh 现在不带 Enter/，不挡一下会让别的组也编不过。带上以后用 DICE_SWIFT_FLAGS="-Xswiftc -DENTER_CHECK" 打开。
#if canImport(UIKit) || ENTER_CHECK
import CoreGraphics
import XCTest
@testable import L22StoryRun

final class SREntranceSurvivalTests: XCTestCase {
    private typealias Path = SREntranceSurvivalPath
    private let size = CGSize(width: 390, height: 844), box = CGRect(x: 45, y: 191, width: 300, height: 450)

    func testHeadAndTail() {
        for s in [size, CGSize(width: 320, height: 568), CGSize(width: 440, height: 956)] {
            XCTAssertEqual(Path.pose(at: Path.length, in: s), SREntrancePose())
            let first = Path.pose(at: 0, in: s), last = Path.pose(at: Path.land - 0.01, in: s)
            XCTAssertLessThan(first.scale, 0.3)
            XCTAssertEqual(last.scale, 1, accuracy: 1e-3); XCTAssertEqual(last.x, 0, accuracy: 0.05); XCTAssertEqual(last.y, 0, accuracy: 0.05)
        }
        // 头一格：六块纸都平躺着，一点没皱没撕；末一格：纸、雨都没了，这一层全让开。
        let sheets = Path.sheets(at: 0, in: size)
        XCTAssertEqual(sheets.count, 6)
        XCTAssertTrue(sheets.allSatisfy { $0[0].y == 0 && $0[4] == .zero && $0[8].x == 0 })
        let end = Path.shot(at: Path.length, in: size)
        XCTAssertTrue(Path.sheets(at: Path.length, in: size).isEmpty)
        XCTAssertEqual(Path.rain(at: Path.length).much, 0)
        XCTAssertEqual(Path.slots(end, Path.ticket(end), box: box, scale: 2)[12].y, 1)
    }

    /// 毫秒数照 in-survival.js 抄的；后面几行是把网页的算式用 node 跑出来的数。
    func testMatchesTheWeb() {
        XCTAssertEqual([Path.near, Path.join, Path.open, Path.land, Path.gone, Path.length], [2400, 2640, 4070, 4420, 4070 + 700, 4070 + 840])
        XCTAssertEqual([Path.swap.from, Path.swap.to], [2060, 2160])
        XCTAssertEqual(Path.rips, [1330, 1250, 1450, 1390, 1480, 1420])
        XCTAssertTrue(Path.sheets(at: Path.join, in: size).isEmpty)
        let web: [(Double, Double, Double, Double, Double, Double, Double, Double)] = [
            (0, 0.40710, 80.994, 0.0000, 0.1000, 0.2079, -16.34, 35.35),
            (600, 0.43211, 88.840, 0.0000, 0.1000, 0.2495, -16.29, 38.51),
            (1250, 0.47292, 98.031, 0.0000, 0.1000, 0.3260, -17.56, 45.11),
            (2060, 0.55519, 107.325, 0.0000, 0.1000, 0.4726, -21.45, 63.42),
            (2400, 0.60481, 110.398, 0.0000, 0.1000, 0.5551, -24.12, 84.42),
            (2640, 0.63995, 112.238, 0.0422, 0.1856, 0.6200, -24.88, 103.87),
            (3200, 0.70779, 115.327, 0.4053, 0.5015, 0.7727, -9.96, 146.84),
            (3800, 0.77472, 117.437, 0.8541, 0.8556, 0.9206, 0.00, 29.88),
            (4300, 0.84112, 118.183, 1.0000, 1.0000, 0.9965, 0.00, -7.12),
        ]
        for w in web {
            let s = Path.shot(at: w.0, in: size), pose = Path.pose(at: w.0, in: size), name = "\(w.0)"
            XCTAssertEqual(s.u, w.1, accuracy: 1e-4, name); XCTAssertEqual(s.z, w.2, accuracy: 2e-3, name)
            XCTAssertEqual(s.dusk, w.3, accuracy: 1e-3, name); XCTAssertEqual(s.wet, w.4, accuracy: 1e-3, name)
            XCTAssertEqual(pose.scale, w.5, accuracy: 1e-3, name); XCTAssertEqual(pose.x, w.6, accuracy: 0.05, name); XCTAssertEqual(pose.y, w.7, accuracy: 0.05, name)
        }
    }

    /// 任何一刻屏幕上都有看得清的东西：要么票夹页还在，要么火、天边的光亮着，要么真的那一屏已经露出来；底下那一屏从不变黑。
    func testNeverBlankAndNeverStops() {
        var last = -1.0
        for ms in stride(from: 0.0, through: Path.length, by: 50) {
            let s = Path.shot(at: ms, in: size), pose = Path.pose(at: ms, in: size), slots = Path.slots(s, Path.ticket(s), box: box, scale: 2)
            let hasPage = !Path.sheets(at: ms, in: size).isEmpty
            XCTAssertTrue(hasPage || slots[5].w > 0.09 || s.dusk == 1, "\(ms)")
            XCTAssertEqual(pose.light, 1)
            let foot = s.look(SIMD3(s.pet.x * Path.unit, 0, s.end + s.pet.distance * Path.unit))
            XCTAssertTrue((0...Double(size.width)).contains(foot.x) && (0...Double(size.height)).contains(foot.y), "\(ms)")
            if ms < Path.land - 100 { XCTAssertGreaterThan(s.z, last, "\(ms)") }
            last = s.z
        }
    }

    func testBackwardsIsTheSame() {
        let times = Array(stride(from: 0.0, through: Path.length, by: 37))
        func all(_ ms: Double) -> [[SIMD4<Float>]] {
            let s = Path.shot(at: ms, in: size), t = Path.ticket(s)
            return [Path.slots(s, t, box: box, scale: 2), Path.loose(s, t, box: box)] + Path.sheets(at: ms, in: size)
        }
        XCTAssertEqual(times.map(all), Array(times.reversed().map(all).reversed()))
    }

    /// 票从纸上那张换成路上那张：两张的正中叠在一起。
    func testTicketsMeet() {
        let s = Path.shot(at: Path.swap.to, in: size), t = Path.ticket(s), there = s.look(t.at), one = Path.loose(s, t, box: box)
        let near = (1000 - Double(one[4].z)) / 1000, x = (Double(one[4].x) + 150 - 195) / near + 195, y = (Double(one[4].y) + 225 - 422) / near + 422
        XCTAssertEqual(x, there.x, accuracy: 0.1); XCTAssertEqual(y, there.y, accuracy: 0.1)
    }
}
#endif
