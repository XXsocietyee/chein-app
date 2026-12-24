// check.sh 还没把 Enter/ 编进来，那边加上以前先不编这一份，免得别的测试跟着编不过。
#if SR_ENTER
import XCTest
@testable import L22StoryRun

/// 对的数都是网页 in-cyber.js（f261f5df）真跑出来的。
final class SREntranceCyberTests: XCTestCase {
    private typealias Path = SREntranceCyberPath
    private let screens = [CGSize(width: 390, height: 844), CGSize(width: 320, height: 568), CGSize(width: 430, height: 932)]
    private func walk(_ size: CGSize) -> Path.Walk { Path.Walk(size: size, ticket: Path.ticket(in: size)) }
    private func camera(_ size: CGSize) -> DGCamera { DGCamera(width: Double(size.width), height: Double(size.height)) }

    func testFirstAndLastPose() {
        for size in screens {
            XCTAssertEqual(Path.lens(at: Path.end, size: size), Path.Lens(), "停下来一定是真的那一屏")
            XCTAssertEqual(Path.lens(at: Path.rest, size: size), Path.Lens())
            XCTAssertEqual(Path.lens(at: Path.rest - 1, size: size).scale, 1, accuracy: 0.001, "最后一格不跳")
            XCTAssertEqual(Path.lens(at: Path.rest - 1, size: size).y, 0, accuracy: 0.2)
            XCTAssertLessThan(Path.lens(at: 0, size: size).scale, size.height < 600 ? 0.22 : 0.2, "开头它在街尽头，很小")
            XCTAssertEqual(Path.air(at: Path.rest, walk: walk(size), camera: camera(size)).calm, 1, accuracy: 1e-9)
        }
    }

    /// 画面本身要在真机上看；这里钉住的是每一刻都有东西可看：票夹页还在、街还亮着，或者底下那一屏已经露出来。
    func testNeverFlatFor150Milliseconds() {
        for size in screens {
            let walk = walk(size), camera = camera(size)
            var flat = 0.0
            for t in stride(from: 0.0, through: Path.end, by: 10) {
                let a = Path.air(at: t, walk: walk, camera: camera), isPage = t < Path.join && -Path.wall - a.y > walk.out
                let street = a.night * (1 - a.calm) * min(1, a.glow * 4), real = a.shown * a.calm
                flat = isPage || street > 0.25 || real > 0.25 ? 0 : flat + 10
                XCTAssertLessThan(flat, 150, "\(size) \(t)")
            }
        }
    }

    func testBackwardsIsTheSame() {
        let size = screens[0], walk = walk(size), camera = camera(size), times = Array(stride(from: 0.0, through: Path.end, by: 20))
        func look(_ t: Double) -> [Double] {
            let a = Path.air(at: t, walk: walk, camera: camera), l = Path.lens(at: t, size: size)
            return [a.y, a.bob, a.rise, a.glow, a.spread, a.night, a.clear, a.fog, a.calm, a.wet, a.rain, a.slant, a.shown, a.lamp, l.scale, l.y, Path.gap(at: t), Path.glare(at: t)]
        }
        XCTAssertEqual(times.map(look), Array(times.reversed().map(look).reversed()))
    }

    func testTimetable() {
        XCTAssertEqual([Path.open, Path.rise, Path.step, Path.stand, Path.pass, Path.door, Path.join, Path.back, Path.stride, Path.rest, Path.end], [440, 880, 210, 640, 2070, 2250, 2370, 2460, 2900, 4274, 4294])
        let web: [(turn: Int, at: Double, tilt: Double, lit: Double)] = [(0, 900, -1.556648, 0.000000), (0, 1200, -0.714893, 0.000000), (0, 1500, -0.002793, 0.216625), (0, 1700, 0.019309, 1.000000), (0, 1800, 0.002153, 1.000000), (1, 900, -1.560000, 0.000000), (1, 1200, -1.458615, 0.000000), (1, 1500, -0.369315, 0.000000), (1, 1700, -0.006283, 0.203395), (1, 1800, 0.022303, 0.617138), (2, 900, -1.560000, 0.000000), (2, 1200, -1.560000, 0.000000), (2, 1500, -1.224844, 0.000000), (2, 1700, -0.402127, 0.000000), (2, 1800, -0.136835, 0.000000)]
        for q in web {
            XCTAssertEqual(Path.tilt(at: q.at, turn: q.turn), q.tilt, accuracy: 1e-5)
            XCTAssertEqual(Path.lit(at: q.at, turn: q.turn), q.lit, accuracy: 1e-5)
        }
    }

