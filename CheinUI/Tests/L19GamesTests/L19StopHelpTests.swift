import SwiftUI
import Testing
import CheinDesign
import CheinRoute
@testable import L19Games

// games-1226 S: hints, report and a refused arrival on the plain stop sheet.

/// Only what the protocol requires, so every new requirement answers with its default.
@MainActor
private final class PlainFake: L19GamesData {
    var l19SignedIn: Bool { true }
    func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> { .empty }
    func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Answer(scope: L19PlayScope, stationID: Int, answer: String) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Scan(scope: L19PlayScope, stationID: Int, code: String) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Scanner(onCode: @escaping (String) -> Void) -> AnyView? { nil }
}

@Suite @MainActor
struct L19StopHelpTests {
    @Test func withoutAnAppNothingIsOffered() async {
        let data: L19GamesData = PlainFake()
        let scope = L19PlayScope.activity(7)
        let ways = L19RefusedArrivalWays(arriveAgain: nil, scan: nil, refresh: {}, openStation: { _ in })
        let offered = await data.l19OffersHelp(scope: scope, stationID: 1)
        #expect(!offered)
        #expect(data.l19StopHelp(scope: scope, stationID: 1, changed: {}, close: {}) == nil)
        #expect(data.l19RefusedArrival(scope: scope, stationID: 1, ways: ways) == nil)
        #expect(data.l19ReportIssue(scope: scope, stationID: 1, close: {}) == nil)
    }

    @Test func aRefusalWithoutAWayOnGetsTheNextStep() {
        let bare = [L19Refusal.tooFar(meters: 120), .tooFar(meters: nil), .server(""), .notOpen]
        for refusal in bare {
            let text = L19LiveCopy.refusal(refusal, fallback: L19LiveCopy.rejected)
            #expect(L19LiveStopSheet.needsNextStep(L19LiveNotice(text: text, failed: true)))
        }
    }

    @Test func linesThatAlreadySayWhatToDoGetNone() {
        let complete = [L19Refusal.accuracyLow, .locationOff, .scanRequired, .network]
        for refusal in complete {
            let text = L19LiveCopy.refusal(refusal, fallback: L19LiveCopy.rejected)
            #expect(!L19LiveStopSheet.needsNextStep(L19LiveNotice(text: text, failed: true)))
        }
        #expect(!L19LiveStopSheet.needsNextStep(L19LiveNotice(text: L19LiveCopy.pending, failed: true)))
        #expect(!L19LiveStopSheet.needsNextStep(L19LiveNotice(text: L19LiveCopy.confirmedArrived, failed: false)))
    }

    private func station(done: Bool = false, locked: Bool = false, arrived: Bool = false, closed: Bool = false,
                         task: L19StationTask = .answer, kit: Bool = false) -> L19PlayStation {
        L19PlayStation(id: 1, name: "", address: "", story: "", passed: "", done: done, locked: locked, lockReason: nil,
                       task: task, arrived: arrived, kit: kit, closed: closed)
    }

    @Test func navigationIsForAStopStillAhead() {
        #expect(station().awaitsWalk)
        #expect(!station(done: true).awaitsWalk)
        #expect(!station(locked: true).awaitsWalk)
        #expect(!station(arrived: true).awaitsWalk)
        #expect(!station(closed: true).awaitsWalk)
    }

    @Test func onlyAnAnswerStopSaysYouCanAnswer() {
        #expect(L19LiveCopy.arrivedLine(station(arrived: true)) == L19LiveCopy.arrived)
        #expect(L19LiveCopy.arrivedLine(station(arrived: true, kit: true)) == L19LiveCopy.reached)
        #expect(L19LiveCopy.arrivedLine(station(arrived: true, task: .scan)) == L19LiveCopy.reached)
    }

    @Test func anEnglishPageShowsOurOwnLine() {
        let own = L19LiveCopy.rejected
        #expect(L19LiveCopy.serverLine("答案不对", own: own, lang: .zh) == "答案不对")
        #expect(L19LiveCopy.serverLine("答案不对", own: own, lang: .en) == own.en)
        #expect(L19LiveCopy.serverLine("", own: own, lang: .zh) == own.zh)
    }
}
