import XCTest
@testable import L22StoryRun

/// 星尘进场的时间表。标准答案是跑网页定稿 hole-a.js（提交 c131c6b1）的 cam、ZZ、OLD、rays 得到的。
final class EnterStardustTests: XCTestCase {
    private let path = SREntranceStardustPath.self
    private let sizes = [CGSize(width: 390, height: 844), CGSize(width: 320, height: 568), CGSize(width: 440, height: 956)]
    private let length = SREntranceStardustPath.touch

    func testBothEnds() {
        for size in sizes {
            XCTAssertEqual(path.pose(at: 0, in: size).light, 0, "还在票夹那一页，底下是黑的")
            XCTAssertEqual(path.pose(at: length, in: size), SREntrancePose())
            let last = path.pose(at: length - 1, in: size)
            XCTAssertEqual(last.scale, 1, accuracy: 0.001)
            XCTAssertEqual(last.y, 0, accuracy: 0.1)
            XCTAssertEqual(last.light, 1, "到位以前就已经全亮，不是最后才淡上来")
        }
    }

    /// 时刻、转了多少、往里掉到哪、张开、躺角、歪头、抬头、绕行、焦距、抽走、拧、散开、断到哪、盘几成。
    func testShotMatchesWeb() {
        let rows: [[Double]] = [
            [0, 0, 4.57, 2.6, 0, 0, 0, 0, 900, 0, 0, 0, -0.6, 0],
            [120, 0.307827, 4.537791, 0.9, 0.710698, -0.441224, 0, 0.748962, 896.247932, 0.011397, 0.033522, 0, -0.6, 0.597638],
            [430, 1.170569, 4.434884, 0.051829, 3.796742, -1.628284, 0, 2.399432, 887.936393, 0.034, 0.1, 0, -0.6, 0.889899],
            [680, 1.939834, 4.330813, 0, 9.555889, -3.388057, 0, 3.74424, 881.166583, 0.016, 0.08, 0.014766, -0.6, 0.989311],
            [1000, 3.052438, 4.165444, 0, 19.386167, -7.165337, 0, 6.010314, 869.85509, 0.075, 0.254382, 0.170689, -0.6, 1],
            [1300, 4.29083, 3.969891, 0, 32.471471, -11.628646, 0, 9.455729, 852.287886, 0.161034, 0.556037, 0.392795, -0.433232, 1],
            [1700, 6.331344, 3.638758, 0, 52.508003, -20.022263, 0, 20.40994, 791.399507, 0.386944, 1.170874, 0.709642, 0.02, 1],
            [2200, 9.617059, 3.107638, 0, 73.646431, -28.974378, 0.777778, 41.859598, 700, 0.78, 2.226036, 1, 0.694513, 1],
            [2600, 12.999941, 2.565345, 0, 80.772727, -35, 3, 68.59068, 643.277712, 0.95, 3.2, 1, 1.75, 1],
            [3000, 17.418452, 1.8515, 0, 81.28, -40.593843, 1.875, 101.770003, 590, 0.95, 3.2, 1, 1.75, 1],
            [3200, 20.205896, 1.373095, 0, 76.96, -43.285191, 0.890625, 121.023216, 564.736842, 0.95, 3.2, 1, 1.75, 1],
            [3400, 23.408684, 0.735638, 0, 72, -46, 0, 140, 540, 0.95, 3.2, 1, 1.75, 1],
        ]
        for row in rows {
            let s = path.shot(at: row[0]), mine = [s.spin, s.fall, s.open, s.tilt, s.roll, s.look, s.orbit, s.focal, s.eat, s.twist, s.shred, s.gone, s.disc]
            for (i, value) in mine.enumerated() { XCTAssertEqual(value, row[i + 1], accuracy: 1e-5, "\(row[0]) 毫秒第 \(i + 1) 个数") }
        }
    }

    func testDropMatchesWeb() {
        let rows = [(3400, 3.8, 3896.6063), (3500, 3.235218, 4198.415), (3700, 2.256889, 4483.4538), (4000, 1.149455, 4789.2396), (4300, 0.440622, 5029.306), (4600, 0.082536, 5321.0539), (4800, 0.004627, 5395.8399), (4880, 0, 5400)]
        for (ms, left, tempo) in rows {
            let d = path.drop(at: Double(ms), in: sizes[0])
            XCTAssertEqual(d.left, left, accuracy: 1e-5)
            XCTAssertEqual(d.tempo, tempo, accuracy: 1e-3)
        }
    }

