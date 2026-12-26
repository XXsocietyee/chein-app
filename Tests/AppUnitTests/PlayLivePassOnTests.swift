import CheinRoute
import L19Games
import SwiftUI
import XCTest
@testable import Questify

/// The pages resolve `L19GamesUsage`, a wrapper. A member it leaves out answers with the protocol's empty default, so
/// every test here uses an answer that is not the default.
@MainActor final class PlayLivePassOnTests: XCTestCase {
    private final class Answers: L19GamesData {
        var calls: [String] = []
        let read = L19PlayRead(scope: .topic(12), title: "t", summary: "", mode: .story, availability: .active, stations: [], doneCount: 0, activityID: nil)
        var l19SignedIn: Bool { true }
        var l19AccountKey: String? { "7:player" }
        func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> { .loaded(read) }
        func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome { calls.append("arrive \(stationID)"); return .pending(read) }
        func l19Answer(scope: L19PlayScope, stationID: Int, answer: String) async -> L19CommandOutcome { calls.append("answer \(stationID) \(answer)"); return .rejected(.server("no"), read: read) }
        func l19Scan(scope: L19PlayScope, stationID: Int, code: String) async -> L19CommandOutcome { calls.append("scan \(stationID) \(code)"); return .unavailable(.cameraOff) }
        func l19Scanner(onCode: @escaping (String) -> Void) -> AnyView? { onCode("synthetic"); return AnyView(EmptyView()) }
        func l19RetryPending(scope: L19PlayScope) async -> L19CommandOutcome { calls.append("retry"); return .confirmed(read) }
        func l19SaveAndExit(scope: L19PlayScope) async -> Bool { calls.append("save"); return false }
        func l19SkipClosed(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome { calls.append("skip \(stationID)"); return .confirmed(read) }
        func l19StoryFork(scope: L19PlayScope, stationID: Int) async -> CheinLoad<L19StoryForkRead> {
            .loaded(L19StoryForkRead(stationID: stationID, title: "fork", body: "", options: []))
        }
        func l19ChooseFork(scope: L19PlayScope, stationID: Int, optionID: String) async -> L19StoryForkOutcome { calls.append("choose \(stationID) \(optionID)"); return .moved }
        func l19RetryFork(scope: L19PlayScope, stationID: Int) async -> L19StoryForkOutcome { calls.append("retryFork \(stationID)"); return .conflict }
    }

    private let scope = L19PlayScope.topic(12)

    func testEveryAnswerOfTheRunReachesThePageUnchanged() async {
        let data = Answers(), usage = L19GamesUsage(data, owner: { 7 }, record: { _ in })
        XCTAssertTrue(usage.l19SignedIn)
        XCTAssertEqual(usage.l19AccountKey, "7:player")
        let arrive = await usage.l19Arrive(scope: scope, stationID: 1)
        XCTAssertEqual(arrive, .pending(data.read))
        let answer = await usage.l19Answer(scope: scope, stationID: 2, answer: "A")
        XCTAssertEqual(answer, .rejected(.server("no"), read: data.read))
        let scan = await usage.l19Scan(scope: scope, stationID: 3, code: "c")
        XCTAssertEqual(scan, .unavailable(.cameraOff))
        let retry = await usage.l19RetryPending(scope: scope)
        XCTAssertEqual(retry, .confirmed(data.read))
        let saved = await usage.l19SaveAndExit(scope: scope)
        XCTAssertFalse(saved)
        let skipped = await usage.l19SkipClosed(scope: scope, stationID: 4)
        XCTAssertEqual(skipped, .confirmed(data.read))
        guard case .loaded(let fork) = await usage.l19StoryFork(scope: scope, stationID: 5) else { return XCTFail("the fork was hidden") }
        XCTAssertEqual(fork.stationID, 5)
        let chosen = await usage.l19ChooseFork(scope: scope, stationID: 5, optionID: "left")
        XCTAssertEqual(chosen, .moved)
        let again = await usage.l19RetryFork(scope: scope, stationID: 5)
        XCTAssertEqual(again, .conflict)
        var code = ""
        XCTAssertNotNil(usage.l19Scanner { code = $0 })
        XCTAssertEqual(code, "synthetic")
        XCTAssertEqual(data.calls, ["arrive 1", "answer 2 A", "scan 3 c", "retry", "save", "skip 4", "choose 5 left", "retryFork 5"])
    }

    /// These members are answered by the live data itself (`PlayLiveFinish.live`, `PlayLiveStopHelp.current`), as
    /// `L19GamesLiveRegistration` sets it.
    func testTheEndAndTheHelpOfTheLiveRunReachThePage() async throws {
        let bench = try await playLiveBench(nodes: PlayLiveRun.nodes(done: PlayLiveRun.everyStop))
        let before = PlayLiveFinish.live
        defer { PlayLiveFinish.live = before }
        PlayLiveFinish.live = bench.live
        let usage = L19GamesUsage(bench.live, owner: { 7 }, record: { _ in }), activity = L19PlayScope.activity(41)
        _ = await usage.l19Play(scope: activity)
        bench.server.replies["play/ending"] = .offline
        guard case .failed = await usage.l19FinishEnding(scope: activity) else { return XCTFail("a failed ending read was hidden") }
        bench.server.replies["play/ending"] = .json(#"{"code":200,"data":{"opener":"Synthetic opener","fragments":[]}}"#)
        guard case .loaded(let ending) = await usage.l19FinishEnding(scope: activity) else { return XCTFail("the letter was hidden") }
        XCTAssertTrue(ending.letter)
        XCTAssertNotNil(usage.l19FinishPage(scope: activity, part: .letter, toSquare: {}))
        XCTAssertNotNil(usage.l19ReportIssue(scope: activity, stationID: 1, close: {}))
        XCTAssertNotNil(usage.l19StopHelp(scope: activity, stationID: 1, changed: {}, close: {}))
        XCTAssertNotNil(usage.l19RunHost(scope: activity))
        XCTAssertNotNil(usage.l19StationPage(scope: activity, stationID: 1))
    }
}
