import CheinDesign
import Foundation
import Testing
@testable import L03RoamLive

private func paused(_ issue: L03WalkIssue) -> L03WalkSnapshot { L03WalkSnapshot(phase: .paused, issue: issue) }

/// Location switched off or made approximate during a walk: the walk pauses and the page says why, with the way to Settings.
@Test func aWalkPausedByTheLocationSaysWhy() {
    #expect(L03WalkNoticeRule.shown(paused(.locationOff)) == .locationOff)
    #expect(L03WalkNoticeRule.shown(paused(.locationQuality)) == .locationQuality)
    // Refused at the start: the card itself says it.
    #expect(L03WalkNoticeRule.shown(L03WalkSnapshot(phase: .locationDenied, issue: .locationOff)) == L03WalkIssue.none)
    #expect(L03WalkNoticeRule.shown(L03WalkSnapshot(phase: .locationDenied, issue: .locationQuality)) == L03WalkIssue.none)
}

/// The recorder keeps its last error after the walk goes on: a walk under way shows no old reason.
@Test func aWalkUnderWayShowsNoOldReason() {
    for issue in [L03WalkIssue.offline, .foregroundRequired, .consentRequired, .locationOff, .locationQuality] {
        #expect(L03WalkNoticeRule.shown(L03WalkSnapshot(phase: .active, issue: issue)) == L03WalkIssue.none)
    }
    #expect(L03WalkNoticeRule.shown(L03WalkSnapshot(phase: .recoveryRequired, issue: .offline)) == .offline)
    #expect(L03WalkNoticeRule.shown(paused(.foregroundRequired)) == .foregroundRequired)
    #expect(L03WalkNoticeRule.shown(L03WalkSnapshot(phase: .ready, issue: .consentRequired)) == .consentRequired)
    #expect(L03WalkNoticeRule.shown(paused(.other)) == L03WalkIssue.none)
}

/// Without a connection the walk goes on, and the page says that its tiles wait on this phone.
@Test func aWalkWithoutAConnectionSaysSoAndGoesOn() {
    #expect(L03WalkNoticeRule.shown(L03WalkSnapshot(phase: .active, uploadOffline: true)) == .offline)
    #expect(L03WalkNoticeRule.shown(L03WalkSnapshot(phase: .paused, uploadOffline: true)) == L03WalkIssue.none)
}

/// A walk whose end was confirmed is told apart from a paused one.
@Test func anEndThatDidNotSettleIsMarked() {
    #expect(!L03WalkSnapshot(phase: .paused).endRequested)
    #expect(L03WalkSnapshot(phase: .paused, endRequested: true).endRequested)
}

/// 开始漫游 and 漫游地图: a route read without an answer is a failure with 重试, not an empty list.
@Test func aRouteReadWithoutAnAnswerIsNotAnEmptyList() {
    #expect(L03StartLive.routesFailed(.failed(message: "")))
    #expect(L03StartLive.routesFailed(.loading))
    #expect(!L03StartLive.routesFailed(.empty))
    #expect(!L03StartLive.routesFailed(.loaded([])))
}
