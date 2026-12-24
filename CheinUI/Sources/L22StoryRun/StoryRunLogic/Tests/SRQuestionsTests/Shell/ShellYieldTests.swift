import Foundation
import SRCore
import XCTest
@testable import SRQuestions

/// 任务书 a5-18 第一部分，一条一个。期望值由 node 直接跑原型源码得到（ShellCases.json 的 web）。
final class QuestionShellYieldTests: XCTestCase {
    private struct Root: Decodable { var web: Web }
    private struct Web: Decodable {
        struct Yield: Decodable { var y0: Double, top: Double, row: Double, n: Double, message: Double, y: Double, scale: Double }
        struct Spare: Decodable { var rows: Int, message: Double, order: Double, sorting: Double }
        struct Spot: Decodable { var lowest: Double, right: Double, bottom: Double, scale: Double }
        struct Turn: Decodable { var first: Double, again: Double, act: String, seconds: Double }
        struct Tight: Decodable { var size: Double, leading: Double, space: Double }
        var yields: [Yield], spare: [Spare], spots: [Spot], turn: Turn, walk: Double, cheer: Double, talk: Double, lookEvery: Double, tight: Tight, origin: Double, shift: Double
    }
    private func web() throws -> Web { try JSONDecoder().decode(Root.self, from: Data(ShellCases.json.utf8)).web }
    private static func wide(_ text: String, _ size: Double) -> Double {
        var sum = 0.0
        for c in text { sum += (c.isASCII ? 0.55 : 1.0) * size }
        return sum
    }
    private func wrong(_ kind: QZKind, _ cue: QZPetCue, canLookUp: Bool) throws -> QZPetVisit {
        try XCTUnwrap(QZShellPet.wrong(cue, spot: QZPetSpot(), pet: .mian, hearts: 3, misses: 1, canHint: false, turn: 0, canLookUp: canLookUp))
    }

    /// 1. 答错以后把工具拿回去再动手：抬起头来，只抬一次；别的题一直垂着头到走。
    func testPetLooksUpWhenThePlayerTriesAgain() throws {
        XCTAssertEqual(QZShellPet.lookUpDelay, try web().lookEvery)
        var order = try wrong(.order, QZOrderPet.cue, canLookUp: true)
        XCTAssertEqual(order.act, .sad)
        let leaveAt = order.leaveAt
        XCTAssertTrue(order.lookUp()); XCTAssertEqual(order.act, .idle); XCTAssertEqual(order.leaveAt, leaveAt, "什么时候走不变")
        XCTAssertFalse(order.lookUp())
        var other = try wrong(.image, QZImagePet.cue, canLookUp: false)
        XCTAssertFalse(other.lookUp()); XCTAssertEqual(other.act, .sad)
    }

    /// 站定以后各题自己的那一下（kinds/image、choice、sorting 的 pet.js，buddy.js 的连跳两下）。
    func testPetMovesLikeTheWeb() throws {
        func right(_ kind: QZKind, _ first: Bool = true, reduced: Bool = false) -> QZPetVisit {
            QZShellPet.right(kind, QZImagePet.cue, pet: .peng, first: first, replyBottom: nil, layout: .init(), turn: 0, clockwise: false, reduced: reduced)
        }
        XCTAssertEqual(right(.image).move, .spin(clockwise: false)); XCTAssertEqual(right(.choice).move, .press)
        XCTAssertEqual(right(.match).move, .hops); XCTAssertEqual(right(.spell).move, .hops)
        XCTAssertEqual(right(.image, false).move, .none, "试过才对的只点点头"); XCTAssertEqual(right(.image, reduced: true).move, .none)
        let turns = right(.image).beats.drop { $0.act != .walkf }
        XCTAssertEqual(turns.map(\.act), [.walkf, .walk, .walks, .walkq, .walkb, .walkq, .walks, .walk, .walkf, .idle])
        XCTAssertEqual(try XCTUnwrap(turns.first).at, QZImagePet.cue.waitRight + 1.25, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(turns.last).at, QZImagePet.cue.waitRight + 1.25 + 0.945, accuracy: 1e-9)
        func wrong(_ hearts: Int, _ misses: Int) -> QZPetVisit? {
            QZShellPet.wrong(QZSortingPet.cue, spot: QZPetSpot(), pet: .peng, hearts: hearts, misses: misses, canHint: true, turn: 0, tugs: true)
        }
        XCTAssertEqual(wrong(3, 1)?.move, .tug); XCTAssertEqual(wrong(1, 1)?.move, QZPetVisit.Move.none, "只剩一颗心不闹"); XCTAssertEqual(wrong(3, 2)?.move, QZPetVisit.Move.none, "给提示时不闹")
    }

