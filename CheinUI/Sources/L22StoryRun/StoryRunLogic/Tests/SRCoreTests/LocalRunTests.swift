import XCTest
@testable import SRCore
@testable import SRSamples

/// 考题管不到的：假服务器的壳，断网、重复、换宠物、主线支线来回。
final class LocalRunTests: XCTestCase {
    private func opened(_ dice: [Int], pet: Pet = .peng, config: LocalRun.Config = .init()) async throws -> LocalRunServer {
        let server = LocalRunServer(config, dice: dice)
        let run = try await server.send(.start(pet: pet)).run!
        _ = try await server.send(.points(run.suggest!))
        return server
    }
    private func code(_ body: () async throws -> Void) async -> String? {
        do { try await body(); return nil } catch RunFailure.refused(let code, let message) { XCTAssertFalse(message.isEmpty, code); return code } catch { return "\(error)" }
    }

    func testStopAndWrongDefaultToTheNextStop() async throws {
        let server = try await opened([14])
        try await server.wrong()
        try await server.stop(clean: true)
        let run = try await server.state().run!
        XCTAssertEqual(run.stat, RunStats(hp: 3, sta: 5, luck: 4), "答错过就不算一次答对")
        XCTAssertEqual(run.road, .init(now: 2, over: false, nodeId: "9002", chapterId: "701"))
        XCTAssertEqual(run.log.map(\.text), ["走到第1站 -1", "答错 -1"])
        XCTAssertEqual(run.answers.map(\.nodeId), ["9001"])
        let bad = await code { try await server.stop(9) }
        XCTAssertEqual(bad, "DR_BAD_REQUEST")
    }

    func testEveryPetPlaysToTheCard() async throws {
        for pet in Pet.allCases {
            let server = try await opened([14, 20, 20], pet: pet)
            for _ in 1...3 { try await server.stop(kind: "image") }
            _ = try await server.send(.roll(.mid))
            let side = try await server.send(.side(seq: 0, payload: .null)).run!
            XCTAssertTrue(side.side!.gift!.contains(pet.name), pet.name)
            for _ in 4...8 {
                try await server.stop(kind: "image")
                if try await server.state().run!.zero == [.sta] { _ = try await server.send(.heal(what: "sta", seq: 0)) }
            }
            let run = try await server.send(.roll(.end)).run!
            XCTAssertEqual(run.phase, .done); XCTAssertEqual(run.ending?.version, .whole); XCTAssertNotNil(run.card)
            XCTAssertEqual(run.echo.map(\.stop), [0, 8]); XCTAssertFalse(run.unfinished)
        }
    }

    func testSendingTwiceChangesNothing() async throws {
        let server = try await opened([14, 5, 6])
        for _ in 1...3 { try await server.stop(kind: "image") }
        for act: RunAct in [.roll(.mid), .reroll(.mid), .accept(.mid)] {
            let once = try await server.send(act), twice = try await server.send(act)
            XCTAssertEqual(once, twice, "\(act)")
        }
    }

    func testTroubles() async throws {
        let server = try await opened([14, 5])
        for _ in 1...3 { try await server.stop(kind: "image") }
        await server.fail(.dropped, .conflict, .lost)
        let dropped = await code { _ = try await server.send(.roll(.mid)) }
        let conflict = await code { _ = try await server.send(.roll(.mid)) }
        let lost = await code { _ = try await server.send(.roll(.mid)) }
        XCTAssertEqual([dropped, conflict, lost], ["offline", "DR_CONFLICT", "offline"])
        let run = try await server.state().run!
        XCTAssertEqual(run.mid?.n, 5, "前两次没掷，第三次掷了、回应丢了")
    }

    func testHintsDecideTheGift() async throws {
        let server = try await opened([14])
        await server.change { $0.hints = [1] }
        let run = try await server.send(.deed(stop: 1)).run!
        XCTAssertEqual(run.gifts, [RunGift(stop: 1, k: .hint, n: 1)]); XCTAssertEqual(run.passes, ["1": 1])
    }

    /// 支线判到一半回主线：主线判完了不许再交，支线还能接着交。
    func testEachStopKeepsItsOwnProgress() async throws {
        var config = LocalRun.Config(); config.afterStop = 1
        config.answers = [0: (.spell, .string("等她来")), 2: (.spell, .string("灯"))]
        let server = try await opened([14, 20], config: config)
        try await server.stop(kind: "image"); _ = try await server.send(.roll(.mid))
        _ = try await server.send(.check(stop: 2, seq: 0, payload: .object(["text": .string("灯")])))
        let run = try await server.send(.check(stop: 0, seq: 0, payload: .object(["text": .string("等他来")]))).run!
        XCTAssertEqual(run.judges["2"]?.result, .solved); XCTAssertEqual(run.judge?.badIndexes, [1])
        XCTAssertFalse(RunRules.allows(.check(stop: 2, seq: 1, payload: .null), in: run))
        XCTAssertTrue(RunRules.allows(.check(stop: 0, seq: 1, payload: .null), in: run))
    }

    /// 没配过、配过但这一站没有、有：三种要分得开，编出去再解回来也不变。
    func testLegTellsUnsetFromEmpty() throws {
        var config = LocalRun.Config(); XCTAssertEqual(LocalRun(config).run.leg, .unset)
        config.petStops = [2: .object(["thing": .string("gate"), "play": .string("d20")])]
        XCTAssertEqual(LocalRun(config).run.leg, .empty)
        config.petStops![1] = .object(["word": .string("剪刀"), "play": .string("hop")])
        XCTAssertEqual(LocalRun(config).run.leg.leg?.word, "剪刀")
        for slot in [RunLegSlot.unset, .empty, LocalRun(config).run.leg] {
            var run = Samples.run("走故事"); run.leg = slot
            XCTAssertEqual(try JSONDecoder().decode(RunState.self, from: JSONEncoder().encode(run)).leg, slot)
        }
        var run = LocalRun(config); try run.step(.start(pet: .peng)) { 14 }; try run.step(.points(RunStats(hp: 4, sta: 6, luck: 4))) { 0 }
        XCTAssertTrue(RunRules.allows(.deed(stop: 1), in: run.run))
        try run.arrive(stop: 1, kind: "image", clean: false)
        XCTAssertTrue(RunRules.allows(.deed(stop: 2), in: run.run), "掷骰子的那种赢了一样给")
    }

    func testSideHintsAreGivenOneByOne() async throws {
        var config = LocalRun.Config(); config.afterStop = 1
        let server = try await opened([14, 20], config: config)
        try await server.stop(kind: "image"); _ = try await server.send(.roll(.mid))
        for seq in 0...1 {
            let before = try await server.state().run!
            XCTAssertTrue(RunRules.allows(.hint(stop: 0, seq: seq), in: before))
            _ = try await server.send(.hint(stop: 0, seq: seq))
        }
        let run = try await server.state().run!
        XCTAssertEqual(run.side?.hints, config.sideHints); XCTAssertEqual(run.stat?.luck, 4, "支线的提示不扣幸运")
        XCTAssertFalse(RunRules.allows(.hint(stop: 0, seq: 2), in: run))
    }
}
