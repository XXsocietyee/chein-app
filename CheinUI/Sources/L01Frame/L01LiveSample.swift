#if DEBUG
import CheinDesign
import CheinRoute
import Foundation
import SwiftUI

/// Pictures for 27 (12-24): the REAL live views of the frame's tabs with scripted, real-looking answers, as host
/// states `home@live`, `roam@live`, `clubs@live`, `post-feed@live`, `template@live` and `me@live`. Debug only; the app
/// never shows it. No real person, address or place data: names and texts are made up, pictures are bundled samples.
struct L01LiveSampleRoot: View {
    static let pages: Set<String> = ["home", "roam", "clubs", "post-feed", "template", "me"]

    static func isLiveState(page: String, state: String) -> Bool {
        guard pages.contains(page) else { return false }
        return page == "roam" ? (state == "live-tab" || state == "live-signed-out") : state == "live"
    }
    let page: String
    /// `roam@live-signed-out`: the same scripted answers for a guest (no account, no passport read), on 漫游护照.
    let guest: Bool
    @EnvironmentObject private var session: L01Session

    init(page: String, guest: Bool = false) {
        self.page = page
        self.guest = guest
        // Set before the page builds its state, so it reads the scripted provider like the app reads its own.
        L01Live.scripted = guest ? L01LiveSample.guest : L01LiveSample.shared
    }

    var body: some View {
        Group {
            switch page {
            case "home": HomePage(state: "normal")
            case "roam": RoamPage(state: "normal")
            case "clubs": ClubsPage(state: "normal")
            case "post-feed": PostFeedPage(state: "normal")
            case "template": TemplateRoot(state: "normal")
            default: MeRoot(state: "normal")
            }
        }
        .cheinCurrentAccount(guest ? nil : L01CurrentAccount(id: 9001, nickname: "夜行者"))
        .onAppear { if guest && page == "roam" { session.roamTab = 1 } }
        .onDisappear { L01Live.scripted = nil }
    }
}

@MainActor
final class L01LiveSample: L01FrameData {
    static let shared = L01LiveSample()
    static let guest = L01LiveSample(signedIn: false)

    let l01IsSignedIn: Bool

    init(signedIn: Bool = true) {
        l01IsSignedIn = signedIn
    }

    func l01Clubs() async -> CheinLoad<L01LiveClubs> {
        let clubs = [
            L01LiveClub(id: "5101", name: "城市夜行社", city: "", members: 128, groups: 2, free: true, coverURL: "home-search/club.jpg"),
            L01LiveClub(id: "5102", name: "胶片散步", city: "", members: 46, groups: 0, free: false, coverURL: "city-camera.jpg"),
            L01LiveClub(id: "5103", name: "周末寻味", city: "", members: 312, groups: 1, free: true, coverURL: "home-search/friends.jpg")
        ]
        return .loaded(L01LiveClubs(recommended: clubs, joined: [clubs[0]], nearby: Array(clubs.suffix(2))))
    }

    func l01Posts() async -> CheinLoad<[L01LivePost]> { .loaded(posts(mine: false)) }

    func l01OwnPosts(more: Bool) async -> CheinLoad<L01LiveOwnPosts> {
        .loaded(L01LiveOwnPosts(rows: Array(posts(mine: true).prefix(2)), hasMore: false))
    }

    private func posts(mine: Bool) -> [L01LivePost] {
        [
            L01LivePost(id: "7101", author: mine ? "夜行者" : "老城漫游者", topic: "城市夜行社", createTime: "2026-12-23 21:40:00",
                        body: "第三站的灯比上周亮了一点，拍到了想要的那张。", likes: 24, comments: 3, reposts: 1, verified: false,
                        photoURLs: ["fe-night.jpg"], avatarURL: nil, authorID: mine ? 9001 : 9102, mine: mine),
            L01LivePost(id: "7102", author: mine ? "夜行者" : "胶片小满", topic: nil, createTime: "2026-12-22 18:05:00",
                        body: "周末的散步路线整理好了，四个点位，一个小时走完。", likes: 9, comments: 0, reposts: 0, verified: true,
                        photoURLs: [], avatarURL: nil, authorID: mine ? 9001 : 9103, mine: mine),
            L01LivePost(id: "7103", author: "寻味小队", topic: "周末寻味", createTime: "2026-12-20 12:30:00",
                        body: "巷子里那家面馆还在，排队二十分钟。", likes: 51, comments: 12, reposts: 4, verified: false,
                        photoURLs: ["city-camera.jpg", "home-search/fog.jpg"], avatarURL: nil, authorID: 9104)
        ]
    }

