import Foundation
import SwiftUI
import Testing
import CheinRoute
import CheinDesign
@testable import L19Games

// games-native-1224 fault 1: pull to refresh, a closed station sheet and 刷新 keep the run page while they read.

@MainActor
private final class RefreshFake: L19GamesData {
    var next: CheinLoad<L19PlayRead>
    var reads = 0
    var account: String? = "account-a"
    var signedIn = true
    var answerOutcome: L19CommandOutcome = .unavailable(.notOpen)
    /// Called inside the read, before it answers: what the page looks like, or what lands, while the read runs.
    var during: (() async -> Void)?

    init(_ next: CheinLoad<L19PlayRead>) { self.next = next }

    var l19SignedIn: Bool { signedIn }
    /// As in the app: signed out, there is no account key.
    var l19AccountKey: String? { signedIn ? account : nil }
    func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> {
        reads += 1
        let pending = during
        during = nil
        await pending?()
        return next
    }
    func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Answer(scope: L19PlayScope, stationID: Int, answer: String) async -> L19CommandOutcome { answerOutcome }
    func l19Scan(scope: L19PlayScope, stationID: Int, code: String) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Scanner(onCode: @escaping (String) -> Void) -> AnyView? { nil }
}

private let refreshScope = L19PlayScope.activity(7)

private func refreshRead(_ availability: L19PlayAvailability = .active, done: Bool = false) -> L19PlayRead {
    let stop = L19PlayStation(id: 1, name: "stop 1", address: "", story: "", passed: "", done: done, locked: false, lockReason: nil,
                              task: .answer, question: "q")
    return L19PlayRead(scope: refreshScope, title: "t", summary: "", mode: .story, availability: availability, stations: [stop],
                       doneCount: done ? 1 : 0, activityID: 7, canSubmit: true, contentVersion: "v1")
}

@MainActor
private func refreshSession(_ fake: RefreshFake) -> L19Session {
    CheinData.reset()
    CheinData.register(L19GamesData.self, fake)
    return L19Session(pageID: "play-session", state: "normal", params: ["activityId": "7"])
}

@Suite(.serialized) @MainActor
struct L19LiveRefreshTests {
    @Test func firstLoadStillShowsTheLoadingState() async {
        let fake = RefreshFake(.loaded(refreshRead()))
        let model = refreshSession(fake)
        var seen: (String, Bool)?
        fake.during = { [weak model] in if let model { seen = (model.state, model.livePlayGated) } }
        // (The fake runs `during` once per set.)
        await model.loadLivePlay()
        #expect(seen?.0 == "loading")
        #expect(seen?.1 == true)
        #expect(model.liveRun)
    }

    @Test func aRefreshKeepsThePageWhileItReads() async {
        let fake = RefreshFake(.loaded(refreshRead()))
        let model = refreshSession(fake)
        await model.loadLivePlay()
        #expect(model.liveRun)
        var seen: (String, Bool, Bool)?
        fake.during = { [weak model] in if let model { seen = (model.state, model.livePlayGated, model.liveRun) } }
        await model.loadLivePlay(keepsPage: true)
        #expect(fake.reads == 2)
        #expect(seen?.0 == "normal")
        #expect(seen?.1 == false)
        #expect(seen?.2 == true)
        #expect(model.liveRun)
    }

    @Test func aFailedRefreshKeepsThePageAndSaysNetworkError() async {
        let fake = RefreshFake(.loaded(refreshRead()))
        let model = refreshSession(fake)
        await model.loadLivePlay()
        let shown = model.livePlay
        let ticks = model.outcomeTick
        fake.next = .failed(message: "offline")
        await model.loadLivePlay(keepsPage: true)
        #expect(model.state == "normal")
        #expect(!model.livePlayGated)
        #expect(model.liveRun)
        #expect(model.livePlay == shown)
        #expect(model.outcome == L19Copy.networkBlip)
        #expect(model.outcome?.zh == "网络异常，请稍后重试")
        #expect(model.outcomeTick == ticks + 1)
        #expect(model.haptic == .warning)
    }

    @Test func aRefreshThatBringsAFinishedRunGoesToTheFinishPage() async {
        let fake = RefreshFake(.loaded(refreshRead()))
        let model = refreshSession(fake)
        await model.loadLivePlay()
        fake.next = .loaded(refreshRead(.completed, done: true))
        await model.loadLivePlay(keepsPage: true)
        #expect(model.state == "success")
        #expect(model.livePlayGated)
        #expect(!model.liveRun)
    }

