import SRCore
import XCTest
@testable import SRQuestions

/// 圆形句号停稳以后，每个圆离左右屏边不少于 6，圆和圆不碰，字还在圆里。没开掷骰的主题一个数都不变。
final class ChoiceDotEdgeTests: XCTestCase {
    private let texts = ["守门人", "送信的孩子", "住在楼上的画家", "昨晚最后一个离开的人", "没有人", "灯自己灭的"]
    private func layout(_ n: Int, _ width: Double, edge: Double, isMulti: Bool = false, long: Bool = false, letter: Double = 1) -> QZChoiceDotLayout {
        let all = texts.prefix(n).map { long ? $0 + "，他说他什么都没有看见，也没有听见" : $0 }
        return QZChoiceDotLayout(title: "灯是谁关的？", options: Array(all), context: QZContext(look: .stardust, width: width, top: 122, bottom: width * 2.1 - 40), isMulti: isMulti, edge: edge,
                                 measure: { text, size in text.reduce(0.0) { $0 + ($1.isASCII ? 0.55 : 1) * size * letter } })
    }
    func testEveryCircleKeepsSixPointsFromTheEdge() {
        for width in [320.0, 375, 390, 430] { for n in 1...6 { for isMulti in [false, true] { for long in [false, true] { for letter in [1, 1.25] {
            let l = layout(n, width, edge: QZChoiceDotLayout.safeEdge, isMulti: isMulti, long: long, letter: letter), ring = l.ring(Array(0..<n)), tag = "\(width) \(n) \(isMulti) \(long)"
            // 摆好的样子、拨到底的样子、拨到一半的样子
            for turn in stride(from: 0.0, to: 6.28, by: 0.2) { for i in 0..<n {
                let x = l.across(ring.angles[i]! + turn, ring)
                XCTAssertGreaterThanOrEqual(x - ring.r, 5.99, tag); XCTAssertLessThanOrEqual(x + ring.r, width - 5.99, tag)
            } }
            let at = (0..<n).map { (x: l.across(ring.angles[$0]!, ring), y: sin(ring.angles[$0]!) * ring.reach) }
            for i in 0..<n { for j in 0..<i { XCTAssertGreaterThan(hypot(at[i].x - at[j].x, at[i].y - at[j].y), ring.r * 2 + 2, "两个圆碰上了 " + tag) } }
            for i in 0..<n {
                let b = ring.labels[i]!, mid = Double(b.lines.count - 1) / 2
                for k in b.lines.indices { XCTAssertLessThanOrEqual(hypot(b.widths[k] / 2, abs(Double(k) - mid) * b.lineHeight + b.size / 2), ring.r + 1, "字出了圆 " + tag) }
            }
        } } } } }
    }
    func testWithoutDiceNothingMoves() {
        for width in [320.0, 375, 390, 430] { for n in 2...6 {
            let l = layout(n, width, edge: 0), ring = l.ring(Array(0..<n)), t = QZChoiceDotLayout.table[n]
            XCTAssertEqual(ring.r / ring.reach, t.r / t.reach, accuracy: 1e-9)
            for i in 0..<n { XCTAssertEqual(l.across(ring.angles[i]!, ring), width / 2 + cos(ring.angles[i]!) * ring.reach, accuracy: 1e-9) }
        } }
        let old = layout(5, 390, edge: 0).ring(Array(0..<5))
        XCTAssertGreaterThan(195 + old.reach * cos(.pi * 0.1) + old.r, 390, "网页本来就出屏一点，照旧")
    }
    /// 字不跟着圆缩。
    func testLettersKeepTheirSize() {
        for width in [320.0, 375, 390, 430] { for n in 2...6 {
            let old = layout(n, width, edge: 0).ring(Array(0..<n)), new = layout(n, width, edge: 6).ring(Array(0..<n))
            for i in 0..<n { XCTAssertGreaterThanOrEqual(new.labels[i]!.size, old.labels[i]!.size * 0.9, "\(width) \(n)") }
        } }
    }
}
