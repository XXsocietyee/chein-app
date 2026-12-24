import XCTest
@testable import L22StoryRun

final class SRPetBodyTests: XCTestCase {
    private struct Clip: Decodable { var frames: Int, fps: Double, pingpong: Bool }
    private struct Ref: Decodable { var clips: [String: Clip] }

    func testClipTableMatchesTheWeb() throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../ref/pet.json")
        let ref = try JSONDecoder().decode(Ref.self, from: Data(contentsOf: file))
        XCTAssertEqual(Set(ref.clips.keys), Set(DGPetClip.allCases.map(\.rawValue)))
        for clip in DGPetClip.allCases {
            let want = ref.clips[clip.rawValue]!, s = SRPetSheet.info(clip)
            XCTAssertEqual(s, SRPetSheet(frames: want.frames, fps: want.fps, pingpong: want.pingpong))
            // 按网页的算法一格格对。
            for i in 0..<want.frames * 3 {
                let n = want.frames, f = want.pingpong ? { let m = i % (2 * n - 2); return m < n ? m : 2 * n - 2 - m }() : i % n
                XCTAssertEqual(SRPetClock().frame(clip, elapsed: (Double(i) + 0.5) / want.fps, reduced: false), f, "\(clip) \(i)")
            }
            XCTAssertEqual(SRPetClock().frame(clip, elapsed: 9, reduced: true), 4)
            for (w, h) in [(2880, 381 * s.rows), (1920, 254 * s.rows)] { for i in -1...s.frames {
                let r = s.rect(frame: i, imageWidth: w, imageHeight: h)
                XCTAssertTrue(r.x >= 0 && r.y >= 0 && r.x + r.width <= w && r.y + r.height <= h, "\(clip) \(i)")
            } }
        }
    }

    func testSourceIsOnePlace() {
        XCTAssertEqual(SRPetSource.url(.douya, .cheer, .stage).absoluteString, SRPetSource.base + "pets5-1/douya/cheer@stage.webp")
        XCTAssertEqual(SRPetSource.url(.peng, .cheer, .stage).absoluteString, SRPetSource.base + "pets5-2/peng/cheer@stage.webp", "重新出过的那几张在另一个文件夹")
        var all: Set<URL> = []
        for p in DGPet.allCases { for c in DGPetClip.allCases { all.insert(SRPetSource.url(p, c, .stage)); all.insert(SRPetSource.url(p, c, .small)) }; all.insert(SRPetSource.still(p, .stage)); all.insert(SRPetSource.still(p, .small)) }
        XCTAssertEqual(all.count, 140, "和上传的 140 张对得上")
    }

    func testBlendNeverGoesDark() {
        for i in 0...40 {
            let b = SRPetClock().blend(elapsed: Double(i) * 0.005)
            XCTAssertGreaterThan(1 - (1 - b.old) * (1 - b.new), 0.9, "两张叠起来始终是实的")
        }
        XCTAssertEqual(SRPetClock().blend(elapsed: 0.2).new, 1); XCTAssertEqual(SRPetClock().blend(elapsed: 0.2).old, 0)
    }

    func testSpringIgnoresFrameRate() {
        func run(_ fps: Double, _ seconds: Double) -> SRPetBody {
            var b = SRPetBody(); b.hop(3); b.squash(-4); b.lean(1)
            for _ in 0..<Int(seconds * fps) { b.step(1 / fps) }
            return b
        }
        for t in stride(from: 0.1, through: 1, by: 0.1) {
            let a = run(60, t), b = run(120, t)
            XCTAssertEqual(a.height, b.height, accuracy: 0.02); XCTAssertEqual(a.scaleY, b.scaleY, accuracy: 0.02); XCTAssertEqual(a.tilt, b.tilt, accuracy: 0.02)
        }
        XCTAssertTrue(run(60, 4).isResting)
        var wild = SRPetBody()
        for i in 0..<300 { wild.hop(.nan); wild.hop(Double(i)); wild.squash(-900); wild.lean(900); wild.step(i % 9 == 0 ? 40 : 1 / 60); wild.step(.nan)
            XCTAssertTrue(wild.height.isFinite && wild.height >= 0 && (0.6...1.35).contains(wild.scaleY) && wild.scaleX > 0.7) }
    }

    func testWalk() {
        for (away, side, clip, flip) in [(10.0, 0.0, DGPetClip.walkb, false), (10, 10, .walkq, true), (10, -10, .walkq, false), (0, 10, .walks, true), (0, -10, .walks, false), (-10, 10, .walkr, false), (-10, -10, .walk, false), (-10, 0, .walkf, false)] {
            var w = SRPetWalk(at: DGGround(distance: 20, x: 0)), t = 0.0, last = hypot(away, side)
            w.go(to: DGGround(distance: 20 + away, x: side), speed: 14)
            w.step(1 / 60)
            XCTAssertEqual(w.clip, clip); XCTAssertEqual(w.isFlipped, flip)
            while w.isWalking, t < 10 { w.step(1 / 60); t += 1 / 60
                let d = hypot(20 + away - w.spot.distance, side - w.spot.x); XCTAssertLessThanOrEqual(d, last + 1e-9, "不走过头"); last = d }
            XCTAssertLessThan(t, 4); XCTAssertEqual(w.spot, DGGround(distance: 20 + away, x: side)); XCTAssertEqual(w.clip, .idle)
        }
        // 转到一半换目标，不会一帧换一次样子。
        var w = SRPetWalk(at: DGGround(distance: 20, x: 0)), changes = 0
        for i in 0..<120 { if i % 2 == 0 { w.go(to: DGGround(distance: 40, x: i % 4 == 0 ? 8.7 : 9.1), speed: 5) }; let c = w.clip; w.step(1 / 60); if w.clip != c { changes += 1 } }
        XCTAssertLessThanOrEqual(changes, 12, "0.17 秒里最多换一次")
    }

    /// 放宽的格子：同一只宠物，身上每一点落在屏幕上的位置不变。
    func testWideCellKeepsThePetInPlace() {
        XCTAssertEqual(SRPetCell.of(width: 360, height: 381), .narrow); XCTAssertEqual(SRPetCell.of(width: 420, height: 420), .wide)
        let w = SRPetCell.wide, high = 508.0, across = 480.0
        XCTAssertEqual(across * w.across, 560, accuracy: 1e-9); XCTAssertEqual(high * w.up, 560, accuracy: 1e-9)
        XCTAssertEqual(high * w.up * w.foot - (560 - 508) / 2, high * SRPetPlace.foot, accuracy: 1e-9, "脚在同一条线上")
        XCTAssertEqual(w.inner.x * 560, 40, accuracy: 1e-9); XCTAssertEqual(w.inner.y * 560, 26, accuracy: 1e-9)
        for (a, b) in zip(SRPetMesh.points(SRPetBody(), cell: .wide), SRPetMesh.rest) { XCTAssertEqual(a.x, b.x, accuracy: 1e-5); XCTAssertEqual(a.y, b.y, accuracy: 1e-5) }
        XCTAssertTrue(SRPetSource.url(.peng, .talk, .stage).absoluteString.hasSuffix("pets5-2/peng/talk@stage.webp"))
        XCTAssertTrue(SRPetSource.url(.peng, .idle, .stage).absoluteString.hasSuffix("pets5-1/peng/idle@stage.webp"))
        XCTAssertTrue(SRPetSource.url(.mian, .talk, .small).absoluteString.hasSuffix("pets5-1/mian/talk@small.webp"))
    }

    func testCacheStaysSmall() {
        var c = SRPetCache(pet: .peng), r = DGRandom(seed: 2), live: Set<DGPetClip> = []
        for _ in 0..<300 {
            let before = c.held.last, clip = DGPetClip.allCases.randomElement(using: &r)!, got = c.want(clip)
            if let l = got.load { live.insert(l) }; live.subtract(got.evict)
            XCTAssertEqual(live, Set(c.held)); XCTAssertLessThanOrEqual(c.held.count, 2); XCTAssertLessThanOrEqual(c.bytes, SRPetCache.budget)
            XCTAssertTrue(live.contains(clip)); if let before { XCTAssertTrue(live.contains(before), "正在叠化的那张还在") }
        }
        XCTAssertEqual(c.trim().count, 1); XCTAssertEqual(c.held.count, 1)
        XCTAssertEqual(c.change(to: .mian).count, 1); XCTAssertEqual(c.bytes, 0); XCTAssertEqual(c.change(to: .mian), [])
    }

    func testVisits() {
        var v = SRPetVisit(); v.open()
        XCTAssertEqual(v.pose(now: 0), SRPetVisit.Pose())
        v.solved(firstTry: true, now: 0)
        XCTAssertNil(v.pose(now: 0.5).side); XCTAssertEqual(v.pose(now: 0.8).clip, .walk)
        XCTAssertEqual(v.pose(now: 1.6).clip, .cheer); XCTAssertNotNil(v.pose(now: 1.6).line)
        XCTAssertGreaterThan(v.pose(now: 1.52).hop, 30); XCTAssertGreaterThan(v.pose(now: 2.14).hop, 18); XCTAssertEqual(v.pose(now: 3).hop, 0)
        v.open(); v.solved(firstTry: false, now: 0)
        XCTAssertEqual(v.pose(now: 1.6).clip, .talk); XCTAssertEqual(v.pose(now: 1.6).hop, 0)

        v.open(); v.missed(livesLeft: 3, hasHint: true, now: 0)
        XCTAssertEqual(v.pose(now: 1).side, .bad); XCTAssertEqual(v.pose(now: 1).clip, .sad); XCTAssertFalse(v.pose(now: 1).offersHint); XCTAssertFalse(v.pose(now: 3.5).isIn, "过一会儿自己缩回去")
        XCTAssertFalse(v.tap(now: 1))
        v.missed(livesLeft: 2, hasHint: true, now: 10)
        XCTAssertTrue(v.pose(now: 16).offersHint); XCTAssertTrue(v.tap(now: 16)); XCTAssertFalse(v.tap(now: 16.1), "提示只给一次")
        XCTAssertEqual(v.pose(now: 16.5).clip, .sniff); XCTAssertFalse(v.pose(now: 17.5).isIn)
        v.open(); v.missed(livesLeft: 1, hasHint: true, now: 0); XCTAssertEqual(v.pose(now: 1).line, SRPetVisit.Words.last)
        v.open(); v.missed(livesLeft: 0, hasHint: true, now: 0); XCTAssertNil(v.pose(now: 1).side)
        v.isTucked = true; v.solved(firstTry: true, now: 0); v.missed(livesLeft: 3, hasHint: true, now: 0); XCTAssertNil(v.pose(now: 1).side, "收起来的不会自己出来")
        v.isTucked = false; XCTAssertNil(v.pose(now: 1).side)
        v.open(); v.solved(firstTry: true, now: 0); XCTAssertEqual(v.pose(now: 0.01, reduced: true).clip, .cheer); XCTAssertEqual(v.pose(now: 0.3, reduced: true).hop, 0)
        // 台词里没有写死的名字。
        for l in SRPetVisit.Words().ok + SRPetVisit.Words().again + SRPetVisit.Words().bad + [SRPetVisit.Words.last, SRPetVisit.Words.hint] { XCTAssertFalse(DGPet.allCases.contains { l.contains($0.name) }) }
    }
    /// 较量里换位置和网页一样快：退 3 个单位，快慢 5 和 9。
    func testSlidesAsFastAsTheWeb() {
        for quick in [3.0, 5, 7, 9] {
            var legs = SRPetWalk(at: DGGround(distance: 20, x: 0)), took = 0.0
            legs.slide(to: DGGround(distance: 23, x: 0), quick: quick)
            while legs.slide != nil, took < 5 { XCTAssertFalse(legs.isWalking); legs.stepSlide(1 / 120); took += 1 / 120.0 }
            XCTAssertEqual(took, log(4) / quick, accuracy: 0.035, "快慢 \(quick)"); XCTAssertEqual(legs.spot.distance, 23, accuracy: 0.03)
        }
    }
}
