import CheinRoute
import L19Games
import SwiftUI
import XCTest
@testable import Questify

/// The App side of the usage seam: page moments map one to one, and play-session reports only what a read confirms.
@MainActor final class CheinUsageLiveTests: XCTestCase {
    private final class Games: L19GamesData {
        var l19SignedIn = true
        var reads: [L19PlayRead] = []
        var refuse = false
        private func next() -> L19PlayRead { reads.count > 1 ? reads.removeFirst() : reads[0] }
        func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> { .loaded(next()) }
        func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome {
            refuse ? .rejected(.tooFar(meters: 40), read: next()) : .confirmed(next())
        }
        func l19Answer(scope: L19PlayScope, stationID: Int, answer: String) async -> L19CommandOutcome { .pending(nil) }
        func l19Scan(scope: L19PlayScope, stationID: Int, code: String) async -> L19CommandOutcome { .confirmed(next()) }
        func l19Scanner(onCode: @escaping (String) -> Void) -> AnyView? { nil }
        func l19StationPage(scope: L19PlayScope, stationID: Int) -> AnyView? { AnyView(EmptyView()) }
        func l19HintPage(scope: L19PlayScope, stationID: Int) -> AnyView? { AnyView(EmptyView()) }
        func l19WalkLines(scope: L19PlayScope) -> AnyView? { AnyView(EmptyView()) }
        func l19ArrivalLine(scope: L19PlayScope, stationID: Int) async -> L19SpokenLine? { L19SpokenLine(speaker: "", text: "a") }
        func l19FinaleLine(scope: L19PlayScope) async -> L19SpokenLine? { L19SpokenLine(speaker: "", text: "f") }
        func l19TeamEntry(scope: L19PlayScope) -> AnyView? { scope == .activity(7) ? AnyView(EmptyView()) : nil }
    }

    /// r17 L15: the shipped play page reaches the 队伍 button through this wrapper; a protocol default must not hide it.
    func testTeamEntryPassesThroughToTheLivePlayPage() {
        let usage = L19GamesUsage(Games(), owner: { 7 }, record: { _ in })
        XCTAssertNotNil(usage.l19TeamEntry(scope: .activity(7)))
        XCTAssertNil(usage.l19TeamEntry(scope: .topic(12)))
    }

    private let scope = L19PlayScope.topic(12)

    private func read(done: Set<Int>, completed: Bool = false) -> L19PlayRead {
        let stations = [1, 2].map {
            L19PlayStation(id: $0, name: "", address: "", story: "", passed: "", done: done.contains($0), locked: false, lockReason: nil)
        }
        return L19PlayRead(scope: scope, title: "", summary: "", mode: .story, availability: completed ? .completed : .active,
                           stations: stations, doneCount: done.count, activityID: nil)
    }

    func testPageMomentsMapOneToOne() {
        var seen: [UsageMoment] = []
        let live = CheinUsageLive { seen.append($0) }
        live.topicOpened(id: 12)
        live.searchSubmitted(results: 3, categoryID: nil)
        live.topicPosterSaved(id: 12, saved: false)
        live.postLinkCopied(id: 4021)
        XCTAssertEqual(seen, [.topicOpened(topicID: 12), .searchSubmitted(resultCount: 3, categoryID: nil),
                              .topicShared(topicID: 12, channel: "album", done: false), .postShared(postID: 4021)])
    }

    func testCityGameCallsMapToMomentsAndUnknownKeysAreDropped() {
        var seen: [UsageMoment] = []
        let live = CheinUsageLive { seen.append($0) }
        live.cityGameStarted(game: "monopoly", resumed: false)
        live.cityGameStarted(game: "orienteering", resumed: true)
        live.cityGameFinished(game: "mist")
        live.cityGameFailed(game: "mist", reason: "crash")
        live.cityGameStarted(game: "play-session", resumed: false)
        live.cityGameFinished(game: "city-fog")
        live.cityGameFailed(game: "monopoly", reason: "other")
        XCTAssertEqual(seen, [.cityGameStarted(.monopoly, resumed: false), .cityGameStarted(.orienteering, resumed: true),
                              .cityGameFinished(.mist), .cityGameFailed(.mist, reason: .crash)])
    }

    /// These have protocol defaults: a missing forward compiles and silently hides the live version.
    func testTheWrapperForwardsMembersThatHaveDefaults() async {
        let usage = L19GamesUsage(Games(), owner: { 7 }, record: { _ in })
        XCTAssertNotNil(usage.l19StationPage(scope: scope, stationID: 1))
        XCTAssertNotNil(usage.l19HintPage(scope: scope, stationID: 1))
        XCTAssertNotNil(usage.l19WalkLines(scope: scope))
        let arrival = await usage.l19ArrivalLine(scope: scope, stationID: 1), finale = await usage.l19FinaleLine(scope: scope)
        XCTAssertEqual(arrival?.text, "a"); XCTAssertEqual(finale?.text, "f")
    }

