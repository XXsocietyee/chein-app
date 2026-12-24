import SRCore
import XCTest
@testable import SRQuestions

/// 选完就停住（业主 12-24）：等的时候不动，落定不过头，示范最多两次、碰过就不来。七种题、四套都走一遍。
final class QuestionStillTests: XCTestCase {
    private let dt = 1.0 / 60
    private func rigs(_ look: Look) -> [(String, any AcceptRig, QZQuestion)] {
        let c = QZContext(look: look, top: 150, bottom: 800)
        let list: [(String, QZQuestion, (QZQuestion, QZContext) -> any AcceptRig)] = [
            ("竹简", QZSamples.short(.choice), { AcceptBambooRig($0, $1) }), ("句号", QZSamples.short(.choice), { AcceptDotRig($0, $1) }),
            ("选图", QZSamples.short(.image), { AcceptImageRig($0, $1) }), ("选字", QZSamples.short(.spell), { AcceptSpellRig($0, $1) }),
            ("排序", QZSamples.short(.order), { AcceptOrderRig($0, $1) }), ("连线", QZSamples.short(.match), { AcceptMatchRig($0, $1) }),
            ("分类", QZSamples.short(.sorting), { AcceptSortingRig($0, $1) }), ("剧情", QZSamples.short(.story), { AcceptStoryRig($0, $1) }),
        ]
        return list.map { ("\($0.0) \(look)", $0.2($0.1, c), $0.1) }
    }
    /// 画面上能动的东西都在哪、多大、转了多少。明暗不算。
    private func pose(_ rig: any AcceptRig) -> [Double] {
        switch rig {
        case let r as AcceptBambooRig: return r.stack.slats.flatMap { [$0.top, $0.height, $0.scale * 40] }
        case let r as AcceptDotRig:
            let b = r.desk.ring
            return b.circles.indices.flatMap { i in let o = b.place(i); return [o.x, o.y, o.r * b.circles[i].squash] } + [b.headScale * 100, b.headTilt * 100, b.turn * 100]
        case let r as AcceptImageRig: return [r.desk.board.camera.x, r.desk.board.camera.y, r.desk.board.camera.zoom * 100]
        case let r as AcceptOrderRig: return r.board.strips.flatMap { [$0.x, $0.y, $0.turn * 100, $0.dropX, $0.dropY] } + [r.board.toolX, r.board.toolY]
        case let r as AcceptMatchRig: return r.desk.board.strips.flatMap { [$0.x, $0.y, $0.turn * 100, $0.lift * 10] }
        case let r as AcceptSortingRig: return r.board.rows.map { $0.goalX ?? 0 } + [r.board.frontY]
        case let r as AcceptStoryRig: return r.desk.board.runs.map(\.written)
        default: return []
        }
    }
    private func run(_ rig: inout any AcceptRig, _ seconds: Double, until stop: (any AcceptRig) -> Bool = { _ in false }) {
        for _ in 0..<Int(seconds / dt) { if stop(rig) { return }; _ = rig.tick(dt) }
    }
    /// 这几秒里最多挪了多少。
    private func drift(_ rig: inout any AcceptRig, _ seconds: Double) -> Double {
        let from = pose(rig); var most = 0.0
        run(&rig, seconds) { r in for (a, b) in zip(from, self.pose(r)) { most = max(most, abs(a - b)) }; return false }
        return most
    }

    func testNothingMovesWhileWaitingForTheAnswer() {
        for look in Look.allCases { for (name, made, q) in rigs(look) {
            var rig = made; _ = rig.sync(.playing, q, 0)
            run(&rig, 14) { $0.canAct }
            _ = rig.act(right: true, .playing); run(&rig, 10) { $0.isWaiting }
            XCTAssertTrue(rig.isWaiting, name)
            _ = rig.sync(.sending, q, 0); run(&rig, name.hasPrefix("剧情") ? 5 : 1.2)   // 剧情题先把选的那句写完
            XCTAssertLessThan(drift(&rig, 5), 0.05, "\(name) 等的时候还在动")
        } }
    }
    func testTheDemonstrationComesTwiceAtMost() {
        for look in Look.allCases { for (name, made, q) in rigs(look) {
            var rig = made; _ = rig.sync(.playing, q, 0)
            run(&rig, 32)
            // 星尘的连线没碰过以前整条轻轻浮着，那不是示范，一碰就停
            XCTAssertLessThan(drift(&rig, 14), name == "连线 stardust" ? 3 : 0.05, "\(name) 没完没了地示范")
        } }
    }
    func testTheDemonstrationNeverComesBackOnceTouched() {
        for look in Look.allCases { for (name, made, q) in rigs(look) {
            var rig = made; _ = rig.sync(.playing, q, 0)
            run(&rig, 14) { $0.canAct }
            _ = rig.undo(.playing); run(&rig, 4)
            XCTAssertLessThan(drift(&rig, 14), 0.05, "\(name) 碰过了还在示范")
        } }
    }
    func testSpringsNeverSwingBack() {
        for k in [150.0, 170, 210, 230, 300, 620, 700, 1200] {
            let c = QZStill.damping(k); XCTAssertGreaterThanOrEqual(c / (2 * k.squareRoot()), 0.9)
            var x = 0.0, v = 0.0, most = 0.0
            for _ in 0..<4000 { v += ((1 - x) * k - v * c) * 0.0005; x += v * 0.0005; most = max(most, x) }
            XCTAssertLessThan(most, 1.02); XCTAssertEqual(x, 1, accuracy: 0.001)
        }
        XCTAssertEqual(QZStill.land(QZStill.settle), 1); XCTAssertEqual(QZStill.land(9), 1)
        XCTAssertEqual(QZStill.breath(0.6), 0); XCTAssertGreaterThan(QZStill.breath(1.4), 0.5)
        for i in 1...40 { XCTAssertGreaterThanOrEqual(QZStill.land(Double(i) / 100), QZStill.land(Double(i - 1) / 100)); XCTAssertLessThanOrEqual(QZStill.land(Double(i) / 100), 1) }
    }
}
