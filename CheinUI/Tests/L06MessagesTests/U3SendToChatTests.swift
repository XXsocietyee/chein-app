import Foundation
import Testing
@testable import L06Messages

// send-to-chat: picking (at most nine, requests-only never listed), one send per chat with its own client id,
// part failure keeps the failed chats picked, retry reuses the same client id, a timeout is read before retry.

@MainActor
private final class FakeSendData: U3SendToChatData {
    var isSignedIn = true
    var isOffline = false
    var cards = U3SendToChatCards.routeOnly
    var searchesServer = true
    var chats: [U3SendToChatChat]
    var found: [U3SendToChatChat] = []
    var loadFails = false
    /// Outcomes per conversation, used in order; `.sent` once a queue is empty.
    var outcomes: [String: [U3SendToChatOutcome]] = [:]
    var arrivedAnswer: Bool? = nil
    private(set) var sent: [U3SendToChatOutgoing] = []
    private(set) var reads: [U3SendToChatOutgoing] = []

    init(chats: [U3SendToChatChat]) {
        self.chats = chats
    }

    func recentChats(limit: Int) async throws -> [U3SendToChatChat] {
        if loadFails { throw URLError(.notConnectedToInternet) }
        return Array(chats.prefix(limit))
    }

    func searchChats(_ query: String) async throws -> [U3SendToChatChat] {
        found.filter { $0.name.contains(query) }
    }

    func send(_ message: U3SendToChatOutgoing) async -> U3SendToChatOutcome {
        sent.append(message)
        guard var queue = outcomes[message.conversationID], !queue.isEmpty else { return .sent }
        let next = queue.removeFirst()
        outcomes[message.conversationID] = queue
        return next
    }

    func arrived(_ message: U3SendToChatOutgoing) async -> Bool? {
        reads.append(message)
        return arrivedAnswer
    }
}

private func chat(_ id: String, _ name: String, group: Bool = false, requestsOnly: Bool = false) -> U3SendToChatChat {
    U3SendToChatChat(id: id, name: name, isGroup: group, requestsOnly: requestsOnly)
}

private let ayou = chat("ayou", "阿柚")
private let waitan = chat("waitan", "外滩夜行", group: true)
private let linye = chat("linye", "林野")
private let laozhou = chat("laozhou", "老周")
private let theme = U3SendToChatItem(kind: .theme, id: "t-42", title: "老建筑年份线索", line: "6 站 · 3.2 公里 · 上海",
                                     picture: .asset("midlife-day.jpg"), link: "https://share.example/t/42")

@MainActor
private func counter() -> () -> String {
    var n = 0
    return {
        n += 1
        return "cid-\(n)"
    }
}

@MainActor
private func ready(_ data: FakeSendData, item: U3SendToChatItem = theme) async -> U3SendToChatModel {
    let model = U3SendToChatModel(item: item, data: data, makeClientID: counter())
    await model.start()
    return model
}

// MARK: - Loading

@MainActor @Test func lastEightChatsLoadAndRequestsOnlyPeopleAreNotListed() async {
    var many = (1...10).map { chat("c\($0)", "朋友\($0)") }
    many.insert(chat("req", "林木", requestsOnly: true), at: 2)
    let model = await ready(FakeSendData(chats: many))
    #expect(model.phase == .ready)
    #expect(model.recent.count == 8)
    #expect(!model.recent.contains { $0.id == "req" })
}

@MainActor @Test func signedOutAndNoDataShowNoPeople() async {
    let data = FakeSendData(chats: [ayou])
    data.isSignedIn = false
    let signedOut = await ready(data)
    #expect(signedOut.phase == .signedOut)
    #expect(!signedOut.peopleShown)
    let none = U3SendToChatModel(item: theme, data: nil)
    await none.start()
    #expect(none.phase == .signedOut)
    #expect(!none.canSend)
}