    @Test func aReceiptThatLandsDuringTheReadStays() async {
        let fake = RefreshFake(.loaded(refreshRead()))
        let model = refreshSession(fake)
        await model.loadLivePlay()
        let newer = refreshRead(done: true)
        fake.answerOutcome = .confirmed(newer)
        // The refresh answers with the older read, after the receipt was accepted.
        fake.next = .loaded(refreshRead())
        fake.during = { [weak model] in await model?.liveAnswer(1, answer: "x") }
        let ticks = model.outcomeTick
        await model.loadLivePlay(keepsPage: true)
        #expect(model.livePlay == newer)
        #expect(model.liveStation(1)?.done == true)
        #expect(model.outcomeTick == ticks + 1, "only the receipt's message; the dropped read says nothing")
        #expect(model.outcome == L19LiveCopy.confirmedDone)
    }

    @Test func anAccountSwitchDuringTheReadStaysOnItsScreen() async {
        let fake = RefreshFake(.loaded(refreshRead()))
        let model = refreshSession(fake)
        await model.loadLivePlay()
        fake.next = .loaded(refreshRead(done: true))
        fake.during = { [weak model, weak fake] in
            fake?.account = "account-b"
            await model?.liveAnswer(1, answer: "x")
        }
        await model.loadLivePlay(keepsPage: true)
        #expect(model.state == L19Recovery.account.rawValue)
        #expect(model.livePlayGated)
        #expect(model.livePlay == nil, "the other account's read is never shown")
    }

    @Test func anExpiredSignInSaysSignedOutNotLinkExpired() async {
        let fake = RefreshFake(.loaded(refreshRead()))
        let model = refreshSession(fake)
        await model.loadLivePlay()
        // In place: `.unauthorized` reads empty and the app signs the player out meanwhile.
        fake.next = .empty
        fake.during = { [weak fake] in fake?.signedIn = false }
        await model.loadLivePlay(keepsPage: true)
        #expect(model.state == "signed-out")
        #expect(model.signInExpired)
        #expect(model.livePlayGated)
        #expect(model.livePlay == nil)
        // First load: the same.
        let other = RefreshFake(.empty)
        let first = refreshSession(other)
        other.during = { [weak other] in other?.signedIn = false }
        await first.loadLivePlay()
        #expect(first.state == "signed-out")
        #expect(first.signInExpired)
        // Still signed in: the link is incomplete, as before.
        let signedIn = RefreshFake(.empty)
        let third = refreshSession(signedIn)
        await third.loadLivePlay()
        #expect(third.state == "missing-param")
    }

    @Test func aGuestIsAskedToSignInNotToldThatTheSignInExpired() async {
        // QA-434: a play link opened by somebody who never signed in.
        let fake = RefreshFake(.loaded(refreshRead()))
        fake.signedIn = false
        let model = refreshSession(fake)
        await model.loadLivePlay()
        #expect(model.state == "signed-out")
        #expect(!model.signInExpired)
        #expect(fake.reads == 0, "nothing is read for a guest")
        // The guest signs in and the sign-in is gone later: now it has expired.
        fake.signedIn = true
        await model.loadLivePlay()
        #expect(model.state == "normal")
        fake.signedIn = false
        await model.loadLivePlay()
        #expect(model.state == "signed-out")
        #expect(model.signInExpired)
    }

    @Test func theLastGoodReadWithoutANetworkSaysSo() async {
        // First load: accepted as today, with the message.
        let fake = RefreshFake(.loaded(refreshRead().markingLastGood(true)))
        let model = refreshSession(fake)
        await model.loadLivePlay()
        #expect(model.liveRun)
        #expect(model.outcome == L19Copy.networkBlip)
        // In place: what is shown stays, with the message.
        fake.next = .loaded(refreshRead().markingLastGood(false))
        await model.loadLivePlay(keepsPage: true)
        let shown = model.livePlay
        model.outcome = nil
        let ticks = model.outcomeTick
        fake.next = .loaded(refreshRead(done: true).markingLastGood(true))
        await model.loadLivePlay(keepsPage: true)
        #expect(model.livePlay == shown)
        #expect(model.liveStation(1)?.done == false)
        #expect(model.outcome == L19Copy.networkBlip)
        #expect(model.outcomeTick == ticks + 1)
        #expect(model.haptic == .warning)
    }

    @Test func withoutTheRunOnScreenARefreshReadsAsBefore() async {
        let fake = RefreshFake(.failed(message: "offline"))
        let model = refreshSession(fake)
        await model.loadLivePlay(keepsPage: true)
        #expect(model.state == "error")
        #expect(model.livePlayGated)
    }
}
