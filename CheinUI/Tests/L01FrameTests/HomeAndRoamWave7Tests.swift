import CheinDesign
import CheinRoute
import Foundation
import Testing
@testable import L01Frame

/// A provider that answers only what the protocol asks for: the page shows what its defaults say.
@MainActor
private final class BareFrameData: L01FrameData {
    let l01IsSignedIn = true
    func l01Clubs() async -> CheinLoad<L01LiveClubs> { .empty }
    func l01Posts() async -> CheinLoad<[L01LivePost]> { .empty }
    func l01Templates() async -> CheinLoad<L01LiveTemplates> { .empty }
    func l01Roam() async -> CheinLoad<L01LiveRoam> { .empty }
    func l01Month() async -> CheinLoad<L01LiveMonth> { .empty }
}

/// Rules of 首页, the 漫游 root and the post feed that no other test calls.
@MainActor
@Suite struct HomeAndRoamWave7Tests {
    private func card(event: Bool = true, eyebrow: String = "", time: String = "", place: String = "", beta: Bool = false,
                      type: Int? = nil, stops: Int? = nil, opensAt: Date? = nil) -> L01LiveHomeCard {
        L01LiveHomeCard(id: "1", isActivity: event, title: "夜行", eyebrow: eyebrow, time: time, place: place, beta: beta,
                        productType: type, stops: stops, opensAt: opensAt)
    }

    // MARK: start times

    /// A clock with an offset names another zone: it is not written as the wall clock at the place.
    @Test func aTimeOfAnotherZoneIsNotRewritten() {
        for text in ["2026-12-20T19:30:00+08:00", "2026-12-20 19:30:00Z", "2026-12-20T19:30:00-05:00"] {
            let copy = L01Live.startCopy(text, thisYear: 2026)
            #expect(copy.zh == text)
            #expect(copy.en == text)
        }
    }

    @Test func fractionsAndSpacesAroundATimeAreLeftOut() {
        #expect(L01Live.startCopy(" 2026-12-20 19:30:00.000\n", thisYear: 2026).en == "Dec 20, 19:30")
        #expect(L01Live.startCopy("2026-12-20 19:30", thisYear: 2026).zh == "12月20日 19:30")
    }

    /// Mixed marks, a short day or a month 0 are no server time: shown as sent, never guessed.
    @Test func aHalfReadableTimeIsNotGuessed() {
        for text in ["2026-12/20 19:30:00", "2026-12-2 9:05", "2026-00-20", "2026-12-32", "2026-12-20 19.30.00"] {
            #expect(L01Live.startCopy(text, thisYear: 2026).zh == text)
        }
    }

    @Test func aDayOfAnotherYearNamesItsYear() {
        let old = L01Live.startCopy("2025-12-31", thisYear: 2026)
        #expect(old.zh == "2025年12月31日")
        #expect(old.en == "Dec 31, 2025")
    }

    // MARK: how long until an event starts

