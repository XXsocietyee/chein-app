import XCTest
@testable import L22StoryRun

final class SRPassportTests: XCTestCase {
    private typealias T = SRPassportTimes
    private static let screens = [(375.0, 667.0), (390, 844), (402, 874), (440, 956)]
    private func hand(page: Int = 1, screen: (Double, Double) = (390, 844)) -> SRPassportHand {
        SRPassportHand(camera: SRPassportCamera(width: screen.0, height: screen.1), isStiff: false, page: page)
    }
    /// 走到全停下来，最多三秒。
    private func settle(_ hand: inout SRPassportHand) {
        for _ in 0..<360 where hand.isBusy { hand.step(1 / 120.0) }
        XCTAssertFalse(hand.isBusy)
    }
    /// 从 from 拖到 to，走 seconds 秒，松手。hold 是松手前停多久。
    private func drag(_ hand: inout SRPassportHand, from: Double, to: Double, seconds: Double, hold: Double = 0.2) {
        let n = max(2, Int(seconds * 120)), x = 195.0
        hand.down(x: x, y: from, at: 0)
        for i in 1...n { hand.move(x: x, y: from + (to - from) * Double(i) / Double(n), at: seconds * Double(i) / Double(n)); hand.step(1 / 120.0) }
        hand.up(y: to, at: seconds + hold)
    }

    /// 毫秒数是从 book-time.js 抄下来的另一份，两边对着看。
    func testTimesMatchTheWeb() {
        func same(_ a: [Double], _ b: [Double], _ name: String) { XCTAssertEqual(a, b, name) }
        same([T.Pass.long, T.Pass.shade, T.Pass.land, T.Pass.open.from, T.Pass.open.to, T.Pass.cover.from, T.Pass.cover.to, T.Pass.rest.from, T.Pass.rest.to],
             [5600, 0, 1060, 1560, 5500, 1560, 2420, 3820, 5500], "pass")
        same(T.Pass.flips.flatMap { [$0.at, $0.long] }, [2260, 640, 2470, 520, 2640, 480, 2790, 470, 2950, 520, 3150, 720], "pass.flip")
        same([T.Press.long, T.Press.hit(.paper), T.Press.gone(.paper), T.Press.hit(.stardust), T.Press.gone(.stardust)], [1700, 560, 860, 620, 1000], "press")
        same([T.Tally.long, T.Tally.turn.from, T.Tally.turn.to, T.Tally.items.from, T.Tally.items.to], [3420, 120, 1500, 1500, 3200], "tally")
        same(T.Tally.flips.flatMap { [$0.at, $0.long] }, [120, 660, 390, 600, 720, 780], "tally.flip")
        same([T.settle, T.tap], [620, 640], "hand")
        same([T.Home.long, T.Home.shut, T.Home.breath.from, T.Home.breath.to, T.Home.go.from, T.Home.go.to, T.Home.rise.from, T.Home.rise.to, T.Home.gone, T.Home.hit, T.Home.side.from, T.Home.side.to],
             [3760, 820, 820, 1500, 1860, 2380, 1940, 2660, 2680, 3080, 3340, 3720], "home")
        XCTAssertEqual(T.Pass.flipped, T.Pass.flips.last!.at + T.Pass.flips.last!.long)
        XCTAssertEqual(T.Part.allCases.map(\.start), [0, 5600, 7300, 10720])
    }

    func testPartsJoinWithoutAGap() {
        for (part, next) in zip(T.Part.allCases, T.Part.allCases.dropFirst()) {
            XCTAssertEqual(part.start + part.long, next.start)
            XCTAssertEqual(T.part(next.start).ms, 0)
            XCTAssertEqual(T.part(next.start - 1).ms, part.long - 1)
        }
    }

    /// 每一刻都算得出来，没有 NaN；除了落桌、盖章那几下，一格之内不跳。
    func testNoNaNAndNoJumps() {
        for look in DGLook.allCases { for (w, h) in Self.screens {
            let script = SRPassportScript(look: look, camera: SRPassportCamera(width: w, height: h))
            var last: SRPassportPose?
            for step in 0...Int(T.ends / 4) {
                let ms = Double(step) * 4, p = script.pose(ms), name = "\(look) \(w) \(ms)"
                let numbers = [p.view, p.lid, p.bend, p.x, p.y, p.zoom, p.sweep, p.shine, p.rain, p.dark, p.wet, p.lamp, p.tool.x, p.tool.y, p.tool.z] + p.leaves.flatMap { [$0.turn, $0.bend, $0.twist] }
                XCTAssertTrue(numbers.allSatisfy(\.isFinite), name)
                if let last {
                    XCTAssertLessThan(abs(p.lid - last.lid), 7, name)
                    XCTAssertLessThan(abs(p.view - last.view), 0.1, name)
                    XCTAssertLessThan(abs(p.zoom - last.zoom), 0.03, name)
                    XCTAssertLessThan(hypot(p.x - last.x, p.y - last.y), 20, name)
                }
                last = p
            }
        } }
    }

    func testTheBookGoesThroughEverySpread() {
        let script = SRPassportScript(look: .paper, camera: SRPassportCamera(width: 390, height: 844))
        XCTAssertEqual(script.pose(0).lid, 180)
        XCTAssertNotNil(script.pose(0).fall)
        XCTAssertNil(script.pose(T.Pass.open.from).fall)
        XCTAssertEqual(script.pose(T.Pass.cover.to).low, SRPassportScript.first + 1, "第一张已经掀起来了")
        XCTAssertEqual(script.pose(T.Pass.flipped).low, 0)
        XCTAssertFalse(script.pose(T.Pass.long - 1).isStamped)
        XCTAssertTrue(script.pose(T.Pass.long + T.Press.hit(.paper)).isStamped)
        XCTAssertEqual(script.pose(T.rests - 1).low, SRPassportScript.last)
        XCTAssertGreaterThan(script.pose(T.rests + T.Home.shut).lid, 179)
        XCTAssertEqual(script.pose(T.rests + T.Home.breath.to).breath, 1)
        XCTAssertEqual(script.pose(T.ends).dark, 1)
    }