    func l01Templates() async -> CheinLoad<L01LiveTemplates> {
        let themes = [
            L01LiveTemplate(id: "6101", title: "夜色街区", sub: "4 个点位", tagZh: "主题", tagEn: "Theme", metaZh: "1 小时",
                            metaEn: "1 h", coverURL: "shanghai-slice.jpg", categoryIDs: ["1"]),
            L01LiveTemplate(id: "6102", title: "老街寻味", sub: "5 个点位", tagZh: "主题", tagEn: "Theme", metaZh: "2 小时",
                            metaEn: "2 h", coverURL: "flavor-tour.jpg", categoryIDs: ["2"])
        ]
        let games = [
            L01LiveTemplate(id: "6201", title: "城市寻宝", sub: "单人", tagZh: "玩法", tagEn: "Game", metaZh: "30 分钟",
                            metaEn: "30 min", coverURL: "home-search/fog.jpg", quick: true)
        ]
        return .loaded(L01LiveTemplates(themes: themes, games: games,
                                        chips: [L01LiveChip(id: "1", name: "夜游"), L01LiveChip(id: "2", name: "美食")]))
    }

    func l01Roam() async -> CheinLoad<L01LiveRoam> {
        let activities = [
            L01LiveActivity(id: "8101", title: "周五夜行", startDate: "2026-12-26 19:30:00", place: "老城街区",
                            distanceMeters: 850, coverURL: "home-search/shop.jpg"),
            L01LiveActivity(id: "8102", title: "胶片散步", startDate: "2026-12-27 14:00:00", place: "河边步道",
                            distanceMeters: 2300, coverURL: "home-search/route-ph.jpg")
        ]
        return .loaded(L01LiveRoam(tickets: [], activities: activities))
    }

    func l01Month() async -> CheinLoad<L01LiveMonth> {
        .loaded(L01LiveMonth(year: 2026, month: 12, today: 23, daysInMonth: 31, routes: 3, places: 7, stamps: 4,
                             items: [L01LiveMonthItem(id: "r1", title: "夜色街区", day: 20, month: 12)], partial: false))
    }

    func l01Profile() async -> CheinLoad<L01LiveProfile> {
        .loaded(L01LiveProfile(level: 6, city: "杭州", following: 18, followers: 42, intro: "喜欢在城市里慢慢走。",
                               joinDate: "2026-08-02", streakDays: 5, experience: 1280, points: 360, pointsRank: 27,
                               badgeCount: 4,
                               orders: [L01LiveOrderCard(id: "o-1", title: "夜色街区", coverURL: "shanghai-slice.jpg", startDate: "2026-12-12",
                                                         amount: 68, status: CheinCopy(zh: "已完成", en: "Completed"))],
                               stamps: 4))
    }

    func l01Passport() async -> CheinLoad<L01LivePassport> {
        .loaded(L01LivePassport(trips: 3, shops: 7, days: 12, kilometers: 23.4, streakDays: 5, level: 6, experience: 1280))
    }

    func l01HomeSection(_ section: L01HomeSection, city: String?) async -> CheinLoad<[L01LiveHomeCard]> {
        switch section {
        case .recommended:
            return .loaded([
                L01LiveHomeCard(id: "6101", isActivity: false, title: "夜色街区", eyebrow: "主题", place: "杭州", stops: 4),
                L01LiveHomeCard(id: "6102", isActivity: false, title: "老街寻味", eyebrow: "主题", place: "杭州", stops: 5)
            ])
        case .nearby:
            return .loaded([
                L01LiveHomeCard(id: "6102", isActivity: false, title: "老街寻味", eyebrow: "主题", place: "杭州", stops: 5),
                L01LiveHomeCard(id: "6104", isActivity: false, title: "桥下来信", eyebrow: "主题", place: "杭州", productType: 1, stops: 6)
            ])
        case .upcoming:
            return .loaded([
                L01LiveHomeCard(id: "8101", isActivity: true, title: "周五夜行", eyebrow: "城市夜行社", time: "12月26日 19:30")
            ])
        }
    }

    func l01HomeFeed(activities: Bool, page: Int) async -> CheinLoad<L01LiveHomePage> {
        guard page == 1 else { return .empty }
        let cards = activities
            ? [L01LiveHomeCard(id: "8102", isActivity: true, title: "胶片散步", eyebrow: "胶片散步", time: "12月27日 14:00")]
            : [L01LiveHomeCard(id: "6103", isActivity: false, title: "河边慢走", eyebrow: "主题", place: "杭州", stops: 3)]
        return .loaded(L01LiveHomePage(cards: cards, hasMore: false))
    }

    func l01HomeCounts() async -> L01LiveHomeCounts { L01LiveHomeCounts(unread: 2, tickets: 1) }

    func l01StampTotal() async -> CheinLoad<Int> { .loaded(4) }

    func l01StampSeals(limit: Int) async -> CheinLoad<L01LiveStampSeals> {
        .loaded(L01LiveStampSeals(total: 4, captions: ["夜色街区", "老街", "河边", "面馆"]))
    }

    func l01HelpEntryOpen(_ route: String) -> Bool { true }
}
#endif
