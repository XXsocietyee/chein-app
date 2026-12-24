import Foundation
import XCTest
@testable import L22StoryRun

/// 骰子是实的，手里那颗端正、不大不小，飞出去接得上。数和小程序的对照在 DieLensTruth，node 那边是 solid/hand.mjs、solid/shader.mjs。
final class DieSolidTests: XCTestCase {
    typealias M = SRDieMath
    static let screens: [(Double, Double)] = [(375, 812), (390, 844), (430, 932)]

    private func motion(_ width: Double, _ height: Double, luck: Int = 0) -> SRDieMotion {
        var m = SRDieMotion(skin: .make(look: .stardust, palette: .standard), camera: DGCamera(width: width, height: height), luck: luck)
        m.appear(falling: false)
        for _ in 0..<180 { m.step(1 / 120.0) }
        return m
    }
    /// 骰子身上一点画在屏幕哪里。
    private func spot(_ m: SRDieMotion, _ v: DGVec3) -> (x: Double, y: Double) {
        let at = m.middle
        return SRDieLens.project(SRDieLens.matrix(m.camera, at: at, near: m.near), M.add(at, v, SRDieMotion.radius * m.size), camera: m.camera)
    }

    /// 手里那颗占屏宽 32% 到 34%，上半和下半一样大。
    func testHandDieIsAThirdOfTheScreenAndLevel() {
        for (w, h) in Self.screens {
            let m = motion(w, h)
            XCTAssertEqual(m.near, 1)
            let xs = SRDieGeometry.vertices.map { spot(m, m.rotation.rotate($0)).x }, share = (xs.max()! - xs.min()!) / w
            XCTAssertTrue((0.32...0.34).contains(share), "\(w) 宽占 \(share)")
            let eye = M.sub(DGVec3(m.camera.pan, DGCamera.eye, -m.camera.push), m.middle), far = hypot(eye.y, eye.z), up = DGVec3(0, eye.z / far, -eye.y / far)
            let o = spot(m, DGVec3(0, 0, 0)), top = spot(m, up), low = spot(m, M.scale(up, -1))
            XCTAssertEqual((o.y - top.y) / (low.y - o.y), 1, accuracy: 0.01)
        }
    }

    func testLensMatchesTheMiniProgram() {
        XCTAssertGreaterThan(DieLensTruth.rows.count, 20)
        for r in DieLensTruth.rows {
            var c = DGCamera(width: r[0], height: r[1])
            c.push = r[2]; c.pan = r[3]
            let p = DGVec3(r[4], r[5], r[6])
            XCTAssertEqual(SRDieLens.small(c, z: p.z), r[8], accuracy: 1e-6)
            let s = SRDieLens.project(SRDieLens.matrix(c, at: p, near: r[7]), DGVec3(p.x + 1.3, p.y - 0.4, p.z + 0.9), camera: c)
            XCTAssertEqual(s.x, r[9], accuracy: 1e-5); XCTAssertEqual(s.y, r[10], accuracy: 1e-5)
        }
    }

    /// near 是 0 就是场景那套镜头，和宠物、地面对得上。
    func testSceneLensIsTheSharedCamera() {
        var c = DGCamera(width: 393, height: 852)
        c.push = 1.5; c.pan = -0.6; c.lift = 2; c.zoom = 1.3; c.rise = 20
        for p in [DGVec3(0, 1.6, -13), DGVec3(3, 5, -20), DGVec3(-4, 0.06, -40)] {
            let a = SRDieLens.project(SRDieLens.matrix(c, at: p, near: 0), p, camera: c), b = c.project(DGGround(distance: -p.z, x: p.x), height: p.y)
            XCTAssertEqual(a.x, b.x, accuracy: 1e-6); XCTAssertEqual(a.y, b.y, accuracy: 1e-6)
        }
    }

