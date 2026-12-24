// check.sh 现在不带 Enter/，不挡一下会让别的组也编不过。带上以后用 DICE_SWIFT_FLAGS="-Xswiftc -DENTER_CHECK" 打开。
#if canImport(UIKit) || ENTER_CHECK
import CoreGraphics
import XCTest
@testable import L22StoryRun

final class SREntrancePaperTests: XCTestCase {
    private typealias Path = SREntrancePaperPath
    private let size = CGSize(width: 390, height: 844), box = CGRect(x: 45, y: 191, width: 300, height: 450)

    func testHeadAndTail() {
        for s in [size, CGSize(width: 320, height: 568), CGSize(width: 440, height: 956)] {
            XCTAssertEqual(Path.pose(at: Path.length, in: s), SREntrancePose())
            let first = Path.pose(at: 0, in: s), last = Path.pose(at: Path.length - 0.01, in: s)
            XCTAssertLessThan(first.scale, 0.35)
            XCTAssertEqual(last.scale, 1, accuracy: 1e-3); XCTAssertEqual(last.x, 0, accuracy: 0.05); XCTAssertEqual(last.y, 0, accuracy: 0.05); XCTAssertEqual(last.light, 1, accuracy: 1e-3)
        }
        // 头一格：卡合着，页面四片都平躺着，灯还没打上来；末一格以前这一层已经让开。
        XCTAssertEqual(Path.fold(at: 0), 0); XCTAssertEqual(Path.lit(at: 0), 0); XCTAssertEqual(Path.seen(at: 0), 0)
        XCTAssertTrue(Path.flaps(at: 0, in: size, ticket: box).allSatisfy { $0.turn == 0 })
        XCTAssertEqual(Path.bare(at: Path.length), 1)
        // 头一格票在哪，画出来就在哪。
        let c = Path.camera(at: 0, in: size, ticket: box), f = DGCamera(width: 390, height: 844).focal
        XCTAssertEqual(c.line + (c.y - 0) * f / c.z, 641, accuracy: 0.01); XCTAssertEqual(c.line + (c.y - 15) * f / c.z, 191, accuracy: 0.01)
    }

    /// 毫秒数照 in-paper.js 抄的；下面几行是把网页的算式用 node 跑出来的数：
    /// 毫秒、卡几度、树晃、云晃、镜头高、镜头远、俯仰、正中那条线、灯、暗纸的天亮几成。
    func testMatchesTheWeb() {
        XCTAssertEqual([Path.fall, Path.stand, Path.inside, Path.hand, Path.open, Path.length], [440, 1400, 2050, 3000, 4240, 4500])
        let web: [[Double]] = [
            [0, 0.0000, 0.00000, 0.00000, 15.7000, 20.1000, 0.0000, 170.000, 1.1200, 0.0000],
            [440, 17.0000, 0, 0, 15.7000, 20.2000, 0.0000, 170.000, 1.1200, 0.0000],
            [900, 27.0147, -0.00943, -0.01029, 14.2832, 20.4597, -2.4469, 226.558, 1.1200, 0.0000],
            [1080, 41.4274, -0.01214, -0.01240, 12.7936, 20.0557, -3.4747, 257.793, 1.1200, 0.0000],
            [1400, 90.0000, -0.00770, -0.01250, 8.1546, 17.9931, -5.0166, 330.465, 1.1200, 0.0000],
            [1475, 86.7836, 0.10345, 0.04332, 7.2280, 17.1540, -4.7489, 347.881, 1.1200, 0.0000],
            [1720, 90.0000, -0.04101, 0.01300, 4.7000, 13.2000, -2.0000, 405.000, 1.1200, 0.0000],
            [2050, 90.0000, 0.00037, -0.00892, 2.9500, 8.4000, 0.0000, 455.000, 1.1200, 0.0000],
            [2500, 90.0000, -0.00012, -0.00113, 2.3276, 4.5067, 0.0000, 450.742, 1.1200, 0.0000],
            [3000, 90.0000, -0.00107, -0.00354, 2.0800, 1.3523, 0.0000, 372.556, 1.1200, 0.0284],
            [3350, 90.0000, -0.00107, -0.00354, 1.8600, -0.1842, 0.0000, 320.308, 1.0367, 0.2622],
            [3750, 90.0000, -0.00107, -0.00354, 1.6000, -1.3228, 0.0000, 273.658, 0.7089, 0.6538],
            [4100, 90.0000, -0.00107, -0.00354, 1.4400, -1.8412, 0.0000, 254.998, 0.3086, 0.9305],
            [4240, 90.0000, -0.00107, -0.00354, 1.4027, -1.9394, 0.0000, 251.508, 0.1341, 0.9871],
            [4400, 90.0000, -0.00107, -0.00354, 1.3764, -1.9921, 0.0000, 249.668, 0.0116, 1.0000],
            [4500, 90.0000, -0.00107, -0.00354, 1.3714, -2.0000, 0.0000, 249.400, 0.0062, 1.0000],
        ]
        for w in web {
            let t = w[0], c = Path.camera(at: t, in: size, ticket: box), sway = Path.sway(at: t), name = "\(t)"
            XCTAssertEqual(Path.fold(at: t), w[1], accuracy: 1e-3, name)
            XCTAssertEqual(sway.tree, w[2], accuracy: 1e-4, name); XCTAssertEqual(sway.cloud, w[3], accuracy: 1e-4, name)
            XCTAssertEqual(c.y, w[4], accuracy: 1e-3, name); XCTAssertEqual(c.z, w[5], accuracy: 1e-3, name)
            XCTAssertEqual(c.pitch, w[6], accuracy: 1e-3, name); XCTAssertEqual(c.line, w[7], accuracy: 1e-2, name)
            XCTAssertEqual(Path.lamp(at: t, z: c.z), w[8], accuracy: 1e-3, name); XCTAssertEqual(Path.day(at: t, isLight: false), w[9], accuracy: 1e-3, name)
        }
    }

