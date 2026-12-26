import CheinDesign
import CheinRoute
import Foundation
import Testing
@testable import L02Discover

// ui-3 (12-26): what the L02 pages show and open for live rows, the lane's own navigation, the inbox rows,
// recent cities and count text. Pure helpers and the session object only; no provider is registered.

@MainActor struct AllIn1226Tests {
    private static func notice(_ id: String, unread: Bool) -> L02Notice {
        L02Notice(id: id, kind: 1, unread: unread, symbol: "bell", title: CheinCopy(zh: id, en: id),
                  body: CheinCopy(zh: "", en: ""), when: CheinCopy(zh: "刚刚", en: "Just now"), page: "square", param: "p-\(id)")
    }

    private static func day(_ offset: Int) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        let date = Calendar(identifier: .gregorian).date(byAdding: .day, value: offset, to: Date()) ?? Date()
        return formatter.string(from: date)
    }

    // MARK: home-feed

    /// home-feed: a live stream card opens its own detail page and never invents a price, time or place.
    @Test func homeFeedLiveCardOpensItsDetailAndShowsUnknownsAsDash() {
        let event = L02Live.feedCard(L02LiveCard(id: "41", kind: .activity, title: "外滩夜行",
                                                 tags: ["夜游", "摄影", "老街"], price: nil, time: "", place: ""))
        #expect(event.id == "41")
        #expect(event.page == "activity-detail")
        #expect(event.eyebrow.text(.zh) == "活动")
        #expect(event.priceText(.zh) == "—")
        #expect(event.time == L02Copy.openLong)
        #expect(event.place.text(.zh) == "—")
        #expect(event.tags.map { $0.zh } == ["夜游", "摄影"])

        let theme = L02Live.feedCard(L02LiveCard(id: "7", kind: .topic, title: "苏州河", eyebrow: "城市漫步", price: 39,
                                                 time: "12月27日 19:30", place: "静安区"))
        #expect(theme.page == "topic-detail")
        #expect(theme.eyebrow.text(.en) == "City stroll")
        #expect(theme.priceText(.zh) == "¥39 起")
        #expect(theme.time.text(.zh) == "12月27日 19:30")
    }

    /// home-feed: an 即将开始 row opens its event or theme, and a row without a time says 即将开始.
    @Test func homeFeedUpcomingRowOpensItsPage() {
        let soon = L02Live.upcoming(L02LiveCard(id: "12", kind: .activity, title: "寻宝猎人", time: ""))
        #expect(soon.page == "activity-detail")
        #expect(soon.id == "12")
        #expect(soon.remaining.text(.zh) == "即将开始")
        #expect(soon.remaining.text(.en) == "Starting soon")
        let timed = L02Live.upcoming(L02LiveCard(id: "3", kind: .topic, title: "主题", time: "3 天后开始"))
        #expect(timed.page == "topic-detail")
        #expect(timed.remaining.text(.zh) == "3 天后开始")
    }

    // MARK: topic-list

    /// topic-list: a live theme shows its district pill, its product type when it has no category, and no price when none was sent.
    @Test func topicListLiveRowShowsDistrictTypeAndNoUnknownPrice() {
        let topic = L02Live.topic(L02LiveCard(id: "t9", kind: .topic, title: "南京路寻味", price: nil,
                                              place: "上海市黄浦区南京东路 188 号", productType: 1, stops: 1))
        #expect(topic.place.text(.zh) == "黄浦区")
        #expect(topic.tag.text(.zh) == "城市定向")
        #expect(topic.tag.text(.en) == "City Orienteering")
        #expect(topic.meta.text(.zh) == "1 个点位")
        #expect(topic.meta.text(.en) == "1 stop")
        #expect(topic.unknownPrice)
        #expect(topic.priceText(.zh) == "—")
        #expect(L02TopicList.listPrice(topic, .zh) == nil)
        // A row with tags shows them as its meta and its first tag as the label; no place is a dash, not blank.
        let tagged = L02Live.topic(L02LiveCard(id: "t10", kind: .topic, title: "x", tags: ["夜游", "摄影"], price: 0))
        #expect(tagged.tag.text(.zh) == "夜游")
        #expect(tagged.meta.text(.zh) == "夜游 · 摄影")
        #expect(tagged.place.text(.zh) == "—")
        #expect(L02TopicList.listPrice(tagged, .zh) == L02Copy.free.text(.zh))
    }

    // MARK: activity-list

    /// activity-list: each server status lands on its own tab with its own label; an unknown status is on no status tab.
    @Test func activityListStatusesLandOnTheirTabs() {
        let running = L02Live.event(L02LiveEvent(id: "1", title: "a", bucket: 0, percent: 37, mine: true))
        #expect(running.tab == 0)
        #expect(running.live)
        #expect(running.status.text(.zh) == "进行中")
        #expect(running.pct == 37)
        #expect(running.mine)
        let soon = L02Live.event(L02LiveEvent(id: "2", title: "b", bucket: 1))
        #expect(soon.tab == 1)
        #expect(!soon.live)
        #expect(soon.status.text(.en) == "Coming soon")
        let ended = L02Live.event(L02LiveEvent(id: "3", title: "c", bucket: 2, cover: "https://img.example.invalid/c.jpg"))
        #expect(ended.tab == 2)
        #expect(ended.status.text(.zh) == "已结束")
        #expect(ended.hasCover)
        let unknown = L02Live.event(L02LiveEvent(id: "4", title: "d", bucket: -1))
        #expect(![0, 1, 2].contains(unknown.tab))
        #expect(unknown.status.text(.zh) == "—")
        #expect(unknown.time.text(.zh) == "—")
        #expect(unknown.city.text(.zh) == "—")
        #expect(!unknown.hasCover)
        #expect(unknown.pct == -1)
    }

    // MARK: search-results

    /// search-results: each live row kind opens its own page with the server id, and ids stay unique across kinds.
    @Test func searchResultsRowsOpenTheirOwnPage() {
        let rows = [
            L02LiveResult(id: "7", type: "topic", title: "主题"),
            L02LiveResult(id: "7", type: "activity", title: "活动"),
            L02LiveResult(id: "7", type: "club", title: "俱乐部"),
            L02LiveResult(id: "7", type: "merchant", title: "店")
        ].map { L02Live.result($0) }
        #expect(rows.map { $0.page } == ["topic-detail", "activity-detail", "club-detail", "poi-detail"])
        #expect(rows.map { $0.label.text(.zh) } == ["主题", "活动", "俱乐部", "商家"])
        #expect(rows.allSatisfy { $0.item == "7" })
        #expect(Set(rows.map { $0.id }).count == 4)
        // A live row shows no price it was not sent.
        #expect(rows.allSatisfy { $0.price == nil })
    }

    /// search-results: the filter sheet's date and price choices become the request; untouched limits are not sent.
    @Test func searchResultsFilterBecomesTheRequest() {
        var filter = L02Filter()
        let plain = L02Live.query(keyword: "  外滩 ", categoryID: nil, filter: filter)
        #expect(plain == L02LiveSearchQuery(keyword: "外滩"))

        filter.date = "1"
        filter.minPrice = 50
        filter.maxPrice = 200
        let today = L02Live.query(keyword: "", categoryID: 3, filter: filter)
        #expect(today.startDay == Self.day(0))
        #expect(today.endDay == Self.day(0))
        #expect(today.minPrice == 50)
        #expect(today.maxPrice == 200)
        #expect(today.categoryID == 3)

        filter.date = "2"
        let tomorrow = L02Live.query(keyword: "", categoryID: nil, filter: filter)
        #expect(tomorrow.startDay == Self.day(1))
        #expect(tomorrow.endDay == Self.day(1))

        // 自选日期: a day that is no real date is left out instead of sent.
        filter.date = "3"
        filter.start = "2026-12-30"
        filter.end = "下周"
        let custom = L02Live.query(keyword: "", categoryID: nil, filter: filter)
        #expect(custom.startDay == "2026-12-30")
        #expect(custom.endDay == nil)
    }

    /// search-results: the filter pill names every narrowing choice, and an untouched filter names none.
    @Test func searchResultsFilterSummaryNamesTheChoices() {
        var filter = L02Filter()
        #expect(!filter.isNarrow)
        #expect(filter.summary(.zh).isEmpty)
        filter.date = "1"
        filter.minPrice = 50
        filter.maxPrice = 200
        filter.recent = false
        #expect(filter.isNarrow)
        #expect(filter.summary(.zh) == "今天 · ¥50–200 · 不限时间")
        #expect(filter.summary(.en) == "Today · ¥50–200 · Any time")
        var category = L02Filter()
        category.category = "咖啡"
        #expect(category.isNarrow)
        #expect(category.summary(.zh) == "咖啡")
    }

    // MARK: navigation (every page)

    /// All pages: a row push opens the named page with the row's id, and a row without an id sends no params.
    @Test func aRowPushOpensThePageWithItsID() {
        let session = L02Session(pageID: "search-results", state: "normal")
        #expect(session.pageID == "search-results")
        session.open("topic-detail", item: "7")
        #expect(session.stack.count == 2)
        #expect(session.pageID == "topic-detail")
        #expect(session.stack.last?.params == ["id": "7"])
        #expect(session.stack.last?.state == "normal")
        #expect(session.route == "topic-detail")
        session.open("square", item: "")
        #expect(session.pageID == "square")
        #expect(session.stack.last?.params == [:])
        session.open("merchant-intro", state: "applied")
        #expect(session.stack.last?.state == "applied")
        #expect(session.stack.last?.params == [:])
    }

    /// All pages: back leaves the pushed page for the one below, and a state change stays on the same page.
    @Test func backReturnsToThePageBelow() {
        let session = L02Session(pageID: "activity-list", state: "error")
        session.open("activity-detail", item: "12")
        let below = session.stack[0].token
        session.pop(animated: false)
        #expect(session.stack.count == 1)
        #expect(session.pageID == "activity-list")
        #expect(session.stack[0].token == below)
        session.replaceState("normal")
        #expect(session.stack.count == 1)
        #expect(session.stack.last?.state == "normal")
        #expect(session.pageID == "activity-list")
    }

    // MARK: notifications

    /// notifications: deleting a row removes it and 撤销 puts it back in the same place, unread dot included.
    @Test func notificationsDeleteCanBeUndoneInPlace() throws {
        let session = L02Session(pageID: "notifications", state: "normal")
        session.notices = [Self.notice("a", unread: false), Self.notice("b", unread: true), Self.notice("c", unread: false)]
        #expect(session.unread == 1)
        session.removeNotice("b")
        #expect(session.notices.map { $0.id } == ["a", "c"])
        #expect(session.unread == 0)
        let undo = try #require(session.undo)
        #expect(undo.message == L02Copy.noticeDeleted)
        undo.restore()
        #expect(session.notices.map { $0.id } == ["a", "b", "c"])
        #expect(session.unread == 1)
        // Removing a row that is not there changes nothing.
        session.removeNotice("zz")
        #expect(session.notices.count == 3)
    }

    /// notifications: 标为已读 clears one dot, 全部已读 clears the bell badge.
    @Test func notificationsReadClearsTheBadge() {
        let session = L02Session(pageID: "notifications", state: "normal")
        session.notices = [Self.notice("a", unread: true), Self.notice("b", unread: true), Self.notice("c", unread: true)]
        #expect(session.unread == 3)
        session.markRead("b")
        #expect(session.unread == 2)
        #expect(session.notices.first { $0.id == "b" }?.unread == false)
        session.markRead("zz")
        #expect(session.unread == 2)
        session.markAllRead()
        #expect(session.unread == 0)
        #expect(session.notices.count == 3)
    }

    // MARK: city-picker

    /// city-picker: a picked city goes first in 最近, without repeats, and at most four are kept.
    @Test func cityPickerRecentCitiesNewestFirst() {
        let kept = L02MCRecent.cities
        defer { L02MCRecent.cities = kept }
        L02MCRecent.cities = ["杭州市", "苏州市"]
        #expect(L02MCRecent.push("上海市") == ["上海市", "杭州市", "苏州市"])
        #expect(L02MCRecent.push("苏州市") == ["苏州市", "上海市", "杭州市"])
        _ = L02MCRecent.push("北京市")
        #expect(L02MCRecent.push("广州市") == ["广州市", "北京市", "苏州市", "上海市"])
        #expect(L02MCRecent.cities.count == 4)
    }

    // MARK: my-likes

    /// my-likes: like and comment counts read 999, 1,284, 1.2万 / 12K and 150万 / 1.5M.
    @Test func myLikesCountsAreShortened() {
        #expect(L02Format.social(999, lang: .zh) == "999")
        #expect(L02Format.social(1_284, lang: .zh) == "1,284")
        #expect(L02Format.social(1_284, lang: .en) == "1,284")
        #expect(L02Format.social(10_000, lang: .zh) == "1万")
        #expect(L02Format.social(12_345, lang: .zh) == "1.2万")
        #expect(L02Format.social(12_345, lang: .en) == "12K")
        #expect(L02Format.social(125_000, lang: .en) == "125K")
        #expect(L02Format.social(1_500_000, lang: .zh) == "150万")
        #expect(L02Format.social(1_500_000, lang: .en) == "1.5M")
    }

    // MARK: u3-allin5 discover2 (12-26)

    /// LATE L02-1: a row deleted on notifications stays out of a reload in the undo window, and 撤销 after
    /// such a reload brings it back once, not twice.
    @Test func deletedNoticeStaysOutOfAReloadAndUndoRestoresItOnce() {
        let session = L02Session(pageID: "notifications", state: "normal")
        let kept = Self.notice("a", unread: false)
        let gone = Self.notice("b", unread: true)
        session.notices = [kept]
        session.pendingNoticeHides.insert("b")
        session.notices = session.liveNotices([kept, gone])
        #expect(session.notices.map(\.id) == ["a"])
        session.restoreNotice(gone, at: 1)
        session.restoreNotice(gone, at: 1)
        #expect(session.notices.map(\.id) == ["a", "b"])
        #expect(session.pendingNoticeHides.isEmpty)
    }
}