    func testWalk() {
        let tall: [(Double, Double)] = [(0, -40.105532), (1200, -39.869104), (2070, -38.525824), (2250, -38.161459), (2370, -37.877426), (2600, -36.753542), (2900, -31.017405), (3400, -14.268551), (3900, -1.888449), (4200, -0.021665), (4274, 0.000000)]
        let short: [(Double, Double)] = [(0, -39.775304), (1200, -39.579849), (2070, -38.469359), (2250, -38.025468), (2370, -37.537023), (2600, -36.289319), (2900, -31.017405), (3400, -14.268551), (3900, -1.888449), (4200, -0.021665), (4274, 0.000000)]
        for (size, web) in [(screens[0], tall), (screens[1], short)] {
            let walk = walk(size)
            for (t, y) in web { XCTAssertEqual(walk.at(t), y, accuracy: 1e-5, "\(size) \(t)") }
            for t in stride(from: 0.0, to: Path.rest, by: 5) { XCTAssertGreaterThanOrEqual(walk.at(t + 5), walk.at(t) - 1e-9, "一直往前走 \(t)") }
            XCTAssertEqual(-Path.wall - walk.at(Path.join), walk.out, accuracy: 1e-9, "门框正好全部出画")
        }
    }

    func testTwelveHouses() {
        // 左右、沿街从哪到哪、两头离街心、墙高
        let web: [[Double]] = [
            [-1, -35.1, -29.5, 2.75, 2.45, 17.6], [-1, -29.5, -23.2, 3.35, 2.95, 6.7], [-1, -23.2, -19.4, 2.2, 2.2, 13.6], [-1, -19.4, -11.7, 2.75, 2.35, 11.2], [-1, -11.7, -5.2, 3.0, 2.75, 5.7], [-1, -5.2, 5, 3.6, 3.9, 7.6],
            [1, -35.1, -29.2, 2.35, 2.3, 10.4], [1, -29.2, -22.7, 3.25, 3.15, 12.2], [1, -22.7, -17.3, 2.25, 2.3, 4.2], [1, -17.3, -11.3, 2.75, 2.4, 16.2], [1, -11.3, -5.2, 2.3, 2.3, 13.6], [1, -5.2, 5.2, 3.7, 3.9, 6.6],
        ]
        XCTAssertEqual(Path.houses.map { [$0.side, $0.y0, $0.y1, $0.x0, $0.x1, $0.height] }, web)
        XCTAssertEqual(Path.houses.map(\.wall), [.plaster, .grey, .flat, .wash, .wood, .shutter, .red, .block, .plaster, .wash, .tile, .plaster])
        XCTAssertEqual(Path.ends.map { [$0.x, $0.y, $0.width, $0.height, Double($0.turn)] }, [[-4.3, 13, 6.4, 15, 1], [4.9, 16, 6.8, 21, 2], [0.35, 30, 2.7, 34, 0]])
    }

    /// 每盖完一栋，实的、透的各几个顶点，和网页一样多；最亮的十处灯也一样。
    func testStreetIsBuiltLikeTheWeb() {
        let street = SREntranceCyberStreet()
        XCTAssertEqual(street.marks, [[5238, 210], [7836, 282], [11364, 366], [16476, 462], [18984, 504], [21438, 558], [25038, 642], [31218, 732], [33858, 774], [40944, 978], [45594, 1188], [47688, 1224], [47844, 1224], [48432, 1224],
                                      [52890, 1344], [62730, 1494], [70608, 1614]])
        XCTAssertEqual(street.vertices.count / SREntranceCyberStreet.stride, 72222)
        for (s, power) in zip(street.signs, [0.572, 0.360, 0.360, 0.330, 0.330, 0.330, 0.300, 0.300, 0.285, 0.285]) { XCTAssertEqual(s.power, power, accuracy: 1e-3) }
        XCTAssertEqual(street.signs.count, 10); XCTAssertEqual(street.puffs.count, 8)
    }
}
#endif
