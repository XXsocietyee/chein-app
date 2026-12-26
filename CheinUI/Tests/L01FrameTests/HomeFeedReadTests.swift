import CheinRoute
import Testing
@testable import L01Frame

/// allin-02 (12-26): the 发现 feed of 首页 with a scripted provider.
@MainActor
private final class ScriptedHome: L01FrameData {
    /// Answers per kind and page ("t1" = 主题 page 1, "a1" = 活动 page 1); a page that is not listed is empty.
    var feed: [String: CheinLoad<L01LiveHomePage>] = [:]
    var asked: [String] = []
    var counts = L01LiveHomeCounts(unread: 3, tickets: 2)

    let l01IsSignedIn = true
    func l01Clubs() async -> CheinLoad<L01LiveClubs> { .empty }
    func l01Posts() async -> CheinLoad<[L01LivePost]> { .empty }
    func l01Templates() async -> CheinLoad<L01LiveTemplates> { .empty }
    func l01Roam() async -> CheinLoad<L01LiveRoam> { .empty }
    func l01Month() async -> CheinLoad<L01LiveMonth> { .empty }
    /// Answers per section; one that is not listed has one row.
    var sections: [L01HomeSection: CheinLoad<[L01LiveHomeCard]>] = [:]
    /// The city each section was read for ("recommended 上海").
    var askedCities: [String] = []
    /// Answers for one section of one city ("recommended 上海"); they come before `sections`.
    var cityAnswers: [String: CheinLoad<[L01LiveHomeCard]>] = [:]
    /// Runs once while that section of that city is being read.
    var duringSection: [String: @MainActor () async -> Void] = [:]
    /// Reads that a test runs side by side.
    var loading: Task<Bool?, Never>?
    var retrying: Task<Void, Never>?
    func l01HomeSection(_ section: L01HomeSection, city: String?) async -> CheinLoad<[L01LiveHomeCard]> {
        let key = "\(section.rawValue) \(city ?? "-")"
        askedCities.append(key)
        if let act = duringSection.removeValue(forKey: key) { await act() }
        if let answer = cityAnswers[key] { return answer }
        return sections[section] ?? .loaded([L01LiveHomeCard(id: "1", isActivity: section == .upcoming, title: "老城")])
    }
    func l01HomeCounts() async -> L01LiveHomeCounts { counts }
    /// Runs once while the next feed page is being read.
    var duringFeed: (@MainActor () async -> Void)?
    func l01HomeFeed(activities: Bool, page: Int) async -> CheinLoad<L01LiveHomePage> {
        let key = (activities ? "a" : "t") + "\(page)"
        asked.append(key)
        let answer = feed[key] ?? .empty
        if let act = duringFeed {
            duringFeed = nil
            await act()
        }
        return answer
    }
}

private func page(_ ids: [String], more: Bool) -> CheinLoad<L01LiveHomePage> {
    .loaded(L01LiveHomePage(cards: ids.map { L01LiveHomeCard(id: $0, isActivity: false, title: $0) }, hasMore: more))
}

@MainActor @Suite struct HomeFeedReadTests {
    private func scripted(_ body: @MainActor (ScriptedHome, L01HomeModel) async -> Void) async {
        let data = ScriptedHome()
        await body(data, L01HomeModel(source: { data }))
    }

    @Test func anUnreadFeedIsNotAnEmptyOne() async {
        await scripted { data, model in
            #expect(model.feedRead == [false, false])
            await model.load(city: nil, lang: .zh, owner: 7)
            // 主题 answered with nothing; 活动 was never asked.
            #expect(model.feeds[0].isEmpty && model.feedRead[0])
            #expect(!model.feedRead[1])
            #expect(data.asked == ["t1"])
        }
    }

    @Test func aReloadReadsTheTabOnScreen() async {
        await scripted { data, model in
            data.feed = ["a1": page(["7"], more: false)]
            model.shownTab = 1
            await model.load(city: nil, lang: .zh, owner: 7)
            #expect(data.asked == ["a1"])
            #expect(model.feeds[1].map(\.id) == ["7"])
        }
    }

