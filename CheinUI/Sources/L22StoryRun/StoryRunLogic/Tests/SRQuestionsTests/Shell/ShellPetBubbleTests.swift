import SRCore
import XCTest
@testable import SRQuestions

/// 气泡照网页：pet.css:7、run.css:208、各题的 pet.css。网页从盒子右边量，图的右边在它左边 26。
final class ShellPetBubbleTests: XCTestCase {
    private func wrong(_ kind: QZKind, isDot: Bool = false, _ spot: QZPetSpot = QZPetSpot()) -> QZPetBubble {
        var v = QZPetVisit(entrance: .fromBelow, spot: spot, act: .sad, cue: nil, line: "话", sayAt: 0, saySeconds: 1, leaveAt: nil, offersHint: false, asideButton: false)
        v.kind = kind; v.isDot = isDot
        return v.bubble
    }

    func testEachKindMatchesTheWeb() {
        let want: [(String, QZPetBubble, right: Double, bottom: Double, width: Double?, size: Double)] = [
            ("选字", wrong(.spell, QZPetSpot(scale: 0.44, sink: 0)), 132, 44, 210, 15), ("分类", wrong(.sorting), 118, 60, 236, 15),
            ("连线", wrong(.match), 118, 54, nil, 15), ("连线挤", wrong(.match, QZPetSpot(scale: 0.54)), 124, 50, nil, 23),
            ("选择", wrong(.choice), 118, 61, 190, 15), ("句号", wrong(.choice, isDot: true), 98, 61, 86, 14),
            ("选图", wrong(.image, QZPetSpot(right: 8, scale: 0.72, sink: 50)), 132, 54, nil, 19)
        ]
        for (name, b, right, bottom, width, size) in want {
            XCTAssertEqual(b.right + 26, right, accuracy: 0.001, name); XCTAssertEqual(b.bottom, bottom, accuracy: 0.001, name)
            XCTAssertEqual(b.width, width, name); XCTAssertEqual(b.type.size, size, name); XCTAssertNil(b.left, name); XCTAssertEqual(b.tip, .bottomRight, name)
        }
        let order = wrong(.order)
        XCTAssertEqual(order.left, 130 - 124); XCTAssertEqual(order.bottom, 55); XCTAssertEqual(order.width, 149); XCTAssertEqual(order.tip, .bottomLeft)
        XCTAssertEqual(wrong(.spell, QZPetSpot(scale: 0.44)).grow, 2.27, accuracy: 0.01)
    }

    /// 选图露得越多，气泡在屏幕上还在原处。
    func testTheImageBubbleStaysPut() {
        for sink in [0.0, 12, 50] {
            let s = QZPetSpot(right: 8, scale: 0.72, sink: sink)
            XCTAssertEqual((wrong(.image, s).bottom - s.sink) * s.scale, 4 * 0.72, accuracy: 0.001)
        }
    }

    /// 回应长到站不下：话在屏幕上离右边 35、字还是 15 那么大。
    func testRightAnswerBubbles() {
        let cue = QZPetCue(right: ["好"], rightAfterMiss: ["好"], wrong: [])
        let roomy = QZShellPet.right(.order, cue, pet: .peng, first: true, replyBottom: nil, layout: .init(), turn: 0)
        XCTAssertEqual(roomy.bubble, QZPetBubble()); XCTAssertEqual(roomy.bubble.right + 26, 118)
        let low = QZShellPet.right(.order, cue, pet: .peng, first: true, replyBottom: 731, layout: .init(), turn: 0), b = low.bubble
        XCTAssertTrue(low.asideButton); XCTAssertEqual(b.tip, .topRight); XCTAssertNil(b.width)
        XCTAssertEqual(low.spot.edge + b.right * low.spot.scale, 35, accuracy: 0.001); XCTAssertEqual(b.grow * low.spot.scale, 1, accuracy: 0.001)
        XCTAssertEqual(low.spot.bottom + b.bottom * low.spot.scale, QZShellLayout().buttonBottom - 44 + 7, accuracy: 0.001)
    }
}
