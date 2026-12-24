import Foundation
import XCTest
@testable import L22StoryRun

final class DiePlanTests: XCTestCase {
    typealias M = SRDieMath
    static let widths: [(Double, Double)] = [(375, 812), (393, 852), (402, 874), (440, 956)]

    static func hand(_ cam: DGCamera, _ r: inout DGRandom) -> SRDieThrow {
        let d = cam.distance(atScreenY: cam.line(0.93))
        let tap = Double.random(in: 0..<1, using: &r) < 0.25
        let q = SRQuat(x: .random(in: -1...1, using: &r), y: .random(in: -1...1, using: &r), z: .random(in: -1...1, using: &r), w: .random(in: 0.1...1, using: &r)).normalized
        return SRDieThrow(velocityX: tap ? 0 : .random(in: -2...2, using: &r), velocityY: tap ? 0 : .random(in: -3...0.4, using: &r),
                          start: DGVec3(tap ? 0 : .random(in: -4...4, using: &r), tap ? 1.63 : .random(in: 1.7...8, using: &r), -d), rotation: q)
    }

    /// 宠物那颗平常站的地方。
    static func rival(_ cam: DGCamera) -> (x: Double, y: Double, radius: Double) {
        let d = cam.distance(atScreenY: cam.line(0.40)) - 5, R = SRDieGeometry.radius * 1.34, x = cam.width * d / cam.focal * 0.25
        let s = cam.project(DGGround(distance: d, x: x), height: SRDieGeometry.inner * R)
        return (s.x, s.y, R * s.scale)
    }

    /// 20 面 × 50 个种子，四种屏宽轮着来：点数、停稳、在画内、不压人、时长、没有突跳。
    func testThousandThrows() {
        let lock = NSLock()
        var slides: [Double] = []
        var bad: [String] = [], longest = 0.0, tries = 0, slowest = 0.0
        let t0 = Date()
        DispatchQueue.concurrentPerform(iterations: 1000) { i in
            let face = i % 20 + 1, seed = UInt64(i / 20 + 1) &* 1_000_003 &+ UInt64(face)
            let (w, h) = Self.widths[(i / 20) % 4], cam = DGCamera(width: w, height: h)
            var r = DGRandom(seed: seed)
            let t = Self.hand(cam, &r), avoid = [Self.rival(cam)], c0 = Date()
            let p = SRDiePlan.make(face: face, throwing: t, camera: cam, avoid: avoid, tense: .random(in: 0...1, using: &r), seed: seed)
            let cost = Date().timeIntervalSince(c0)
            let faults = Self.faults(p, face: face, camera: cam, avoid: avoid)
            lock.lock()
            bad += faults.map { "第 \(i) 把：\($0)" }
            longest = max(longest, p.duration); tries += p.tries; slides.append(p.slide); slowest = max(slowest, cost)
            lock.unlock()
        }
        print("1000 把用时 \(String(format: "%.1f", Date().timeIntervalSince(t0))) 秒，最长一把 \(String(format: "%.2f", longest)) 秒，平均试 \(tries / 1000) 次，算得最慢 \(Int(slowest * 1000)) 毫秒")
        slides.sort()
        XCTAssertLessThan(slides[990], 3, "停稳以后要横着拖太远")
        XCTAssertEqual(bad.count, 0, bad.prefix(12).joined(separator: "\n"))
    }

