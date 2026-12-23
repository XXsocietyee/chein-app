import XCTest
@testable import SRCore
@testable import SRSamples

/// 考题管不到的：假服务器的壳，断网、重复、换宠物、分支。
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
        XCTAssertEqual(run.road.now, 2)
        XCTAssertEqual(run.log.map(\.text), ["走到第 1 站 -1", "答错 -1"])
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
            XCTAssertEqual(run.echo.map(\.stop), [0, 8])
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
        let codes = [await code { _ = try await server.send(.roll(.mid)) }, await code { _ = try await server.send(.roll(.mid)) }]
        XCTAssertEqual(codes, ["offline", "DR_CONFLICT"])
        var run = try await server.state().run!
        XCTAssertNil(run.mid)
        let lost = await code { _ = try await server.send(.roll(.mid)) }
        XCTAssertEqual(lost, "offline")
        run = try await server.state().run!
        XCTAssertEqual(run.mid?.n, 5)
    }

    func testHintsDecideTheGift() async throws {
        let server = try await opened([14])
        await server.change { $0.hints = [1] }
        let run = try await server.send(.deed(stop: 1)).run!
        XCTAssertEqual(run.gifts, [RunGift(stop: 1, k: .hint, n: 1)]); XCTAssertEqual(run.passes, [1: 1])
    }

    func testCheckWithTheBuiltInAnswers() throws {
        var local = LocalRun()
        try local.step(.start(pet: .mian)) { 14 }
        try local.step(.points(RunStats(hp: 5, sta: 8, luck: 1))) { 0 }
        try local.check(stop: 1, seq: 0, payload: .object(["text": .string("等他来")]))
        XCTAssertEqual(local.run.judge?.bad, [.number(1)]); XCTAssertEqual(local.run.stat?.hp, 4)
        try local.check(stop: 1, seq: 1, payload: .object(["text": .string("等她来")]))
        XCTAssertEqual(local.run.judge?.result, .solved)
        XCTAssertThrowsError(try local.check(stop: 2, seq: 0, payload: .null))
    }
}
