import CheinRoute
import L19Games
import XCTest
@testable import Questify

/// The end of a run on the live play page (`PlayLiveFinish`): a read that failed is said and read again, and nothing of a
/// run stays for a player who is gone.
@MainActor final class PlayLiveEndTests: XCTestCase {
    private let scope = L19PlayScope.activity(41)
    private let letter = #"{"code":200,"data":{"opener":"Synthetic opener","fragments":[{"step":1,"name":"Clock tower","nodeId":1,"text":"Synthetic line"}]}}"#

    func testAFailedEndingReadIsAFailureAndTheNextOneShowsTheLetter() async throws {
        let bench = try await playLiveBench(nodes: PlayLiveRun.nodes(done: PlayLiveRun.everyStop))
        let read = try loadedPlay(await bench.live.l19Play(scope: scope))
        XCTAssertEqual(read.availability, .completed)
        bench.server.replies["play/ending"] = .offline
        let first = await bench.live.l19FinishEnding(scope: scope)
        guard case .failed = first else { return XCTFail("a read that failed is not a run without an ending") }
        XCTAssertNil(bench.live.l19FinishPage(scope: scope, part: .letter, toSquare: {}))

        bench.server.replies["play/ending"] = .json(letter)
        let second = await bench.live.l19FinishEnding(scope: scope)
        guard case .loaded(let ending) = second else { return XCTFail("the letter is there now") }
        XCTAssertEqual(ending, L19FinishEnding(letter: true, archive: false, record: false))
        XCTAssertNotNil(bench.live.l19FinishPage(scope: scope, part: .letter, toSquare: {}))

        // A later read that fails keeps the letter that was read.
        bench.server.replies["play/ending"] = .offline
        let third = await bench.live.l19FinishEnding(scope: scope)
        guard case .loaded(let kept) = third else { return XCTFail("the letter was read before") }
        XCTAssertEqual(kept, L19FinishEnding(letter: true, archive: false, record: false))
        XCTAssertTrue(bench.server.commands.isEmpty)
    }

    func testAnEndingWithNothingInItOffersNothing() async throws {
        let bench = try await playLiveBench(nodes: PlayLiveRun.nodes(done: PlayLiveRun.everyStop))
        _ = await bench.live.l19Play(scope: scope)
        bench.server.replies["play/ending"] = .json(#"{"code":200,"data":{"opener":" ","fragments":[]}}"#)
        let ending = await bench.live.l19FinishEnding(scope: scope)
        guard case .empty = ending else { return XCTFail("an empty letter is no letter") }
    }

    func testAnOpenRunHasNoEndAndAsksForNone() async throws {
        let bench = try await playLiveBench()
        _ = await bench.live.l19Play(scope: scope)
        bench.server.replies["play/ending"] = .json(letter)
        let ending = await bench.live.l19FinishEnding(scope: scope)
        guard case .empty = ending else { return XCTFail("the run is still open") }
        let route = await bench.live.l19FinishRoute(scope: scope)
        guard case .empty = route else { return XCTFail("the run is still open") }
        XCTAssertTrue(bench.server.sent("play/ending").isEmpty)
    }

    /// The run in this read has no id, so the server cannot be asked whether it may be played again.
    func testWithoutARunIDNothingIsPlayedAgain() async throws {
        let bench = try await playLiveBench(nodes: PlayLiveRun.nodes(done: PlayLiveRun.everyStop))
        _ = await bench.live.l19Play(scope: scope)
        let offer = await bench.live.l19ReplayOffer(scope: scope)
        XCTAssertEqual(offer, .hidden)
        let outcome = await bench.live.l19Replay(scope: scope)
        XCTAssertEqual(outcome, .failed)
        XCTAssertTrue(bench.server.commands.isEmpty)
    }

    func testTheEndOfTheRunGoesWithTheSignIn() async throws {
        let bench = try await playLiveBench(nodes: PlayLiveRun.nodes(done: PlayLiveRun.everyStop))
        _ = await bench.live.l19Play(scope: scope)
        bench.server.replies["play/ending"] = .json(letter)
        let mine = await bench.live.l19FinishEnding(scope: scope)
        guard case .loaded = mine else { return XCTFail("the letter is there") }

        await bench.session.logout()
        let signedOut = await bench.live.l19FinishEnding(scope: scope)
        guard case .empty = signedOut else { return XCTFail("nobody is signed in") }
        XCTAssertNil(bench.live.l19FinishPage(scope: scope, part: .letter, toSquare: {}))
        XCTAssertFalse(bench.live.l19CanPost)
        let offer = await bench.live.l19ReplayOffer(scope: scope)
        XCTAssertEqual(offer, .hidden)

        // The next member has finished nothing here yet.
        bench.server.member = 8
        bench.server.replies["play/nodes"] = .json(PlayLiveRun.nodes())
        try await bench.signIn()
        _ = await bench.live.l19Play(scope: scope)
        XCTAssertNil(bench.live.l19FinishPage(scope: scope, part: .letter, toSquare: {}))
        let theirs = await bench.live.l19FinishEnding(scope: scope)
        guard case .empty = theirs else { return XCTFail("the letter of the member before") }
    }
}