    /// hand 那一刻，门扇最里头那条边（x=±1，z=-1.72）刚好出画，哪种宽都一样。
    func testDoorLeavesAtTheHandover() {
        for s in [CGSize(width: 320, height: 568), CGSize(width: 375, height: 812), size, CGSize(width: 430, height: 932)] {
            let w = Double(s.width) * 0.77, c = Path.camera(at: Path.hand, in: s, ticket: CGRect(x: Double(s.width) * 0.115, y: Double(s.height) * 0.226, width: w, height: w * 1.5))
            let edge = DGCamera(width: Double(s.width), height: Double(s.height)).focal / (c.z + 1.72)
            XCTAssertGreaterThan(edge, Double(s.width) / 2); XCTAssertLessThan(edge, Double(s.width) / 2 + 3)
        }
    }

    /// 任何一刻都有亮的东西：要么票夹页、卡还在，要么灯或天亮着，要么真的那一屏已经露出来。镜头一路往里，不停。
    func testNeverBlankAndNeverStops() {
        var last = Double.infinity
        for ms in stride(from: 0.0, through: Path.length, by: 50) {
            let c = Path.camera(at: ms, in: size, ticket: box), pose = Path.pose(at: ms, in: size)
            for isLight in [false, true] { XCTAssertTrue(ms < Path.hand || Path.lamp(at: ms, z: c.z) > 0.5 || Path.day(at: ms, isLight: isLight) > 0.5, "\(ms)") }
            // 灯下偏暖：红不低于绿，绿不低于蓝，谁都不会黑掉；走到头是本来的颜色
            XCTAssertGreaterThanOrEqual(pose.tint.x, pose.tint.y); XCTAssertGreaterThanOrEqual(pose.tint.y, pose.tint.z); XCTAssertGreaterThanOrEqual(pose.tint.z, 0.44)
            if ms >= 1000 { XCTAssertLessThan(c.z, last, "\(ms)"); last = c.z }
        }
        XCTAssertEqual(Path.pose(at: Path.length, in: size).tint, SIMD3(1, 1, 1))
    }

    func testBackwardsIsTheSame() {
        let times = Array(stride(from: 0.0, through: Path.length, by: 37))
        func one(_ ms: Double) -> [SIMD4<Float>] {
            let c = Path.camera(at: ms, in: size, ticket: box), sway = Path.sway(at: ms), pose = Path.pose(at: ms, in: size)
            return SREntrancePaperCard.flaps(at: ms, in: size, ticket: box) + [SIMD4(Float(c.y), Float(c.z), Float(c.pitch), Float(c.line)), SIMD4(Float(sway.tree), Float(sway.cloud), Float(pose.scale), Float(pose.y))]
        }
        XCTAssertEqual(times.map(one), Array(times.reversed().map(one).reversed()))
    }

    /// 哪扇窗亮，和网页 in-paper.js 的 card() 用 node 跑出来的一样，照剪的先后；别的一片都不动。
    func testWindowsMatchTheWeb() throws {
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try XCTUnwrap(CGContext(data: nil, width: 60, height: 90, bitsPerComponent: 8, bytesPerRow: 240, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let dye = SREntrancePaperDye(cover: try XCTUnwrap(context.makeImage()))
        func card(_ route: String) -> SREntrancePaperCard { SREntrancePaperCard(dye: dye, radius: Path.corner, route: route) }
        for (route, web) in [("9900001", "0110111001110111011111111010111111"), ("42", "1000011001111110101111011000111110"), ("", "0101001111011110011111111110101101")] {
            XCTAssertEqual(card(route).windows.map { $0 ? "1" : "0" }.joined(), web, route)
        }
        XCTAssertEqual(SREntrancePaperCard(dye: dye, radius: Path.corner).windows, card("9900001").windows)
        // 换一条路线，每个角还在原来的地方：山、树、房子不变，只有窗的颜色变
        let a = card("9900001").corners, b = card("42").corners
        XCTAssertEqual(a.count, b.count)
        for i in stride(from: 0, to: min(a.count, b.count), by: 3) where a[i] != b[i] { return XCTFail("第 \(i / 3) 个角挪了") }
    }

    /// 封面是一整块颜色、或者全透明，也剪得出一张卡；合上的时候没有一片伸到卡外面。
    func testAnyCover() throws {
        for alpha in [0.0, 1.0] {
            let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
            let context = try XCTUnwrap(CGContext(data: nil, width: 60, height: 90, bitsPerComponent: 8, bytesPerRow: 240, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.setFillColor(red: 0.2, green: 0.5, blue: 0.8, alpha: alpha)
            context.fill(CGRect(x: 0, y: 0, width: 60, height: 90))
            let card = SREntrancePaperCard(dye: SREntrancePaperDye(cover: try XCTUnwrap(context.makeImage())), radius: Path.corner)
            XCTAssertEqual(card.corners.count % 9, 0); XCTAssertGreaterThan(card.corners.count, 9000)
            for i in stride(from: 0, to: card.corners.count, by: 3) {
                let p = card.corners[i]
                XCTAssertTrue(p.x.isFinite && p.y.isFinite && p.z.isFinite && p.w.isFinite)
                XCTAssertLessThanOrEqual(p.z < -50 ? p.y : p.y + p.z, 15.01)
            }
        }
    }
}
#endif
