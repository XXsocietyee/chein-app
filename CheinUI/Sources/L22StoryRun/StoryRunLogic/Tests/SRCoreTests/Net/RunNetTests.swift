import XCTest
@testable import SRCore
@testable import SRSamples

final class RunRequestTests: XCTestCase {
    func testEveryActMatchesTheContract() {
        let scope = RunScope(topicId: "7", activityId: "3", sessionId: "9", pet: .mian)
        let common = ["topicId": "7", "activityId": "3", "sessionId": "9"]
        let want: [(RunAct, String, [String: String])] = [
            (.start(pet: .gudu), "start", ["pet": "gudu"]), (.points(.init(hp: 4, sta: 6, luck: 1)), "points", ["hp": "4", "sta": "6", "luck": "1"]),
            (.roll(.mid), "roll", ["at": "mid"]), (.reroll(.end), "reroll", ["at": "end"]), (.accept(.mid), "accept", ["at": "mid"]),
            (.heal(what: "all", seq: 2), "heal", ["what": "all", "seq": "2"]), (.deed(stop: 5), "deed", ["stop": "5"]),
            (.side(seq: 1, payload: .object(["path": .array([.string("a/b"), .number(2)])])), "side", ["seq": "1", "payload": #"{"path":["a/b",2]}"#]),
            (.check(stop: 5, seq: 1, payload: .object(["pair": .array([.string("a"), .string("1")])])), "check", ["stop": "5", "seq": "1", "payload": #"{"pair":["a","1"]}"#]),
            (.hint(stop: 2, seq: 0), "hint", ["stop": "2", "seq": "0"]), (.item(stop: 3, .take), "item", ["stop": "3", "do": "take"]),
        ]
        for (act, name, extra) in want {
            XCTAssertEqual(RunRequest.send(act, scope), RunRequest(method: .post, path: "/api/play/check/run/" + name, form: common.merging(extra) { $1 }))
        }
        XCTAssertEqual(RunRequest.state(.init(topicId: "7")), RunRequest(method: .get, path: "/api/play/check/run/state", form: ["topicId": "7", "pet": "peng"]))
    }

    private struct Fixed: RunTransport { var body: String?; func call(_ r: RunRequest) async throws -> Data { guard let body else { throw URLError(.timedOut) }; return Data(body.utf8) } }
    func testReplies() async {
        let want: [(String?, RunFailure)] = [
            (nil, .offline), ("<html>502</html>", .unreadable), (#"{"code":200,"msg":"ok"}"#, .unreadable), (#"{"code":200,"data":{"enabled":true}}"#, .unreadable),
            (#"{"code":401,"msg":"请先登录"}"#, .refused(code: "DR_LOGIN", message: "请先登录")), (#"{"code":500,"msg":"忙"}"#, .refused(code: "HTTP_500", message: "忙")),
            (#"{"code":409,"msg":"归零了","errorCode":"DR_ZERO"}"#, .refused(code: "DR_ZERO", message: "归零了")),
            (#"{"code":409,"msg":"x","errorCode":"DR_ZERO","data":"坏"}"#, .refused(code: "DR_ZERO", message: "x")),
        ]
        for (body, failure) in want {
            do { _ = try await RemoteRunService(scope: .init(topicId: "7"), transport: Fixed(body: body)).state(); XCTFail(body ?? "nil") }
            catch { XCTAssertEqual(error as? RunFailure, failure, body ?? "nil") }
        }
    }

    private actor Echo: RunTransport {
        var seen: [RunRequest] = []
        func call(_ r: RunRequest) async throws -> Data {
            seen.append(r)
            var run = Samples.run("走故事").json.object; run["enabled"] = .bool(true)
            return try JSONEncoder().encode(JSONValue.object(["code": .number(200), "data": .object(run)]))
        }
    }
    func testSessionIdIsCarriedOnceKnown() async throws {
        let echo = Echo(), service = RemoteRunService(scope: .init(topicId: "7"), transport: echo)
        _ = try await service.state(); _ = try await service.send(.deed(stop: 1))
        let ids = await echo.seen.map { $0.form["sessionId"] }
        XCTAssertEqual(ids, [nil, "9000001"])
    }
}

/// 21 个状态：解开、再写回去，和原始 JSON 逐个字段一样。多出来的字段说明合同变了而我们没跟上。
final class SampleRoundTripTests: XCTestCase {
    func testNothingIsLostOrInvented() throws {
        let raw = try JSONDecoder().decode([String: JSONValue].self, from: Samples.raw)
        XCTAssertEqual(raw.count, Samples.all.count)
        for (name, value) in raw where name != "没开掷骰" {
            var want = value.object; want["enabled"] = nil
            XCTAssertEqual(Samples.run(name).json.droppingNulls, JSONValue.object(want).droppingNulls, name)
        }
    }
}
private extension JSONValue {
    var droppingNulls: JSONValue {
        switch self {
        case .object(let v): .object(v.filter { $0.value != .null }.mapValues(\.droppingNulls))
        case .array(let v): .array(v.map(\.droppingNulls))
        default: self
        }
    }
}

@MainActor final class RunStoreTests: XCTestCase {
    private func opened(_ dice: [Int]) async -> (RunStore, LocalRunServer) {
        let server = LocalRunServer(dice: dice), store = RunStore(service: server)
        await store.reload()
        return (store, server)
    }

    func testWholeRunFromStartToCard() async throws {
        let (store, server) = await opened([14, 12, 16])
        await store.send(.start(pet: .douya)); await store.send(.points(store.run!.suggest!))
        for stop in 1...8 {
            try await server.change { try $0.arrive(stop: stop, kind: "image", clean: true) }
            await store.reload()
            if store.run!.zero.isEmpty == false { await store.send(.heal(what: "all", seq: store.run!.heals.hp + store.run!.heals.sta)) }
            if store.run!.rollable == .mid { await store.send(.roll(.mid)); await store.send(.side(seq: 0, payload: .null)) }
        }
        await store.send(.roll(.end))
        XCTAssertEqual(store.run?.phase, .done); XCTAssertEqual(store.run?.pet, .douya); XCTAssertNotNil(store.run?.card); XCTAssertEqual(store.run?.side?.done, true)
    }

    func testTenTapsSendOnce() async {
        let (store, server) = await opened([14])
        let before = await server.requests
        await withTaskGroup(of: Void.self) { g in for _ in 0..<10 { g.addTask { await store.send(.start(pet: .peng)) } } }
        let after = await server.requests
        XCTAssertEqual(after - before, 1); XCTAssertEqual(store.run?.start?.n, 14)
    }

    func testReplyLostOnTheWayShowsTheSameDie() async {
        let (store, server) = await opened([14, 3])
        await server.fail(.lost)
        await store.send(.start(pet: .peng))
        XCTAssertEqual(store.failure, .offline); XCTAssertNil(store.run?.start); XCTAssertNil(store.busy)
        await store.reload()
        XCTAssertNil(store.failure); XCTAssertEqual(store.run?.start?.n, 14)
    }

    func testNeverArrivedCanBeThrownAgain() async {
        let (store, server) = await opened([14])
        await server.fail(.dropped)
        await store.send(.start(pet: .peng)); await store.reload()
        XCTAssertNil(store.run?.start)
        await store.send(.start(pet: .peng))
        XCTAssertEqual(store.run?.start?.n, 14)
    }

    func testConflictReadsAgainAndDoesNotResend() async {
        let (store, server) = await opened([14])
        await server.fail(.conflict)
        let before = await server.requests
        await store.send(.start(pet: .peng))
        let after = await server.requests
        XCTAssertEqual(after - before, 2, "一次发、一次读"); XCTAssertNil(store.run?.start); XCTAssertNil(store.failure)
    }

    func testActsOutOfTurnAreNotSent() async throws {
        let (store, server) = await opened([4])
        await store.send(.start(pet: .peng))
        let before = await server.requests
        for act: RunAct in [.start(pet: .mian), .roll(.mid), .roll(.end), .reroll(.mid), .accept(.end), .heal(what: "hp", seq: 0), .deed(stop: 1), .side(seq: 0, payload: .null), .points(.init(hp: 0, sta: 6, luck: 0))] {
            let sent = await store.send(act); XCTAssertFalse(sent, "\(act)")
        }
        let after = await server.requests
        XCTAssertEqual(after, before)
    }

    /// 自己决定什么时候回应的服务器：测乱序、换账号、没开掷骰。
    private actor Gate: RunService {
        var waiting: [CheckedContinuation<RunSnapshot, Error>] = [], sent = 0
        func state() async throws -> RunSnapshot { try await withCheckedThrowingContinuation { waiting.append($0) } }
        func send(_ act: RunAct) async throws -> RunSnapshot { sent += 1; return .off }
        func answer(_ i: Int, _ s: RunSnapshot) { waiting[i].resume(returning: s) }
        var count: Int { waiting.count }
    }
    private func until(_ n: Int, _ gate: Gate) async { while await gate.count < n { await Task.yield() } }

    func testOldReplyNeverCoversANewerOne() async {
        let gate = Gate(), store = RunStore(service: gate)
        let a = Task { await store.reload() }; await until(1, gate)
        let b = Task { await store.reload() }; await until(2, gate)
        await gate.answer(1, .on(Samples.run("圆满"))); await b.value
        await gate.answer(0, .on(Samples.run("走故事"))); await a.value
        XCTAssertEqual(store.run?.phase, .done)
    }

    func testSwitchingAccountDropsLateReplies() async {
        let gate = Gate(), store = RunStore(service: gate)
        let a = Task { await store.reload() }; await until(1, gate)
        store.reset(service: LocalRunServer())
        await gate.answer(0, .on(Samples.run("圆满"))); await a.value
        XCTAssertNil(store.snapshot)
        await store.reload()
        XCTAssertEqual(store.run?.phase, .start)
    }

    /// 掷出去就离开、又回来：路上还是那一份，等它，不另发；没有在路上的就不等。
    private actor Slow: RunService {
        private var held: CheckedContinuation<Void, Never>?
        private(set) var sent = 0
        var isHeld: Bool { held != nil }
        func state() async throws -> RunSnapshot { .on(Samples.run("还没掷开局")) }
        func send(_ act: RunAct) async throws -> RunSnapshot {
            sent += 1
            await withCheckedContinuation { held = $0 }
            return .on(Samples.run("走故事"))
        }
        func answer() { held?.resume(); held = nil }
    }
    func testWaitsForTheActAlreadyOnTheWay() async {
        let slow = Slow(), store = RunStore(service: slow)
        await store.settled(); await store.reload()
        let act = RunAct.start(pet: .peng), first = Task { await store.send(act) }
        while await !slow.isHeld { await Task.yield() }
        XCTAssertEqual(store.busy, act)
        var isBack = false
        let second = Task { await store.settled(); isBack = true }
        for _ in 0..<20 { await Task.yield() }
        XCTAssertFalse(isBack, "没回来以前一直等")
        await slow.answer(); await second.value; _ = await first.value
        let sent = await slow.sent
        XCTAssertEqual(sent, 1); XCTAssertNil(store.busy); XCTAssertNotNil(store.run?.start)
        // 换了局：等着的放走，不挂住
        store.reset(service: slow); await store.reload()
        let third = Task { await store.send(act) }
        while await !slow.isHeld { await Task.yield() }
        let fourth = Task { await store.settled() }
        for _ in 0..<20 { await Task.yield() }
        store.reset(service: LocalRunServer()); await fourth.value
        await slow.answer(); _ = await third.value
        XCTAssertNil(store.snapshot)
    }

    func testThemeWithoutDiceSendsNothing() async {
        let gate = Gate(), store = RunStore(service: gate)
        let a = Task { await store.reload() }; await until(1, gate); await gate.answer(0, .off); await a.value
        let sent = await store.send(.start(pet: .peng)), n = await gate.sent
        XCTAssertFalse(sent); XCTAssertEqual(n, 0); XCTAssertEqual(store.snapshot, .off)
    }

    /// 站号看 road.now，不自己数：分支路线上第 5 站可能是走到的第 4 个。
    func testOnlyTheCurrentStopCanBeCheckedOrHinted() throws {
        var run = Samples.run("走故事")
        run.road = .init(now: 5, over: false); run.stat = .init(hp: 5, sta: 8, luck: 1); run.passes = [:]; run.judge = nil
        XCTAssertTrue(RunRules.allows(.hint(stop: 5, seq: 0), in: run)); XCTAssertFalse(RunRules.allows(.hint(stop: 4, seq: 0), in: run))
        XCTAssertTrue(RunRules.allows(.check(stop: 5, seq: 0, payload: .null), in: run)); XCTAssertFalse(RunRules.allows(.check(stop: 4, seq: 0, payload: .null), in: run))
    }

    func testUnfinishedMeansStartedAndNotSettled() {
        XCTAssertFalse(Samples.run("还没掷开局").unfinished)
        XCTAssertTrue(Samples.run("走故事").unfinished)
        XCTAssertFalse(Samples.run("圆满").unfinished)
    }
}
