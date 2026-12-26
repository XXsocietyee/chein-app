import CheinDesign
import CheinRoute
import SwiftUI
import Testing
@testable import L17Topics

/// 我的项目, a live event card in every status, with the writer on and off and 取消活动 closed (1.0): only what reaches
/// the server is offered (编辑 opens the event in 发布活动), and a card with nothing left has no ⋯ button and no long-press menu (`actions` empty).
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
        #expect(names("notStarted", writes: true) == ["edit", "off"])
        #expect(names("x", stateText: "进行中", writes: true) == ["edit", "off"])
        #expect(names("pending", writes: true) == ["edit", "audit"])
        #expect(names("draft", writes: true) == ["edit", "delete"])
        #expect(names("rejected", writes: true) == ["edit", "audit", "delete"])
        #expect(names("offline", writes: true) == ["edit", "on", "audit", "delete"])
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
        #expect(names("notStarted", writes: true, cancel: true) == ["edit", "off", "cancel"])
        #expect(!names("notStarted", writes: true, cancel: false).contains("cancel"))
    }

    /// QA-558: 取消活动 opens the event page's own form (reason, refund count); the card sends nothing itself.
    @Test func cancelOpensTheEventPagesForm() throws {
        let box = SessionBox()
        let session: Binding<L17Session> = Binding(get: { box.page }, set: { box.page = $0 })
        let cancel = L17ProjAction(id: "cancel-live-activity-411", title: L17Copy("取消活动", "Cancel event"), symbol: "xmark.circle") {}
        let actions: [L17ProjAction] = L17ProjOps.live([cancel], kind: "activity", serverID: 411, sold: true, writes: true,
                                                       cancel: true, session: session)
        try #require(actions.count == 1)
        actions[0].run()
        #expect(box.page.destination == CheinLink.to("activity-detail"))
        #expect(box.page.destinationParams == ["id": "411", "cancel": "1"])
        #expect(box.page.dialog == nil)
    }

    /// 编辑 opens 发布活动 on the server's event; with a sign-up it says why not (mini-program 我的项目).
    @Test func editOpensTheEventUnlessTicketsAreSold() throws {
        let box = SessionBox()
        let session: Binding<L17Session> = Binding(get: { box.page }, set: { box.page = $0 })
        let edit = L17ProjAction(id: "edit-live-activity-411", title: L17Copy("编辑", "Edit"), symbol: "pencil") {}
        func run(sold: Bool) throws {
            let actions: [L17ProjAction] = L17ProjOps.live([edit], kind: "activity", serverID: 411, sold: sold, writes: true,
                                                           cancel: false, session: session)
            try #require(actions.count == 1)
            actions[0].run()
        }
        try run(sold: true)
        #expect(box.page.destination == nil && box.page.notice?.zh == "已有人买票，不能再改这场活动")
        try run(sold: false)
        #expect(box.page.destination == CheinLink.to("publish-activity"))
        #expect(box.page.destinationParams["activityId"] == "411")
    }
}

@MainActor private final class SessionBox {
    var page = L17Session(pageState: "normal")
}