    /// 离洞多远、洞边的角、天的角、第 140 条光绕了多少角、离正后方多少、反查一弧度。
    func testRaysMatchWeb() {
        let rows = [[40, 0.064179, 3.077414, 5.878609, 3.074548, 0.986514], [5, 0.483361, 2.658231, 9, 2.655756, 0.886527], [1.6, 1.464622, 1.67697, 9, 1.675409, 0.59616], [1.2, 2.057491, 1.084101, 9, 1.083092, 0.394157]]
        for row in rows {
            let r = SREntranceStardustRays(distance: row[0], table: true)
            for (mine, web) in zip([r.hole, r.sky, r.ends[140], r.backs[140], r.seen(1)], row.dropFirst()) { XCTAssertEqual(mine, web, accuracy: 1e-5) }
        }
        let near = SREntranceStardustRays(distance: 5, table: true).table[40 * 256 + 140]
        XCTAssertEqual(near.x, 1.0107, accuracy: 0.001)
        XCTAssertEqual(near.y, 6.3438, accuracy: 0.004)
    }

    /// 掉进洞里一路越来越快；穿过去接着更快，然后一路收，停的时候速度是零。
    func testSpeedOnlyRises() {
        var spin = 0.0, fall = 0.0
        for ms in stride(from: 0.0, to: path.hand, by: 20) {
            let a = path.shot(at: ms), b = path.shot(at: ms + 20)
            XCTAssertGreaterThanOrEqual(b.spin - a.spin, spin - 1e-9, "\(ms)")
            XCTAssertGreaterThanOrEqual(a.fall - b.fall, fall - 1e-9, "\(ms)")
            spin = b.spin - a.spin; fall = a.fall - b.fall
        }
        var last = Double.infinity
        for ms in stride(from: path.hand, to: length, by: 20) {
            let step = path.drop(at: ms, in: sizes[0]).left - path.drop(at: ms + 20, in: sizes[0]).left
            if ms == path.hand { XCTAssertGreaterThan(step, fall, "穿过去不能慢一下") }
            XCTAssertLessThan(step, last); XCTAssertGreaterThan(step, 0, "没有一格停住")
            last = step
        }
        XCTAssertLessThan(last, 0.001)
    }

    func testNeverDarkForLong() {
        var dark = 0
        for ms in 0...Int(length) {
            dark = path.glow(at: Double(ms)) < 0.1 ? dark + 1 : 0
            XCTAssertLessThan(dark, 150, "\(ms)")
        }
        for size in sizes {
            XCTAssertFalse(SREntranceStardustSky().rush(path.hand + 45, in: size).isEmpty, "换过去马上就有星")
        }
    }

    func testBackwardsIsTheSame() {
        let times = stride(from: 0.0, through: length, by: 40).map { $0 }, sky = SREntranceStardustSky(), size = sizes[0]
        let forward = times.map { path.pose(at: $0, in: size) }, stars = times.map { sky.rush(max(path.hand, $0), in: size).map(\.ends) }
        XCTAssertEqual(times.reversed().map { path.pose(at: $0, in: size) }, forward.reversed())
        XCTAssertEqual(times.reversed().map { sky.rush(max(path.hand, $0), in: size).map(\.ends) }, stars.reversed())
    }

    /// 洞的正中最后就是灯，换过去那一格灯不跳；阿蓬的脚一路跟着镜头。
    func testLampMeets() {
        for size in sizes {
            let hole = path.hole(at: path.hand, ticket: CGPoint(x: 60, y: 90), in: size), lamp = path.drop(at: path.hand, in: size).lamp
            XCTAssertEqual(hole.x, lamp.x, accuracy: 1e-9); XCTAssertEqual(hole.y, lamp.y, accuracy: 1e-9)
            let home = path.drop(at: length, in: size).foot
            for ms in stride(from: path.hand, through: length, by: 60) {
                let p = path.pose(at: ms, in: size), foot = path.drop(at: ms, in: size).foot
                XCTAssertEqual(Double(size.width) / 2 + Double(home.x - size.width / 2) * p.scale + p.x, Double(foot.x), accuracy: 1e-6)
                XCTAssertEqual(Double(size.height) / 2 + Double(home.y - size.height / 2) * p.scale + p.y, Double(foot.y), accuracy: 1e-6)
            }
        }
    }

    func testColorComesFromCover() {
        let bare = SREntranceStardustInk.ring(cover: [UInt8](repeating: 0, count: 256 * 256 * 4)).tone
        XCTAssertGreaterThan(bare.z, bare.x); XCTAssertGreaterThan(bare.x, 0.6, "没有封面是银白")
        let red = SREntranceStardustInk.ring(cover: (0..<256 * 256).flatMap { _ in [200, 30, 30, 255] as [UInt8] }).tone
        XCTAssertGreaterThan(red.x, red.z * 2)
    }
}
