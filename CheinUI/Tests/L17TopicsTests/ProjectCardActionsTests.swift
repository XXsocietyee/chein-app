import CheinDesign
import CheinRoute
import SwiftUI
import Testing
@testable import L17Topics

/// 我的项目, a live event card in every status, with the writer on and off and 取消活动 closed (1.0): only what reaches
/// the server is offered, and a card with nothing left has no ⋯ button and no long-press menu (`actions` empty).
@MainActor @Suite struct ProjectCardActionsTests {
    private func names(_ state: String, stateText: String = "", writes: Bool, cancel: Bool = false) -> [String] {
        let live = L17LiveProject(id: 411, kind: "activity", title: "外滩夜行 · 周五场", state: state, stateText: stateText,
                                  when: "12月27日 19:30", address: nil, signups: 18, views: 260, invite: false)
        L17LiveCache.projectRefs["live-activity-411"] = ("activity", 411)
        defer { L17LiveCache.projectRefs["live-activity-411"] = nil }
        let project: L17Project = L17Live.project(live)
        let session: Binding<L17Session> = .constant(L17Session(pageState: "normal"))
        return L17ProjOps.actions(for: project, session: session, writes: writes, cancel: cancel)
            .map { $0.id.components(separatedBy: "-").first ?? "" }
    }

    @Test func everyEventStatusWithTheWriterOn() {
        #expect(names("notStarted", writes: true) == ["off"])
        #expect(names("x", stateText: "进行中", writes: true) == ["off"])
        #expect(names("pending", writes: true) == ["audit"])
        #expect(names("draft", writes: true) == ["delete"])
        #expect(names("rejected", writes: true) == ["audit", "delete"])
        #expect(names("offline", writes: true) == ["on", "audit", "delete"])
        #expect(names("x", stateText: "已取消", writes: true) == ["delete"])
        #expect(names("completed", writes: true).isEmpty)
    }

    @Test func everyEventStatusWithTheWriterOff() {
        // No writer (signed out, or not installed): only 审核记录 is left; every other card has no menu at all.
        #expect(names("notStarted", writes: false).isEmpty)
        #expect(names("x", stateText: "进行中", writes: false).isEmpty)
        #expect(names("pending", writes: false) == ["audit"])
        #expect(names("draft", writes: false).isEmpty)
        #expect(names("rejected", writes: false) == ["audit"])
        #expect(names("offline", writes: false) == ["audit"])
        #expect(names("x", stateText: "已取消", writes: false).isEmpty)
        #expect(names("completed", writes: false).isEmpty)
    }

    @Test func aLiveEventInReviewOpensItsReviewHistoryNotAnEmptyForm() {
        for status in ["审核中", "未通过"] {
            #expect(L17ProjOps.eventTap(status: status, live: true) == .audit)
            #expect(L17ProjOps.eventTap(status: status, live: false) == .page("publish-activity"))
        }
        for status in ["报名中", "进行中", "已结束", "已取消"] {
            #expect(L17ProjOps.eventTap(status: status, live: true) == .page("activity-detail"))
        }
    }

    @Test func cancelOnlyWhereTheWriterMaySendIt() {
        #expect(names("notStarted", writes: true, cancel: true) == ["off", "cancel"])
        #expect(!names("notStarted", writes: true, cancel: false).contains("cancel"))
    }
}