    @Test func theCountdownChangesAtADayAndNeverSaysZeroHours() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        func opens(_ seconds: TimeInterval) -> CheinCopy {
            L01A1.opens(now.addingTimeInterval(seconds), now: now)
        }
        #expect(opens(86_399).zh == "23 小时后开始")
        #expect(opens(86_400).zh == "1 天后开始")
        #expect(opens(2 * 86_400 - 1).en == "Starts in 1 day")
        #expect(opens(2 * 3_600).en == "Starts in 2 hours")
        #expect(opens(1).zh == "1 小时后开始")
        #expect(opens(-60).en == "Started")
    }

    /// An upcoming event says how long until it, in place of its date, on every card.
    @Test func anUpcomingEventReplacesItsDate() {
        let begun = card(time: "2026-12-20 19:30:00", place: "外滩", opensAt: Date(timeIntervalSince1970: 0))
        #expect(L01A1.time(begun, .zh) == "已开始")
        #expect(L01A1.feedParts(begun, .en) == ["Started", "外滩"])
        #expect(L01A1.meta(begun, .en) == "外滩 · Started")
    }

    // MARK: the kind and the line of a card

    @Test func betaComesBeforeTheProductType() {
        #expect(L01A1.kind(card(beta: true, type: 1), .zh) == "Beta 试玩")
        #expect(L01A1.kind(card(eyebrow: "夜跑社", type: 1), .en) == "City Orienteering")
        #expect(L01A1.kind(card(eyebrow: "夜跑社", type: 2), .en) == "Free Explore")
    }

    @Test func aCardWithoutAKnownTypeSaysWhatItIs() {
        #expect(L01A1.kind(card(eyebrow: "夜跑社", type: 9), .zh) == "夜跑社")
        #expect(L01A1.kind(card(event: true), .en) == "Event")
        #expect(L01A1.kind(card(event: false), .en) == "Theme")
        #expect(L01A1.kind(card(event: false), .zh) == "主题")
    }

    @Test func aCardsLineCountsItsStopsAndInventsNone() {
        #expect(L01A1.meta(card(place: "外滩", stops: 1), .en) == "外滩 · 1 stop")
        #expect(L01A1.meta(card(place: "外滩", stops: 6), .en) == "外滩 · 6 stops")
        #expect(L01A1.meta(card(stops: 6), .zh) == "6 个据点")
        #expect(L01A1.meta(card(stops: 0), .zh).isEmpty)
        #expect(L01A1.meta(card(), .zh).isEmpty)
    }

    @Test func aCardWithoutAStartIsAlwaysOpen() {
        #expect(L01A1.feedParts(card(event: false), .zh) == ["长期开放"])
        #expect(L01A1.feedParts(card(event: false, place: "外滩"), .en) == ["Always open", "外滩"])
    }

    // MARK: 漫游

    /// While no event is near the band holds themes: each opens its own kind of page.
    @Test func aThemeInTheBandOpensTheThemePage() {
        let empty = CheinCopy(zh: "", en: "")
        var row = L01Fixtures.Activity(id: "81", title: empty, when: empty, place: empty)
        #expect(row.page == "activity-detail")
        row.isTopic = true
        #expect(row.page == "topic-detail")
        #expect(L01RoamCopy.caption(row).zh.isEmpty)
    }

    /// What a provider does not say is not claimed: no 继续漫游, no teams nearby, no theme.
    @Test func whatWasNotReadIsNotClaimed() {
        #expect(!BareFrameData().l01WalkUnfinished)
        #expect(L01LiveRoam(tickets: [], activities: []).teams == 0)
        let event = L01LiveActivity(id: "81", title: "夜行", startDate: "", place: "", distanceMeters: nil, coverURL: nil)
        #expect(!event.isTopic)
    }

    // MARK: 帖文

    @Test func aRefusedFeedSpeaksThePagesLanguage() {
        let chinese = PostFeedPage.failedDetail(.failed(message: " 请稍后再来 "))
        #expect(chinese.zh == "请稍后再来")
        #expect(chinese.en == "Posts didn't load. Try again.")
        let english = PostFeedPage.failedDetail(.failed(message: "Come back later"))
        #expect(english.zh == "Come back later")
        #expect(english.en == "Come back later")
    }

    /// A row without a real repost id is a post of its own, whoever is named beside it.
    @Test func onlyARealRepostNamesAReposter() {
        let post = L01LivePost(id: "5", author: "城瘾玩家", topic: nil, createTime: "2026-12-20 10:00:00", body: "", likes: 0,
                               comments: 0, reposts: 0, verified: false, photoURLs: [], avatarURL: nil)
        let own = L01FeedRow(post: post, clubID: 2, repostID: 0, reposter: "阿城")
        #expect(L01ThreadCard.repostCopy(own) == nil)
        #expect(own.id == "club-5")
        let unnamed = L01FeedRow(post: post, clubID: 2, repostID: 9)
        #expect(L01ThreadCard.repostCopy(unnamed)?.zh == "城瘾玩家 转发了")
    }
}