@MainActor @Test func noChatsAndLoadErrorWithRetry() async {
    let empty = await ready(FakeSendData(chats: []))
    #expect(empty.phase == .noChats)
    let data = FakeSendData(chats: [ayou])
    data.loadFails = true
    let model = await ready(data)
    #expect(model.phase == .failed)
    data.loadFails = false
    await model.retryLoad()
    #expect(model.phase == .ready)
    #expect(model.recent == [ayou])
}

// MARK: - Picking

@MainActor @Test func tapPicksTapAgainLetsGoAndTheButtonFollows() async {
    let model = await ready(FakeSendData(chats: [ayou, waitan, linye]))
    #expect(model.sendLabel == .choose)
    #expect(!model.canSend)
    #expect(model.toggle(ayou) == .picked)
    #expect(model.sendLabel == .one("阿柚"))
    #expect(model.canSend)
    #expect(model.toggle(waitan) == .picked)
    #expect(model.sendLabel == .many(2))
    #expect(model.toggle(ayou) == .released)
    #expect(model.picks.ids == ["waitan"])
    #expect(model.pickTicks == 3)
}

@MainActor @Test func atMostNineChats() async {
    let ten = (1...10).map { chat("c\($0)", "朋友\($0)") }
    let data = FakeSendData(chats: Array(ten.prefix(8)))
    data.found = Array(ten.suffix(2))
    let model = await ready(data)
    for c in ten.prefix(8) { model.toggle(c) }
    #expect(model.toggle(ten[8]) == .picked)
    #expect(model.toggle(ten[9]) == .full)
    #expect(model.picks.count == U3SendToChatPicks.limit)
    #expect(!model.picks.contains("c10"))
    #expect(model.pickTicks == 9)
}

@MainActor @Test func searchFindsFriendsAndGroupsButNotRequestsOnlyPeople() async {
    let data = FakeSendData(chats: [ayou, linye])
    data.found = [chat("xiaolin", "小林"), chat("linmu", "林木", requestsOnly: true), chat("club", "林间小组", group: true)]
    let model = await ready(data)
    model.query = "林"
    await model.search()
    #expect(model.results.map(\.id) == ["linye", "xiaolin", "club"])
    model.query = "老码头"
    await model.search()
    #expect(model.noResult)
    // a chat picked from search stays in the grid after search closes, before the last eight
    model.query = "林"
    await model.search()
    if let found = model.results.first(where: { $0.id == "xiaolin" }) { model.toggle(found) }
    model.query = ""
    await model.search()
    #expect(model.gridChats.map(\.id) == ["xiaolin", "ayou", "linye"])
}

@MainActor @Test func withoutASearchEndpointSearchOnlyFiltersLoadedChats() async {
    let data = FakeSendData(chats: [ayou, linye])
    data.searchesServer = false
    data.found = [chat("xiaolin", "小林")]
    let model = await ready(data)
    model.query = "林"
    await model.search()
    #expect(model.results.map(\.id) == ["linye"])
}

@MainActor @Test func requestsOnlyChatCannotBePicked() async {
    let model = await ready(FakeSendData(chats: [ayou]))
    #expect(model.toggle(chat("linmu", "林木", requestsOnly: true)) == .full)
    #expect(model.picks.isEmpty)
}

// MARK: - Sending

@MainActor @Test func oneSendPerChatEachWithItsOwnClientIDAndTheSheetFinishes() async {
    let data = FakeSendData(chats: [ayou, waitan])
    let model = await ready(data)
    model.toggle(ayou)
    model.toggle(waitan)
    model.setNote("  周六走这条？ ")
    await model.send()
    #expect(data.sent.map(\.conversationID) == ["ayou", "waitan"])
    #expect(Set(data.sent.map(\.clientID)).count == 2)
    #expect(data.sent.allSatisfy { $0.payload == .route(topicID: "t-42") && $0.note == "周六走这条？" })
    #expect(model.finished)
    #expect(model.deliveries == ["ayou": .sent, "waitan": .sent])
}