// MARK: u3-allin10 discover (12-26): scanned player links the scan router leaves out

struct AllIn10DiscoverScanTests {
    @Test func ticketPassOpensTicketDetail() {
        let link: L02SCPlayerLink? = L02SCPlayerLink("chein://ticket/42")
        #expect(link == L02SCPlayerLink(page: "ticket-detail", params: ["id": "42"]))
        #expect(L02SCPlayerLink(" chengyin://ticket/7 ")?.params == ["id": "7"])
    }

    @Test func roamCodeOpensRoam() {
        #expect(L02SCPlayerLink("chein://roam/go") == L02SCPlayerLink(page: "roam", params: [:]))
    }

    @Test func otherFormsStayInvalid() {
        let rejected: [String] = [
            "chein://ticket/0", "chein://ticket/012", "chein://ticket/-3", "chein://ticket/k1", "chein://ticket/4/5",
            "chein://ticket/4?x=1", "chein://ticket/4#a", "chein://roam/stop", "https://example.invalid/ticket/4",
            "chein://club/7", "hello",
        ]
        for raw in rejected {
            #expect(L02SCPlayerLink(raw) == nil, "\(raw)")
        }
    }
}

// MARK: u3-allin13 discover (12-26): the Universal Link forms of the ticket pass and roam code, scanned

