import CheinDesign
import CheinRoute
import Foundation
import SwiftUI
import Testing
@testable import L19Games

// r17 lane C: heads-up layer, festival line, clocks, 遇到问题, offline copy, routes without on-site codes.

@Suite struct L19HeadsUpTests {
    @Test func walkingReminderShowsOncePerPhoneAndOnlyWhileWalking() {
        var layer = L19HeadsUp(reminderShown: false)
        // tap() is mutating, which #expect cannot call: take each result first, in the same order.
        let still = layer.tap()
        #expect(!still)
        layer.observe(0.5)
        let slow = layer.tap()
        #expect(!slow)
        layer.observe(0.8)
        let walking = layer.tap()
        #expect(walking)
        let again = layer.tap()
        #expect(!again)
        var remembered = L19HeadsUp(reminderShown: true)
        remembered.observe(1.4)
        let shownBefore = remembered.tap()
        #expect(!shownBefore)
    }

    @Test func twoFastSamplesInARowPauseAndAsk() {
        var layer = L19HeadsUp(reminderShown: true)
        layer.observe(7)
        layer.observe(6.94)
        layer.observe(7.5)
        #expect(!layer.paused, "exactly 25 km/h is not faster, and it breaks the row")
        layer.observe(8)
        #expect(layer.paused)
        #expect(layer.asking)
    }

    @Test func aPassengerGoesOnForTheRunAndANoWaitsUntilSlow() {
        var passenger = L19HeadsUp(reminderShown: true)
        passenger.observe(10); passenger.observe(10)
        passenger.answer(passenger: true)
        passenger.observe(12); passenger.observe(12)
        #expect(!passenger.paused)
        passenger.newRun()
        passenger.observe(12); passenger.observe(12)
        #expect(passenger.asking, "a new run asks again")

        var other = L19HeadsUp(reminderShown: true)
        other.observe(10); other.observe(10)
        other.answer(passenger: false)
        #expect(other.paused)
        #expect(!other.asking)
        other.observe(9)
        #expect(!other.asking, "asked once")
        other.observe(5)
        #expect(!other.paused)
    }

    @Test func unknownSpeedChangesNothing() {
        var layer = L19HeadsUp(reminderShown: true)
        layer.observe(10)
        layer.observe(-1)
        layer.observe(.nan)
        #expect(layer.fastSamples == 1)
        layer.observe(10)
        #expect(layer.paused)
        layer.lostLocation()
        #expect(!layer.paused)
    }
}

@Suite struct L19RunLayerRulesTests {
    @Test func festivalLinesFollowTheServerCount() {
        let festival = L19Festival(enter: ["in"], checkin: ["a", "b"], finish: ["end"])
        #expect(festival.line(before: nil, done: 3, completed: false) == "in")
        #expect(festival.line(before: 0, done: 1, completed: false) == "a")
        #expect(festival.line(before: 1, done: 2, completed: false) == "b")
        #expect(festival.line(before: 2, done: 3, completed: false) == "a")
        #expect(festival.line(before: 3, done: 3, completed: false) == nil)
        #expect(festival.line(before: 3, done: 4, completed: true) == "end")
        #expect(L19Festival(enter: [], checkin: [], finish: []).line(before: 0, done: 1, completed: false) == nil)
    }

    @Test func atMostThreeClocksAndNoEmptyOnes() {
        let clocks = (0...4).map { L19PlayClock(id: "\($0)", label: "c", value: 9, segments: $0) }
        #expect(L19PlayClock.shown(clocks).map(\.id) == ["1", "2", "3"])
        #expect(clocks[4].fraction == 1)
        #expect(clocks[0].fraction == 0)
    }

    @Test func aRouteWithoutCodesIsNeverSentToScan() {
        for refusal in [L19Refusal.accuracyLow, .locationOff] {
            let words = L19LiveCopy.refusal(refusal, fallback: L19LiveCopy.rejected, codes: false)
            #expect(!words.zh.contains("码"))
            #expect(!words.en.lowercased().contains("code"))
            #expect(L19LiveCopy.refusal(refusal, fallback: L19LiveCopy.rejected).zh.contains("码"))
        }
    }

    @Test func distanceLeftIsRoundedAndSaysAbout() {
        #expect(L19RunCopy.left(2_640, .zh) == "剩余约 2.6 公里")
        #expect(L19RunCopy.left(344, .en) == "About 340 m left")
    }

    @Test func theFiveChoicesKeepTheServerCodes() {
        #expect(L19IssueChoice.allCases.map(\.rawValue) == ["STUCK", "NOT_FOUND", "ALT_MATERIAL", "LOGIC_ERROR", "OTHER"])
    }
}

@MainActor private final class LayerPlay: L19GamesData {
    var next: L19PlayRead
    var extras: L19PlayExtras?
    var arrives = 0, reports: [(Int?, L19IssueChoice)] = [], notes: [L19PlayNote] = []
    var outcome: L19IssueOutcome = .received

    init(_ next: L19PlayRead) { self.next = next }