@MainActor @Test func partFailureStaysOpenAndKeepsTheFailedOnesPicked() async {
    let data = FakeSendData(chats: [ayou, waitan, linye])
    data.outcomes["linye"] = [.failed]
    let model = await ready(data)
    [ayou, waitan, linye].forEach { model.toggle($0) }
    await model.send()
    #expect(!model.finished)
    #expect(model.picks.ids == ["linye"])
    #expect(model.problems.map(\.name) == ["林野"])
    #expect(!model.problemsUnconfirmed)
    #expect(model.deliveries["ayou"] == .sent)
    #expect(model.deliveries["linye"] == .failed)
    #expect(model.problemTicks == 1)
    #expect(model.sendLabel == .one("林野"))
}

@MainActor @Test func retryReusesTheSameClientIDSoNothingArrivesTwice() async {
    let data = FakeSendData(chats: [ayou, linye])
    data.outcomes["linye"] = [.failed]
    let model = await ready(data)
    model.toggle(ayou)
    model.toggle(linye)
    await model.send()
    let first = data.sent.first { $0.conversationID == "linye" }
    #expect(first != nil)
    #expect(model.clientID(for: "linye") == first?.clientID)
    await model.retry()
    let toLinye = data.sent.filter { $0.conversationID == "linye" }
    #expect(toLinye.count == 2)
    #expect(toLinye[0].clientID == toLinye[1].clientID)
    #expect(data.sent.filter { $0.conversationID == "ayou" }.count == 1) // retry sends only the failed chat
    #expect(model.finished)
}

@MainActor @Test func aTimeoutIsReadFirstThenRetryIsOffered() async {
    // the read proves it arrived: sent, no retry
    let arrivedData = FakeSendData(chats: [ayou])
    arrivedData.outcomes["ayou"] = [.timedOut]
    arrivedData.arrivedAnswer = true
    let arrived = await ready(arrivedData)
    arrived.toggle(ayou)
    await arrived.send()
    #expect(arrivedData.reads.count == 1)
    #expect(arrived.finished)

    // the read cannot tell: not confirmed, retry with the same client id
    let unknownData = FakeSendData(chats: [ayou])
    unknownData.outcomes["ayou"] = [.timedOut]
    unknownData.arrivedAnswer = nil
    let unknown = await ready(unknownData)
    unknown.toggle(ayou)
    await unknown.send()
    #expect(!unknown.finished)
    #expect(unknown.deliveries["ayou"] == .unconfirmed)
    #expect(unknown.problemsUnconfirmed)
    await unknown.retry()
    #expect(unknownData.sent.count == 2)
    #expect(unknownData.sent[0].clientID == unknownData.sent[1].clientID)
    #expect(unknown.finished)
}

@MainActor @Test func lettingGoOfAFailedChatClearsItsLine() async {
    let data = FakeSendData(chats: [ayou, linye])
    data.outcomes["linye"] = [.failed]
    let model = await ready(data)
    model.toggle(ayou)
    model.toggle(linye)
    await model.send()
    model.toggle(linye)
    #expect(model.problems.isEmpty)
    #expect(model.picks.isEmpty)
    #expect(!model.canSend)
}

@MainActor @Test func pickingASentChatAgainSendsANewMessage() async {
    let data = FakeSendData(chats: [ayou, linye])
    data.outcomes["linye"] = [.failed]
    let model = await ready(data)
    model.toggle(ayou)
    model.toggle(linye)
    await model.send()
    model.toggle(ayou) // sent before: picked again on purpose
    await model.send()
    let toAyou = data.sent.filter { $0.conversationID == "ayou" }
    #expect(toAyou.count == 2)
    #expect(toAyou[0].clientID != toAyou[1].clientID)
}