    static func faults(_ p: SRDiePlan, face: Int, camera cam: DGCamera, avoid: [(x: Double, y: Double, radius: Double)]) -> [String] {
        var out: [String] = []
        let R = SRDieGeometry.radius, end = p.pose(at: p.duration), eye = SRDieGeometry.eye(from: end.position, camera: cam)
        if SRDieGeometry.facing(end.rotation, eye: eye)[0] != face { out.append("朝着人的不是 \(face)") }
        let az = atan2(-end.position.x, -end.position.z)
        if SRDieGeometry.facing(end.rotation, eye: DGVec3(sin(az) * cos(0.36), sin(0.36), cos(az) * cos(0.36)))[0] != face { out.append("人的高度看过去不是 \(face)") }
        if p.duration < 2 || p.duration > 3.45 { out.append("时长 \(p.duration)") }
        let corners = SRDieGeometry.vertices.map { M.add(end.position, end.rotation.rotate($0), R) }, low = corners.map(\.y).min()!
        if abs(low) > 1e-3 || corners.filter({ $0.y < low + 1e-3 }).count != 3 { out.append("没贴地 \(low)") }
        for c in corners {
            let s = cam.project(DGGround(distance: -c.z, x: c.x), height: c.y)
            if s.x < 0 || s.x > cam.width || s.y < 60 || s.y > cam.height { out.append("出画 \(s)"); break }
        }
        let me = cam.project(DGGround(distance: -end.position.z, x: end.position.x), height: end.position.y)
        for a in avoid where hypot(me.x - a.x, me.y - a.y) < a.radius + R * me.scale { out.append("压到别人") }
        // 相邻两帧（120 帧）最多转多少；再细看一遍，转角要跟着时间变小，不然就是硬跳。
        var q = p.pose(at: 0), t = 0.0
        while t < p.duration {
            t += 1 / 120.0
            let n = p.pose(at: t), a = q.rotation.angle(to: n.rotation), d = M.length(M.sub(n.position, q.position))
            if a > 0.36 { out.append("第 \(t) 秒转角突跳 \(a)"); break }
            if d > 0.6 { out.append("第 \(t) 秒位置突跳 \(d)"); break }
            if a > 0.2 {
                for k in 0..<8 {
                    let x = p.pose(at: t - Double(k) / 960).rotation.angle(to: p.pose(at: t - Double(k + 1) / 960).rotation)
                    if x > 0.06 { out.append("第 \(t) 秒硬扭 \(x)"); break }
                }
            }
            q = n
        }
        // 停下前那一帧几乎不动，不是被按住的。
        if p.pose(at: p.duration - 1 / 60.0).rotation.angle(to: end.rotation) > 0.03 { out.append("停得太硬") }
        if p.near.last != face || p.near.count > 3 || Set(p.near).count != p.near.count { out.append("near \(p.near)") }
        if p.slowAt <= 0 || p.slowAt >= p.duration { out.append("slowAt \(p.slowAt)") }
        if p.hits.isEmpty || p.hits.contains(where: { $0.strength <= 0 || $0.strength > 1 || $0.time < 0 || $0.time > p.duration }) { out.append("hits") }
        return out
    }

    func testSameSeedSamePlan() {
        let cam = DGCamera(width: 393, height: 852)
        var r = DGRandom(seed: 5)
        let t = Self.hand(cam, &r)
        let a = SRDiePlan.make(face: 7, throwing: t, camera: cam, avoid: [], tense: 0.5, seed: 9), b = SRDiePlan.make(face: 7, throwing: t, camera: cam, avoid: [], tense: 0.5, seed: 9)
        XCTAssertEqual(a.duration, b.duration)
        XCTAssertEqual(a.near, b.near)
        for i in 0...200 {
            let x = a.pose(at: a.duration * Double(i) / 200), y = b.pose(at: b.duration * Double(i) / 200)
            XCTAssertEqual(x.position, y.position)
            XCTAssertEqual(x.rotation, y.rotation)
        }
    }

    func testStartsInTheHandAndRelabelIsInvisible() {
        let cam = DGCamera(width: 393, height: 852)
        var r = DGRandom(seed: 11)
        for seed in 1...10 {
            let t = Self.hand(cam, &r), p = SRDiePlan.make(face: seed, throwing: t, camera: cam, avoid: [], tense: 0, seed: UInt64(seed))
            XCTAssertLessThan(M.length(M.sub(p.pose(at: 0).position, t.start)), 1e-9)
            XCTAssertLessThan(p.shown(at: 0).rotation.angle(to: t.rotation), 1e-9)
            // 换编号前后外形一样：十二个角还在原来十二个位置上。
            let at = p.firstHit + 0.01, a = p.pose(at: at).rotation, b = p.shown(at: p.firstHit - 1e-9).rotation, c = p.pose(at: p.firstHit - 1e-9).rotation
            XCTAssertEqual(p.shown(at: at).rotation, a)
            for v in SRDieGeometry.vertices {
                let w = b.rotate(v)
                XCTAssertTrue(SRDieGeometry.vertices.contains { M.length(M.sub(c.rotate($0), w)) < 1e-6 })
            }
        }
    }