    /// 扔出去：位置和大小一格一格连着；停稳就是场景里本来的样子。回手里也一样。
    func testHandOffHasNoJump() {
        for (w, h) in Self.screens {
            var m = motion(w, h)
            /// 屏幕上的半径，除掉远近本身；镜头和大小在换的那一份。
            func look(_ m: SRDieMotion) -> (wide: Double, drop: Double) {
                let k = m.camera.focal / (-m.position.z - m.camera.push), a = spot(m, DGVec3(1, 0, 0)), b = spot(m, DGVec3(-1, 0, 0)), o = spot(m, DGVec3(0, 0, 0))
                let s = m.camera.project(DGGround(distance: -m.position.z, x: m.position.x), height: m.position.y)
                return ((a.x - b.x) / 2 / k / SRDieMotion.radius, (o.y - s.y) / k)
            }
            func run(_ frames: Int) {
                var was = look(m), y = m.position.y
                for _ in 0..<frames {
                    m.step(1 / 60.0)
                    let now = look(m), moved = abs(m.position.y - y)
                    XCTAssertLessThan(abs(now.wide - was.wide), 0.035); XCTAssertLessThan(abs(now.drop - was.drop), 0.035 + moved * 0.25)
                    was = now; y = m.position.y
                }
            }
            m.toss(velocityX: 0.3, velocityY: -1.4, seed: 7)
            run(80)
            XCTAssertEqual(m.near, 0); XCTAssertEqual(m.size, 1); XCTAssertEqual(m.middle, m.position)
            m.comeBack()
            run(60)
            XCTAssertEqual(m.near, 1); XCTAssertLessThan(m.size, 0.8)
        }
    }

    /// 只管画：滚法、停在哪、哪一面都还是计划里的。
    func testLandsWhereThePlanSays() {
        for face in [1, 7, 14, 20] {
            var m = motion(390, 844)
            m.toss(velocityX: 0.5, velocityY: -1.7, seed: UInt64(face))
            guard let loop = m.loop else { return XCTFail("没扔出去") }
            let got = loop.land(on: face, after: 0.3, avoid: [], tense: 0.4, seed: 9)
            XCTAssertTrue(m.join(at: got.at, plan: got.plan))
            for _ in 0..<900 where m.flying { m.step(1 / 120.0) }
            let end = got.plan.pose(at: got.plan.duration)
            XCTAssertEqual(m.face, face); XCTAssertEqual(m.position, end.position); XCTAssertEqual(m.rotation, end.rotation)
            XCTAssertEqual(m.size, 1); XCTAssertEqual(m.near, 0)
            // 收干净了还停在场上，不会自己缩回去；一碰就回到手里那套。
            m.reset()
            for _ in 0..<120 { m.step(1 / 120.0) }
            XCTAssertEqual(m.near, 0)
            m.grab()
            for _ in 0..<120 { m.step(1 / 120.0) }
            XCTAssertEqual(m.near, 1)
        }
    }

    func testReducedMotionSwitchesAtOnce() {
        var m = SRDieMotion(skin: .make(look: .paper, palette: .standard), camera: DGCamera(width: 390, height: 844))
        m.reduced = true
        m.appear(falling: false)
        XCTAssertLessThan(m.size, 0.8)
        m.place(face: 4, avoid: [])
        XCTAssertEqual(m.size, 1); XCTAssertEqual(m.face, 4)
        m.comeBack()
        XCTAssertEqual(m.near, 1)
    }

    /// 没亮的数字对面至少 3 倍，亮的至少 4.5 倍；五种配色都算。
    func testNumbersReadOnSolidFaces() {
        for l in DGLook.allCases {
            for p in DGPalette.allCases {
                let s = SRDieSkin.make(look: l, palette: p)
                XCTAssertGreaterThanOrEqual(SRDieSkin.contrast(s.body, s.ink), 3, "\(l) \(p)")
                for c in [s.glow, s.passed, s.failed, s.critical] { XCTAssertGreaterThanOrEqual(SRDieSkin.contrast(s.litBody, c), 4.5, "\(l) \(p) \(c)") }
            }
        }
    }

    /// 着色器里的料和 SRDieSkin.stones 是同一组数；没有折射，画出来不透。
    func testShaderUsesTheSameStones() {
        let source = SRDieShader.source
        for s in SRDieSkin.stones {
            let text = "float3(" + [s.x, s.y, s.z].map { String(format: "%.3f", $0) }.joined(separator: ", ") + ")"
            XCTAssertTrue(source.contains(text), text)
        }
        XCTAssertFalse(source.contains("refract("))
        XCTAssertTrue(source.contains("return float4(clamp(C, 0.0, 1.0), 1.0);"))
    }

    /// 一包的大小、次序和着色器里的 U 一样：24 个四个一组。
    func testUniformLayout() {
        XCTAssertEqual(MemoryLayout<SRDieUniform>.size, 384); XCTAssertEqual(MemoryLayout<SRDieUniform>.stride, 384)
        XCTAssertEqual(MemoryLayout<SRDieUniform>.offset(of: \.eye), 96); XCTAssertEqual(MemoryLayout<SRDieUniform>.offset(of: \.blaze), 368)
    }
}
