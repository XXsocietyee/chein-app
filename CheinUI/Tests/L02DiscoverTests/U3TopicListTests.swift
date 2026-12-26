import Testing
import CheinDesign
@testable import L02Discover

// U3 (12-22): topic-list shows no price for a theme the server sent without one (never ¥0 / 免费 for unknown).

private func topic(price: Int, unknown: Bool) -> L02Topic {
    L02Topic(
        id: "t1", title: CheinCopy(zh: "外滩夜行", en: "Bund at night"), sub: CheinCopy(zh: "", en: ""),
        tag: CheinCopy(zh: "", en: ""), meta: CheinCopy(zh: "", en: ""), place: CheinCopy(zh: "", en: ""),
        price: price, beta: false, line: CheinCopy(zh: "", en: ""), dist: nil, kind: CheinCopy(zh: "", en: ""),
        unknownPrice: unknown
    )
}

@Test func unknownPriceShowsNoPrice() {
    #expect(L02TopicList.listPrice(topic(price: 0, unknown: true), .zh) == nil)
    #expect(L02TopicList.listPrice(topic(price: 0, unknown: true), .en) == nil)
}

@Test func knownPricesKeepTheirText() {
    #expect(L02TopicList.listPrice(topic(price: 39, unknown: false), .zh) == "¥39")
    #expect(L02TopicList.listPrice(topic(price: 0, unknown: false), .zh) == L02Copy.free.text(.zh))
}

@Test func theDiscoverCardSpeaksOnlyWhatItShows() {
    let card = L02FeedCard(
        id: "t1", name: CheinCopy(zh: "外滩夜行", en: "Bund at night"), eyebrow: CheinCopy(zh: "主题", en: "Theme"), tags: [],
        price: 39, time: CheinCopy(zh: "长期开放", en: "Always open"), place: CheinCopy(zh: "", en: ""), page: "topic-detail", day: ""
    )
    #expect(card.priceText(.zh) == "¥39 起")
    #expect(card.spokenText(.zh) == "主题，外滩夜行，¥39 起，长期开放")
}

// u3-allin15 discover (12-26): the server's chip row replaces the first page's chips; the picked one is kept by name.

@Test func topicChipKeepsPickedCategoryByName() {
    let next: [String] = ["全部", "城市剧情", "自由探索", "玩法"]
    #expect(L02TopicChips.index(of: "自由探索", in: next) == 2)
}

@Test func topicChipFallsBackToAllWhenGoneOrNonePicked() {
    let next: [String] = ["全部", "城市剧情"]
    #expect(L02TopicChips.index(of: "夜游", in: next) == 0)
    #expect(L02TopicChips.index(of: "", in: next) == 0)
}

// u3-allin15 discover: a failed re-read of activity-list keeps rows only when they were read with this sign-in.

@Test func activityListFailedReloadKeepsRowsOfSameSignIn() {
    #expect(L02ActivityListReload.keepsRows(hasRows: true, signedIn: true, readWith: true))
    #expect(L02ActivityListReload.keepsRows(hasRows: true, signedIn: false, readWith: false))
}

@Test func activityListFailedReloadShowsErrorWithoutRowsOrAfterSignInChange() {
    #expect(!L02ActivityListReload.keepsRows(hasRows: false, signedIn: true, readWith: true))
    #expect(!L02ActivityListReload.keepsRows(hasRows: true, signedIn: true, readWith: false))
    #expect(!L02ActivityListReload.keepsRows(hasRows: true, signedIn: false, readWith: true))
}
