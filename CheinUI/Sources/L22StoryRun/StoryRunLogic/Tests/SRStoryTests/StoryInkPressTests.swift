import XCTest
import SRCore
@testable import SRStory

/// 写过的话画出来的样子。噪点和字形都是假的：只查形状对不对，像不像网页由组长看图。
final class StoryInkPressTests: XCTestCase {
    private let text = "把门留着，等她自己来拿", lines = ["把门留着，", "等她自己来拿"]
    private let white = StoryInkPress.Tint(r: 1, g: 1, b: 1), black = StoryInkPress.Tint(r: 0, g: 0, b: 0)
    private func layout(_ size: Double = 26) -> StoryInkLayout { StoryInkLayout(text: text, fontSize: size, width: 330, keep: lines) }

    /// 平滑起伏的假噪点，头尾接得上。
    private let cloud: [Float] = (0..<512 * 512).map { i in
        let x = Double(i % 512) / 512 * 2 * Double.pi, y = Double(i / 512) / 512 * 2 * Double.pi
        let one: Double = sin(x * 9 + 2 * sin(y * 3)), two: Double = cos(y * 11 + 2 * cos(x * 5))
        return Float(0.5 + 0.25 * one + 0.2 * two)
    }
    private let speck: [Float] = (0..<512 * 512).map { Float(($0 * 7919) % 1009) / 1009 }

    private struct Picture {
        var bytes: [UInt8], width: Int, height: Int
        /// 离字的左上角 (x, y) 点的地方有多实。
        func alpha(_ x: Double, _ y: Double) -> Double {
            let column = Int((x + StoryInkMap.pad) * 2), row = Int((y + StoryInkMap.pad) * 2)
            return Double(bytes[(row * width + column) * 4 + 3]) / 255
        }
        func mean(_ x: ClosedRange<Double>, _ y: Double) -> Double {
            let all = stride(from: x.lowerBound, through: x.upperBound, by: 0.5).map { alpha($0, y) }
            return all.reduce(0, +) / Double(all.count)
        }
    }
    private func draw(_ look: Look, _ made: StoryInkLayout, cut: Bool = false) -> Picture {
        let map = StoryInkMap(made, cut: cut), blank = [UInt8](repeating: 0, count: map.columns * 4 * map.rows * 4)
        let plate = StoryInkPlate(map, look: look, cloud: cloud, speck: speck, hand: blank, print: cut ? blank : nil)
        let timeline = StoryInkTimeline(length: made.length, count: text.count, dwell: [], cut: cut ? made.cutAt : nil)
        let field = StoryInkField(made, map: map, look: look, timeline: timeline, elapsed: nil)
        let tints = StoryInkPress.Tints(ground: black, print: white, ink: white, neon: white, isLight: false)
        let image = StoryInkPress.image(plate, field: field, look: look, tints: tints)
        return Picture(bytes: image.bytes, width: image.width, height: image.height)
    }

    func testStoneIsOnePieceNotOneBoxPerLine() {
        for size in [20.0, 26, 50] {
            let made = layout(size), picture = draw(.survival, made), seam = made.lineHeight, shared = made.lines.map(\.width).min()! - 6
            let middle = picture.mean(6...shared, seam / 2)
            XCTAssertGreaterThan(middle, 0.5)
            for y in stride(from: seam - 4, through: seam + 4, by: 0.5) {
                XCTAssertGreaterThan(picture.mean(6...shared, y), middle * 0.7, "两行之间不能有缝：字号 \(size)，离接缝 \(y - seam)")
            }
        }
    }
    func testStoneEdgeIsTorn() {
        let made = layout(50), picture = draw(.survival, made)
        let edges: [Double] = stride(from: 6.0, to: made.height - 6, by: 2).map { y in
            stride(from: -17.0, to: 20, by: 0.5).first { picture.alpha($0, y) > 0.5 } ?? 20
        }
        XCTAssertGreaterThan(edges.max()! - edges.min()!, 1.5, "左边不能是一条直线")
        XCTAssertGreaterThan(edges.min()!, -17, "撕边不能碰到图的边")
        XCTAssertEqual(picture.mean(-17...made.width, -17), 0, accuracy: 0.02)
    }
    func testStoneStopsWhereInkRanOut() {
        let made = layout(50), picture = draw(.survival, made, cut: true), last = made.lines[1], stop = made.cutAt - last.start
        XCTAssertGreaterThan(stop, 20); XCTAssertLessThan(stop, last.width - 40)
        XCTAssertGreaterThan(picture.mean(6...(stop - 12), made.lineHeight * 1.5), 0.5)
        XCTAssertLessThan(picture.mean((stop + 14)...(last.width - 6), made.lineHeight * 1.5), 0.05)
    }
    func testOnlyStoneHasGround() {
        for look in [Look.paper, .stardust, .cyber] { XCTAssertLessThan(draw(look, layout()).mean(0...100, 18), 0.05, look.rawValue) }
    }