    var l19SignedIn: Bool { true }
    func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> { .loaded(next) }
    func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome { arrives += 1; return .pending(nil) }
    func l19Answer(scope: L19PlayScope, stationID: Int, answer: String) async -> L19CommandOutcome { .pending(nil) }
    func l19Scan(scope: L19PlayScope, stationID: Int, code: String) async -> L19CommandOutcome { .pending(nil) }
    func l19Scanner(onCode: @escaping (String) -> Void) -> AnyView? { nil }
    func l19Extras(scope: L19PlayScope) async -> L19PlayExtras? { extras }
    func l19CanReportIssue(scope: L19PlayScope) -> Bool { true }
    func l19ReportIssue(scope: L19PlayScope, stationID: Int?, choice: L19IssueChoice) async -> L19IssueOutcome {
        reports.append((stationID, choice)); return outcome
    }
    func l19Note(_ note: L19PlayNote, scope: L19PlayScope) { notes.append(note) }
}

private let layerScope = L19PlayScope.activity(7)

private func layerRead(done: Int, of total: Int = 3, offline: Bool = false, completed: Bool = false) -> L19PlayRead {
    let stations = (1...total).map { id in
        L19PlayStation(id: id, name: "s\(id)", address: "", story: "", passed: "", done: id <= done, locked: false, lockReason: nil, task: .arrive)
    }
    return L19PlayRead(scope: layerScope, title: "t", summary: "", mode: .story, availability: completed ? .completed : .active, stations: stations,
                       doneCount: done, activityID: 7, canSubmit: !offline, offline: offline)
}

// `CheinData` is process-wide, so these join the serialized suite that owns it.
extension L19ResilienceTests {
    private func layerSession(_ play: LayerPlay) async -> L19Session {
        CheinData.reset()
        CheinData.register(L19GamesData.self, play)
        let model = L19Session(pageID: "play-session", state: "normal", params: ["activityId": "7"])
        await model.loadLivePlay()
        return model
    }

    @Test func festivalSpeaksOnEntryOnALandedStopAndOnceAtTheEnd() async {
        let play = LayerPlay(layerRead(done: 0))
        play.extras = L19PlayExtras(festival: L19Festival(enter: ["in"], checkin: ["a"], finish: ["end"]))
        let model = await layerSession(play)
        await model.loadExtras()
        #expect(model.festivalLine == "in")
        model.festivalLine = nil
        await model.loadLivePlay()
        #expect(model.festivalLine == nil, "the same progress says nothing again")
        play.next = layerRead(done: 1)
        await model.loadLivePlay()
        #expect(model.festivalLine == "a")
        play.next = layerRead(done: 3, completed: true)
        await model.loadLivePlay()
        #expect(model.festivalLine == "end")
        model.festivalLine = nil
        await model.loadLivePlay()
        #expect(model.festivalLine == nil)
        CheinData.reset()
    }

    @Test func aFastMovingPhoneCannotArriveUntilItIsAPassenger() async {
        let play = LayerPlay(layerRead(done: 0))
        let model = await layerSession(play)
        model.speedAt = Date()
        model.headsUp.observe(12); model.headsUp.observe(12)
        model.openLiveStop(1)
        #expect(model.liveStop == nil)
        await model.liveArrive(1)
        #expect(play.arrives == 0)
        model.answerPassenger(true)
        await model.liveArrive(1)
        #expect(play.arrives == 1)
        CheinData.reset()
    }

    @Test func anOldSpeedDoesNotHoldTheRun() async {
        let model = await layerSession(LayerPlay(layerRead(done: 0)))
        model.headsUp.observe(12); model.headsUp.observe(12)
        model.speedAt = Date(timeIntervalSinceNow: -90)
        #expect(!model.arrivalPaused())
        #expect(!model.headsUp.paused)
        CheinData.reset()
    }

    @Test func aReportNamesTheStopThePlayerIsAt() async {
        let play = LayerPlay(layerRead(done: 1))
        let model = await layerSession(play)
        #expect(model.canReportIssue)
        await model.reportIssue(.notFound)
        #expect(play.reports.map(\.0) == [2])
        #expect(model.outcome == L19RunCopy.issueSent)
        play.outcome = .unconfirmed
        await model.reportIssue(.notFound)
        #expect(model.outcome == L19RunCopy.issueUnconfirmed)
        #expect(!model.issueSending)
        CheinData.reset()
    }

    @Test func theOfflineCopyIsReadOnly() async {
        let model = await layerSession(LayerPlay(layerRead(done: 1, offline: true)))
        #expect(model.liveRun)
        #expect(model.livePlay?.canSubmit == false)
        #expect(!model.canReportIssue)
        CheinData.reset()
    }

    @Test func leavingAndHidingAreNotedForARunningPlayOnly() async {
        let play = LayerPlay(layerRead(done: 1))
        let model = await layerSession(play)
        model.didEnterBackground(at: Date(timeIntervalSinceNow: 5))
        #expect(play.notes.count == 1)
        if case .hidden(let milliseconds)? = play.notes.first { #expect(milliseconds >= 4_000) } else { Issue.record("no hidden note") }
        await model.saveAndExit()
        #expect(play.notes.last == .left)
        play.notes = []
        play.next = layerRead(done: 3, completed: true)
        let finished = await layerSession(play)
        finished.didEnterBackground()
        #expect(play.notes.isEmpty)
        CheinData.reset()
    }
}
