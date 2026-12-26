import CheinRoute
import L19Games
import XCTest
@testable import Questify

/// What the live play page is told (`L19GamesLive`), through the real session and the release grant.
@MainActor final class PlayLiveDataTests: XCTestCase {
    private let scope = L19PlayScope.activity(41)
    private let core = PlaySessionScope.activity(41)

    // MARK: The read

    func testTheReadCarriesTheServersStops() async throws {
        let bench = try await playLiveBench()
        let read = try loadedPlay(await bench.live.l19Play(scope: scope))
        XCTAssertEqual(read.scope, scope)
        XCTAssertEqual(read.mode, .story)
        XCTAssertEqual(read.availability, .active)
        XCTAssertEqual(read.stations.map(\.id), [1, 2, 3, 4])
        XCTAssertEqual(read.stations.map(\.done), [true, false, false, false])
        XCTAssertEqual(read.stations.map(\.task), [.arrive, .answer, .arrive, .answer])
        XCTAssertEqual(read.stations.map(\.needsArrival), [false, false, false, true])
        XCTAssertEqual(read.stations[1].options.map(\.id), ["A", "B"])
        XCTAssertEqual(read.stations[1].place?.latitude, 31.24)
        XCTAssertNil(read.stations[0].place)
        XCTAssertEqual(read.doneCount, 1)
        XCTAssertEqual(read.activityID, 41)
        XCTAssertTrue(read.canSubmit)
        XCTAssertNil(read.submission)
        XCTAssertFalse(read.showsLastGoodRead)
        XCTAssertTrue(bench.server.commands.isEmpty)
    }