    /// 坏数据也得有个结果：速度不是数、点数越界、挤满了人。
    func testBadInput() {
        let cam = DGCamera(width: 375, height: 667)
        let t = SRDieThrow(velocityX: .nan, velocityY: .infinity, start: DGVec3(0, 0, -15), rotation: SRQuat(x: 0, y: 0, z: 0, w: 0))
        let p = SRDiePlan.make(face: 99, throwing: t, camera: cam, avoid: [(x: 187, y: 400, radius: 400)], tense: .nan, seed: 0)
        XCTAssertEqual(p.face, 20)
        XCTAssertTrue(p.pose(at: .nan).position.x.isFinite)
        XCTAssertTrue((2...3.45).contains(p.duration))
    }
}

final class DieGeometryTests: XCTestCase {
    typealias M = SRDieMath
    func testFaces() {
        let f = SRDieGeometry.faces
        XCTAssertEqual(SRDieGeometry.vertices.count, 12)
        XCTAssertEqual(f.map(\.number).sorted(), Array(1...20))
        for a in f {
            let b = f.first { M.dot($0.normal, a.normal) < -0.99 }!
            XCTAssertEqual(a.number + b.number, 21)
            XCTAssertEqual(M.dot(a.up, a.normal), 0, accuracy: 1e-9)
        }
        let petals = f.filter { $0.number <= 5 }.map { Set($0.corners) }
        XCTAssertEqual(petals.dropFirst().reduce(petals[0]) { $0.intersection($1) }, [SRDieGeometry.cap])
        for n in 1...5 {   // 挨着的两瓣共一条棱
            let a = Set(SRDieGeometry.byNumber[n].corners), b = Set(SRDieGeometry.byNumber[n % 5 + 1].corners)
            XCTAssertEqual(a.intersection(b).count, 2)
        }
    }

    /// 网页 die.js 跑出来的真值（node 里原样执行它的几何那一段）。
    func testMatchesTheWebPage() throws {
        let web = DieWebTruth.faces
        XCTAssertEqual(web.count, 20)
        for (n, corners, up) in web {
            let f = SRDieGeometry.byNumber[n]
            XCTAssertEqual(f.corners, corners, "\(n) 号面")
            XCTAssertLessThan(M.length(M.sub(f.up, DGVec3(up[0], up[1], up[2]))), 1e-6, "\(n) 号面的上方")
        }
        for (n, az, q) in DieWebTruth.rests {
            let mine = n == 0 ? SRDieGeometry.restCap(azimuth: az) : SRDieGeometry.rest(face: n, azimuth: az)
            XCTAssertLessThan(mine.angle(to: SRQuat(x: q[0], y: q[1], z: q[2], w: q[3])), 1e-6, "\(n) 号面平放")
        }
    }

    func testRestFacesThePlayer() {
        for n in 1...20 {
            for az in [-0.6, 0, 0.35] {
                let q = SRDieGeometry.rest(face: n, azimuth: az)
                XCTAssertEqual(SRDieGeometry.facing(q, eye: DGVec3(sin(az) * cos(0.36), sin(0.36), cos(az) * cos(0.36)))[0], n)
                XCTAssertEqual(SRDieGeometry.drop(q), SRDieGeometry.inner, accuracy: 1e-6)
            }
        }
    }

