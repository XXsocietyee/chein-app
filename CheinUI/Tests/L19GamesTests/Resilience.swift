import Foundation
import SwiftUI
import Testing
import CheinRoute
import CheinDesign
@testable import L19Games

// wave-1224 O5: a game never loses progress or traps the player. One test per scenario row of the PR.

@MainActor
private final class FakePlay: L19GamesData {
    var account: String? = "account-a"
    var read: L19PlayRead
    var reads = 0, arrives = 0, answers = 0, scans = 0, retries = 0, saves = 0, skips = 0
    var arriveOutcome: L19CommandOutcome = .unavailable(.notOpen)
    var answerOutcome: L19CommandOutcome = .pending(nil)
    var retryOutcome: L19CommandOutcome = .pending(nil)
    var saveResult = true

    init(_ read: L19PlayRead) { self.read = read }

    var l19SignedIn: Bool { account != nil }
    var l19AccountKey: String? { account }
    func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> { reads += 1; return .loaded(read) }
    func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome { arrives += 1; return arriveOutcome }
    func l19Answer(scope: L19PlayScope, stationID: Int, answer: String) async -> L19CommandOutcome { answers += 1; return answerOutcome }
    func l19Scan(scope: L19PlayScope, stationID: Int, code: String) async -> L19CommandOutcome { scans += 1; return .pending(nil) }
    func l19Scanner(onCode: @escaping (String) -> Void) -> AnyView? { nil }
    func l19RetryPending(scope: L19PlayScope) async -> L19CommandOutcome { retries += 1; return retryOutcome }
    func l19SaveAndExit(scope: L19PlayScope) async -> Bool { saves += 1; return saveResult }
    func l19SkipClosed(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome { skips += 1; return .pending(nil) }
}

private let scope = L19PlayScope.activity(7)

private func station(_ id: Int = 1, task: L19StationTask = .answer, done: Bool = false, closed: Bool = false, skippable: Bool = false) -> L19PlayStation {
    L19PlayStation(id: id, name: "stop \(id)", address: "", story: "", passed: "", done: done, locked: false, lockReason: nil,
                   task: task, question: "q", closed: closed, closedReason: closed ? "已打烊" : "", skippable: skippable)
}

private func read(_ stations: [L19PlayStation] = [station()], submission: L19Submission? = nil, retry: Bool = false, version: String? = "v1") -> L19PlayRead {
    L19PlayRead(scope: scope, title: "t", summary: "", mode: .story, availability: .active, stations: stations,
                doneCount: stations.filter(\.done).count, activityID: 7, canSubmit: true, submission: submission,
                retryAllowed: retry, contentVersion: version)
}

@MainActor
private func session(_ fake: FakePlay) -> L19Session {
    CheinData.reset()
    CheinData.register(L19GamesData.self, fake)
    return L19Session(pageID: "play-session", state: "normal", params: ["activityId": "7"])
}

@Suite(.serialized) @MainActor
struct L19ResilienceTests {
    // MARK: policy

    @Test func everyReturnReadsFirstAndNeverReplays() {
        for trigger in [L19ResumeTrigger.relaunch, .foreground(seconds: 5), .foreground(seconds: 1800), .reconnected] {
            let plan = L19ResumePolicy.plan(trigger)
            #expect(plan.readFirst)
            #expect(!plan.replay)
        }
        #expect(L19ResumePolicy.plan(.foreground(seconds: 1800)).askToContinue)
        #expect(L19ResumePolicy.plan(.foreground(seconds: 1800)).holdClock)
        #expect(L19ResumePolicy.plan(.foreground(seconds: 1800)).closeStation)
        #expect(!L19ResumePolicy.plan(.foreground(seconds: 5)).closeStation)
        #expect(L19ResumePolicy.plan(.relaunch).closeStation)
    }