@MainActor @Test func offlineKeepsTheButtonAndATapWithNetworkSendsOnce() async {
    let data = FakeSendData(chats: [ayou])
    data.isOffline = true
    let model = await ready(data)
    model.toggle(ayou)
    #expect(model.offline)
    #expect(model.canSend) // the button stays active
    await model.send()
    #expect(data.sent.isEmpty)
    #expect(model.picks.ids == ["ayou"])
    data.isOffline = false
    await model.send()
    #expect(!model.offline)
    #expect(data.sent.count == 1)
    #expect(model.finished)
}

@MainActor @Test func goingOfflineMidSendRetriesWithTheSameClientIDOnTheNextTap() async {
    let data = FakeSendData(chats: [ayou])
    data.outcomes["ayou"] = [.offline]
    let model = await ready(data)
    model.toggle(ayou)
    await model.send()
    #expect(model.offline)
    #expect(model.deliveries["ayou"] == .failed)
    #expect(model.picks.ids == ["ayou"])
    #expect(model.canSend)
    await model.send() // network is back
    #expect(!model.offline)
    #expect(data.sent.count == 2)
    #expect(data.sent[0].clientID == data.sent[1].clientID)
    #expect(model.finished)
}

@MainActor @Test func noteIsAtMostTwoHundredCharactersAndEmptyIsLeftOut() async {
    let data = FakeSendData(chats: [ayou])
    let model = await ready(data)
    model.setNote(String(repeating: "字", count: 230))
    #expect(model.note.count == U3SendToChatModel.noteLimit)
    model.setNote("   ")
    model.toggle(ayou)
    await model.send()
    #expect(data.sent.first?.note == nil)
}

// MARK: - Payload

@Test func payloadPerKind() {
    let cardsOff = U3SendToChatCards.routeOnly
    #expect(U3SendToChatPayload.make(for: theme, cards: cardsOff) == .route(topicID: "t-42"))
    let route = U3SendToChatItem(kind: .route, id: "t-7", title: "外滩夜线")
    #expect(U3SendToChatPayload.make(for: route, cards: cardsOff) == .route(topicID: "t-7"))
    let event = U3SendToChatItem(kind: .event, id: "e-1", title: "外滩夜行", link: "https://share.example/e/1")
    #expect(U3SendToChatPayload.make(for: event, cards: cardsOff) == .text("外滩夜行\nhttps://share.example/e/1"))
    #expect(U3SendToChatPayload.make(for: event, cards: U3SendToChatCards(event: true)) == .card(kind: .event, id: "e-1"))
    let club = U3SendToChatItem(kind: .club, id: "c-1", title: "外滩夜行俱乐部")
    #expect(U3SendToChatPayload.make(for: club, cards: cardsOff) == .text("外滩夜行俱乐部"))
    #expect(U3SendToChatPayload.make(for: club, cards: U3SendToChatCards(club: true)) == .card(kind: .club, id: "c-1"))
    let photo = U3SendToChatItem(kind: .photo, id: "m-9", title: "照片", picture: .asset("shanghai-slice.jpg"))
    #expect(U3SendToChatPayload.make(for: photo, cards: cardsOff) == .picture(.asset("shanghai-slice.jpg")))
}

@Test func picturesParseOnlyBundlePathsAndHTTPS() {
    #expect(U3SendToChatPicture.parse("member/memoji-1.webp") == .asset("member/memoji-1.webp"))
    #expect(U3SendToChatPicture.parse("https://img.example/a.jpg") == .remote(URL(string: "https://img.example/a.jpg")!))
    #expect(U3SendToChatPicture.parse("http://img.example/a.jpg") == nil)
    #expect(U3SendToChatPicture.parse("/etc/a.jpg") == nil)
    #expect(U3SendToChatPicture.parse("  ") == nil)
    #expect(U3SendToChatPicture.parse(nil) == nil)
}

@Test func initialIsTheLastCharacter() {
    #expect(chat("a", "小北").initial == "北")
    #expect(chat("b", "墨墨").initial == "墨")
    #expect(chat("c", "kai").initial == "I")
}
