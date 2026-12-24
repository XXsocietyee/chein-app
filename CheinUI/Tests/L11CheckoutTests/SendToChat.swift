import SwiftUI
import Testing
import CheinDesign
import CheinRoute
@testable import L11Checkout

private func activity(id: String = "992031", name: String = "外滩夜行", cover: String? = "https://img.example/a.jpg") -> L11LiveActivity {
    L11LiveActivity(id: id, name: name, coverURL: cover, stage: .open, statusText: nil, dateText: "12月12日 周六 19:30", category: nil,
                    place: "外滩源", joined: nil, rating: nil, reviewCount: nil, about: nil, host: nil, hostIsShop: false,
                    tickets: [], action: .signUp)
}

@MainActor @Test func aLiveEventIsSharedByItsServerId() {
    let request = L11SendToChat.request(activity())
    #expect(request?.kind == .event)
    #expect(request?.id == "992031")
    #expect(request?.line == "12月12日 周六 19:30 · 外滩源")
    #expect(request?.picture == "https://img.example/a.jpg")
    #expect(L11SendToChat.request(activity(id: "a1")) == nil)
    #expect(L11SendToChat.request(activity(name: "  ")) == nil)
    #expect(L11SendToChat.request(activity(cover: "http://img.example/a.jpg"))?.picture == nil)
}

@MainActor @Test func theSystemShareTextNamesTheEventAndItsTime() throws {
    let request = try #require(L11SendToChat.request(activity()))
    #expect(L11LiveTools.shareText(request, lang: .zh) == "城瘾 · 外滩夜行\n12月12日 周六 19:30 · 外滩源")
    #expect(L11LiveTools.shareText(request, lang: .en) == "Chein · 外滩夜行\n12月12日 周六 19:30 · 外滩源")
}

@Test func theEventMenuKeepsTheOrderOnScreen() {
    #expect(L11LiveMenu.rows(hasLink: true, hasTopic: true, canReport: true) == [.report, .share, .copyLink, .topic])
    #expect(L11LiveMenu.rows(hasLink: true, hasTopic: false, canReport: true) == [.report, .share, .copyLink])
    #expect(L11LiveMenu.rows(hasLink: false, hasTopic: true, canReport: true) == [.report, .share, .topic])
    #expect(L11LiveMenu.rows(hasLink: true, hasTopic: true, canReport: false) == [.share, .copyLink, .topic])
    #expect(L11LiveMenu.rows(hasLink: false, hasTopic: false, canReport: false) == [.share])
}

private final class ToolBox: @unchecked Sendable {
    var tool: L11LiveTool?
    init(_ tool: L11LiveTool?) { self.tool = tool }
}

/// QA-390: the ⋯ menu reports that it closed after 举报活动 was chosen; that must not clear the report step.
@Test func theClosingMenuKeepsTheStepItsRowOpened() {
    for step in [L11LiveTool.report, .share] {
        let box = ToolBox(step)
        let tool = Binding<L11LiveTool?>(get: { box.tool }, set: { box.tool = $0 })
        L11LiveMenu.shown(.menu, in: tool).wrappedValue = false
        #expect(box.tool == step)
        #expect(L11LiveMenu.shown(step, in: tool).wrappedValue)
        L11LiveMenu.shown(step, in: tool).wrappedValue = false
        #expect(box.tool == nil)
    }
}

@Test func aLiveEventHasNoThemeUnlessTheServerSendsOne() {
    #expect(activity().topicID == nil)
}

#if DEBUG
@Test func eachPictureStateOpensItsOwnStep() {
    #expect(L11ShareSample.tool("menu") == .menu)
    #expect(L11ShareSample.tool("report") == .report)
    #expect(L11ShareSample.tool("share") == .share)
}
#endif
