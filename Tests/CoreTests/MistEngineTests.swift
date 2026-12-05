import XCTest
@testable import QuestifyCore

/// 迷雾 Mist v2 rules (prototype `mist.js`): narrow band, streets at 90 %, loops of 2,800 m², riddles, pickups.
final class MistEngineTests: XCTestCase {
    private let lat0 = 31.2, lng0 = 121.44
    /// Metres (x east, y south) around (lat0, lng0) to a coordinate.
    private func geo(_ x: Double, _ y: Double) -> MistGeo {
        MistGeo(lat: lat0 - y / 110_574, lng: lng0 + x / (111_320 * cos(lat0 * .pi / 180)))
    }
    private func way(_ name: String, _ points: [(Double, Double)]) -> MistStreetCatalog.Way {
        .init(name: name, points: points.map { let g = geo($0.0, $0.1); return [g.lat, g.lng] })
    }
    /// A block of four named streets (0…100 m), 湖南路 to the south, a dead-end lane, a library inside the block.
    private func catalog() -> MistStreetCatalog {
        MistStreetCatalog(city: "上海", ways: [
            way("东一路", [(0, 0), (50, 0), (100, 0)]),
            way("南一路", [(100, 0), (100, 50), (100, 100)]),
            way("西一路", [(100, 100), (50, 100), (0, 100)]),
            way("北一路", [(0, 100), (0, 50), (0, 0)]),
            way("湖南路", [(-200, 200), (0, 200), (100, 200), (300, 200)]),
            way("", [(200, -100), (200, 0), (200, 50)]),
        ], districts: [.init(name: "湖南路", lat: geo(0, 100).lat, lng: geo(0, 100).lng)],
        landmarks: [.init(name: "上海图书馆", lat: geo(50, 50).lat, lng: geo(50, 50).lng)])
    }
    private func engine() -> MistEngine {
        var e = MistEngine(world: MistWorld(catalog: catalog()), ledger: MistLedger())
        e.prepareLetter(day: "2026-12-05", near: geo(0, 0))
        return e
    }
    /// Walks straight lines through `points`, one fix every 10 m, one second apart.
    private func walk(_ e: inout MistEngine, _ points: [(Double, Double)], from t0: Double = 0) -> [MistEvent] {
        var events: [MistEvent] = []
        var t = t0
        var last: (Double, Double)?
        for p in points {
            if let a = last {
                let d = hypot(p.0 - a.0, p.1 - a.1)
                let n = max(1, Int((d / 10).rounded(.up)))
                for k in 1...n {
                    t += 1
                    let q = (a.0 + (p.0 - a.0) * Double(k) / Double(n), a.1 + (p.1 - a.1) * Double(k) / Double(n))
                    events += e.move(to: geo(q.0, q.1), at: t)
                }
            } else {
                t += 1
                events += e.move(to: geo(p.0, p.1), at: t)
            }
            last = p
        }
        return events
    }

    func testRandomIsThePrototypeLCG() {
        var r = MistRandom()
        XCTAssertEqual(r.next(), 2_212_948_656 / 4_294_967_296, accuracy: 1e-12)
        XCTAssertEqual(r.next(), 3_688_562_255 / 4_294_967_296, accuracy: 1e-12)
    }

    func testPrototypeNumbers() {
        XCTAssertEqual(MistRules.bandMeters, 20)
        XCTAssertEqual(MistRules.walkSnapMeters, 15)
        XCTAssertEqual(MistRules.loopCloseMeters, 14)
        XCTAssertEqual(MistRules.loopMinArea, 2800)
        XCTAssertEqual(MistRules.streetDoneShare, 0.9)
        XCTAssertEqual(MistRules.glowMeters, 170)
        XCTAssertEqual(MistRules.maxGlows, 5)
        XCTAssertEqual(MistRules.pickMeters, 26)
        XCTAssertEqual(MistRules.tierPercents, [10, 35, 60, 90])
        XCTAssertEqual(MistEngine.tier(of: 59.9), 1)
        XCTAssertEqual(MistEngine.tier(of: 60), 2)
        XCTAssertEqual(MistEngine.tier(of: 9), -1)
    }

    func testLetterHasThreeRiddlesFromTheStreetData() {
        let e = engine()
        XCTAssertEqual(e.riddles.map(\.kind), [.name, .loop, .dead])
        XCTAssertEqual(e.riddles.first?.answer, "湖南路")
        XCTAssertEqual(e.riddles.first?.province, "湖南")
        XCTAssertEqual(e.riddles[1].answer, "上海图书馆")
    }

    func testWalkingAStreetEndToEndCompletesItAndSolvesTheNameRiddle() {
        var e = engine()
        _ = e.startWalk(at: 0, coach: false)
        let events = walk(&e, [(-200, 200), (300, 200)])
        XCTAssertTrue(events.contains { if case .streetDone(let name, _) = $0 { return name == "湖南路" }; return false })
        XCTAssertTrue(events.contains { if case .riddleSolved(1, .name, _) = $0 { return true }; return false })
        XCTAssertTrue(e.streetIsDone("湖南路"))
        XCTAssertEqual(e.streetPercent("湖南路"), 100)
        XCTAssertTrue(e.pocket.contains { $0.type == .sign && $0.street == "湖南路" })
        XCTAssertGreaterThan(e.cityPercent ?? 0, 0)
    }