struct AllIn13DiscoverScanTests {
    @Test func appLinkTicketOpensTicketDetailOnTheVerifiedDomainOnly() {
        let domain: String = "links.example.com"
        #expect(L02SCPlayerLink("https://links.example.com/app/ticket/42", appLinkDomain: domain)
                == L02SCPlayerLink(page: "ticket-detail", params: ["id": "42"]))
        #expect(L02SCPlayerLink("https://LINKS.example.com/app/roam/go", appLinkDomain: domain)
                == L02SCPlayerLink(page: "roam", params: [:]))
        // Without a configured domain, or on another one, the https form opens nothing.
        #expect(L02SCPlayerLink("https://links.example.com/app/ticket/42", appLinkDomain: nil) == nil)
        #expect(L02SCPlayerLink("https://other.example.com/app/ticket/42", appLinkDomain: domain) == nil)
    }

    @Test func otherAppLinkFormsStayInvalid() {
        let domain: String = "links.example.com"
        let rejected: [String] = [
            "https://links.example.com/ticket/4", "https://links.example.com/app/ticket/0",
            "https://links.example.com/app/ticket/4/5", "https://links.example.com/app/ticket/4?x=1",
            "https://links.example.com/app/ticket/", "https://links.example.com/app/roam/stop",
            "https://links.example.com:8443/app/ticket/4", "http://links.example.com/app/ticket/4",
            "https://links.example.com/app/club/7",
        ]
        for raw in rejected {
            #expect(L02SCPlayerLink(raw, appLinkDomain: domain) == nil, "\(raw)")
        }
        #expect(L02SCPlayerLink.domain("bad domain") == nil)
        #expect(L02SCPlayerLink.domain(" Links.Example.com ") == "links.example.com")
    }
}

// MARK: u3-allin13 discover (12-26): English counts

struct AllIn13DiscoverEnglishCountTests {
    @Test func oneIsSingularOthersPlural() {
        #expect(L02Format.en(1, "result") == "1 result")
        #expect(L02Format.en(0, "result") == "0 results")
        #expect(L02Format.en(12, "theme") == "12 themes")
        #expect(L02Format.en(2, "reply", "replies") == "2 replies")
    }
}