    @Test func aPageOfKnownCardsReadsOnToTheNextOne() async {
        await scripted { data, model in
            data.feed = ["t1": page(["1", "2"], more: true), "t2": page(["2", "1"], more: true), "t3": page(["3"], more: false)]
            await model.load(city: nil, lang: .zh, owner: 7)
            await model.loadFeed(0, more: true)
            #expect(data.asked == ["t1", "t2", "t3"])
            #expect(model.feeds[0].map(\.id) == ["1", "2", "3"])
            #expect(!model.feedMore[0])
        }
    }

    @Test func aFailedFirstPageOffersARetryThatReadsItAgain() async {
        await scripted { data, model in
            data.feed = ["t1": .failed(message: "")]
            await model.load(city: nil, lang: .zh, owner: 7)
            #expect(model.feedFailed[0] && !model.feedRead[0])
            data.feed = ["t1": page(["1"], more: false)]
            await model.retryFeed(0)
            #expect(!model.feedFailed[0])
            #expect(model.feeds[0].map(\.id) == ["1"])
        }
    }

    @Test func comingBackKeepsTheFeedAndReadsTheCounts() async {
        await scripted { data, model in
            data.feed = ["t1": page(["1"], more: true), "t2": page(["2"], more: false)]
            await model.load(city: "上海", lang: .zh, owner: 7)
            await model.loadFeed(0, more: true)
            data.counts = L01LiveHomeCounts(unread: 0, tickets: 1)
            await model.appear(city: "上海", lang: .zh, owner: 7)
            #expect(data.asked == ["t1", "t2"])
            #expect(model.feeds[0].map(\.id) == ["1", "2"])
            #expect(model.content.unread == 0 && model.content.tickets == 1)
        }
    }

    /// allin2-08: 活动 was never read when the pull failed: 重试, not a spinner without a read.
    @Test func aFailedPullOfAnUnreadTabOffersARetry() async {
        await scripted { data, model in
            await model.load(city: nil, lang: .zh, owner: 7)
            model.shownTab = 1
            data.feed = ["a1": .failed(message: "")]
            _ = await model.refresh(city: nil, lang: .zh, owner: 7)
            #expect(model.feedFailed[1] && !model.feedRead[1])
        }
    }

    /// allin2-08: back from an event while a pull still read 活动: its page is shown, nothing spins on.
    @Test func comingBackDuringAPullKeepsThePageOfThePull() async {
        await scripted { data, model in
            await model.load(city: nil, lang: .zh, owner: 7)
            model.shownTab = 1
            data.feed = ["a1": page(["7"], more: false)]
            data.duringFeed = { await model.appear(city: nil, lang: .zh, owner: 7) }
            _ = await model.refresh(city: nil, lang: .zh, owner: 7)
            #expect(model.feedRead[1])
            #expect(model.feeds[1].map(\.id) == ["7"])
        }
    }

    /// allin2-08: the sections are read for the chosen city, in Chinese in the English app too.
    @Test func theSectionsAreReadForTheChosenCity() async {
        await scripted { data, model in
            await model.load(city: "上海市", lang: .en, owner: 7)
            #expect(data.askedCities.contains("recommended 上海") && data.askedCities.contains("nearby 上海"))
            #expect(model.content.pass.kicker == "Shanghai")
            data.askedCities = []
            await model.load(city: nil, lang: .zh, owner: 7)
            #expect(data.askedCities.contains("recommended -"))
        }
    }

    /// allin2-08: the upcoming events are the last rows of 附近, also when the city has no themes or none is chosen.
    @Test func upcomingEventsCloseTheNearbyList() async {
        await scripted { data, model in
            await model.load(city: "上海市", lang: .zh, owner: 7)
            #expect(model.content.nearbyRows.map(\.listID) == ["topic-1", "activity-1"])
            data.sections = [.nearby: .empty]
            await model.load(city: nil, lang: .zh, owner: 7)
            #expect(model.content.nearbyRows.map(\.listID) == ["activity-1"])
        }
    }