    // MARK: 写到哪

    private func cell(_ field: StoryInkField, _ map: StoryInkMap, line: Int, x: Double) -> [UInt8] {
        let at = map.rows * 3 + (line * map.columns + Int((StoryInkMap.left + x) / 2)) * 4
        return Array(field.bytes[at..<at + 4])
    }
    func testFieldFollowsTheHand() {
        let made = layout(), map = StoryInkMap(made, cut: false), timeline = StoryInkTimeline(length: made.length, count: text.count, dwell: [5])
        let half = timeline.time(at: made.length / 2)!
        for look in Look.allCases {
            let field = StoryInkField(made, map: map, look: look, timeline: timeline, elapsed: half)
            XCTAssertEqual(cell(field, map, line: 0, x: 20)[0], 255, look.rawValue)
            let ahead = cell(field, map, line: 1, x: made.lines[1].width - 10)
            XCTAssertEqual(ahead[0], 0); XCTAssertEqual(ahead[1], 0, "没写到的地方没有停顿")
            XCTAssertGreaterThan(cell(field, map, line: 1, x: 6)[2], cell(field, map, line: 0, x: 20)[2], "后写的更湿")
            let done = StoryInkField(made, map: map, look: look, timeline: timeline, elapsed: nil)
            XCTAssertEqual(cell(done, map, line: 1, x: made.lines[1].width - 10), [255, 141, 0, 1], "写好的是干的")
            let blank = StoryInkField(made, map: map, look: look, timeline: timeline, elapsed: nil, blank: true)
            XCTAssertEqual(cell(blank, map, line: 0, x: 20)[0], 0)
        }
    }
    func testRowsTouch() {
        let made = layout(37), map = StoryInkMap(made, cut: false), timeline = StoryInkTimeline(length: made.length, count: 11, dwell: [])
        let field = StoryInkField(made, map: map, look: .survival, timeline: timeline, elapsed: nil)
        let owners = (0..<map.rows).map { Int(field.bytes[$0 * 3]) }
        let first = owners.firstIndex { $0 > 0 }!, last = owners.lastIndex { $0 > 0 }!, inside = Array(owners[first...last])
        XCTAssertFalse(inside.contains(0)); XCTAssertEqual(Set(inside), [1, 2])
    }
    func testMapMatchesWeb() {
        let made = layout(), map = StoryInkMap(made, cut: true)
        XCTAssertEqual(map.top, 256); XCTAssertEqual(map.columns, 195); XCTAssertEqual(map.width, 1030)
        XCTAssertEqual(map.printY, map.handY + map.rows * 4 + 2); XCTAssertEqual(map.height, map.printY + map.rows * 4)
        XCTAssertEqual(StoryInkMap(made, cut: false).printY, 0); XCTAssertEqual(map.uniforms(seconds: 1, isLight: true).count, 11)
        let wide = StoryInkLayout(text: String(repeating: "字", count: 12), fontSize: 50, width: 700)
        XCTAssertGreaterThanOrEqual(StoryInkMap(wide, cut: false).width, StoryInkMap(wide, cut: false).columns * 4)
    }
}