    @Test func unknownVersionsOrAccountsNeverBlock() {
        #expect(!L19ResumePolicy.versionChanged(from: nil, to: "v2"))
        #expect(!L19ResumePolicy.versionChanged(from: "v1", to: nil))
        #expect(!L19ResumePolicy.versionChanged(from: "v1", to: "v1"))
        #expect(L19ResumePolicy.versionChanged(from: "v1", to: "v2"))
        #expect(!L19ResumePolicy.accountChanged(from: nil, to: "b"))
        #expect(L19ResumePolicy.accountChanged(from: "a", to: "b"))
        #expect(L19ResumePolicy.accountChanged(from: "a", to: nil))
    }

    @Test func ledgerReportsAStationOnce() {
        var ledger = L19RewardLedger()
        let firstTime = ledger.first(1)
        let secondTime = ledger.first(1)
        ledger.adopt(read([station(2, done: true)]))
        let adopted = ledger.first(2)
        #expect(firstTime)
        #expect(!secondTime)
        #expect(!adopted)
    }

    // MARK: (1) offline / killed / background / account switch

    @Test func relaunchWithPendingAnswerReadsFirstAndDoesNotResend() async {
        let fake = FakePlay(read(submission: .pending(stationID: 1)))
        let model = session(fake)
        await model.resumeLive(.relaunch)
        #expect(fake.reads == 1)
        #expect(model.state == L19Recovery.pending.rawValue)
        #expect(fake.answers == 0 && fake.retries == 0)
    }

    @Test func retrySendsTheSameJournaledCommandOnlyOnTap() async {
        let fake = FakePlay(read(submission: .pending(stationID: 1), retry: true))
        let model = session(fake)
        await model.resumeLive(.relaunch)
        #expect(fake.retries == 0)
        fake.retryOutcome = .confirmed(read([station(done: true)]))
        let ticks = model.outcomeTick
        await model.liveRetryPending()
        #expect(fake.retries == 1)
        #expect(fake.answers == 0, "a retry never mints a new answer")
        #expect(model.outcomeTick == ticks + 1)
    }

    @Test func retryIsRefusedWhenTheRuntimeDidNotVerifyTheReadback() async {
        let fake = FakePlay(read(submission: .pending(stationID: 1), retry: false))
        let model = session(fake)
        await model.resumeLive(.relaunch)
        await model.liveRetryPending()
        #expect(fake.retries == 0)
    }

    @Test func thirtyMinutesAwayHoldsTheClockAndAsks() async {
        let fake = FakePlay(read())
        let model = session(fake)
        await model.resumeLive(.relaunch)
        model.openLiveStop(1)
        let t0 = Date(timeIntervalSince1970: 1_000)
        model.didEnterBackground(at: t0)
        await model.didBecomeActive(at: t0.addingTimeInterval(30 * 60))
        #expect(fake.reads == 2)
        #expect(model.state == L19Recovery.resumed.rawValue)
        #expect(model.clockHeld)
        #expect(model.liveStop == nil, "an on-site action never continues silently")
        #expect(fake.answers == 0 && fake.arrives == 0)
        model.continueRun()
        #expect(model.state == "normal")
        #expect(!model.clockHeld)
    }

    @Test func aShortTripKeepsTheOpenStation() async {
        let fake = FakePlay(read())
        let model = session(fake)
        await model.resumeLive(.relaunch)
        model.openLiveStop(1)
        let t0 = Date(timeIntervalSince1970: 1_000)
        model.didEnterBackground(at: t0)
        await model.didBecomeActive(at: t0.addingTimeInterval(10))
        #expect(model.state == "normal")
        #expect(model.liveStop?.id == 1)
    }

    @Test func accountSwitchDropsTheRunAndSendsNothing() async {
        let fake = FakePlay(read())
        let model = session(fake)
        await model.resumeLive(.relaunch)
        fake.account = "account-b"
        await model.liveAnswer(1, answer: "x")
        #expect(fake.answers == 0)
        #expect(model.state == L19Recovery.account.rawValue)
        #expect(model.livePlay == nil)
    }

