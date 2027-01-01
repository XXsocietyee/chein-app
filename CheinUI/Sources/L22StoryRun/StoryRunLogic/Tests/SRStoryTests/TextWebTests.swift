import XCTest
import SRCore
import SRSkins
@testable import SRStory

/// 正文、配图、看大图和网页对的数（见 Checks/story/WEB-A2-N.md）。
final class TextWebTests: XCTestCase {
    typealias G = StoryPhotoGeometry

    func testShadesBehindTheWords() {
        XCTAssertEqual(StoryTextShade.layers(look: .stardust, pal: .white), [.init(color: RGBA(0x000000, 0.55), radius: 5, y: 1)])
        XCTAssertEqual(StoryTextShade.layers(look: .survival, pal: .white), [.init(color: RGBA(0xFFFFFF, 0.6), radius: 6, y: 0)])
        for pal in Palette.allCases {
            XCTAssertEqual(StoryTextShade.layers(look: .paper, pal: pal), [])
            XCTAssertEqual(StoryTextShade.layers(look: .cyber, pal: pal).map(\.radius), [1.5, 9])
            if pal != .white { XCTAssertEqual(StoryTextShade.layers(look: .survival, pal: pal).map(\.radius), [1, 5, 12]) }
        }
    }

    func testWetInk() {
        // 网页量到：字 238 230 210，刚落笔 252 236 180
        let ink = RGBA(0xEEE6D2), wet = StoryWetInk(ink: ink).scale(1)
        XCTAssertEqual(ink.r * wet.r * 255, 252, accuracy: 0.01)
        XCTAssertEqual(ink.g * wet.g * 255, 236, accuracy: 0.01)
        XCTAssertEqual(ink.b * wet.b * 255, 180, accuracy: 0.01)
        XCTAssertEqual(StoryWetInk(ink: RGBA(0x1F1C18)).scale(1).r, 0.55, accuracy: 1e-9)
        XCTAssertEqual(StoryWetInk(ink: ink).scale(0).b, 1, accuracy: 1e-9)
    }

    func testSurvivalNeverBlursTheParagraph() {
        let p = TextTimelineTests.plan(TextTimelineTests.mid), t = StoryTextTimeline(look: .survival, plan: p, speed: 1.4)
        for k in 0...20 { XCTAssertEqual(t.mist(at: t.total * Double(k) / 20), 0) }
    }

    func testNextParagraphWaitsForThePen() {
        let p = TextTimelineTests.plan(TextTimelineTests.mid), t = StoryTextTimeline(look: .paper, plan: p, speed: 2.4)
        // 抬笔换行 0.06 到 0.11 秒，墨 0.7 秒干。
        let lift = t.penUp - (t.total - StoryTextTimeline.dryTime)
        XCTAssertTrue(lift >= 0.06 && lift <= 0.11)
        var m = StoryTextMemory()
        m.write(until: 10, drying: StoryTextTimeline.penRest)
        XCTAssertEqual(m.wait(now: 9), 1.12, accuracy: 1e-9)
        XCTAssertEqual(m.wait(now: 10.5), 0.12, accuracy: 1e-9, "写完了墨没干，也隔一下")
        XCTAssertEqual(m.wait(now: 10.77), 0)
        m.liftPen(); XCTAssertEqual(m.wait(now: 9), 0)
    }

    func testStardustStartsALittleLater() {
        // 高 60 的一段：按版式露出四成在 820，画出来的往下挪了 34，要再往上一点
        XCTAssertTrue(StoryTextFlow.appears(look: .cyber, top: 819, height: 60, viewport: 844))
        XCTAssertFalse(StoryTextFlow.appears(look: .stardust, top: 819, height: 60, viewport: 844))
        XCTAssertTrue(StoryTextFlow.appears(look: .stardust, top: 780, height: 60, viewport: 844))
    }

    func testRevealEdgeFollows() {
        XCTAssertEqual(StoryImageReveal.follow(0), 0)
        XCTAssertEqual(StoryImageReveal.follow(1.0 / 60), 0.2, accuracy: 1e-9)
        XCTAssertEqual(StoryImageReveal.follow(2.0 / 60), 0.36, accuracy: 1e-9)
        XCTAssertEqual(StoryImageReveal.follow(0.4), 1)
        XCTAssertEqual(StoryImageReveal.frame, 4.0 / 3, accuracy: 1e-9)
    }

    func testBigPictureRestsWhereTheWebPutsIt() {
        // 网页量到：图 18,178.4 354×472，说明上沿 668.4、高 27.2
        let r = G.rest(aspect: 0.75, caption: 27.2, in: CGSize(width: 390, height: 844), safeTop: 59, safeBottom: 34)
        XCTAssertEqual(r.picture.minX, 18, accuracy: 0.05); XCTAssertEqual(r.picture.minY, 178.4, accuracy: 0.05)
        XCTAssertEqual(r.picture.width, 354, accuracy: 0.05); XCTAssertEqual(r.picture.height, 472, accuracy: 0.05)
        XCTAssertEqual(r.captionTop, 668.4, accuracy: 0.05)
        XCTAssertEqual(G.rest(aspect: 0.3, caption: 0, in: CGSize(width: 390, height: 844), safeTop: 59, safeBottom: 34).picture.height, 560, accuracy: 0.05)
        for s in [CGSize(width: 320, height: 568), CGSize(width: 844, height: 390), CGSize(width: 1024, height: 1366)] {
            let q = G.rest(aspect: 0.75, caption: 60, in: s, safeTop: 0, safeBottom: 0)
            XCTAssertGreaterThanOrEqual(q.picture.minY, 69.9); XCTAssertLessThanOrEqual(q.captionTop + 60, s.height - 39.9)
        }
    }

    func testBigPictureGrowsFromTheWholePicture() {
        // 网页量到：框 390×292.5，里面的图 390×386.1
        let r = G.picture(in: CGRect(x: 0, y: 240, width: 390, height: 292.5), drift: 0)
        XCTAssertEqual(r.height, 386.1, accuracy: 0.05); XCTAssertEqual(r.midY, 386.25, accuracy: 0.01)
        XCTAssertEqual(G.picture(in: CGRect(x: 0, y: 240, width: 390, height: 292.5), drift: 0.1).midY, 415.5, accuracy: 0.01)
    }
}

final class CueLearnedTests: XCTestCase {
    func testTouchingTheThingItselfEndsTheLesson() {
        var beat = StoryCueBeat(kind: .tap)
        beat.appear(at: 0); beat.advance(to: 0.6); XCTAssertTrue(beat.isMoving)
        beat.touch(at: 0.7, onTarget: true); beat.release(at: 0.8)
        XCTAssertNil(beat.nextChange)
        beat.advance(to: 60); XCTAssertEqual(beat.look, .resting, "还是现在要做的，只是不再示范")
        beat.pause(.covered, at: 61); beat.resume(.covered, at: 62)
        beat.advance(to: 90); XCTAssertFalse(beat.isMoving)
    }

    func testTouchingElsewhereStillTeachesAgain() {
        var beat = StoryCueBeat(kind: .tap)
        beat.appear(at: 0); beat.touch(at: 0.1); beat.release(at: 0.2)
        beat.advance(to: 5.3); XCTAssertTrue(beat.isMoving)
    }
}
