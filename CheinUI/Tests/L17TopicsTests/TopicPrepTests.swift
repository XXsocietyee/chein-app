import CheinDesign
import Testing
@testable import L17Topics

@MainActor private final class PrepProvider: L17TopicPrepData {
    var read: L17PrepRead = .hidden
    var answer: L17PrepAnswer = .go
    func l17Prep(topicID: Int) async -> L17PrepRead { read }
    func l17PrepCheck(topicID: Int) async -> L17PrepAnswer { answer }
}

@Test func theRowCountsOnlyTheAuthorsItems() {
    let prep = L17LivePrep(items: ["带手电", "穿雨鞋"], window: .night, closed: false)
    #expect(L17PrepRules.rowLine(prep, ticked: [0]).zh == "还有 1 项未勾选")
    #expect(L17PrepRules.rowLine(prep, ticked: [0, 1]).en == "All ticked")
    #expect(L17PrepRules.ready(prep, ticked: [0, 1]))
    #expect(L17PrepRules.hoursLine(prep)?.zh == "夜间 20:00–06:00")
    #expect(L17PrepRules.hoursLine(L17LivePrep(items: ["a"], window: nil, closed: false)) == nil)
}

@Test func aClosedThemeIsNeverReady() {
    let prep = L17LivePrep(items: [], window: .hours("18:00–22:00"), closed: true)
    #expect(!L17PrepRules.ready(prep, ticked: []))
    #expect(L17PrepRules.rowLine(prep, ticked: []).zh == "18:00–22:00 开放")
}

@MainActor @Test func ticksStayWhileTheItemsAreTheSame() async {
    let store = L17PrepLive()
    let provider = PrepProvider()
    provider.read = .loaded(L17LivePrep(items: ["a", "b"], window: nil, closed: false))
    await store.load(topicID: 7, account: "x", provider: provider, current: { "x" })
    store.toggle(1)
    await store.load(topicID: 7, account: "x", provider: provider, current: { "x" })
    #expect(store.ticked == [1])
    // A failed second read keeps what is shown.
    provider.read = .failed
    await store.load(topicID: 7, account: "x", provider: provider, current: { "x" })
    #expect(store.prep?.items == ["a", "b"])
    // Another theme starts empty, and its failure shows.
    await store.load(topicID: 8, account: "x", provider: provider, current: { "x" })
    #expect(store.phase == .failed)
    #expect(store.ticked.isEmpty)
}

@MainActor @Test func aRefusalStaysAndAnotherAccountsAnswerIsDropped() async {
    let store = L17PrepLive()
    let provider = PrepProvider()
    provider.read = .loaded(L17LivePrep(items: ["a"], window: nil, closed: false))
    await store.load(topicID: 7, account: "x", provider: provider, current: { "y" })
    #expect(store.prep == nil)
    await store.load(topicID: 7, account: "y", provider: provider, current: { "y" })
    provider.answer = .refused
    #expect(await store.check(topicID: 7, provider: provider) == .refused)
    #expect(store.refused)
    await store.load(topicID: 7, account: "y", provider: provider, current: { "y" })
    #expect(!store.refused)
    // No provider: never a start.
    #expect(await store.check(topicID: 7, provider: nil) == .retry(message: nil))
}