    /// 2. 连线合好以后欢呼完，转过身看 1.3 秒再转回来。
    func testPetTurnsToLookAtTheFinishedSheet() throws {
        let want = try web()
        for (first, at) in [(true, want.turn.first), (false, want.turn.again)] {
            let v = QZShellPet.right(.match, QZMatchPet.cue, pet: .peng, first: first, replyBottom: nil, layout: .init(), turn: 0)
            XCTAssertEqual(v.act, .walk, "先走进来")
            let back = try XCTUnwrap(v.beats.first { $0.act.rawValue == want.turn.act })
            XCTAssertEqual(back.at, v.sayAt + at, accuracy: 1e-9)
            let end = try XCTUnwrap(v.beats.last)
            XCTAssertEqual(end.act, .idle); XCTAssertEqual(end.at - back.at, want.turn.seconds, accuracy: 1e-9)
            XCTAssertEqual(v.beats.map(\.at), v.beats.map(\.at).sorted(), "按时间排好")
            XCTAssertEqual(v.beats.first { $0.act == (first ? .cheer : .talk) }?.at, v.sayAt, "说话和欢呼一起")
        }
        let order = QZShellPet.right(.order, QZOrderPet.cue, pet: .peng, first: true, replyBottom: nil, layout: .init(), turn: 0)
        XCTAssertFalse(order.beats.contains { $0.act == .walkq }, "只有连线转身")
        XCTAssertEqual(order.beats.first, QZPetVisit.Beat(at: want.walk, act: .idle), "走到了先站着")
        let still = QZShellPet.right(.match, QZMatchPet.cue, pet: .peng, first: true, replyBottom: nil, layout: .init(), turn: 0, reduced: true)
        XCTAssertTrue(still.beats.isEmpty); XCTAssertEqual(still.act, .cheer)
    }

    /// 3. 底下不够 46 点就缩到 0.54 贴着角，头顶不过最后一行字。五个宠物同一个站位。
    func testPetShrinksUnderTheLastLine() throws {
        let want = try web(), screen = 844.0
        for one in want.spots {
            let s = QZShellPet.clear(QZPetSpot(), lowest: one.lowest, screen: screen)
            XCTAssertEqual(s.scale, one.scale, "\(one.lowest)"); XCTAssertEqual(s.right, one.right); XCTAssertEqual(s.bottom, one.bottom)
            XCTAssertGreaterThanOrEqual(s.headTop(screen: screen), one.lowest - 1e-9, "盖住最后一行字")
            // 图的右边离屏幕右边多远，照网页的缩放中心算
            let pivot = 150 * (1 - want.origin)
            XCTAssertEqual(s.edge, s.right + pivot + (want.shift - pivot) * s.scale, accuracy: 1e-9)
        }
        // 真的一页：八条、三行，小屏
        guard case let .match(left, right) = QZSamples.longest(.match).body else { return XCTFail() }
        let l = QZMatchLayout(left: left.map(\.text), right: right.map(\.text), context: QZContext(look: .paper, width: 375, top: 229, bottom: 647), measure: { Self.wide($0, $1) })
        let box = QZShellYield.Box(l, own: QZMatchYield.target(l, message: 44, screen: 667)), shift = QZShellYield.target(box, asked: 229, message: 87, screen: 667)
        let spot = QZShellPet.placed(QZPetSpot(), .match, box: box, shift: shift, screen: 667)
        XCTAssertEqual(spot.scale, QZShellPet.tightScale); XCTAssertGreaterThanOrEqual(spot.headTop(screen: 667), shift.place(box.lowest, in: box) - 1e-9)
        // 没让过的，别的题照它自己说的站
        XCTAssertEqual(QZShellPet.placed(QZPetSpot(right: 8, scale: 0.72), .image, box: box, shift: QZShellYield(), screen: 667), QZPetSpot(right: 8, scale: 0.72))
    }

