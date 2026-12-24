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

    /// 回应长到站不下：它站到「继续」右边，话在头顶、按钮上面，离右边 35，字还是 15 那么大；不碰按钮，也不碰回应。
    func testRightAnswerBubbles() {
        let cue = QZPetCue(right: ["好"], rightAfterMiss: ["好"], wrong: [])
        let roomy = QZShellPet.right(.order, cue, pet: .peng, first: true, replyBottom: nil, layout: .init(), turn: 0)
        XCTAssertEqual(roomy.bubble, QZPetBubble()); XCTAssertEqual(roomy.bubble.right + 26, 118)
        let layout = QZShellLayout()
        func low(_ reply: Double, _ line: String = "好", scale: Double = 1) -> QZPetVisit {
            QZShellPet.right(.match, QZPetCue(right: [line], rightAfterMiss: [line], wrong: []), pet: .peng, first: true, replyBottom: reply, layout: layout, turn: 0, textScale: scale)
        }
        for (reply, bottom) in [(675.0, 120.0), (695, 112), (703, 104)] {
            let v = low(reply), b = v.bubble, foot = v.spot.bottom + b.bottom * v.spot.scale
            XCTAssertTrue(v.asideButton); XCTAssertEqual(b.tip, .bottomRight); XCTAssertEqual(foot, bottom, accuracy: 0.001, "\(reply)")
            XCTAssertLessThanOrEqual(layout.height - foot, layout.buttonTop - 8, "不碰按钮"); XCTAssertGreaterThanOrEqual(layout.height - foot - 33, reply + 4 - 0.001, "不碰回应")
            XCTAssertEqual(v.spot.edge + b.right * v.spot.scale, 35, accuracy: 0.001); XCTAssertEqual(b.grow * v.spot.scale, 1, accuracy: 0.001)
        }
        XCTAssertEqual(low(720).line, "", "没地方就不说"); XCTAssertTrue(low(720).asideButton)
        let two = String(repeating: "长", count: 30)
        XCTAssertEqual(low(675, two).line, two, "一行放不下折成两行"); XCTAssertEqual(low(690, two).line, ""); XCTAssertEqual(low(640, String(repeating: "长", count: 70)).line, "")
    }
}