    func testQuat() {
        let a = SRQuat(axis: DGVec3(0, 1, 0), angle: 1), b = SRQuat(axis: DGVec3(0, 1, 0), angle: 2)
        XCTAssertEqual(a.slerp(to: b, 0.5).angle(to: SRQuat(axis: DGVec3(0, 1, 0), angle: 1.5)), 0, accuracy: 1e-9)
        XCTAssertEqual((a * a.inverse).angle(to: .identity), 0, accuracy: 1e-9)
        XCTAssertEqual((a * a).angle(to: b), 0, accuracy: 1e-9)
        XCTAssertEqual(SRQuat(axis: DGVec3(0, 0, 1), angle: .pi / 2).rotate(DGVec3(1, 0, 0)).y, 1, accuracy: 1e-9)
    }
}

final class DieLoopTests: XCTestCase {
    typealias M = SRDieMath
    /// 接缝两边：位置、朝向一样，速度、转速也一样；接上以后照样停在那个数。
    func testSeam() {
        let lock = NSLock()
        var bad: [String] = []
        DispatchQueue.concurrentPerform(iterations: 120) { i in
            let (w, h) = DiePlanTests.widths[i % 4], cam = DGCamera(width: w, height: h)
            var r = DGRandom(seed: UInt64(i) + 40)
            let loop = SRDieLoop(throwing: DiePlanTests.hand(cam, &r), camera: cam, seed: UInt64(i)), face = i % 20 + 1
            let when = Double(i % 24) * 0.25 + 0.05, rival = DiePlanTests.rival(cam)
            let (at, p) = loop.land(on: face, after: when, avoid: [rival], tense: 0.5, seed: UInt64(i)), e = 1e-4
            var out: [String] = []
            let a = loop.pose(at: at), b = p.shown(at: 0)
            if at < when || at > when + 0.35 { out.append("接缝时间 \(at)") }
            if M.length(M.sub(a.position, b.position)) > 1e-9 { out.append("位置断开") }
            if a.rotation.angle(to: b.rotation) > 1e-9 { out.append("朝向断开") }
            let m = loop.motion(at: at), n = p.shown(at: e), v = M.scale(M.sub(n.position, b.position), 1 / e)
            // 半步重力以内的差别（50 ÷ 120）看不出来。
            if M.length(M.sub(v, m.velocity)) > 0.7 { out.append("速度断开 \(v) \(m.velocity)") }
            let spin = b.rotation.angle(to: n.rotation) / e
            if abs(spin - M.length(m.spin)) > 0.6 { out.append("转速断开 \(spin) \(M.length(m.spin))") }
            let end = p.pose(at: p.duration)
            if SRDieGeometry.facing(end.rotation, eye: SRDieGeometry.eye(from: end.position, camera: cam))[0] != face { out.append("点数不对") }
            if p.duration > 3.45 || at + p.duration < 2 { out.append("时长 \(at) + \(p.duration)") }
            lock.lock(); bad += out.map { "\(i)：\($0)" }; lock.unlock()
        }
        XCTAssertEqual(bad.count, 0, bad.prefix(12).joined(separator: "\n"))
    }

    /// 一直没有点数：四十秒里不停、不出画、不钻地。
    func testKeepsRolling() {
        for i in 0..<24 {
            let (w, h) = DiePlanTests.widths[i % 4], cam = DGCamera(width: w, height: h)
            var r = DGRandom(seed: UInt64(i) + 900)
            let loop = SRDieLoop(throwing: DiePlanTests.hand(cam, &r), camera: cam, seed: UInt64(i))
            var t = 0.5, still = 0.0, off = 0
            while t < 40 {
                let a = loop.pose(at: t), b = loop.pose(at: t + 1 / 60.0)
                still = a.rotation.angle(to: b.rotation) < 0.01 && M.length(M.sub(b.position, a.position)) < 0.02 ? still + 1 : 0   // 腾空时偶尔转得慢，不算停
                XCTAssertLessThan(still, 12, "第 \(t) 秒停住了")
                XCTAssertGreaterThan(a.position.y - SRDieGeometry.drop(a.rotation) * SRDieGeometry.radius, -0.25)
                let s = cam.project(DGGround(distance: -a.position.z, x: a.position.x), height: a.position.y)
                if s.x < 0 || s.x > w || s.y < 0 || s.y > h { off += 1 }
                t += 1 / 60.0
            }
            XCTAssertEqual(off, 0, "第 \(i) 把出画 \(off) 帧")
        }
    }

