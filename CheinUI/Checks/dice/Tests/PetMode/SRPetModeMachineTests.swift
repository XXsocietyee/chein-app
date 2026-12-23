import XCTest
@testable import L22StoryRun

/// 标准答案和 vectors/PetMode.json 是同一批，抄成常量，不读文件。
final class SRPetModeMachineTests: XCTestCase {
    private let leg = SRPetModeLeg(hasGame: true, object: "radio", part: "knob", game: "turn", metersLeft: 300, metersTotal: 300)

    func testWalksOneWholeLeg() {
        var m = SRPetModeMachine(leg: leg, readingAnchor: "p-12")
        XCTAssertEqual(m.phase, .story)
        XCTAssertEqual(m.send(.open), [.enter, .say(.hello)])
        XCTAssertEqual(m.phase, .pet)
        XCTAssertEqual(m.send(.distance(230)), [.say(.walk)])
        XCTAssertEqual(m.send(.distance(160)), [.dig])
        XCTAssertEqual(m.send(.tapPet), [.takePart])
        XCTAssertEqual(m.phase, .carrying)
        XCTAssertEqual(m.send(.distance(80)), [.sniff, .sayNear("radio")])
        XCTAssertEqual(m.send(.distance(79)), [])
        XCTAssertEqual(m.send(.distance(18)), [.cheer, .say(.here)])
        XCTAssertEqual(m.phase, .arrived)
        XCTAssertTrue(m.canStart)
        XCTAssertEqual(m.send(.distance(60)), [], "到了以后定位再抖也不退回去")
        XCTAssertEqual(m.send(.pick), [.startGame(.turn)])
        XCTAssertEqual(m.phase, .playing)
        XCTAssertEqual(m.send(.gameSolved), [.say(.done), .sendDeed])
        XCTAssertEqual(m.phase, .solved)
        XCTAssertEqual(m.send(.pick), [.stopGame, .startGame(.turn)])
        XCTAssertEqual(m.send(.gameSolved), [.say(.done)], "再赢不再发")
        XCTAssertEqual(m.send(.leave), [.stopGame])
        XCTAssertEqual(m.send(.close), [.exit, .restoreReading("p-12")])
        XCTAssertEqual(m.phase, .story)
    }

    func testThirtyRoundTripsLeaveNothingBehind() {
        let ways: [[SRPetModeEvent]] = [[], [.distance(80)], [.arrive, .pick, .leave], [.arrive, .pick]]
        for way in ways {
            var m = SRPetModeMachine(leg: leg, readingAnchor: "x"), first: SRPetModeMachine?
            for _ in 0..<30 {
                _ = m.send(.distance(300)); _ = m.send(.open)
                for e in way { _ = m.send(e) }
                m.readingAnchor = "moved"
                XCTAssertEqual(m.send(.close).last, .restoreReading("x"))
                XCTAssertEqual(m.readingAnchor, "x")
                _ = m.send(.distance(300))
                if let first { XCTAssertEqual(m, first) } else { first = m }
            }
        }
    }

    func testStowedPetNeverComesOutByItself() {
        var m = SRPetModeMachine(leg: leg)
        XCTAssertEqual(m.send(.stow), [.tuck])
        for e in [SRPetModeEvent.open, .pick, .arrive, .tapPet, .feed, .throwBall, .gameSolved, .leave, .close, .distance(5)] { XCTAssertEqual(m.send(e), []) }
        XCTAssertEqual(m.phase, .stowed)
        XCTAssertEqual(m.send(.unstow), [.untuck, .say(.on)])
        XCTAssertEqual(m.phase, .story)
    }

