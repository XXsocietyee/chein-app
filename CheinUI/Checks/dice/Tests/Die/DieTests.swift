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

    static func seek(_ t: SRDieThrow, _ cam: DGCamera, avoid: [(x: Double, y: Double, radius: Double)] = []) -> SRDieSeek { SRDieSeek(thrown: t, camera: cam, avoid: avoid) }

    // 原来的「一千把」查的是旧的那套：总长 2～3.45 秒、最后要横着拖多远。拖、拧、变速都没有了，换成 DieHeftTests 的二百把。

    func testSameSeedSameTrack() {
        let cam = DGCamera(width: 393, height: 852)
        var r = DGRandom(seed: 5)
        let find = Self.seek(Self.hand(cam, &r), cam), a = find.toss(seed: 9, tries: 60), b = find.toss(seed: 9, tries: 60)
        XCTAssertEqual(a.duration, b.duration)
        XCTAssertEqual(a.hits, b.hits)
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
            let t = Self.hand(cam, &r), p = SRDiePlan(track: Self.seek(t, cam).toss(seed: UInt64(seed), tries: 40), face: seed)
            XCTAssertLessThan(M.length(M.sub(p.pose(at: 0).position, t.start)), 1e-9)
            XCTAssertLessThan(p.shown(at: 0).rotation.angle(to: t.rotation), 1e-9)
            // 换编号前后外形一样：十二个角还在原来十二个位置上。
            let at = p.since, a = p.track.pose(at: at).rotation, b = p.pose(at: at).rotation
            XCTAssertEqual(p.since, p.track.firstHit)
            XCTAssertEqual(p.shown(at: at).rotation, b)
            XCTAssertEqual(p.shown(at: at - 1e-9).rotation, p.track.pose(at: at - 1e-9).rotation)
            for v in SRDieGeometry.vertices {
                let w = b.rotate(v)
                XCTAssertTrue(SRDieGeometry.vertices.contains { M.length(M.sub(a.rotate($0), w)) < 1e-6 })
            }
            XCTAssertEqual(p.near.last, seed)
            XCTAssertEqual(Set(p.near).count, p.near.count)
        }
    }

    /// 坏数据也得有个结果：速度不是数、点数越界、挤满了人。
    func testBadInput() {
        let cam = DGCamera(width: 375, height: 667)
        let t = SRDieThrow(velocityX: .nan, velocityY: .infinity, start: DGVec3(0, 0, -15), rotation: SRQuat(x: 0, y: 0, z: 0, w: 0))
        let p = SRDiePlan(track: Self.seek(t, cam, avoid: [(x: 187, y: 400, radius: 400)]).toss(seed: 0, tries: 60), face: 99)
        XCTAssertEqual(p.face, 20)
        XCTAssertTrue(p.pose(at: .nan).position.x.isFinite)
        XCTAssertTrue((1...4).contains(p.duration))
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