    // MARK: (2) no double reward, versions never mixed

    @Test func aReadBackReceiptRewardsOnce() async {
        let fake = FakePlay(read())
        let model = session(fake)
        await model.resumeLive(.relaunch)
        fake.answerOutcome = .confirmed(read([station(done: true)]))
        let ticks = model.outcomeTick
        await model.liveAnswer(1, answer: "x")
        await model.liveAnswer(1, answer: "x")
        fake.read = read([station(done: true)])
        await model.loadLivePlay()
        #expect(model.outcomeTick == ticks + 1)
    }

    @Test func versionChangeMidPlayAsksAndBlocksCommands() async {
        let fake = FakePlay(read(version: "v1"))
        let model = session(fake)
        await model.resumeLive(.relaunch)
        fake.read = read(version: "v2")
        await model.resumeLive(.reconnected)
        #expect(model.state == L19Recovery.version.rawValue)
        await model.liveAnswer(1, answer: "x")
        #expect(fake.answers == 0)
        model.acceptVersion()
        #expect(model.state == "normal")
        #expect(model.liveVersion == "v2")
    }

    // MARK: (3) refused permission, missing model, broken web game

    @Test func refusedLocationOffersTheCodeAndSaveAndExit() async {
        let fake = FakePlay(read([station(task: .arrive)]))
        let model = session(fake)
        await model.resumeLive(.relaunch)
        fake.arriveOutcome = .unavailable(.locationOff)
        await model.liveArrive(1)
        #expect(model.state == L19Recovery.permission.rawValue)
        model.continueRun(reopenStop: true)
        #expect(model.liveStop?.id == 1)
    }

    @Test func modelUnavailableHasAContinuePath() async {
        let fake = FakePlay(read())
        let model = session(fake)
        await model.resumeLive(.relaunch)
        fake.answerOutcome = .unavailable(.modelUnavailable)
        await model.liveAnswer(1, answer: "x")
        #expect(model.state == L19Recovery.model.rawValue)
        await model.saveAndExit()
        #expect(fake.saves == 1)
    }

    @Test func aFailedSaveSaysSoAndNeverTraps() async {
        let fake = FakePlay(read())
        let model = session(fake)
        await model.resumeLive(.relaunch)
        fake.saveResult = false
        await model.saveAndExit()
        #expect(model.outcome == L19RecoveryCopy.saveFailed, "never claims the server has it when the save failed")
        #expect(model.saveFailed)
        await model.saveAndExit()
        #expect(fake.saves == 2)
        #expect(model.outcome == L19RecoveryCopy.leftUnsaved)
        #expect(!model.saveFailed)
        fake.saveResult = true
        await model.saveAndExit()
        #expect(model.outcome == L19RecoveryCopy.saved)
    }

    @Test func aCrashedWebGameIsNeverABlackScreen() throws {
        CheinData.reset()
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources/DebugFixtures/gameplay-fixture-1220.json")
        try L19FixtureWorld.install(json: Data(contentsOf: url))
        defer { L19FixtureWorld.reset() }
        for page in ["monopoly", "city-fog", "orienteering", "play-session"] {
            let model = L19Session(pageID: page, state: "normal")
            model.webGameFailed()
            #expect(model.state == L19Recovery.web.rawValue, "\(page)")
            let tick = model.webReloadTick
            model.reloadGame()
            #expect(model.webReloadTick == tick + 1)
            #expect(model.state == "normal")
        }
    }

    // MARK: (4) closed / unsafe place

    @Test func aClosedStationIsNeverSentAndOffersAWayOut() async {
        let fake = FakePlay(read([station(closed: true, skippable: true), station(2)]))
        let model = session(fake)
        await model.resumeLive(.relaunch)
        await model.liveAnswer(1, answer: "x")
        #expect(fake.answers == 0)
        #expect(model.state == L19Recovery.closed.rawValue)
        #expect(model.closedStationSkippable)
        await model.liveSkipClosed()
        #expect(fake.skips == 1)
    }