    func testHalfAStreetIsNotDone() {
        var e = engine()
        _ = e.startWalk(at: 0, coach: false)
        _ = walk(&e, [(-200, 200), (50, 200)])
        XCTAssertFalse(e.streetIsDone("湖南路"))
        XCTAssertLessThan(e.streetPercent("湖南路") ?? 100, 100)
    }

    func testClosingABlockClearsItAndSolvesTheLoopRiddle() {
        var e = engine()
        _ = e.startWalk(at: 0, coach: false)
        let events = walk(&e, [(0, 0), (100, 0), (100, 100), (0, 100), (0, 0)])
        let loops = events.compactMap { event -> MistLoop? in if case .loopClosed(let loop, _) = event { return loop }; return nil }
        XCTAssertEqual(loops.count, 1)
        XCTAssertEqual(loops.first?.area ?? 0, 10_000, accuracy: 1_500)
        XCTAssertEqual(e.loopCount, 1)
        XCTAssertTrue(events.contains { if case .riddleSolved(2, .loop, _) = $0 { return true }; return false })
    }

    func testASmallLoopDoesNotCount() {
        var e = engine()
        _ = e.startWalk(at: 0, coach: false)
        let events = walk(&e, [(0, 0), (40, 0), (40, 40), (0, 40), (0, 0)])
        XCTAssertFalse(events.contains { if case .loopClosed = $0 { return true }; return false })
    }

    func testTheSameLoopTwiceInOneWalkCountsOnce() {
        var e = engine()
        _ = e.startWalk(at: 0, coach: false)
        // Walking on round the same block finds the same loop at every step; the duplicate guard skips it.
        let square = [(0.0, 0.0), (100.0, 0.0), (100.0, 100.0), (0.0, 100.0), (0.0, 0.0)]
        _ = walk(&e, square + [(100.0, 0.0), (100.0, 100.0)])
        XCTAssertEqual(e.loopCount, 1)
    }

    func testDeadEndSolvesRiddleThree() {
        var e = engine()
        _ = e.startWalk(at: 0, coach: false)
        let events = walk(&e, [(200, -60), (200, 48)])
        XCTAssertTrue(events.contains { if case .riddleSolved(3, .dead, _) = $0 { return true }; return false })
    }

    func testJitterIsNotAStep() {
        var e = engine()
        _ = e.startWalk(at: 0, coach: false)
        _ = e.move(to: geo(0, 0), at: 1)
        _ = e.move(to: geo(1, 1), at: 2)
        XCTAssertEqual(e.walk?.track.count, 1)
    }

    func testPickingUpAnObjectWithin26Metres() throws {
        var e = engine()
        let object = try XCTUnwrap(e.world?.objects.first)
        _ = e.startWalk(at: 0, coach: false)
        let p = e.plane.point(object.geo)
        let events = walk(&e, [(p.x - 60, p.y), (p.x - 20, p.y)])
        XCTAssertTrue(events.contains { if case .picked(let f, _) = $0 { return f.id == object.id }; return false })
        XCTAssertTrue(e.isDone(object))
        XCTAssertEqual(e.pocket.last?.id, object.id)
    }

    func testWithoutStreetDataTheCityShareIsUnknownAndLoopsStillWork() {
        var e = MistEngine(world: nil, ledger: MistLedger(), fallbackOrigin: geo(0, 0))
        XCTAssertNil(e.cityPercent)
        _ = e.startWalk(at: 0, coach: false)
        _ = walk(&e, [(0, 0), (100, 0), (100, 100), (0, 100), (0, 0)])
        XCTAssertEqual(e.loopCount, 1)
        let result = try? XCTUnwrap(e.endWalk())
        XCTAssertNil(result?.percentAfter)
        XCTAssertEqual(e.ledger.bands.count, 1)
    }

    func testTheLedgerKeepsTheClearedMapAcrossWalks() throws {
        var e = engine()
        _ = e.startWalk(at: 0, coach: false)
        _ = walk(&e, [(-200, 200), (300, 200)])
        let result = try XCTUnwrap(e.endWalk())
        XCTAssertEqual(result.streets, ["湖南路"])
        let data = try JSONEncoder().encode(e.ledger)
        let reloaded = try JSONDecoder().decode(MistLedger.self, from: data)
        let again = MistEngine(world: MistWorld(catalog: catalog()), ledger: reloaded)
        XCTAssertTrue(again.streetIsDone("湖南路"))
        XCTAssertEqual(again.ledger.bands.count, 1)
        XCTAssertEqual(again.cityPercent ?? 0, e.cityPercent ?? -1, accuracy: 1e-9)
    }

    func testCoachMovesOnAfterSeventyMetres() {
        var e = engine()
        let start = e.startWalk(at: 0, coach: true)
        XCTAssertEqual(start, [.coach(step: 0)])
        let events = walk(&e, [(-200, 200), (-100, 200)])
        XCTAssertTrue(events.contains(.coach(step: 1)))
    }
}
