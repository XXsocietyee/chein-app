import XCTest
@testable import L22StoryRun

/// 松手算掷还是放回去；手机晃一下灯怎么荡。node/DuelShake.mjs 里和网页逐条对。
final class DieHandTests: XCTestCase {
    func testPutsBackOnlyWhenHeldStillAndNear() {
        XCTAssertTrue(SRDieHand.putsBack(speed: 0.119, distance: 69.9, held: 0.321))
        XCTAssertFalse(SRDieHand.putsBack(speed: 0.121, distance: 69.9, held: 0.321))
        XCTAssertFalse(SRDieHand.putsBack(speed: 0.119, distance: 70.1, held: 0.321))
        XCTAssertFalse(SRDieHand.putsBack(speed: 0.119, distance: 69.9, held: 0.319))
    }

    func testTapStillThrowsAndLongHoldGoesBack() {
        var h = SRDieHand()
        h.begin(x: 200, y: 600, at: 0)
        XCTAssertFalse(h.putsBack(x: 200, y: 600, at: 0.08))
        XCTAssertTrue(h.putsBack(x: 200, y: 600, at: 0.5))
        for k in 1...10 { _ = h.move(x: 200, y: 600 - Double(k) * 5, at: 0.4 + Double(k) / 60) }
        XCTAssertFalse(h.putsBack(x: 200, y: 550, at: 0.57), "正往上甩")
        XCTAssertTrue(h.putsBack(x: 200, y: 550, at: 1), "停住了才松")
        // 走过六下以后，按下的地方还记得。
        for k in 1...10 { _ = h.move(x: 200, y: 550 - Double(k) * 10, at: 1 + Double(k) / 60) }
        XCTAssertFalse(h.putsBack(x: 200, y: 450, at: 2), "拎远了松开还是掷")
    }

    /// 落下来还在弹：从原处往上甩、抓在半空，都认；隔壁和很远的地方不认。
    func testGrabCoversTheWholeHop() {
        for (width, height) in [(320.0, 568.0), (375, 812), (390, 844), (430, 932)] {
            var m = SRDieMotion(skin: .make(look: .stardust, palette: .standard), camera: DGCamera(width: width, height: height))
            m.appear(falling: true)
            func screen(_ p: DGVec3) -> (x: Double, y: Double, radius: Double) { let s = m.camera.project(DGGround(distance: -p.z, x: p.x), height: p.y); return (s.x, s.y, 40) }
            var most = 0.0
            for _ in 0..<240 {
                let foot = screen(m.foot), now = screen(m.position)
                most = max(most, foot.y - now.y)
                for k in 0...10 {
                    let y = foot.y + (now.y - foot.y) * Double(k) / 10
                    XCTAssertTrue(SRDieHand.touches(x: foot.x, y: y, die: now, foot: foot), "\(width) 第 \(k) 段")
                }
                XCTAssertFalse(SRDieHand.touches(x: foot.x + SRDieHand.reach + 4, y: foot.y, die: now, foot: foot))
                XCTAssertFalse(SRDieHand.touches(x: now.x, y: now.y - SRDieHand.reach - 4, die: now, foot: foot))
                m.step(1 / 120.0)
            }
            XCTAssertGreaterThan(most, SRDieHand.reach, "\(width) 跳得比老的范围高，只看现在在哪就抓不到原处")
            XCTAssertEqual(m.foot, m.position, "停稳以后和原来一样")
        }
    }

    func testSloshMovesTheLampNotTheDie() {
        var m = SRDieMotion(skin: .make(look: .stardust, palette: .standard), camera: DGCamera(width: 393, height: 852))
        m.appear(falling: false)
        for _ in 0..<240 { m.step(1 / 120.0) }
        let at = m.position, turned = m.rotation, lamp = m.body.lamp
        m.slosh(x: 1.6, y: 0)
        XCTAssertEqual(m.position, at); XCTAssertEqual(m.rotation, turned)
        var far = 0.0
        for _ in 0..<24 { m.step(1 / 120.0); far = max(far, SRDieMath.length(SRDieMath.sub(m.body.lamp, lamp))) }
        XCTAssertGreaterThan(far, 0.05)
        for _ in 0..<240 { m.step(1 / 120.0) }
        XCTAssertLessThan(SRDieMath.length(SRDieMath.sub(m.body.lamp, lamp)), 0.01)
    }

    func testSloshIsStillWhenReduced() {
        var m = SRDieMotion(skin: .make(look: .stardust, palette: .standard), camera: DGCamera(width: 393, height: 852))
        m.reduced = true
        m.appear(falling: false)
        m.step(1 / 120.0)
        let lamp = m.body.lamp
        m.slosh(x: 3, y: 3)
        m.step(1 / 120.0)
        XCTAssertEqual(m.body.lamp, lamp)
    }
}
