import CheinDesign
import CheinRoute
import Foundation
import SwiftUI
import Testing
@testable import L19Games

// games-1226 T: the end of a play and of a chapter (finished chapters, play again, the next route's page).

@MainActor
private final class EndFake: L19GamesData {
    var next: L19PlayRead
    var outcome: L19ReplayOutcome = .failed
    var replays = 0
    /// What the server reads once a replay started.
    var afterReplay: L19PlayRead?

    init(_ next: L19PlayRead) { self.next = next }

    var l19SignedIn: Bool { true }
    var l19AccountKey: String? { "account-a" }
    func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> { .loaded(next) }
    func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Answer(scope: L19PlayScope, stationID: Int, answer: String) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Scan(scope: L19PlayScope, stationID: Int, code: String) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Scanner(onCode: @escaping (String) -> Void) -> AnyView? { nil }
    func l19Replay(scope: L19PlayScope) async -> L19ReplayOutcome {
        replays += 1
        if outcome == .started, let afterReplay { next = afterReplay }
        return outcome
    }
}

private func endStation(_ id: Int, chapter: Int, done: Bool) -> L19PlayStation {
    L19PlayStation(id: id, name: "stop \(id)", address: "", story: "", passed: "", done: done, locked: false, lockReason: nil, chapterID: chapter)
}

private func endChapter(_ id: Int, open: Bool = true) -> L19PlayChapter {
    L19PlayChapter(id: id, number: id, title: "chapter \(id)", text: "text", pictureURL: nil, narration: nil, open: open)
}

private func endRead(_ availability: L19PlayAvailability, done: Set<Int>, version: String = "v1") -> L19PlayRead {
    let stations = [endStation(1, chapter: 1, done: done.contains(1)), endStation(2, chapter: 2, done: done.contains(2))]
    return L19PlayRead(scope: .topic(7), title: "t", summary: "", mode: .story, availability: availability, stations: stations,
                       doneCount: done.count, activityID: nil, canSubmit: true, contentVersion: version,
                       chapters: [endChapter(1), endChapter(2), endChapter(3)])
}

@MainActor
private func endSession(_ fake: EndFake) -> L19Session {
    CheinData.reset()
    CheinData.register(L19GamesData.self, fake)
    return L19Session(pageID: "play-session", state: "normal", params: ["topicId": "7"])
}

@Suite(.serialized) @MainActor
struct L19FinishEndTests {
    @Test func aChapterIsFinishedWithItsStops() {
        let read = endRead(.active, done: [1])
        #expect(read.finished(endChapter(1)))
        #expect(!read.finished(endChapter(2)))
        #expect(!read.finished(endChapter(1, open: false)))
        #expect(read.lastFinishedChapter?.id == 1)
    }

    @Test func aChapterWithoutStopsIsFinishedWithTheRun() {
        #expect(!endRead(.active, done: [1, 2]).finished(endChapter(3)))
        #expect(endRead(.completed, done: [1, 2]).finished(endChapter(3)))
        #expect(endRead(.active, done: []).lastFinishedChapter == nil)
    }

    @Test func playAgainShowsTheNewRun() async {
        let fake = EndFake(endRead(.completed, done: [1, 2]))
        fake.outcome = .started
        fake.afterReplay = endRead(.active, done: [], version: "v2")
        let model = endSession(fake)
        await model.loadLivePlay()
        #expect(model.state == "success")
        await model.playAgain()
        #expect(fake.replays == 1)
        #expect(model.liveRun)
        #expect(model.state == "normal")
        #expect(model.replayNote == nil)
        #expect(!model.ledger.has(1))
    }

    @Test func aStartedRunTheReadDoesNotShowYetIsSaid() async {
        let fake = EndFake(endRead(.completed, done: [1, 2]))
        fake.outcome = .started
        let model = endSession(fake)
        await model.loadLivePlay()
        await model.playAgain()
        #expect(model.state == "success")
        #expect(model.replayNote == .started)
    }

    @Test func aFailedOrUnknownReplayKeepsTheFinishedPage() async {
        let fake = EndFake(endRead(.completed, done: [1, 2]))
        let model = endSession(fake)
        await model.loadLivePlay()
        await model.playAgain()
        #expect(model.replayNote == .failed)
        fake.outcome = .unconfirmed
        await model.playAgain()
        #expect(model.replayNote == .unconfirmed)
        #expect(model.state == "success")
        #expect(!model.replayBusy)
    }

    @Test func recapLeavesTheChapterPageFirst() async {
        let fake = EndFake(endRead(.completed, done: [1, 2]))
        let model = endSession(fake)
        await model.loadLivePlay()
        model.openLiveChapter(1)
        #expect(model.liveChapter != nil)
        model.openRecap()
        #expect(model.liveChapter == nil)
        #expect(model.pushes.isEmpty)
        #expect(!model.chapterPageFree)
        model.chapterCoverClosed()
        #expect(model.pushes.last?.pageID == "journey-report")
        #expect(model.pushes.last?.params == ["topicId": "7"])
        #expect(!model.recapWanted)
    }

    @Test func theNextRouteOpensItsOwnPage() {
        #expect(L19FinishRouteCard.page(.topic(9)).id == "topic-detail")
        #expect(L19FinishRouteCard.page(.topic(9)).params == ["id": "9"])
        #expect(L19FinishRouteCard.page(.activity(4)).id == "activity-detail")
        #expect(L19FinishRouteCard.page(.activity(4)).params == ["id": "4"])
    }

    @Test func distanceIsSaidOnlyWhenItIsANumber() {
        #expect(L19FinishCopy.distance(320)?.text(.en) == "320 m from your last stop")
        #expect(L19FinishCopy.distance(1_240)?.text(.zh) == "离最后一站 1.2 公里")
        #expect(L19FinishCopy.distance(-1) == nil)
        #expect(L19FinishCopy.distance(.infinity) == nil)
    }

    @Test func aProviderWithoutTheEndPartsOffersNone() async {
        let fake = EndFake(endRead(.completed, done: [1, 2]))
        #expect(!fake.l19CanPost)
        #expect(await fake.l19ReplayOffer(scope: .topic(7)) == .hidden)
        #expect(fake.l19FinishPage(scope: .topic(7), part: .letter, toSquare: {}) == nil)
    }
}
