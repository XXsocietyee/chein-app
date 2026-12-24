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
    /// Called inside the read, before it answers: what the page looks like while the read runs.
    var during: (() -> Void)?

    init(_ next: CheinLoad<L19PlayRead>) { self.next = next }

    var l19SignedIn: Bool { true }
    var l19AccountKey: String? { "account-a" }
    func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> { reads += 1; during?(); return next }
    func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Answer(scope: L19PlayScope, stationID: Int, answer: String) async -> L19CommandOutcome { .unavailable(.notOpen) }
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

    @Test func withoutTheRunOnScreenARefreshReadsAsBefore() async {
        let fake = RefreshFake(.failed(message: "offline"))
        let model = refreshSession(fake)
        await model.loadLivePlay(keepsPage: true)
        #expect(model.state == "error")
        #expect(model.livePlayGated)
    }
}
