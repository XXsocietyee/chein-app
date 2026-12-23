import XCTest
import SRCore
@testable import SRStory

final class PhotoGeometryTests: XCTestCase {
    typealias G = StoryPhotoGeometry
    private let screens = [CGSize(width: 375, height: 667), CGSize(width: 393, height: 852), CGSize(width: 440, height: 956)]

    func testTargetStaysInsideAndKeepsShape() {
        for s in screens { for a: CGFloat in [0.3, 0.75, 1, 1.5, 4] {
            let t = G.target(aspect: a, in: s, top: 115, bottom: 90)
            XCTAssertGreaterThanOrEqual(t.minX, 17.99); XCTAssertLessThanOrEqual(t.maxX, s.width - 17.99)
            XCTAssertGreaterThanOrEqual(t.minY, 114.99); XCTAssertLessThanOrEqual(t.maxY, s.height - 89.99)
            XCTAssertEqual(t.width / t.height, a, accuracy: 0.001)
        } }
        XCTAssertGreaterThan(G.target(aspect: .nan, in: .zero, top: 10, bottom: 10).width, 0)
    }
    func testStartsExactlyOnThePictureAndEndsAtRest() throws {
        let screen = screens[1], source = CGRect(x: 30, y: 500, width: 333, height: 222)
        let target = G.target(aspect: 1.5, in: screen, top: 115, bottom: 90)
        let f = try XCTUnwrap(G.flight(from: source, to: target, in: screen))
        let p0 = f.at(0)
        XCTAssertEqual(target.width * p0.scale, source.width, accuracy: 0.001)
        XCTAssertEqual(target.height * p0.scale, source.height, accuracy: 0.001)
        XCTAssertEqual(target.midX + p0.dx, source.midX, accuracy: 0.001)
        XCTAssertEqual(target.midY + p0.dy, source.midY, accuracy: 0.001)
        XCTAssertEqual(f.at(1), .init(scale: 1, dx: 0, dy: 0))
    }
    func testFadesWhenThePictureIsGone() {
        let screen = screens[1], target = G.target(aspect: 1.5, in: screen, top: 115, bottom: 90)
        XCTAssertNil(G.flight(from: nil, to: target, in: screen))
        XCTAssertNil(G.flight(from: .zero, to: target, in: screen))
        XCTAssertNil(G.flight(from: CGRect(x: 30, y: -400, width: 333, height: 222), to: target, in: screen))
        XCTAssertNil(G.flight(from: CGRect(x: 30, y: 900, width: 333, height: 222), to: target, in: screen))
        XCTAssertNotNil(G.flight(from: CGRect(x: 30, y: -100, width: 333, height: 222), to: target, in: screen))
    }
    func testZoomIsHeldAndSettles() {
        XCTAssertEqual(G.liveZoom(2), 2)
        XCTAssertLessThan(G.liveZoom(100), 5); XCTAssertGreaterThan(G.liveZoom(0.01), 0.69)
        XCTAssertEqual(G.settledZoom(9), 4); XCTAssertEqual(G.settledZoom(0.5), 1); XCTAssertEqual(G.settledZoom(.nan), 1)
    }
    func testPointUnderTheFingersDoesNotMove() {
        let anchor = CGPoint(x: 60, y: -40), pan = CGSize(width: 10, height: 5)
        let next = G.pan(pan, zoomingFrom: 1.5, to: 3, about: anchor)
        XCTAssertEqual((anchor.x - pan.width) / 1.5, (anchor.x - next.width) / 3, accuracy: 0.001)
        XCTAssertEqual((anchor.y - pan.height) / 1.5, (anchor.y - next.height) / 3, accuracy: 0.001)
    }
    func testPanStopsAtTheEdges() {
        let s = CGSize(width: 357, height: 238), box = screens[1]
        XCTAssertEqual(G.settledPan(CGSize(width: 90, height: 90), size: s, zoom: 1, in: box), .zero)
        let p = G.settledPan(CGSize(width: 900, height: 900), size: s, zoom: 2, in: box)
        XCTAssertEqual(p.width, (714 - 393) / 2, accuracy: 0.001)
        XCTAssertEqual(p.height, 0, "图比屏幕矮，竖着不动")
    }
    func testOnlyAPullDownDismisses() {
        func d(_ x: CGFloat, _ y: CGFloat, _ py: CGFloat = 0) -> Bool { G.dismisses(translation: CGSize(width: x, height: y), predicted: CGSize(width: x, height: py)) }
        XCTAssertTrue(d(10, 121)); XCTAssertTrue(d(0, 40, 400))
        XCTAssertFalse(d(0, 60, 100)); XCTAssertFalse(d(0, -300, -600)); XCTAssertFalse(d(200, 130)); XCTAssertFalse(d(0, 10, 900))
        XCTAssertGreaterThan(G.pull(CGSize(width: 0, height: -500)).height, -40)
    }
}

final class PhotoStageTests: XCTestCase {
    func testOpensAndClosesOnce() throws {
        var s = StoryPhotoStage()
        XCTAssertNil(s.close())
        let a = try XCTUnwrap(s.open())
        XCTAssertNil(s.open()); XCTAssertFalse(s.finish(a)); XCTAssertEqual(s.phase, .open)
        let b = try XCTUnwrap(s.close())
        XCTAssertNil(s.close()); XCTAssertFalse(s.isLive); XCTAssertTrue(s.isVisible)
        XCTAssertTrue(s.finish(b)); XCTAssertFalse(s.finish(b)); XCTAssertEqual(s.phase, .closed)
    }
    func testClosingWhileOpeningIgnoresTheOldEnding() throws {
        var s = StoryPhotoStage()
        let a = try XCTUnwrap(s.open()), b = try XCTUnwrap(s.close())
        XCTAssertFalse(s.finish(a)); XCTAssertEqual(s.phase, .closing)
        let c = try XCTUnwrap(s.open())
        XCTAssertFalse(s.finish(b)); XCTAssertEqual(s.phase, .opening)
        XCTAssertFalse(s.finish(c)); XCTAssertEqual(s.phase, .open)
    }
}
