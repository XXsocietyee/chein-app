import Foundation
import Testing
@testable import L19Games

/// QA-097: a live run that is started and not finished asks 离开这一局？ before the run page closes.
@Suite struct L19LiveLeaveTests {
    private func station(_ id: Int, done: Bool) -> L19PlayStation {
        L19PlayStation(id: id, name: "", address: "", story: "", passed: "", done: done, locked: false, lockReason: nil)
    }
    private func read(_ availability: L19PlayAvailability, done: Int, of count: Int) -> L19PlayRead {
        let stations = (0..<count).map { station($0 + 1, done: $0 < done) }
        return L19PlayRead(scope: .topic(1), title: "", summary: "", mode: .story, availability: availability,
                           stations: stations, doneCount: done, activityID: nil)
    }

    @Test func activeUnfinishedRunAsks() {
        #expect(read(.active, done: 0, of: 3).asksBeforeLeaving)
        #expect(read(.active, done: 2, of: 3).asksBeforeLeaving)
    }

    @Test func finishedOrNotRunningLeavesWithoutAsking() {
        #expect(!read(.active, done: 3, of: 3).asksBeforeLeaving)
        #expect(!read(.completed, done: 3, of: 3).asksBeforeLeaving)
        #expect(!read(.unavailable, done: 0, of: 3).asksBeforeLeaving)
        #expect(!read(.registrationRequired, done: 0, of: 3).asksBeforeLeaving)
        #expect(!read(.empty, done: 0, of: 0).asksBeforeLeaving)
    }

    /// The empty / unknown mask is no dead end: 重新加载 wherever a read can run, else only 返回.
    @Test func emptyPlayMaskOffersReloadOnlyWhereAReadCanRun() {
        #expect(L19LivePlayGate.reloads(registered: true, params: ["activityId": "41"]))
        #expect(L19LivePlayGate.reloads(registered: true, params: ["topicId": "7"]))
        #expect(!L19LivePlayGate.reloads(registered: false, params: ["activityId": "41"]))
        #expect(!L19LivePlayGate.reloads(registered: true, params: [:]))
    }
}