    /// 接了一段又一段：接缝看不出来，不越滚越快，也不重复。
    func testLongRollHasNoSeamAndNoRepeat() {
        for i in 0..<12 {
            let (w, h) = DiePlanTests.widths[i % 4], cam = DGCamera(width: w, height: h)
            var r = DGRandom(seed: UInt64(i) + 300)
            let loop = SRDieLoop(throwing: DiePlanTests.hand(cam, &r), camera: cam, seed: UInt64(i))
            func speed(_ from: Double) -> Double { stride(from: from, to: from + 6, by: 0.05).map { M.length(loop.motion(at: $0).spin) }.reduce(0, +) / 120 }
            var t = 1.0
            while t < 40 {
                let a = loop.pose(at: t), b = loop.pose(at: t + SRDieRigid.frame)
                XCTAssertLessThan(M.length(M.sub(b.position, a.position)), 0.5, "第 \(t) 秒跳了一下")
                XCTAssertLessThan(a.rotation.angle(to: b.rotation), 0.5, "第 \(t) 秒转了一下")
                t += SRDieRigid.frame
            }
            XCTAssertLessThan(speed(34), speed(4) * 1.6 + 2, "越滚越快")
            for shift in stride(from: 1.0, to: 20, by: 0.5) {
                let gap = stride(from: 12.0, to: 16, by: 0.1).map { M.length(M.sub(loop.pose(at: $0).position, loop.pose(at: $0 + shift).position)) }.max()!
                XCTAssertGreaterThan(gap, 0.5, "隔 \(shift) 秒滚的是同一段")
            }
        }
    }

    /// 等多久接上去都停在要的那个数上。
    func testLandsAfterAnyWait() {
        for (i, wait) in [0.1, 3, 9, 30].enumerated() {
            let cam = DGCamera(width: 390, height: 844)
            var r = DGRandom(seed: UInt64(i) + 70)
            let loop = SRDieLoop(throwing: DiePlanTests.hand(cam, &r), camera: cam, seed: UInt64(i)), face = 3 + i * 5, got = loop.land(on: face, after: wait, avoid: [], tense: 0.5, seed: 4)
            XCTAssertLessThanOrEqual(got.at, wait + 0.35)
            XCTAssertLessThan(M.length(M.sub(loop.pose(at: got.at).position, got.plan.shown(at: 0).position)), 1e-9)
            let end = got.plan.pose(at: got.plan.duration)
            XCTAssertEqual(SRDieGeometry.facing(end.rotation, eye: SRDieGeometry.eye(from: end.position, camera: cam))[0], face, "\(wait) 秒")
        }
    }
}

final class DieSkinTests: XCTestCase {
    func testContrast() {
        for l in DGLook.allCases {
            for p in DGPalette.allCases {
                let s = SRDieSkin.make(look: l, palette: p)
                XCTAssertGreaterThanOrEqual(SRDieSkin.contrast(s.body, s.ink), 3, "\(l) \(p) \(s.body) \(s.ink)")
                for c in [s.body, s.ink, s.edge, s.glow, s.passed, s.failed, s.critical, s.gold, s.shade, s.base] + s.luck {
                    XCTAssertNotNil(c.range(of: "^#[0-9a-f]{6}$", options: .regularExpression), c)
                }
                XCTAssertEqual(s.luck.count, 5)
            }
        }
        XCTAssertEqual(SRDieSkin.contrast("#ffffff", "#000000"), 21, accuracy: 1e-9)
    }

    func testWarmFaces() {
        for luck in 0...7 { for f in 0...20 { XCTAssertEqual(SRDieSkin.warm(face: f, luck: luck), f >= 1 && f <= min(luck, 5)) } }
    }
}