    func testARouteReportsStartStopsAndFinishOnce() async {
        let games = Games(); var seen: [UsageMoment] = []
        let usage = L19GamesUsage(games, owner: { 7 }, record: { seen.append($0) })
        games.reads = [read(done: [])]
        _ = await usage.l19Play(scope: scope)
        games.reads = [read(done: [1])]
        _ = await usage.l19Arrive(scope: scope, stationID: 1)
        _ = await usage.l19Play(scope: scope) // back and in again
        XCTAssertEqual(seen, [.routeStarted(.topic(12)), .stopReached(.topic(12), stationID: 1)])
        games.reads = [read(done: [1, 2], completed: true)]
        _ = await usage.l19Scan(scope: scope, stationID: 2, code: "synthetic")
        _ = await usage.l19Play(scope: scope)
        XCTAssertEqual(seen.suffix(2), [.stopReached(.topic(12), stationID: 2), .routeFinished(.topic(12))])
        XCTAssertEqual(seen.count, 4)
    }

    func testRefusedUnsettledAndOtherAccountsReportNothing() async {
        let games = Games(); var seen: [UsageMoment] = []; var account: Int? = 7
        let usage = L19GamesUsage(games, owner: { account }, record: { seen.append($0) })
        games.reads = [read(done: [])]; games.refuse = true
        _ = await usage.l19Play(scope: scope)
        _ = await usage.l19Arrive(scope: scope, stationID: 1)
        _ = await usage.l19Answer(scope: scope, stationID: 1, answer: "synthetic")
        XCTAssertEqual(seen, [])
        // Another account on this device starts from its own first read.
        account = 8; games.reads = [read(done: [1])]
        _ = await usage.l19Play(scope: scope)
        account = nil
        _ = await usage.l19Play(scope: scope)
        XCTAssertEqual(seen, [])
        // The unsettled answer counts once its own account's read confirms it.
        account = 7
        _ = await usage.l19Play(scope: scope)
        XCTAssertEqual(seen, [.routeStarted(.topic(12)), .stopReached(.topic(12), stationID: 1)])
    }

    func testAStationPageCountsAfterTheNextRead() async {
        let games = Games(); var seen: [UsageMoment] = []
        let usage = L19GamesUsage(games, owner: { 7 }, record: { seen.append($0) })
        games.reads = [read(done: [])]
        _ = await usage.l19Play(scope: scope)
        XCTAssertNotNil(usage.l19StationPage(scope: scope, stationID: 2))
        games.reads = [read(done: [2])]
        _ = await usage.l19Play(scope: scope)
        XCTAssertEqual(seen, [.routeStarted(.topic(12)), .stopReached(.topic(12), stationID: 2)])
    }

    func testASignedOutSessionHasNoClientAndRecordsNothing() {
        let session = AppCompositionRoot(deployment: .unconfigured).makeSession()
        XCTAssertNil(session.analyticsEventClient)
        session.recordUsage(.roamStarted)
    }

    /// r17 L06: the usage wrapper must not hide the live distance and maps of the page's data source.
    func testTheWrapperPassesDistanceThrough() async {
        final class Near: L19GamesData {
            var l19SignedIn = true
            func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> { .empty }
            func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome { .pending(nil) }
            func l19Answer(scope: L19PlayScope, stationID: Int, answer: String) async -> L19CommandOutcome { .pending(nil) }
            func l19Scan(scope: L19PlayScope, stationID: Int, code: String) async -> L19CommandOutcome { .pending(nil) }
            func l19Scanner(onCode: @escaping (String) -> Void) -> AnyView? { nil }
            func l19Distance(scope: L19PlayScope, stationID: Int) -> AsyncStream<Double> { AsyncStream { $0.yield(42); $0.finish() } }
            func l19Directions(scope: L19PlayScope, stationID: Int) -> AnyView? { AnyView(EmptyView()) }
        }
        let usage = L19GamesUsage(Near(), owner: { 7 }, record: { _ in })
        var meters: [Double] = []
        for await value in usage.l19Distance(scope: scope, stationID: 1) { meters.append(value) }
        XCTAssertEqual(meters, [42])
        XCTAssertNotNil(usage.l19Directions(scope: scope, stationID: 1))
    }
}
