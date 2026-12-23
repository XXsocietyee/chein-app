import XCTest
@testable import L22StoryRun

final class SRPetTouchTests: XCTestCase {
    private func run(_ b: inout SRPetBody, _ seconds: Double, fps: Double = 60) { for _ in 0..<Int(seconds * fps) { b.step(1 / fps) } }

    /// 网页 play3d.js 的 flesh() 原样照抄，逐点比。
    func testSameShapeAsTheWeb() {
        var b = SRPetBody()
        b.press(u: 0.2, v: 0.5); for _ in 0..<12 { b.stroke(u: 0.25, v: 0.55, du: 0.05, dv: 0.03); b.step(1 / 60) }
        b.squash(-3); b.lean(1); run(&b, 0.05)
        let sq = min(0.35, max(-0.4, b.stretch)), sy = 1 + sq, sx = 1 - sq * 0.7
        for x in [-0.5, -0.1, 0.2, 0.6] { for y in [-0.1, 0, 0.3, 0.7, 1.2] {
            let w = exp(-(pow(x - b.touch.u, 2) + pow(y - b.touch.v, 2)) / 0.1), hh = min(1.1, max(0, y + 0.02))
            let p = b.place(x: x, y: y)
            XCTAssertEqual(p.x, (x + b.fur.u * w) * sx + b.shear * hh * hh, accuracy: 1e-9)
            XCTAssertEqual(p.y, (y + b.fur.v * w * min(1, hh * 2)) * sy, accuracy: 1e-9)
        } }
    }
    func testFurFollowsTheFingerMostNearIt() {
        var b = SRPetBody()
        b.press(u: 0.2, v: 0.6)
        for _ in 0..<10 { b.stroke(u: 0.2, v: 0.6, du: 0.05, dv: 0); b.step(1 / 60) }
        let near = b.place(x: 0.2, y: 0.6).x - 0.2, mid = b.place(x: 0.45, y: 0.6).x - 0.45, far = b.place(x: -0.5, y: 0.1).x + 0.5
        XCTAssertGreaterThan(near, 0.05); XCTAssertGreaterThan(near, mid); XCTAssertGreaterThan(mid, far); XCTAssertLessThan(abs(far), 0.01)
    }
    func testPressSinksAndReleaseSpringsBackPastRest() {
        var b = SRPetBody()
        b.press(u: 0, v: 0.6); run(&b, 0.6)
        XCTAssertEqual(b.fur.v, -0.07, accuracy: 0.01)
        XCTAssertFalse(b.isResting)
        b.release()
        var top = -1.0
        for _ in 0..<60 { b.step(1 / 60); top = max(top, b.fur.v) }
        XCTAssertGreaterThan(top, 0.005)   // 弹过头一点才像毛
        run(&b, 3); XCTAssertTrue(b.isResting); XCTAssertEqual(SRPetMesh.points(b), SRPetMesh.rest)
    }
    func testFeetStayPut() {
        var b = SRPetBody()
        b.poke(.belly, u: 0.2, v: 0.5, right: true, times: 1)
        for _ in 0..<60 { b.step(1 / 60); XCTAssertLessThan(abs(b.place(x: 0, y: 0).x), 0.05); XCTAssertEqual(b.place(x: 0, y: 0).y, 0, accuracy: 0.01) }
    }
    func testEachPartReactsItsOwnWay() {
        var head = SRPetBody(), belly = SRPetBody(), foot = SRPetBody()
        head.poke(.head, u: 0, v: 0.9, right: false, times: 1); belly.poke(.belly, u: 0.2, v: 0.5, right: true, times: 1); foot.poke(.foot, u: 0, v: 0.1, right: false, times: 1)
        head.step(0.05); belly.step(0.05); foot.step(0.05)
        XCTAssertLessThan(head.fur.v, -0.05); XCTAssertEqual(head.height, 0)
        XCTAssertLessThan(belly.fur.u, -0.05); XCTAssertGreaterThan(foot.height, 0.2)
        var many = SRPetBody(); many.poke(.belly, u: 0.2, v: 0.5, right: true, times: 3); many.step(0.1); belly.step(0.05)
        XCTAssertGreaterThan(many.height, belly.height)
    }
    /// 五只高矮不同，每一只的头、肚子、脚都要点得到。
    func testEveryPetHasAHeadABellyAndFeet() {
        for pet in DGPet.allCases {
            let s = SRPetShape.of(pet)
            XCTAssertEqual(s.part(at: s.tall * 0.95), .head, pet.rawValue); XCTAssertEqual(s.part(at: s.tall * 0.5), .belly); XCTAssertEqual(s.part(at: s.tall * 0.08), .foot)
        }
    }
    func testSwingsBehindTheHandAndSettles() {
        var b = SRPetBody()
        b.lift()
        for _ in 0..<12 { b.carry(height: 5, sideSpeed: 12, dt: 1 / 60); b.step(1 / 60) }
        XCTAssertLessThan(b.swing, -0.05)   // 手往右，脚留在左边
        XCTAssertLessThan(b.place(x: 0, y: 0).x, -0.03)
        XCTAssertEqual(b.height, 5)
        b.land(); XCTAssertEqual(b.height, 0); run(&b, 4); XCTAssertTrue(b.isResting)
    }
    func testNothingBreaksUnderWildHands() {
        var b = SRPetBody(), random = DGRandom(seed: 9)
        for i in 0..<4000 {
            switch Int.random(in: 0..<8, using: &random) {
            case 0: b.press(u: .random(in: -1...1, using: &random), v: .random(in: -1...2, using: &random))
            case 1: b.stroke(u: .random(in: -1...1, using: &random), v: .random(in: 0...1, using: &random), du: .random(in: -9...9, using: &random), dv: .nan)
            case 2: b.stroke(u: 0.1, v: 0.5, du: .random(in: -9...9, using: &random), dv: .random(in: -9...9, using: &random))
            case 3: b.release()
            case 4: b.lift()
            case 5: b.carry(height: .random(in: -5...20, using: &random), sideSpeed: .random(in: -900...900, using: &random), dt: 0.016)
            case 6: b.land()
            default: b.poke(SRPetShape.Part.allCases[i % 3], u: 0.1, v: 0.5, right: i % 2 == 0, times: i % 6)
            }
            b.step(.random(in: 0.001...0.1, using: &random))
            for p in SRPetMesh.points(b) { XCTAssertTrue(p.x.isFinite && p.y.isFinite && abs(p.x) < 6 && abs(p.y) < 6) }
        }
    }
    /// 小程序出过的毛病：跳起来那一下去量身子在哪，把速度清零了，跳被吃掉。这里每一帧都量、都按、都算网，跳多高一点不能少。
    func testJumpIsNotEatenByMeasuringOrTouching() {
        func peak(_ start: (inout SRPetBody) -> Void) -> Double {
            var b = SRPetBody(), top = 0.0
            start(&b)
            for _ in 0..<90 {
                _ = SRPetPlace.make(camera: DGCamera(width: 390, height: 844), spot: DGGround(distance: 20, x: 0), tall: 11, body: b, shape: .of(.mashu)); _ = SRPetMesh.points(b)
                b.press(u: 0, v: 0.5); b.stroke(u: 0, v: 0.5, du: 0.01, dv: 0); b.release()
                b.step(1 / 60); top = max(top, b.height)
            }
            XCTAssertEqual(b.height, 0)
            return top
        }
        func web(_ n: Double) -> Double { pow(8 + n * 1.7, 2) / 68 }
        XCTAssertEqual(peak { $0.poke(.foot, u: 0, v: 0.1, right: false, times: 1) }, web(2), accuracy: 0.08)            // 点脚
        XCTAssertEqual(peak { $0.poke(.belly, u: 0, v: 0.4, right: false, times: 3) }, web(3), accuracy: 0.08)          // 连点肚子
        XCTAssertEqual(peak { $0.hop(3) }, web(3), accuracy: 0.08)                                                       // 答对、玩赢
        XCTAssertEqual(peak { $0.squash(-4); $0.hop(2.4) }, web(2.4), accuracy: 0.08)                                    // 掷赢
    }
    func testTuftsFadeAndGo() {
        var p = SRPetPuffs(), random = DGRandom(seed: 3)
        for _ in 0..<40 { p.add(1, at: DGGround(distance: 20, x: 0), height: 5, small: true, color: "#ff9a3c", using: &random) }
        XCTAssertEqual(p.all.count, SRPetPuffs.limit)
        for _ in 0..<40 { p.step(1 / 60) }
        XCTAssertTrue(p.isEmpty)
    }
}
