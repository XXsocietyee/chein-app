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
        XCTAssertEqual(StoryInkMap(made, cut: false).printY, 0); XCTAssertEqual(map.uniforms(seconds: 1, isLight: true).count, 12)
        let wide = StoryInkLayout(text: String(repeating: "字", count: 12), fontSize: 50, width: 700)
        XCTAssertGreaterThanOrEqual(StoryInkMap(wide, cut: false).width, StoryInkMap(wide, cut: false).columns * 4)
    }

    // MARK: 跟着屏幕的倍数

    func testDensityFollowsTheScreen() {
        XCTAssertEqual([1.0, 2, 3, 3.6].map(StoryInkMap.density), [2, 2, 3, 4], "分享图是 3.6 倍")
        let made = layout(), two = StoryInkMap(made, cut: true), three = StoryInkMap(made, cut: true, density: 3)
        XCTAssertEqual(StoryInkMap(made, cut: true, density: 2), two, "两倍屏一个数都不变")
        XCTAssertEqual([three.columns, three.rows], [two.columns, two.rows]); XCTAssertEqual([three.sheetWidth, three.sheetHeight], [two.sheetWidth, two.sheetHeight])
        XCTAssertEqual(three.width, max(1030, three.columns * 6)); XCTAssertEqual(three.printY, three.handY + three.rows * 6 + 2); XCTAssertEqual(three.height, three.printY + three.rows * 6)
        XCTAssertEqual(three.uniforms(seconds: 1, isLight: true)[11], 3); XCTAssertEqual(two.uniforms(seconds: 1, isLight: true)[11], 2)
    }
    /// 一条 4 点宽的横线，两倍和三倍画出来一样粗、在一样的地方。
    func testStrokeKeepsItsWeight() {
        for look in Look.allCases {
            let made = layout(), sums = [2, 3].map { d -> Double in
                let map = StoryInkMap(made, cut: false, density: d), wide = map.columns * 2 * d, tall = map.rows * 2 * d
                var hand = [UInt8](repeating: 0, count: wide * tall)
                let top = Int(StoryInkMap.line - map.top + 14) * d
                for y in top..<top + 4 * d { for x in 40 * d..<100 * d { hand[y * wide + x] = 255 } }
                let plate = StoryInkPlate(map, look: look, cloud: cloud, speck: speck, hand: hand, print: nil), timeline = StoryInkTimeline(length: made.length, count: text.count, dwell: [])
                let field = StoryInkField(made, map: map, look: look, timeline: timeline, elapsed: nil), tints = StoryInkPress.Tints(ground: black, print: white, ink: white, neon: white, isLight: false)
                let image = StoryInkPress.image(plate, field: field, look: look, tints: tints)
                XCTAssertEqual(image.width, Int(map.sheetWidth) * d)
                let alpha = stride(from: 3, to: image.bytes.count, by: 4).reduce(0.0) { $0 + Double(image.bytes[$1]) }
                return alpha / 255 / Double(d * d)
            }
            XCTAssertGreaterThan(sums[0], 10, look.rawValue); XCTAssertEqual(sums[1] / sums[0], 1, accuracy: 0.03, look.rawValue)
        }
    }
    /// 封面的照片、写回去的答案都不许再写死倍数。
    func testNothingInTheStoryPinsTheScale() throws {
        var root = URL(fileURLWithPath: #filePath); for _ in 0..<4 { root.deleteLastPathComponent() }
        for file in ["Story/Front/StoryChapterGate.swift", "Story/Echo/StoryInkPaint.swift", "Story/Echo/StoryInkView.swift"] {
            let source = try String(contentsOf: root.appendingPathComponent(file), encoding: .utf8)
            XCTAssertFalse(source.contains("scale: 2)"), file); XCTAssertFalse(source.contains("handScale"), file)
        }
        XCTAssertTrue(try String(contentsOf: root.appendingPathComponent("Story/Front/StoryChapterGate.swift"), encoding: .utf8).contains("scale: displayScale)"))
    }
}