    func testARefusedReadSaysWhyAndOnlyABusyServerIsWorthAnotherTry() async throws {
        let bench = try await playLiveBench(nodes: #"{"code":402,"msg":"请先购票"}"#)
        let ticket = try loadedPlay(await bench.live.l19Play(scope: scope))
        XCTAssertEqual(ticket.availability, .ticketRequired)
        XCTAssertTrue(ticket.stations.isEmpty)
        XCTAssertFalse(ticket.canSubmit)

        bench.server.replies["play/nodes"] = .json(#"{"code":500,"msg":"活动已暂停"}"#)
        let paused = try loadedPlay(await bench.live.l19Play(scope: scope))
        XCTAssertEqual(paused.availability, .unavailable)
        XCTAssertFalse(paused.over)
        XCTAssertEqual(paused.unavailableNote?.isEmpty, false)

        bench.server.replies["play/nodes"] = .json(#"{"code":503,"msg":"busy"}"#)
        guard case .failed = await bench.live.l19Play(scope: scope) else { return XCTFail("a busy server is not a closed play") }
    }

    /// The server's own refusal is code 500 with a sentence; without one, or with 401, the read is worth another try.
    func testOnlyARefusalWithItsReasonIsFinal() {
        func failed(_ code: Int, _ message: String?) -> Bool {
            if case .failed = L19GamesLive.refused(code, message: message, scope: scope) { return true }
            return false
        }
        XCTAssertFalse(failed(402, nil)); XCTAssertFalse(failed(500, "活动已暂停")); XCTAssertFalse(failed(404, nil))
        XCTAssertTrue(failed(500, nil)); XCTAssertTrue(failed(401, "请先登录")); XCTAssertTrue(failed(503, "busy"))
    }

    func testACityRunWithoutANetworkSaysSo() async throws {
        let bench = try await playLiveBench()
        _ = try loadedPlay(await bench.live.l19Play(scope: scope))
        bench.server.replies["play/nodes"] = .offline
        let kept = try loadedPlay(await bench.live.l19Play(scope: scope))
        XCTAssertTrue(kept.showsLastGoodRead)
        let answer = await bench.live.l19Answer(scope: scope, stationID: 2, answer: "A")
        XCTAssertEqual(answer, .unavailable(.network))
    }

    func testATicketThatRanOutTakesTheRunFromThePage() async throws {
        let bench = try await playLiveBench()
        _ = try loadedPlay(await bench.live.l19Play(scope: scope))
        bench.server.replies["play/nodes"] = .json(#"{"code":402,"msg":"票已过期"}"#)
        let read = try loadedPlay(await bench.live.l19Play(scope: scope))
        XCTAssertEqual(read.availability, .ticketRequired)
        XCTAssertTrue(read.stations.isEmpty)
        XCTAssertFalse(read.showsLastGoodRead)
    }

    func testWithoutANetworkAFirstReadFailsAndAFreeRunKeepsItsStops() async throws {
        let bench = try await playLiveBench(nodes: PlayLiveRun.nodes(mode: 2))
        bench.server.replies["play/nodes"] = .offline
        guard case .failed = await bench.live.l19Play(scope: scope) else { return XCTFail("nothing was read yet") }
        bench.server.replies["play/nodes"] = .json(PlayLiveRun.nodes(mode: 2))
        let first = try loadedPlay(await bench.live.l19Play(scope: scope))
        XCTAssertEqual(first.mode, .free)
        XCTAssertFalse(first.showsLastGoodRead)
        bench.server.replies["play/nodes"] = .offline
        let kept = try loadedPlay(await bench.live.l19Play(scope: scope))
        XCTAssertTrue(kept.showsLastGoodRead)
        XCTAssertEqual(kept.stations.map(\.id), first.stations.map(\.id))
    }

    func testAPlayWithoutAnIDIsNotAsked() async throws {
        let bench = try await playLiveBench()
        guard case .empty = await bench.live.l19Play(scope: .topic(0)) else { return XCTFail("no play") }
        XCTAssertTrue(bench.server.sent("play/nodes").isEmpty)
    }

    // MARK: Commands that never leave the phone

    func testAStopThatCannotTakeTheCommandSendsNothing() async throws {
        let bench = try await playLiveBench()
        bench.server.replies["play/action-context"] = .json(PlayLiveRun.actionContext)
        _ = await bench.live.l19Play(scope: scope)
        let done = await bench.live.l19Answer(scope: scope, stationID: 1, answer: "A")
        XCTAssertEqual(done, .unavailable(.notOpen))
        let unknownChoice = await bench.live.l19Answer(scope: scope, stationID: 2, answer: "C")
        XCTAssertEqual(unknownChoice, .unavailable(.notOpen))
        let notThere = await bench.live.l19Answer(scope: scope, stationID: 4, answer: "Nanjing Road")
        XCTAssertEqual(notThere, .unavailable(.scanRequired))
        let answerStop = await bench.live.l19Arrive(scope: scope, stationID: 2)
        XCTAssertEqual(answerStop, .unavailable(.scanRequired))
        let hidden = await bench.live.l19Arrive(scope: scope, stationID: 99)
        XCTAssertEqual(hidden, .unavailable(.scanRequired))
        XCTAssertTrue(bench.server.commands.isEmpty)
        XCTAssertTrue(bench.server.sent("play/action-context").isEmpty)
        // The page is still open for the stop that can take one.
        XCTAssertNil(try bench.runtime(core).reviewRefusal(nodeID: 2, evidence: .answer("A")))
    }

    func testAnArrivalBeforeTheStopsGameIsRefusedInPlace() async throws {
        let bench = try await playLiveBench(nodes: PlayLiveRun.nodes(more: [3: #","advancedConfigJson":{"qa":{"enabled":true}}"#]))
        _ = await bench.live.l19Play(scope: scope)
        let outcome = await bench.live.l19Arrive(scope: scope, stationID: 3)
        guard case .rejected(.server, let read?) = outcome else { return XCTFail("the player must hear what comes first") }
        XCTAssertEqual(read.stations.first { $0.id == 3 }?.arrived, false)
        XCTAssertNil(read.submission)
        XCTAssertTrue(bench.server.commands.isEmpty)
    }

    func testANetworkLostBeforeSendingWaitsForNothing() async throws {
        let bench = try await playLiveBench()
        bench.server.replies["play/action-context"] = .offline
        _ = await bench.live.l19Play(scope: scope)
        let answer = await bench.live.l19Answer(scope: scope, stationID: 2, answer: "A")
        XCTAssertEqual(answer, .unavailable(.network))
        let arrival = await bench.live.l19Arrive(scope: scope, stationID: 3)
        XCTAssertEqual(arrival, .unavailable(.network))
        XCTAssertTrue(bench.server.commands.isEmpty)
        let read = try loadedPlay(await bench.live.l19Play(scope: scope))
        XCTAssertNil(read.submission)
        XCTAssertTrue(bench.server.sent("play/action-receipt").isEmpty)
    }

    func testASignInThatExpiredBeforeSendingIsSaid() async throws {
        let bench = try await playLiveBench()
        bench.server.replies["play/action-context"] = .json(#"{"code":401}"#)
        _ = await bench.live.l19Play(scope: scope)
        let outcome = await bench.live.l19Answer(scope: scope, stationID: 2, answer: "A")
        XCTAssertEqual(outcome, .unavailable(.signedOut))
        XCTAssertFalse(bench.live.l19SignedIn)
        XCTAssertNil(bench.live.l19AccountKey)
        XCTAssertTrue(bench.server.commands.isEmpty)
    }

    // MARK: A lost and a repeated command

    func testALostAnswerWaitsAndIsNeverSentAgain() async throws {
        let bench = try await playLiveBench()
        bench.server.replies["play/action-receipt"] = .json(#"{"code":520,"data":null}"#)
        _ = try await bench.leaveUnsettled(stop: 2, evidence: .answer("A"), scope: core)
        let read = try loadedPlay(await bench.live.l19Play(scope: scope))
        XCTAssertEqual(read.submission, .pending(stationID: 2))
        XCTAssertFalse(read.retryAllowed)

        let again = await bench.live.l19Answer(scope: scope, stationID: 2, answer: "B")
        guard case .pending(let shown?) = again else { return XCTFail("the first answer is still on its way") }
        XCTAssertEqual(shown.submission, .pending(stationID: 2))
        guard case .pending = await bench.live.l19Arrive(scope: scope, stationID: 3) else { return XCTFail("one command at a time") }
        guard case .pending = await bench.live.l19RetryPending(scope: scope) else { return XCTFail("not checked, so not sent again") }
        XCTAssertTrue(bench.server.commands.isEmpty)
    }

    func testTheKeptReceiptSettlesALostAnswer() async throws {
        let bench = try await playLiveBench()
        let action = try await bench.leaveUnsettled(stop: 2, evidence: .answer("A"), scope: core)
        bench.server.replies["play/action-receipt"] = .json("{\"code\":200,\"data\":{\"nodeId\":2,\"routeActionId\":\"\(action)\"}}")
        bench.server.replies["play/nodes"] = .json(PlayLiveRun.nodes(done: [1, 2]))
        let read = try loadedPlay(await bench.live.l19Play(scope: scope))
        XCTAssertEqual(read.submission, .confirmed(stationID: 2))
        XCTAssertEqual(read.stations.first { $0.id == 2 }?.done, true)
        XCTAssertEqual(read.doneCount, 2)
        let asked = try XCTUnwrap(bench.server.sent("play/action-receipt").first?.url?.query)
        XCTAssertTrue(asked.contains(action))
        XCTAssertTrue(bench.server.commands.isEmpty)
    }

    func testARefusedLostAnswerShowsTheServersSentenceNeverACode() async throws {
        for (message, shown) in [("答案不正确", "答案不正确"), ("java.lang.IllegalStateException", "")] {
            let bench = try await playLiveBench()
            _ = try await bench.leaveUnsettled(stop: 2, evidence: .answer("B"), scope: core)
            bench.server.replies["play/action-receipt"] = .json(
                "{\"code\":500,\"msg\":\"\(message)\",\"errorCode\":\"ANSWER_WRONG\",\"intentTerminal\":true,\"newActionIdRequired\":true}")
            let read = try loadedPlay(await bench.live.l19Play(scope: scope))
            XCTAssertEqual(read.submission, .failed(stationID: 2, message: shown))
            XCTAssertEqual(read.stations.first { $0.id == 2 }?.done, false)
            // Settled: the stop takes a new answer.
            XCTAssertNil(try bench.runtime(core).reviewRefusal(nodeID: 2, evidence: .answer("A")))
        }
    }

    // MARK: Another account

    func testASignOutDuringAReadShowsNothingOfTheRun() async throws {
        let bench = try await playLiveBench()
        XCTAssertEqual(bench.live.l19AccountKey, "7:player")
        let held = expectation(description: "the read is on its way")
        bench.server.onHeld = { held.fulfill() }
        bench.server.holdsRun = true
        let live = bench.live, play = scope
        let reading = Task { await live.l19Play(scope: play) }
        await fulfillment(of: [held], timeout: 2)
        await bench.session.logout()
        bench.server.releaseRun()
        let late = await reading.value
        if case .loaded = late { XCTFail("the run of a signed-out player was shown") }
        XCTAssertFalse(live.l19SignedIn)
        XCTAssertNil(live.l19AccountKey)
        let answer = await live.l19Answer(scope: scope, stationID: 2, answer: "A")
        XCTAssertEqual(answer, .unavailable(.notOpen))
        XCTAssertNil(live.l19StationPage(scope: scope, stationID: 2))
        XCTAssertTrue(live.l19Tools(scope: scope).isEmpty)
        XCTAssertTrue(bench.server.commands.isEmpty)
    }

    func testAnotherMemberNeverSeesTheWaitingAnswerOfTheOneBefore() async throws {
        let bench = try await playLiveBench()
        bench.server.replies["play/action-receipt"] = .json(#"{"code":520,"data":null}"#)
        _ = try await bench.leaveUnsettled(stop: 2, evidence: .answer("A"), scope: core)
        let mine = try loadedPlay(await bench.live.l19Play(scope: scope))
        XCTAssertEqual(mine.submission, .pending(stationID: 2))

        await bench.session.logout()
        bench.server.member = 8
        bench.server.replies["play/nodes"] = .json(PlayLiveRun.nodes(done: [1, 2, 3]))
        try await bench.signIn()
        XCTAssertEqual(bench.live.l19AccountKey, "8:player")
        let theirs = try loadedPlay(await bench.live.l19Play(scope: scope))
        XCTAssertNil(theirs.submission)
        XCTAssertEqual(theirs.doneCount, 3)

        // The first member's answer is still theirs to settle.
        await bench.session.logout()
        bench.server.member = 7
        bench.server.replies["play/nodes"] = .json(PlayLiveRun.nodes())
        try await bench.signIn()
        let back = try loadedPlay(await bench.live.l19Play(scope: scope))
        XCTAssertEqual(back.submission, .pending(stationID: 2))
    }

    // MARK: Leaving

    func testLeavingSaysWhenTheClockCouldNotBeSaved() async throws {
        let bench = try await playLiveBench()
        _ = await bench.live.l19Play(scope: scope)
        let nothingToSave = await bench.live.l19SaveAndExit(scope: scope)
        XCTAssertTrue(nothingToSave)
        let runtime = try bench.runtime(core)
        await runtime.restoreRun()
        runtime.startRun(now: ProcessInfo.processInfo.systemUptime)
        XCTAssertEqual(runtime.clock.phase, .running)
        // The save does not reach this server, so it is not confirmed; the clock stands still all the same.
        let saved = await bench.live.l19SaveAndExit(scope: scope)
        XCTAssertFalse(saved)
        XCTAssertEqual(runtime.clock.phase, .paused)
    }

    // MARK: The rules behind the read

    func testWhatACommandThatNeverLeftSays() {
        XCTAssertEqual(L19GamesLive.unsent(.unknownResult), .unavailable(.network))
        XCTAssertEqual(L19GamesLive.unsent(.malformed), .unavailable(.network))
        XCTAssertEqual(L19GamesLive.unsent(.unauthorized), .unavailable(.signedOut))
        XCTAssertEqual(L19GamesLive.unsent(.invalidAction), .unavailable(.accuracyLow))
        XCTAssertEqual(L19GamesLive.unsent(.rejected(500, " 本站暂停 ")), .unavailable(.server("本站暂停")))
        for error in [PlayExperienceError.disabled, .staleSession, .busy, .unsupported, .persistenceUnavailable, .rejected(500, nil)] {
            XCTAssertEqual(L19GamesLive.unsent(error), .unavailable(.server("")))
        }
    }

    func testAnEarlierArrivalIsNoReceiptForAnAnswer() throws {
        let result = try JSONDecoder().decode(PlayNodesResult.self, from: Data(
            #"{"mode":1,"registered":true,"playable":true,"nodes":[{"nodeId":1,"done":true},{"nodeId":2,"done":false,"arrived":true},{"nodeId":3,"done":false}]}"#.utf8))
        let snapshot = try PlaySnapshot(scope: core, result: result)
        func landed(_ id: Int, _ evidence: PlayCompletionEvidence) -> Bool {
            L19GamesLive.landed(result.nodes.first { $0.id == id }, in: snapshot, evidence: evidence)
        }
        XCTAssertTrue(landed(1, .answer("A")))
        XCTAssertFalse(landed(2, .answer("A")))
        XCTAssertTrue(landed(2, .scan("synthetic")))
        XCTAssertFalse(landed(3, .scan("synthetic")))
        XCTAssertFalse(landed(99, .scan("synthetic")))
    }

    func testWhichStopsOpenTheirOwnPage() throws {
        func own(_ extra: String, mode: Int = 1) throws -> Bool {
            let stop = try node(extra)
            return L19GamesLive.needsStationPage(stop, task: PlayNodeTask.resolve(mode: mode, node: stop), mode: mode)
        }
        XCTAssertFalse(try own(#""validationMethod":0"#))
        XCTAssertFalse(try own(#""validationMethod":1"#))
        XCTAssertFalse(try own(#""validationMethod":4"#))
        XCTAssertTrue(try own(#""validationMethod":2"#), "a photo")
        XCTAssertTrue(try own(#""validationMethod":7,"sensorType":"still""#), "a sensor")
        XCTAssertTrue(try own(#""validationMethod":0"#, mode: 2), "a shop")
        XCTAssertTrue(try own(#""validationMethod":0,"advancedConfigJson":{"qa":{"enabled":true}}"#), "a special game")
        let check = #","advancedConfigJson":{"check":{"enabled":true}}"#
        XCTAssertTrue(try own(#""validationMethod":1"# + check), "a check before the answer")
        XCTAssertFalse(try own(#""validationMethod":0"# + check), "an arrival has no check")
    }

    func testOnlyAnEnabledBranchIsAFork() throws {
        func fork(_ config: String) throws -> Bool { L19GamesLive.hasBranchKit(try node(#""advancedConfigJson":"# + config)) }
        XCTAssertTrue(try fork(#"{"branch":{"enabled":true}}"#))
        XCTAssertTrue(try fork(#""{\"branch\":{\"enabled\":true}}""#), "the server also sends it as a text")
        XCTAssertFalse(try fork(#"{"branch":{"enabled":false}}"#))
        XCTAssertFalse(try fork(#"{"qa":{"enabled":true}}"#))
        XCTAssertFalse(try fork(#""{broken""#))
        XCTAssertFalse(L19GamesLive.hasBranchKit(try node(#""name":"x""#)))
    }

    func testAClosedPlaceSaysWhyAndAnOpenOneNothing() throws {
        XCTAssertEqual(L19GamesLive.closedReason(try node(#""weatherLocked":true,"lockReason":"暴雨""#)), "暴雨")
        XCTAssertEqual(L19GamesLive.closedReason(try node(#""weatherLocked":true"#)), "")
        XCTAssertEqual(L19GamesLive.closedReason(try node(#""openStatus":"已打烊""#)), "已打烊")
        XCTAssertNil(L19GamesLive.closedReason(try node(#""openStatus":"营业中""#)))
        XCTAssertNil(L19GamesLive.closedReason(try node(#""name":"x""#)))
    }

    func testAChapterOpensOnlyWithAReachedStop() throws {
        let result = try JSONDecoder().decode(PlayNodesResult.self, from: Data(#"""
        {"mode":1,"registered":true,"playable":true,
         "nodes":[{"nodeId":1,"done":true,"chapterId":11},{"nodeId":2,"done":false,"chapterId":12},{"nodeId":3,"done":true,"chapterId":13}],
         "chapters":[{"chapterId":11,"name":"One","description":"First text"},{"chapterId":12,"name":"Two","description":"Second text"},
                     {"chapterId":13,"name":"Three","description":"Third text","chapterLocked":true}]}
        """#.utf8))
        let chapters = PlayLiveChapters.read(try PlaySnapshot(scope: core, result: result), runtime: nil)
        XCTAssertEqual(chapters.map(\.number), [1, 2, 3])
        XCTAssertEqual(chapters.map(\.open), [true, false, false])
        XCTAssertTrue(chapters.allSatisfy { $0.story.isEmpty })
        XCTAssertEqual(chapters.map(\.title), ["One", "Two", "Three"])
    }

    private func node(_ facts: String) throws -> PlayNode {
        try JSONDecoder().decode(PlayNode.self, from: Data("{\"nodeId\":5,\"done\":false,\(facts)}".utf8))
    }
}
