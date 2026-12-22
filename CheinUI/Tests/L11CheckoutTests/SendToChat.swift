import Testing
import CheinRoute
@testable import L11Checkout

// u3 · 12-22 connect: what the live event pages hand to 发给朋友.

private func activity(id: String = "8812", name: String = "外滩夜行", cover: String? = "https://example.invalid/a.jpg") -> L11LiveActivity {
    L11LiveActivity(id: id, name: name, coverURL: cover, stage: .open, statusText: nil, dateText: "12月26日 19:30",
                    category: nil, place: "黄浦", joined: nil, rating: nil, reviewCount: nil, about: nil,
                    host: nil, hostIsShop: false, tickets: [], action: .signUp)
}

@Test func activityRequestKindIDTitleLink() throws {
    let request = try #require(L11SendToChat.request(activity()))
    #expect(request.kind == .event)
    #expect(request.id == "8812")
    #expect(request.title == "外滩夜行")
    #expect(request.line == "12月26日 19:30 · 黄浦")
    #expect(request.picture == "https://example.invalid/a.jpg")
    #expect(request.link == L11SendToChat.link(id: "8812", official: false))
}

@Test func activityRequestDropsPlainHTTPCover() throws {
    let request = try #require(L11SendToChat.request(activity(cover: "http://example.invalid/a.jpg")))
    #expect(request.picture == nil)
}

@Test func activityRequestNilForNonServerIDOrNoName() {
    #expect(L11SendToChat.request(activity(id: "a1")) == nil)
    #expect(L11SendToChat.request(activity(id: "0")) == nil)
    #expect(L11SendToChat.request(activity(name: "  ")) == nil)
}

@Test func officialRequestUsesItsOwnLink() throws {
    let event = L11LiveOfficialEvent(id: "77", title: "城市夜跑", subtitle: nil, coverURL: nil, stage: .upcoming, city: "上海",
                                     dateText: nil, participants: nil, story: nil, missions: [], notice: nil, action: .signIn)
    let request = try #require(L11SendToChat.request(event))
    #expect(request.kind == .event)
    #expect(request.id == "77")
    #expect(request.line == "上海")
    #expect(request.link == L11SendToChat.link(id: "77", official: true))
    #expect(L11SendToChat.link(id: "x", official: true) == nil)
}