    func testRandomEventsReachEveryPhaseAndSendOneDeed() {
        var r = DGRandom(seed: 5), m = SRPetModeMachine(leg: leg, readingAnchor: "k"), seen: Set<SRPetModePhase> = [], deeds = 0
        for _ in 0..<20_000 {
            let all: [SRPetModeEvent] = [.open, .close, .stow, .unstow, .distance(Int.random(in: 0..<300, using: &r)), .pick, .tapPet, .throwBall, .feed, .arrive, .gameSolved, .leave]
            let was = m.phase, out = m.send(all[Int.random(in: 0..<all.count, using: &r)])
            seen.insert(m.phase); deeds += out.filter { $0 == .sendDeed }.count
            XCTAssertGreaterThanOrEqual(m.cookies, 0); XCTAssertEqual(m.readingAnchor, "k")
            if was == .stowed, m.phase != .stowed { XCTAssertTrue(out.contains(.untuck)) }
        }
        XCTAssertEqual(deeds, 1); XCTAssertEqual(seen, Set(SRPetModePhase.allCases))
    }

    func testNoGameUnlessTheAuthorSetOne() {
        for (has, game) in [(false, "turn"), (true, nil), (true, "ask"), (true, "乱写")] as [(Bool, String?)] {
            var m = SRPetModeMachine(leg: SRPetModeLeg(hasGame: has, object: "gate", part: "ring", game: game, metersLeft: 100, metersTotal: 300))
            _ = m.send(.open); _ = m.send(.arrive)
            XCTAssertFalse(m.canStart)
            XCTAssertFalse(m.send(.pick).contains { if case .startGame = $0 { true } else { false } })
            XCTAssertEqual(m.phase, .arrived)
            XCTAssertEqual(m.send(.throwBall), [.throwBall]); XCTAssertEqual(m.send(.feed), [.eat]); XCTAssertEqual(m.send(.tapPet), [.touched])
        }
        // 动手模块没填内容，也当没配。
        XCTAssertNil(SRPetModeStop(number: 1, leg: SRPetModeLeg(hasGame: true, game: "unpack")).leg.playable)
        XCTAssertEqual(SRPetModeStop(number: 1, leg: SRPetModeLeg(hasGame: true, game: "unpack"), kit: .unpack(screws: 3, items: [])).leg.playable, .unpack)
    }

    func testWorksWithoutLocation() {
        var m = SRPetModeMachine(leg: SRPetModeLeg(hasGame: true, object: "clock", part: "hand", game: "strike"))
        XCTAssertFalse(m.hasLocation)
        XCTAssertEqual(m.send(.open), [.enter, .say(.hello), .dig])
        XCTAssertEqual(m.send(.pick), [.takePart])
        XCTAssertEqual(m.send(.arrive), [.cheer, .say(.here)])
        XCTAssertEqual(m.send(.pick), [.startGame(.strike)])
        XCTAssertEqual(m.send(.gameSolved), [.say(.done), .sendDeed])
    }

    func testCookiesRunOutAndComeBack() {
        var m = SRPetModeMachine(leg: leg)
        _ = m.send(.open)
        for _ in 0..<3 { XCTAssertEqual(m.send(.feed), [.eat]) }
        XCTAssertEqual(m.send(.feed), [.say(.full)])
        _ = m.send(.arrive); _ = m.send(.pick); _ = m.send(.gameSolved)
        XCTAssertEqual(m.cookies, 1)
    }

    func testDeedAsksBeforeSendingAgain() {
        let gift = SRPetModeGift(stop: 3, k: .hint, n: 1)
        var d = SRPetModeDeed(stop: 3)
        XCTAssertEqual(d.won(), [.submit(stop: 3)]); XCTAssertEqual(d.won(), [])
        XCTAssertEqual(d.failed(), [.refetchState])
        XCTAssertEqual(d.received(deeds: [3], gifts: [gift]), [.show(gift)]); XCTAssertEqual(d.received(deeds: [3], gifts: [gift]), [])
        var e = SRPetModeDeed(stop: 3)
        _ = e.won(); _ = e.failed()
        XCTAssertEqual(e.received(deeds: [], gifts: []), [], "没记上也不自己重发"); XCTAssertEqual(e.phase, .waiting)
        XCTAssertEqual(e.retry(), [.refetchState]); XCTAssertEqual(e.received(deeds: [], gifts: []), [.submit(stop: 3)])
        _ = e.failed(); _ = e.failed(); XCTAssertEqual(e.phase, .waiting)
        var f = SRPetModeDeed(stop: 3, isRecorded: true); XCTAssertEqual(f.won(), [])
        XCTAssertEqual(gift.words, "提示 +1"); XCTAssertEqual(SRPetModeGift(stop: 1, k: .luck, n: 1).words, "幸运 +1"); XCTAssertNil(SRPetModeGift(stop: 1, k: .luck, n: 0).words)
    }