    /// allin2-08: one section failed: it is marked, the page stays, and its retry reads only that section.
    @Test func aFailedSectionIsMarkedAndReadAgainAlone() async {
        await scripted { data, model in
            data.sections = [.recommended: .failed(message: ""), .upcoming: .empty]
            await model.load(city: "上海市", lang: .zh, owner: 7)
            #expect(model.phase == "normal")
            #expect(model.sectionFailed == [.recommended])
            data.sections = [:]
            data.askedCities = []
            await model.retrySections([.recommended])
            #expect(data.askedCities == ["recommended 上海"])
            #expect(model.sectionFailed.isEmpty && model.content.reco.map(\.id) == ["1"])
        }
    }

    /// allin2-08: a pull keeps the rows of a section that failed and answers false, so the page says it once.
    @Test func aPullKeepsTheRowsOfAFailedSectionAndSaysSo() async {
        await scripted { data, model in
            await model.load(city: "上海市", lang: .zh, owner: 7)
            data.sections = [.nearby: .failed(message: "")]
            let came = await model.refresh(city: "上海市", lang: .zh, owner: 7)
            #expect(came == false)
            #expect(model.sectionFailed.isEmpty && !model.content.nearby.isEmpty)
        }
    }

    /// allin4-01: a pull while the new city's first read is on its way: a section of the new city that failed says so and
    /// never keeps the rows of the city before.
    @Test func aPullForAnotherCityNeverKeepsTheRowsOfTheOneBefore() async {
        await scripted { data, model in
            await model.load(city: "上海市", lang: .zh, owner: 7)
            #expect(!model.content.nearby.isEmpty)
            data.cityAnswers = ["nearby 杭州": .failed(message: "")]
            _ = await model.refresh(city: "杭州市", lang: .zh, owner: 7)
            #expect(model.content.nearby.isEmpty)
            #expect(model.sectionFailed == [.nearby])
        }
    }

    /// allin4-01: a retry for the city before, begun while the new city loads and answered after it, is dropped.
    @Test func aLateRetryOfTheCityBeforeIsDropped() async {
        await scripted { data, model in
            data.cityAnswers = ["recommended 上海": .failed(message: "")]
            await model.load(city: "上海市", lang: .zh, owner: 7)
            #expect(model.sectionFailed == [.recommended])
            data.cityAnswers = [
                "recommended 上海": .loaded([L01LiveHomeCard(id: "21", isActivity: false, title: "外滩")]),
                "recommended 杭州": .loaded([L01LiveHomeCard(id: "571", isActivity: false, title: "西湖")])
            ]
            data.askedCities = []
            data.duringSection["recommended 杭州"] = {
                data.retrying = Task { await model.retrySections([.recommended]) }
                var turns = 0
                while !data.askedCities.contains("recommended 上海"), turns < 1000 {
                    turns += 1
                    await Task.yield()
                }
            }
            data.duringSection["recommended 上海"] = { _ = await data.loading?.value }
            data.loading = Task { await model.load(city: "杭州市", lang: .zh, owner: 7) }
            _ = await data.loading?.value
            await data.retrying?.value
            #expect(data.askedCities.contains("recommended 上海"))
            #expect(model.content.reco.map(\.id) == ["571"])
        }
    }

    /// allin2-08: nothing came back and no city was asked for: the page's own error box, as before.
    @Test func allSectionsFailedIsTheErrorBox() async {
        await scripted { data, model in
            data.sections = [.recommended: .failed(message: ""), .nearby: .empty, .upcoming: .failed(message: "")]
            await model.load(city: nil, lang: .zh, owner: 7)
            #expect(model.phase == "error")
        }
    }

    @Test func anotherAccountNeverSeesTheCountsOfTheFirst() async {
        await scripted { data, model in
            await model.load(city: nil, lang: .zh, owner: 7)
            #expect(model.content.tickets == 2)
            // The new person's counts could not be read: nothing of the old account stays.
            data.counts = L01LiveHomeCounts(unread: nil, tickets: nil)
            _ = await model.refresh(city: nil, lang: .zh, owner: 8)
            #expect(model.content.unread == nil && model.content.tickets == nil)
            #expect(!model.content.reco.isEmpty)
        }
    }

    @Test func anActivityAndATopicWithOneNumberAreTwoRows() {
        let activity = L01LiveHomeCard(id: "12", isActivity: true, title: "夜行")
        let topic = L01LiveHomeCard(id: "12", isActivity: false, title: "老城")
        #expect(activity.listID != topic.listID)
    }
}
