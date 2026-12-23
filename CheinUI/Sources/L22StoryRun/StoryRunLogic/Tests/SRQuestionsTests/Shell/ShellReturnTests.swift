import XCTest
@testable import SRQuestions

final class QuestionShellReturnTests: XCTestCase {
    private let kinds: [QZKind] = [.spell, .order, .match, .sorting, .story, .choice, .image]
    private func enter(_ kind: QZKind) -> QZEnter {
        let glyphs = QZGlyph.collect(["来问过的人，簿子上都记着他们说的话，", "却没写丢的是什么。"], size: 17, top: 96, bottom: 840) { p, i in
            QZRect(x: 30 + Double(i) * 17, y: 480 + Double(p) * 40, width: 17, height: 24)
        }
        return QZEnter(kind: kind, glyphs: glyphs, questionBottom: 200, width: 390, height: 844)
    }

    /// 收到最后，每个字都在正文原来的地方、一样大、一样实，别的线和条都没了。
    func testEndsExactlyOnTheStory() {
        for kind in kinds {
            let e = enter(kind), f = QZReturn.frame(e, at: QZReturn.seconds)
            XCTAssertEqual(f.glyphs.count, e.glyphs.count, "\(kind)")
            for m in f.glyphs {
                let g = e.glyphs[m.index]
                XCTAssertEqual(m.x, g.x + g.width / 2, accuracy: 0.01, "\(kind)"); XCTAssertEqual(m.y, g.y - g.size * 0.36, accuracy: 0.01, "\(kind)")
                XCTAssertEqual(m.scaleX, 1, accuracy: 0.001); XCTAssertEqual(m.scaleY, 1, accuracy: 0.001); XCTAssertEqual(m.angle, 0, accuracy: 0.001)
                XCTAssertEqual(m.alpha, 1, accuracy: 0.001, "\(kind)")
            }
            XCTAssertTrue(f.strokes.allSatisfy { $0.alpha < 0.001 }); XCTAssertTrue(f.bars.allSatisfy { $0.alpha < 0.001 })
            XCTAssertLessThan(f.lens?.alpha ?? 0, 0.001); XCTAssertLessThan(f.hole?.alpha ?? 0, 0.001)
        }
    }

    /// 开头接着「字都退完了」，中间一直往回走，不跳。
    func testRunsBackwards() {
        for kind in kinds {
            XCTAssertEqual(QZReturn.moment(0, kind), QZEnter.times(kind).done, accuracy: 0.0001)
            XCTAssertEqual(QZReturn.moment(QZReturn.seconds, kind), 0, accuracy: 0.0001)
            var last = Double.infinity
            for i in 0...36 { let m = QZReturn.moment(Double(i) / 60, kind); XCTAssertLessThanOrEqual(m, last); last = m }
        }
    }

    /// 成品缩到记号那么宽，两边的正中对正中。
    func testLandsOnTheMark() {
        let item = QZRect(x: 0, y: 112, width: 390, height: 528), mark = QZRect(x: 9, y: 285, width: 14, height: 14)
        let r = QZShellLayout.landing(item: item, on: mark)
        XCTAssertEqual(item.width * r.scale, 12, accuracy: 0.001)
        XCTAssertEqual(r.x + item.width * r.scale / 2, 16, accuracy: 0.001); XCTAssertEqual(r.y + item.height * r.scale / 2, 292, accuracy: 0.001)
    }
}
