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