    /// 4. 三四行的话：题整块往下让，不叠；手还按着时不动。
    func testTheQuestionMakesRoomForALongReply() throws {
        let want = try web()
        for c in want.yields {
            let box = QZShellYield.Box(top: c.top, bottom: c.top + c.n * c.row, lowest: c.top + c.n * c.row, gap: 20, hasRoomForTwo: false)
            let y = QZShellYield.target(box, asked: c.y0, message: c.message, screen: 844), name = "\(c.y0) \(c.message)"
            XCTAssertEqual(y.y, c.y, accuracy: 0.001, name); XCTAssertEqual(y.scale, c.scale, accuracy: 0.001, name)
        }
        let context = QZContext(look: .paper, top: 187, bottom: 800)
        guard case let .order(items, _) = QZSamples.longest(.order).body, case let .sorting(bins, rows) = QZSamples.longest(.sorting).body else { return XCTFail() }
        let order = QZShellYield.Box(QZOrderLayout(texts: items.map(\.text), word: nil, context: context, measure: { Self.wide($0, $1) }), sag: 35)
        let heads = [bins[0].text, bins.dropFirst().map(\.text).joined(separator: "\n")]
        let sorting = QZShellYield.Box(QZSortingLayout(heads: heads, items: rows, context: context.sortingDesk, measure: { text, size, _ in Self.wide(text, size) }))
        let image = QZShellYield.Box(QZImageLayout(ratios: [1.3, 1.3, 1.3], context: context))
        let spell = QZShellYield.Box(try XCTUnwrap(QZSpellDesk.layout(QZSamples.longest(.spell), context)))
        for (name, box) in [("排序", order), ("分类", sorting), ("选图", image), ("选字", spell)] {
            XCTAssertEqual(QZShellYield.target(box, asked: 187, message: 21.75, screen: 844), QZShellYield(), name + " 一行不用让")
            for c in want.spare {
                let y = QZShellYield.target(box, asked: 187, message: c.message, screen: 844), top = y.place(box.top, in: box)
                XCTAssertGreaterThanOrEqual(top, 187 + 10 + c.message + 8 - 0.51, "\(name) \(c.rows) 行：字和题叠了")
                XCTAssertLessThanOrEqual(y.place(box.bottom, in: box), 844 - 18 + 0.001, "\(name) \(c.rows) 行：掉出去了")
            }
        }
        for c in want.spare {
            XCTAssertEqual(10 + c.message + order.gap, c.order, accuracy: 0.001); XCTAssertEqual(10 + c.message + sorting.gap, c.sorting, accuracy: 0.001)
        }
        let here = QZShellYield(), there = QZShellYield(y: 32)
        XCTAssertNil(QZShellYield.wait(from: here, to: there, isHeld: true), "正拖着，不动"); XCTAssertEqual(QZShellYield.wait(from: here, to: there, isHeld: false), 0)
        XCTAssertNil(QZShellYield.wait(from: there, to: here, isHeld: true)); XCTAssertEqual(QZShellYield.wait(from: there, to: here, isHeld: false), 0.2, "刚按下去那一下别抽走")
        XCTAssertNil(QZShellYield.wait(from: there, to: there, isHeld: false))
    }

    /// 选字的宠物站在字块盘上，盘往下让，它跟着。
    func testSpellPetFollowsTheTray() throws {
        let context = QZContext(look: .cyber, top: 187, bottom: 800), layout = try XCTUnwrap(QZSpellDesk.layout(QZSamples.longest(.spell), context))
        let box = QZShellYield.Box(layout), shift = QZShellYield(y: 30, scale: 0.9), spot = QZSpellPet.petSpot(layout, width: 390, height: 844)
        let moved = QZShellPet.placed(spot, .spell, box: box, shift: shift, screen: 844), tray = try XCTUnwrap(layout.tiles.first).y
        XCTAssertEqual(844 - moved.bottom, shift.place(tray, in: box), accuracy: 1.6); XCTAssertEqual(moved.scale, spot.scale * 0.9, accuracy: 1e-9)
    }

    /// 5. 分类太满，题面缩成 16.5 号，题跟着往上挪。
    func testAFullSortingQuestionGetsASmallerTitle() throws {
        let want = try web().tight
        XCTAssertEqual(QZShellType.tightTitle, QZShellType(size: want.size, leading: want.leading))
        func layout(_ q: QZQuestion, top: Double) throws -> QZSortingLayout {
            guard case let .sorting(bins, items) = q.body else { throw CocoaError(.featureUnsupported) }
            return QZSortingLayout(heads: [bins[0].text, bins.dropFirst().map(\.text).joined(separator: "\n")], items: items, context: QZContext(look: .paper, top: top, bottom: 800).sortingDesk,
                                   measure: { text, size, _ in Self.wide(text, size) })
        }
        XCTAssertFalse(QZShellType.isTooFull(try layout(QZSamples.short(.sorting), top: 187))); XCTAssertTrue(QZShellType.isTooFull(try layout(QZSamples.longest(.sorting), top: 252)))
        let shell = QZShellLayout(), before = shell.questionBottom(box: 3 * QZShellType.title.line()), after = shell.questionBottom(box: 3 * QZShellType.tightTitle.line(), type: .tightTitle)
        XCTAssertEqual(before, 220); XCTAssertEqual(after, 194)
    }
}