    /// 停稳的那一格和交给手的那一格是同一个样子。
    func testHandTakesOverWithoutAJump() {
        for look in DGLook.allCases {
            let camera = SRPassportCamera(width: 390, height: 844), script = SRPassportScript(look: look, camera: camera)
            let still = script.pose(T.rests - 1), held = script.held(SRPassportHand(camera: camera, isStiff: script.isStiff))
            XCTAssertEqual(still.leaves, held.leaves); XCTAssertEqual(still.low, held.low); XCTAssertEqual(still.lid, held.lid)
        }
    }

    func testFacesCountFromTheFirstPageSeen() {
        XCTAssertEqual(SRPassportScript.face(SRPassportScript.first, low: false, count: 20), 0)
        XCTAssertEqual(SRPassportScript.face(0, low: false, count: 20), 12)
        XCTAssertEqual(SRPassportScript.face(0, low: true, count: 20), 13)
        XCTAssertEqual(SRPassportScript.face(SRPassportScript.last, low: true, count: 20), 19)
        XCTAssertEqual(SRPassportScript.face(SRPassportScript.last, low: true, count: 16), 15)
        for count in [2, 14, 16, 20, 24] { for spread in SRPassportScript.first...SRPassportScript.last { for low in [false, true] {
            XCTAssertTrue((0..<count).contains(SRPassportScript.face(spread, low: low, count: count)))
        } } }
    }

    // MARK: 手

    func testHalfwayDecidesWhereItFalls() {
        XCTAssertTrue(SRPassportHand.falls(turn: SRPassportHand.top / 2 + 1, speed: 0))
        XCTAssertFalse(SRPassportHand.falls(turn: SRPassportHand.top / 2 - 1, speed: 0))
        XCTAssertTrue(SRPassportHand.falls(turn: 20, speed: -500), "往上快甩")
        XCTAssertFalse(SRPassportHand.falls(turn: 150, speed: 500), "往下快甩")
    }

    func testDraggingUpTurnsForwardAndDownTurnsBack() {
        for screen in Self.screens {
            let camera = SRPassportCamera(width: screen.0, height: screen.1), middle = camera.onScreen(.zero).y, far = camera.height * camera.open.scale * 0.8
            var h = hand(page: 0, screen: screen)
            drag(&h, from: middle + far, to: middle - far * 0.6, seconds: 0.6); settle(&h)
            XCTAssertEqual(h.page, 1, "\(screen)")
            drag(&h, from: middle - far, to: middle + far * 0.6, seconds: 0.6); settle(&h)
            XCTAssertEqual(h.page, 0, "\(screen)")
        }
    }

    func testAShortDragSpringsBackButAFlickTurns() {
        let camera = SRPassportCamera(width: 390, height: 844), middle = camera.onScreen(.zero).y, far = camera.height * camera.open.scale * 0.8
        var h = hand(page: 0)
        drag(&h, from: middle + far, to: middle + far - 40, seconds: 0.4); settle(&h)
        XCTAssertEqual(h.page, 0)
        drag(&h, from: middle + far, to: middle + far - 60, seconds: 0.05, hold: 0); settle(&h)
        XCTAssertEqual(h.page, 1)
    }

    func testTheEndsDoNotTurn() {
        let camera = SRPassportCamera(width: 390, height: 844), middle = camera.onScreen(.zero).y
        var first = hand(page: 0)
        drag(&first, from: middle - 120, to: middle + 200, seconds: 0.1, hold: 0); settle(&first)
        XCTAssertEqual(first.page, 0); XCTAssertEqual(first.book, 0)
        first.go(-1); XCTAssertTrue(first.isBusy); settle(&first)
        XCTAssertEqual(first.page, 0)
        var last = hand()
        drag(&last, from: middle + 180, to: middle - 200, seconds: 0.1, hold: 0); settle(&last)
        XCTAssertEqual(last.page, 1)
        last.go(1); XCTAssertTrue(last.isBusy); settle(&last)
        XCTAssertEqual(last.page, 1)
    }

    func testTapTurnsInTheWebsTime() {
        var h = hand(page: 0)
        h.go(1)
        for _ in 0..<63 { h.step(0.01) }
        XCTAssertTrue(h.isBusy)
        h.step(0.02)
        XCTAssertFalse(h.isBusy); XCTAssertEqual(h.page, 1); XCTAssertEqual(h.takeLandings().count, 1); XCTAssertTrue(h.takeLandings().isEmpty)
    }

    // MARK: 东西

    func testThingsStayOnThePageAndLandInTime() {
        for (w, h) in Self.screens { for stops in 0...12 { for items in 0...5 {
            let camera = SRPassportCamera(width: w, height: h)
            for thing in SRPassportLayout.tally(stops: stops, clues: 1, items: items, dice: 3, width: camera.width, height: camera.height) {
                XCTAssertGreaterThan(thing.width, 0)
                XCTAssertLessThanOrEqual(abs(thing.x) + thing.width / 2, camera.width / 2 + 1, "\(w) \(stops) \(items) \(thing.kind)")
                XCTAssertLessThanOrEqual(thing.at + SRPassportThing.fallLong, T.Tally.long - T.Tally.turn.to)
                XCTAssertGreaterThanOrEqual(thing.v - thing.height / 2, -1); XCTAssertLessThanOrEqual(thing.v + thing.height / 2, camera.height + 1)
            }
        } } }
    }
}