    func testLinesNeverTellTheStoryOrAPlace() {
        let banned = ["阿禾", "白塔", "渡口", "失物", "招领", "登记簿", "带子", "录音", "阁楼", "十七号", "对岸", "末班船", "包子铺", "示例文字", "月亮", "地图", "下一站"] + DGPet.allCases.map(\.name)
        XCTAssertGreaterThan(SRPetModeLines.all.count, 70)
        for line in SRPetModeLines.all { XCTAssertFalse(line.isEmpty); for word in banned { XCTAssertFalse(line.contains(word), line) } }
    }

    func testFivePetsTakeTurnsThroughTheirLines() {
        for pet in DGPet.allCases {
            for topic in SRPetModeTopic.allCases {
                for i in -3..<40 {
                    let a = SRPetModeLines.next(topic, count: i, pet: pet)
                    XCTAssertFalse(a.isEmpty || a.contains("{pet}"))
                    if SRPetModeLines.lines(topic).count > 2 { XCTAssertNotEqual(a, SRPetModeLines.next(topic, count: i + 1, pet: pet)) }
                    if pet != .peng, pet != .mian { XCTAssertFalse(a.contains("角")) }   // 有角的只有阿蓬和绵绵
                }
            }
            XCTAssertTrue(SRPetModeLines.next(.hello, count: 0, pet: pet).contains(pet.name))
        }
        XCTAssertEqual((0..<4).map { SRPetModeLines.next(.poke, count: $0) }, ["痒！", "别戳，刚梳好的毛。", "肚子那块最软。", "痒！"])
    }

    func testNamesMatchTheWebTables() {
        XCTAssertEqual(SRPetModeThing.allCases.count, 22); XCTAssertEqual(SRPetModePart.allCases.count, 17); XCTAssertEqual(SRPetModePaper.allCases.count, 8); XCTAssertEqual(SRPetModeGame.allCases.count, 18)
        XCTAssertEqual(SRPetModeThing.well.name, "老井"); XCTAssertEqual(SRPetModePart.knob.name, "电键帽")
        let clock = SRPetModeThing.clock.size
        XCTAssertEqual([clock.height, clock.width, clock.scale], [17, 7, 0.82]); XCTAssertEqual(clock.hand, SRPetModePoint(0, 7.6))
    }

    func testCornerPet() {
        var c = SRPetModeCorner(now: 0)
        func tick(_ now: Double, stop: Int = 1, _ m: Int?, tucked: Bool = false, quiet: Bool = false) -> SRPetModeCorner.Pose? { c.tick(now: now, stop: stop, metersLeft: m, metersTotal: m == nil ? nil : 300, isTucked: tucked, isQuiet: quiet) }
        XCTAssertEqual(tick(1, 80)?.topic, .near); XCTAssertNil(tick(2, 80)); XCTAssertEqual(tick(5, 80)?.clip, .sniff)
        c.scrolled(now: 6); XCTAssertEqual(tick(6.1, 80)?.clip, .walk); XCTAssertEqual(tick(29, 80)?.clip, .sleep)
        XCTAssertEqual(c.touched(now: 29.5), .wake); XCTAssertNil(c.touched(now: 29.6))
        XCTAssertEqual(tick(30, 10)?.topic, .here); XCTAssertEqual(tick(33, 10)?.clip, .idle)
        XCTAssertNil(tick(34, stop: 2, 10, quiet: true)); XCTAssertNil(tick(34, stop: 2, 10, tucked: true)); XCTAssertEqual(tick(35, stop: 2, nil)?.clip, .idle)
        XCTAssertEqual(SRPetModeCorner.swiped(30), true); XCTAssertEqual(SRPetModeCorner.swiped(-30), false); XCTAssertNil(SRPetModeCorner.swiped(10))
    }
}
