import CheinDesign
import CheinRoute
import Testing
@testable import L01Frame

/// Page standard 12-22 (E): when neither the stamp total nor the month could be read, the home card has no count
/// (it draws "—"), never a 0 it does not know.
@Test func homePassHasNoCountWhenNothingWasRead() {
    let pass = L01HomeContent.pass(month: .failed(message: ""), seals: .failed(message: ""), city: "", lang: .zh)
    #expect(pass.count == nil)
    #expect(L01HomeContent.empty.pass.count == nil)
}

@Test func homePassCountIsTheStampTotalWhenItWasRead() {
    let pass = L01HomeContent.pass(month: .failed(message: ""), seals: .loaded(L01LiveStampSeals(total: 7, captions: ["外滩", ""])), city: "", lang: .zh)
    #expect(pass.count == 7)
}

/// Decision 2 (12-24): the seals are the player's own album stamps, never letters of route titles, and there is no
/// 下一枚 without a source for it.
@Test func homePassSealsAreTheAlbumStampsOnly() {
    let month = L01LiveMonth(year: 2026, month: 12, today: 23, daysInMonth: 31, routes: 2, places: 3, stamps: 4,
                             items: [L01LiveMonthItem(id: "r1", title: "苏州河胶片计划", day: 3, month: 12)], partial: false)
    let pass = L01HomeContent.pass(month: .loaded(month), seals: .loaded(L01LiveStampSeals(total: 2, captions: ["外滩", " "])), city: nil, lang: .zh)
    #expect(pass.seals.map(\.glyph) == ["外", "印", "印", "印", "印", "印"])
    #expect(pass.seals.map(\.stamped) == [true, true, false, false, false, false])
    #expect(pass.next == nil && pass.distance == nil)
    #expect(pass.hasStamps)
    #expect(pass.kicker == "12月")
}

@Test func homePassWithoutStampsIsTheEmptyCard() {
    let none = L01HomeContent.pass(month: .failed(message: ""), seals: .empty, city: "宁波", lang: .zh)
    #expect(none.count == 0)
    #expect(!none.hasStamps)
    let unread = L01HomeContent.pass(month: .failed(message: ""), seals: .failed(message: ""), city: nil, lang: .zh)
    #expect(unread.count == nil)
    #expect(!unread.hasStamps)
}
