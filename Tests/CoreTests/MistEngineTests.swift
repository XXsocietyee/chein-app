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
    /// Objects need a named street of at least nine 12 m samples (`streetMinSamples`, ≈108 m); the 100 m block
    /// streets above are shorter, so `catalog()` makes no objects. 长乐路 runs 600 m along y = 0 with a vertex every
    /// 50 m, between two unnamed edge ways, so the data is centred on (0, 0): plane and test metres coincide.
    private func objectEngine() -> MistEngine {
        let objectCatalog = MistStreetCatalog(city: "上海", ways: [
            way("长乐路", stride(from: -300.0, through: 300.0, by: 50.0).map { ($0, 0.0) }),
            way("", [(-300, -150), (300, -150)]),
            way("", [(-300, 150), (300, 150)]),
        ], districts: [])
        var e = MistEngine(world: MistWorld(catalog: objectCatalog), ledger: MistLedger())
        e.prepareLetter(day: "2026-12-05", near: geo(0, 0))
        return e
    }
    private func engine() -> MistEngine {
        var e = MistEngine(world: MistWorld(catalog: catalog()), ledger: MistLedger())
        e.prepareLetter(day: "2026-12-05", near: geo(0, 0))
        return e
    }
    /// Walks straight lines through `points`, one fix every 10 m, `dt` seconds apart (default 2 s: 5 m/s, under the
    /// 7 m/s fast limit).
    private func walk(_ e: inout MistEngine, _ points: [(Double, Double)], from t0: Double = 0, dt: Double = 2) -> [MistEvent] {
        var events: [MistEvent] = []
        var t = t0
        var last: (Double, Double)?
        for p in points {
            if let a = last {
                let d = hypot(p.0 - a.0, p.1 - a.1)
                let n = max(1, Int((d / 10).rounded(.up)))
                for k in 1...n {
                    t += dt
                    let q = (a.0 + (p.0 - a.0) * Double(k) / Double(n), a.1 + (p.1 - a.1) * Double(k) / Double(n))
                    events += e.move(to: geo(q.0, q.1), at: t)
                }
            } else {
                t += dt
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
        var e = objectEngine()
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

    // MARK: cloud-1209: gaps against the prototype and the merged mini-program (`mist-v2.js`)

    func testStreetNamesFromAddresses() {
        XCTAssertEqual(MistStreetNames.street(address: "上海市徐汇区湖南路 105 号", name: nil), "湖南路")
        XCTAssertEqual(MistStreetNames.street(address: "武康路 100 弄", name: nil), "武康路")
        XCTAssertEqual(MistStreetNames.street(address: "江苏省南京市鼓楼区中山北路1号", name: nil), "中山北路")
        XCTAssertEqual(MistStreetNames.street(address: nil, name: "南锣鼓巷"), "南锣鼓巷")
        XCTAssertEqual(MistStreetNames.street(address: "", name: "咖啡馆"), "")
    }

    private func placeEngine() -> MistEngine {
        var e = MistEngine(world: nil, ledger: MistLedger(), fallbackOrigin: geo(0, 0))
        let rows: [(String, String, Double, Double)] = [
            ("一号店", "上海市徐汇区湖南路 1 号", -200, 200), ("二号店", "上海市徐汇区湖南路 50 号", 0, 200),
            ("三号店", "上海市徐汇区湖南路 99 号", 300, 200), ("四号店", "徐汇区东一路 2 号", 0, 0), ("五号店", "东一路 8 号", 150, 0),
        ]
        e.addPlaceStreets(rows.map { (name: $0.0, address: Optional($0.1), geo: geo($0.2, $0.3)) })
        e.prepareLetter(day: "2026-12-09", near: geo(0, 0))
        return e
    }

    func testStreetsFromPlaceAddressesWorkWithoutACatalog() throws {
        var e = placeEngine()
        let world = try XCTUnwrap(e.world)
        XCTAssertTrue(world.isFromPlaces)
        XCTAssertEqual(Set(world.streets.map(\.name)), ["湖南路", "东一路"])
        XCTAssertEqual(e.cityPercent ?? -1, 0, accuracy: 1e-9)
        XCTAssertEqual(e.riddles.first?.kind, .name)
        XCTAssertFalse(world.deadEnds.isEmpty)
        _ = e.startWalk(at: 0, coach: false)
        let events = walk(&e, [(-200, 200), (300, 200)])
        XCTAssertTrue(events.contains { if case .streetDone(let name, _) = $0 { return name == "湖南路" }; return false })
        XCTAssertTrue(events.contains { if case .riddleSolved(1, .name, _) = $0 { return true }; return false })
        XCTAssertGreaterThan(e.cityPercent ?? 0, 0)
    }

    func testGrowingStreetsFromPlacesKeepsTheWalkedShare() throws {
        var e = placeEngine()
        _ = e.startWalk(at: 0, coach: false)
        _ = walk(&e, [(-200, 200), (300, 200)])
        _ = try XCTUnwrap(e.endWalk())
        let before = try XCTUnwrap(e.streetPercent("湖南路"))
        XCTAssertTrue(e.addPlaceStreets([(name: "六号店", address: "上海市徐汇区湖南路 200 号", geo: geo(320, 201))]))
        XCTAssertEqual(Double(e.streetPercent("湖南路") ?? 0), Double(before), accuracy: 10)
        XCTAssertTrue(e.streetIsDone("湖南路"))
        // A reload rebuilds the streets from the ledger and replays the stored path.
        let data = try JSONEncoder().encode(e.ledgerSnapshot)
        let again = MistEngine(world: nil, ledger: try JSONDecoder().decode(MistLedger.self, from: data))
        XCTAssertTrue(again.streetIsDone("湖南路"))
        XCTAssertEqual(again.cityPercent ?? -1, e.cityPercent ?? -2, accuracy: 1e-9)
        XCTAssertEqual(again.objects.map(\.id), e.objects.map(\.id))
    }

    func testAnyStreetHidingAProvinceSolvesRiddleOne() {
        var c = catalog()
        c = MistStreetCatalog(city: c.city, ways: c.ways + [way("河北路", [(-200, 400), (300, 400)])], districts: c.districts, landmarks: c.landmarks)
        var e = MistEngine(world: MistWorld(catalog: c), ledger: MistLedger())
        e.prepareLetter(day: "2026-12-05", near: geo(0, 0))
        _ = e.startWalk(at: 0, coach: false)
        let events = walk(&e, [(-200, 400), (300, 400)])
        XCTAssertTrue(events.contains { if case .riddleSolved(1, .name, _) = $0 { return true }; return false })
        XCTAssertEqual(e.riddles.first?.answer, "河北路")
        XCTAssertEqual(e.riddles.first?.province, "河北")
    }

    func testASecondLapRoundTheSameBlockCountsOnce() {
        var e = engine()
        _ = e.startWalk(at: 0, coach: false)
        let square = [(0.0, 0.0), (100.0, 0.0), (100.0, 100.0), (0.0, 100.0), (0.0, 0.0)]
        _ = walk(&e, square + Array(square.dropFirst()) + [(100.0, 0.0)])
        XCTAssertEqual(e.loopCount, 1)
    }

    func testMovingFastClearsButPicksNothingUp() throws {
        var e = objectEngine()
        let object = try XCTUnwrap(e.world?.objects.first)
        _ = e.startWalk(at: 0, coach: false)
        let p = e.plane.point(object.geo)
        let events = walk(&e, [(p.x - 60, p.y), (p.x + 60, p.y)], dt: 1)
        XCTAssertFalse(events.contains { if case .picked = $0 { return true }; return false })
        XCTAssertFalse(e.isDone(object))
        XCTAssertGreaterThan(e.walk?.track.count ?? 0, 10)
        XCTAssertFalse(e.spendGuideLine(priority: 0))
    }

    func testAPauseBreaksThePath() {
        var e = engine()
        _ = e.startWalk(at: 0, coach: false)
        _ = walk(&e, [(0, 0), (100, 0), (100, 100)])
        e.breakPath()
        _ = walk(&e, [(0, 100), (0, 0)], from: 1_000)
        XCTAssertEqual(e.loopCount, 0)
        XCTAssertEqual(e.walk?.segmentStarts.count, 2)
    }

    func testThePocketOpensAfterTwentySecondsStill() throws {
        var e = objectEngine()
        let object = try XCTUnwrap(e.world?.objects.first)
        _ = e.startWalk(at: 0, coach: false)
        let p = e.plane.point(object.geo)
        _ = walk(&e, [(p.x - 60, p.y), (p.x - 20, p.y)])
        let last = try XCTUnwrap(e.walk?.lastMoveAt)
        XCTAssertFalse(e.pocket.isEmpty)
        XCTAssertFalse(e.shouldOpenPocket(at: last + 10, lastOpenedAt: nil))
        XCTAssertTrue(e.shouldOpenPocket(at: last + 21, lastOpenedAt: nil))
    }

    func testTheLoopRiddleTakesAPlaceWhenThereIsNoLandmark() {
        var e = MistEngine(world: nil, ledger: MistLedger(), fallbackOrigin: geo(0, 0))
        e.prepareLetter(day: "2026-12-09", near: geo(0, 0))
        XCTAssertNil(e.ledger.letter)
        e.setPlaces([(id: 7, name: "城市书房", category: "shop", geo: geo(50, 50)), (id: 8, name: "咖啡", category: "shop", geo: geo(10, 10))])
        XCTAssertTrue(e.riddles.isEmpty)
        e.prepareLetter(day: "2026-12-09", near: geo(0, 0))
        XCTAssertEqual(e.riddles.map(\.kind), [.loop])
        XCTAssertEqual(e.riddles.first?.answer, "城市书房")
        _ = e.startWalk(at: 0, coach: false)
        let events = walk(&e, [(0, 0), (100, 0), (100, 100), (0, 100), (0, 0)])
        XCTAssertTrue(events.contains { if case .riddleSolved(2, .loop, _) = $0 { return true }; return false })
    }
}
