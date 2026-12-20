import Testing
@testable import CheinApp
@testable import L19Games
@testable import L20Play

@MainActor @Test func merchantRouteKeepsItsOwnSelection() {
    let session = L20Session(pageID: "play-merchant", state: "normal", params: ["id": "3"])
    #expect(session.shopID == 3)
    session.open("play-merchant", state: "photo", params: ["id": "5"])
    #expect(session.shopID == 5)
    session.back()
    #expect(session.shopID == 3)
    #expect(session.state == "normal")
    for id in ["", "-1", "6", "bad", "99999999999999999999999"] {
        let invalid = L20Session(pageID: "play-merchant", state: "normal", params: ["id": id])
        #expect(invalid.shopID == 0)
    }
}

@MainActor @Test func directExplorationPreservesTheDealtBoard() {
    let direct = L20Session(pageID: "fe-play", state: "normal")
    #expect(direct.state == "dealt")
    let fresh = L20Session(pageID: "fe-play", state: "pack")
    #expect(fresh.state == "pack")
}

@MainActor @Test func huntProgressBelongsToTheSelectedCity() async throws {
    let model = L19Session(pageID: "xmas-hunt", state: "hunting", cityID: "hk")
    #expect(model.city?.id == "hk")
    model.arriveTree()
    model.arriveTree()
    for _ in 0..<60 where model.busy {
        try await Task.sleep(for: .milliseconds(50))
    }
    #expect(model.xmasGot == 1)
    model.xmasCityID = "sh"
    #expect(model.xmasGot == 0)
    model.xmasCityID = "hk"
    #expect(model.xmasGot == 1)
    let fallback = L19Session(pageID: "xmas-hunt", state: "normal", cityID: "unknown")
    #expect(fallback.city?.id == "sh")
}

@Test func walletPlayScopeReachesThePlaySession() {
    let pushed = ["topicId": "992001", "id": "992240", "title": "外滩钟声"]
    #expect(L19RootParams.filter("play-session", pushed) == ["topicId": "992001"])
    #expect(L19RootParams.filter("play-session", ["activityId": "7", "id": "1"]) == ["activityId": "7"])
    #expect(L19RootParams.filter("theme-picker", pushed).isEmpty)
}

@Test func homeOrderCardReachesTheOrderDetail() {
    let pushed = ["id": "992240", "title": "外滩钟声"]
    #expect(L13RootParams.filter("order-detail", pushed) == ["id": "992240"])
    #expect(L13RootParams.filter("refund", pushed) == ["id": "992240"])
    #expect(L13RootParams.filter("ticket-detail", pushed) == ["id": "992240"])
    #expect(L13RootParams.filter("order-list", pushed).isEmpty)
}

@MainActor @Test func backAtAPushedRootLeavesThroughThePushingLane() {
    let model = L19Session(pageID: "play-session", state: "missing-param", params: ["topicId": "992001"])
    var left = 0
    model.leave = { left += 1 }
    model.back()
    #expect(left == 1)
    #expect(model.pageID == "play-session")
}

@MainActor @Test func anInLaneStepIsAPushWithItsOwnSession() {
    let picker = L19Session(pageID: "theme-picker", state: "normal")
    picker.themeIndex = 2
    picker.go("monopoly")
    picker.go("order-list")
    #expect(picker.pageID == "theme-picker")
    #expect(picker.pushes.map(\.pageID) == ["monopoly", "order-list"])
    let game = picker.child(picker.pushes[0])
    #expect(game.pageID == "monopoly")
    #expect(game.themeIndex == 2)
    #expect(game.pushes.isEmpty)
    picker.pop(picker.pushes[0])
    #expect(picker.pushes.isEmpty)
}