    // MARK: r17 #9 answer costs and the hint page

    @Test func theServerCooldownRoundsUpAndEnds() {
        let now = Date(timeIntervalSince1970: 1000)
        #expect(L19AnswerGate.secondsLeft(until: nil, now: now) == 0)
        #expect(L19AnswerGate.secondsLeft(until: now.addingTimeInterval(1.2), now: now) == 2)
        #expect(L19AnswerGate.secondsLeft(until: now.addingTimeInterval(-3), now: now) == 0)
    }

    @Test func aHintPageThatSettledTheStationClosesItOtherwiseItStaysOpen() async {
        let fake = FakePlay(read())
        let model = session(fake)
        await model.resumeLive(.relaunch)
        model.openLiveStop(1)
        await model.hintPageClosed(1)
        #expect(model.liveStop?.id == 1)
        fake.read = read([station(done: true)])
        await model.hintPageClosed(1)
        #expect(model.liveStop == nil)
        #expect(fake.answers == 0)
    }

    @Test func theEndCountdownShowsOnlyInTheLastTwoHours() {
        let now = Date(timeIntervalSince1970: 1000)
        #expect(L19EndCountdown.minutesLeft(until: now.addingTimeInterval(30 * 60 + 1), now: now) == 31)
        #expect(L19EndCountdown.minutesLeft(until: now.addingTimeInterval(3 * 3600), now: now) == nil)
        #expect(L19EndCountdown.minutesLeft(until: now.addingTimeInterval(-1), now: now) == nil)
        #expect(L19EndCountdown.minutesLeft(until: nil, now: now) == nil)
    }

    // MARK: r17-L33 underpass / metro

    @Test func anOfflineRereadKeepsTheRouteReadOnlyAndRetryOnlyReads() async {
        let fake = FakePlay(read([station(1, done: true), station(2)]))
        let model = session(fake)
        await model.loadLivePlay()
        #expect(model.livePlay?.offline == false)
        // The re-read could not reach the server: the provider hands back the last good read.
        fake.read = L19PlayRead(scope: scope, title: "t", summary: "", mode: .story, availability: .active,
                                stations: [station(1, done: true), station(2)], doneCount: 1, activityID: 7,
                                canSubmit: false, contentVersion: "v1", offline: true)
        await model.loadLivePlay()
        #expect(model.liveRun)
        #expect(model.livePlay?.offline == true)
        #expect(model.livePlay?.canSubmit == false)
        #expect(model.livePlay?.stations.count == 2)
        // 重试 reads; it never sends a command.
        fake.read = read([station(1, done: true), station(2)])
        await model.resumeLive(.reconnected)
        #expect(model.livePlay?.offline == false)
        #expect(fake.reads == 3)
        #expect(fake.answers + fake.arrives + fake.scans + fake.retries == 0)
    }

    // MARK: (5) sharing stopped

    @Test func sharingStoppedShowsItsScreen() {
        CheinData.reset()
        let model = L19Session(pageID: "play-session", state: "normal")
        model.sharingStopped()
        #expect(model.state == L19Recovery.sharingOff.rawValue)
    }

    // MARK: CheinHost states

    @Test func everyRecoveryScreenIsAHostState() throws {
        let play = try #require(L19Games.pages.first { $0.id == "play-session" })
        for recovery in L19Recovery.allCases {
            #expect(play.states.contains(recovery.rawValue), "\(recovery.rawValue)")
        }
        for page in ["monopoly", "city-fog", "orienteering"] {
            let spec = try #require(L19Games.pages.first { $0.id == page })
            #expect(spec.states.contains(L19Recovery.web.rawValue), "\(page)")
        }
    }
}

// r17 L06: walking to the start, 「你到了：X」, and turning location on.
@Suite(.serialized) @MainActor
struct L19FirstArrivalTests {
    @MainActor private final class Walk: L19GamesData {
        var read: L19PlayRead
        var meters: [Double] = []
        var asked: [Int] = []
        var arrives = 0
        init(_ read: L19PlayRead) { self.read = read }
        var l19SignedIn: Bool { true }
        func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> { .loaded(read) }
        func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome { arrives += 1; return .unavailable(.locationOff) }
        func l19Answer(scope: L19PlayScope, stationID: Int, answer: String) async -> L19CommandOutcome { .pending(nil) }
        func l19Scan(scope: L19PlayScope, stationID: Int, code: String) async -> L19CommandOutcome { .pending(nil) }
        func l19Scanner(onCode: @escaping (String) -> Void) -> AnyView? { nil }
        func l19Distance(scope: L19PlayScope, stationID: Int) -> AsyncStream<Double> {
            asked.append(stationID)
            let values = meters
            return AsyncStream { continuation in
                values.forEach { continuation.yield($0) }
                continuation.finish()
            }
        }
    }

    private func stop(_ id: Int, name: String, start: Bool = false, located: Bool = true, done: Bool = false) -> L19PlayStation {
        L19PlayStation(id: id, name: name, address: "", story: "", passed: "", done: done, locked: false, lockReason: nil,
                       task: .arrive, start: start, located: located)
    }

    private func open(_ stations: [L19PlayStation], meters: [Double]) async -> (L19Session, Walk) {
        let walk = Walk(read(stations)); walk.meters = meters
        CheinData.reset(); CheinData.register(L19GamesData.self, walk)
        let model = L19Session(pageID: "play-session", state: "normal", params: ["activityId": "7"])
        await model.loadLivePlay()
        return (model, walk)
    }

    @Test func fiftyMetresSaysYouAreHereOnceAndNeverArrives() async {
        let (model, walk) = await open([stop(1, name: "1 · 外滩源", start: true), stop(2, name: "2 · 外白渡桥")], meters: [320, 51, 48, 12, 60, 30])
        await model.watchLiveTarget()
        #expect(walk.asked == [1])
        #expect(model.liveDistance == L19LiveDistance(stationID: 1, meters: 30))
        #expect(model.outcome?.zh == "你到了：外滩源")
        #expect(model.liveCue == 1)
        #expect(walk.arrives == 0)
        let ticks = model.outcomeTick
        await model.watchLiveTarget()
        #expect(model.outcomeTick == ticks, "said once per station")
        CheinData.reset()
    }

    @Test func farAwayIsQuietAndAStopWithoutCoordinatesIsNotWatched() async {
        let (far, _) = await open([stop(1, name: "a", start: true)], meters: [1234])
        await far.watchLiveTarget()
        #expect(far.outcome == nil)
        #expect(far.liveCue == nil)
        let (blind, walk) = await open([stop(1, name: "a", located: false)], meters: [5])
        await blind.watchLiveTarget()
        #expect(walk.asked.isEmpty)
        CheinData.reset()
    }

    @Test func walkingLineUsesTheMiniProgramPace() {
        #expect(L19LiveCopy.walk(320).zh == "约 320 米 · 步行 4 分钟")
        #expect(L19LiveCopy.walk(1234).zh == "约 1.2 公里 · 步行 16 分钟")
        #expect(L19LiveCopy.walk(999).zh == "约 1.0 公里 · 步行 13 分钟")
        #expect(L19LiveCopy.stopName("外滩源") == "外滩源")
    }

    @Test func refusedLocationAtTheStartPutsLocationFirst() async {
        let (model, _) = await open([stop(1, name: "a", start: true)], meters: [])
        await model.liveArrive(1)
        #expect(model.state == L19Recovery.permission.rawValue)
        #expect(model.permissionStopIsStart)
        CheinData.reset()
    }
}
