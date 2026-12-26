import CheinAssets
import CheinDesign
import CheinRoute
import Combine
import SwiftUI

/// 俱乐部 root (`proto/pages/core/roots.js` id 'clubs', backgrounds from zz-bg.js, long-press from zz-ix.js,
/// pull-to-refresh from zz-flow.js, card zoom from proto.js).
struct ClubsPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Live clubs (L01FrameData); nil while no provider is registered (previews, CheinHost, tests).
    @State private var live: CheinLoad<L01LiveClubs>? = nil
    @State private var liveSignedIn = true
    @Environment(\.l01Account) private var account
    /// Whose clubs are shown (nil: a guest's).
    @State private var shownFor: Int?
    @State private var reloads = 0

    init(state: String) {
        self.state = state
        // Live: the first frame is the loading state, never the sample.
        _live = State(initialValue: L01Live.firstFrame(state))
    }

    private var tab: Int { min(max(session.clubsTab, 0), 2) }

    /// The prototype state, or the one the live read answers.
    private var shown: String {
        guard let live else { return state }
        switch live {
        case .loading: return "loading"
        case .empty: return "empty"
        case .failed: return "error"
        case .loaded(let value): return value.isEmpty ? "empty" : "normal"
        }
    }

    private static func card(_ club: L01LiveClub) -> L01Fixtures.Club {
        var card = L01Fixtures.Club(
            id: club.id,
            name: CheinCopy(zh: club.name, en: club.name),
            city: CheinCopy(zh: club.city, en: club.city),
            members: club.members,
            // Unknown is -1, as the counts of a feed card.
            groups: club.groups ?? -1,
            free: club.free
        )
        card.cover = .live(url: club.coverURL, none: L01Pictures.clubCoverDefault)
        return card
    }

    private func clubs(for tab: Int) -> [L01Fixtures.Club] {
        if case .loaded(let value)? = live {
            switch tab {
            case 1: return value.joined.map(ClubsPage.card)
            case 2: return value.nearby.map(ClubsPage.card)
            default: return value.recommended.map(ClubsPage.card)
            }
        }
        switch tab {
        case 1: return Array(L01Fixtures.clubs.prefix(1))
        case 2: return Array(L01Fixtures.clubs.reversed())
        default: return L01Fixtures.clubs
        }
    }

    /// A pull, or coming back from a pushed page, keeps the shown clubs when the new read fails (`L01PullKeep`).
    @discardableResult
    private func load() async -> Bool {
        guard let provider = L01Live.provider else {
            live = nil
            return true
        }
        liveSignedIn = provider.l01IsSignedIn
        let person = account.account?.id
        // The clubs of another person leave at once; 重试 shows that it reads.
        if person != shownFor || live == nil || L01PullKeep.isFailed(live) { live = .loading }
        shownFor = person
        let result = await provider.l01Clubs()
        // Cancelled (page left): nothing to say. An answer for the person before is dropped.
        guard !Task.isCancelled, person == shownFor else { return true }
        if L01PullKeep.keepsShown(live, after: result) { return false }
        live = result
        switch result {
        case .loaded, .empty: return true
        case .loading, .failed: return false
        }
    }

    /// Pull to refresh: reads again and answers whether the read came back (no provider: the sample page, true).
    private func refresh() async -> Bool {
        guard L01Live.provider != nil else { return true }
        return await load()
    }

    /// zzz-a1-roots-1219f.js: 推荐 / 我加入的 / 附近, or 同城 / 附近 for the merchant role.
    private var tabTitles: [String] {
        let titles = merchantPane
            ? [CheinCopy(zh: "同城", en: "This city"), CheinCopy(zh: "附近", en: "Nearby")]
            : [CheinCopy(zh: "推荐", en: "Recommended"), CheinCopy(zh: "我加入的", en: "Joined"), CheinCopy(zh: "附近", en: "Nearby")]
        return titles.map { $0.text(lang) }
    }

    private var tabs: some View {
        CheinPaperSegmented(
            tabTitles,
            selection: Binding(
                get: { merchantPane ? min(tab, 1) : tab },
                set: { next in session.clubsTab = next }
            )
        )
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
    }

    var body: some View {
        L01ClubsPullScroll(onRefresh: { await refresh() }, failure: CheinCopy(zh: "俱乐部加载失败", en: "Couldn't load clubs")) {
            VStack(alignment: .leading, spacing: 0) {
                // zzz-a1-roots-1219f.js d.nav: 搜索, then ＋ (创建俱乐部 / 成为主理人); the merchant role has no ＋.
                L01RootChrome(title: CheinCopy(zh: "俱乐部", en: "Clubs")) {
                    L01IconButton(system: "magnifyingglass", label: CheinCopy(zh: "搜索", en: "Search")) { session.open("search") }
                        .background(.ultraThinMaterial, in: Circle())
                    // club-links-1224: where hosting is closed the menu has no row, so the ＋ goes with it.
                    if !merchantPane && !createMenu.items.isEmpty {
                        L01IconButton(system: "plus", label: CheinCopy(zh: "新建", en: "New")) { session.menu = createMenu }
                            .cheinMenuSource()
                            .background(.ultraThinMaterial, in: Circle())
                    }
                }
                if shown == "signed-out" {
                    // Reference clubs@signed-out: the people glyph, the title and 登录 only.
                    L01ClubsSignedOut(
                        title: CheinCopy(zh: "登录后查看俱乐部", en: "Sign in to view clubs"),
                        symbol: "person.2.fill"
                    )
                } else if shown == "denied" {
                    L01TabState(
                        symbol: "lock.fill",
                        title: CheinCopy(zh: "当前身份不能查看俱乐部", en: "Your current role can't view clubs"),
                        actionTitle: CheinCopy(zh: "重试", en: "Retry")
                    ) { session.setState("clubs", "normal") }
                } else if shown == "error" {
                    tabs
                    if live != nil {
                        failed
                    } else {
                        L01TabState(
                            symbol: "wifi.slash",
                            title: CheinCopy(zh: "加载失败", en: "Couldn't load"),
                            detail: CheinCopy(zh: "检查网络后重试", en: "Check your connection and try again"),
                            actionTitle: CheinCopy(zh: "重试", en: "Retry")
                        ) {
                            session.setState("clubs", "normal")
                        }
                    }
                } else {
                    if shown == "refreshing" { updating }
                    tabs
                    if shown == "merchant-city" {
                        CheinSealList([
                            CheinSealRowModel(
                                id: "merchant-city",
                                lead: .icon("exclamationmark.triangle.fill", tint: L01ClubsTone.warnTile),
                                title: CheinCopy(zh: "同城范围未确认", en: "Couldn't confirm your city").text(lang),
                                subtitle: AnyView(Text(CheinCopy(zh: "点按重试", en: "Tap to retry").text(lang))),
                                dense: true
                            ) { session.setState("clubs", "merchant") }
                        ])
                        .padding(.horizontal, CheinSpace.side - CheinSealMetric.side)
                        .padding(.top, CheinSpace.side + CheinRadius.xs / 2)
                    }
                    pane
                        .id(tab)
                        .transition(.opacity)
                }
            }
        }
        .padding(.top, -15)
        .background { CheinSealTone.ground.ignoresSafeArea() }
        .task(id: "\(reloads) \(account.account?.id ?? 0)") { await load() }
    }

    /// `.a1-upd`: a small spinner and 更新中… above the tabs.
    private var updating: some View {
        HStack(spacing: CheinRadius.xs) {
            ProgressView()
                .controlSize(.mini)
                .tint(CheinSealTone.ink2)
            L01Text(CheinCopy(zh: "更新中…", en: "Updating…"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinSealTone.ink2)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, CheinRadius.xs)
        .accessibilityElement(children: .combine)
    }

    private var createMenu: L01Menu {
        let titles: [String: CheinCopy] = [
            "club-create": CheinCopy(zh: "创建俱乐部", en: "Create club"),
            "club-apply": CheinCopy(zh: "成为主理人", en: "Become a host")
        ]
        return L01Menu(
            title: CheinCopy(zh: "俱乐部", en: "Clubs"),
            items: L01ClubHosting.menuPages(open: L01Live.clubHostingOpen).compactMap { (page: String) -> L01MenuItem? in
                guard let title = titles[page] else { return nil }
                return L01MenuItem(title: title) { session.open(page) }
            }
        )
    }

    // MARK: sections

    /// 推荐 while its directory could not be read (the other tabs were).
    private var recommendedUnread: Bool {
        if case .loaded(let value)? = live { return tab == 0 && !value.recommendedRead }
        return false
    }

    private var merchantPane: Bool {
        live == nil && (shown == "merchant" || shown == "merchant-empty" || shown == "merchant-city")
    }

    private var listedClubs: [L01Fixtures.Club] {
        if merchantPane { return shown == "merchant-empty" ? [] : clubs(for: 2) }
        return clubs(for: tab)
    }

    /// Sample distances of the 附近 rows (prototype `['0.8', '1.6', '2.9']`); live clubs carry none.
    private func distance(_ index: Int) -> String? {
        guard live == nil else { return nil }
        let km = ["0.8", "1.6", "2.9"]
        return index < km.count ? km[index] : nil
    }

    private func membersCopy(_ club: L01Fixtures.Club) -> CheinCopy {
        CheinCopy(zh: "\(club.members) 位成员", en: "\(club.members) \(club.members == 1 ? "member" : "members")")
    }

    /// 我加入的: 会员, and its events only when the server said something about them.
    static func memberLine(groups: Int) -> CheinCopy {
        if groups < 0 { return CheinCopy(zh: "会员", en: "Member") }
        return CheinCopy(
            zh: groups > 0 ? "会员 · \(groups) 个近期活动" : "会员 · 暂无活动",
            en: groups > 0 ? "Member · \(groups) upcoming" : "Member · no events yet"
        )
    }

    /// The events part of a club card; nil when the server said nothing about them.
    static func eventsLine(groups: Int) -> CheinCopy? {
        if groups < 0 { return nil }
        return groups > 0
            ? CheinCopy(zh: "\(groups) 个近期活动", en: "\(groups) upcoming \(groups == 1 ? "event" : "events")")
            : CheinCopy(zh: "暂无活动", en: "No events yet")
    }

    private func termsCopy(_ club: L01Fixtures.Club) -> CheinCopy {
        club.free ? CheinCopy(zh: "免费加入", en: "Free to join") : CheinCopy(zh: "需申请", en: "Apply to join")
    }

    /// `A1.row` for a club: 56 pt cover, name, one grey line.
    private func clubRow(_ club: L01Fixtures.Club, sub: CheinCopy) -> CheinSealRowModel {
        CheinSealRowModel(
            id: club.id,
            lead: .picture(AnyView(L01LivePicture(club.cover, sample: club.picture, title: club.name.text(lang), symbol: "person.3"))),
            title: club.name.text(lang),
            subtitle: AnyView(Text(sub.text(lang)))
        ) {
            session.open("club-detail", params: ["id": club.id])
        }
    }

    /// The `.a1-list` panes (我加入的, 附近, both merchant tabs), inset to the 16 pt page margin.
    private func list(_ rows: [CheinSealRowModel]) -> some View {
        CheinSealList(rows)
            .padding(.horizontal, CheinSpace.side - CheinSealMetric.side)
            .padding(.top, CheinSpace.side + CheinRadius.xs / 2)
    }

    @ViewBuilder
    private var pane: some View {
        VStack(alignment: .leading, spacing: 0) {
            // QA-206: a guest browses 推荐 (the public directory); 我加入的 / 附近 ask to sign in.
            if live != nil && !liveSignedIn && tab != 0 {
                L01ClubsSignedOut(
                    title: CheinCopy(zh: "登录后查看俱乐部", en: "Sign in to view clubs"),
                    detail: CheinCopy(zh: "登录后可查看我的俱乐部", en: "Sign in to see your clubs")
                )
            } else if shown == "loading" {
                L01ClubsSkeleton(kind: .clubCards)
                    .padding(.top, CheinSpace.side)
            } else if shown == "error" || recommendedUnread {
                failed
            } else if shown == "merchant-empty" {
                L01TabState(
                    symbol: merchantTab == 1 ? "mappin.and.ellipse" : "person.2",
                    title: merchantTab == 1 ? CheinCopy(zh: "附近还没有俱乐部", en: "No clubs nearby yet") : CheinCopy(zh: "本城还没有俱乐部", en: "No clubs in this city yet")
                )
            } else if shown == "empty" || listedClubs.isEmpty {
                empty
            } else if merchantPane || tab != 0 {
                list(rows)
            } else {
                VStack(spacing: L01ClubsMetric.cardGap) {
                    ForEach(Array(listedClubs.enumerated()), id: \.element.id) { i, club in
                        L01ClubsCard(club: club, index: i)
                    }
                }
                .padding(.top, CheinSpace.titleToContent)
                .padding(.bottom, CheinRadius.s)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The list panes: 同城 / 附近 for the merchant role, 我加入的 (+ 管理我的俱乐部) and 附近 for players.
    private var rows: [CheinSealRowModel] {
        let items = listedClubs
        if merchantPane && merchantTab == 0 {
            return items.map { club in
                let members = membersCopy(club)
                let terms = termsCopy(club)
                return clubRow(club, sub: CheinCopy(zh: "\(members.zh) · \(terms.zh)", en: "\(members.en) · \(terms.en)"))
            }
        }
        if merchantPane || tab == 2 {
            var out: [CheinSealRowModel] = []
            for (i, club) in items.enumerated() {
                out.append(clubRow(club, sub: nearbyLine(club, index: i)))
            }
            return out
        }
        var out: [CheinSealRowModel] = items.map { club in
            clubRow(club, sub: ClubsPage.memberLine(groups: club.groups))
        }
        out.append(CheinSealRowModel(
            id: "club-mine",
            lead: .icon("gearshape.fill", tint: CheinSealTone.tileStone),
            title: CheinCopy(zh: "管理我的俱乐部", en: "Manage my clubs").text(lang),
            dense: true
        ) { session.open("club-mine") })
        return out
    }

    private var merchantTab: Int { min(tab, 1) }

    private func nearbyLine(_ club: L01Fixtures.Club, index: Int) -> CheinCopy {
        if let km = distance(index) {
            return CheinCopy(zh: "\(km) km · \(membersCopy(club).zh)", en: "\(km) km · \(membersCopy(club).en)")
        }
        // A live club without a city shows its members only, never a sample city.
        if club.city.zh.isEmpty { return membersCopy(club) }
        return CheinCopy(zh: "\(membersCopy(club).zh) · \(club.city.zh)", en: "\(membersCopy(club).en) · \(club.city.en)")
    }

    /// A failed live read: one forward action, retry.
    private var failed: some View {
        let message: String
        if case .failed(let text)? = live { message = text } else { message = "" }
        let copy = L01Live.failedCopy(message)
        return L01TabState(
            symbol: "wifi.exclamationmark",
            title: CheinCopy(zh: "俱乐部加载失败", en: "Couldn't load clubs"),
            detail: CheinCopy(zh: copy.zh, en: copy.en),
            actionTitle: CheinCopy(zh: "重试", en: "Retry")
        ) {
            live = .loading
            reloads += 1
        }
    }

    private var empty: some View {
        let titles = [
            CheinCopy(zh: "还没有俱乐部", en: "No clubs yet"),
            CheinCopy(zh: "你还没加入俱乐部", en: "You haven't joined a club yet"),
            CheinCopy(zh: "附近还没有俱乐部", en: "No clubs nearby yet")
        ]
        let details = [
            CheinCopy(zh: "换个城市看看，或者自己创建一个", en: "Try another city, or create your own"),
            CheinCopy(zh: "去推荐里找一个感兴趣的加入", en: "Find one you like in Recommended"),
            CheinCopy(zh: "创建一个，邀请朋友一起玩", en: "Create one and invite friends to play")
        ]
        let current = tab
        // club-links-1224: where creating is closed, 推荐 and 附近 keep their title and offer nothing (附近's line asks
        // to create one, so it goes too); 我加入的 keeps 去看推荐.
        let action: L01ClubHosting.EmptyAction? = L01ClubHosting.emptyAction(tab: current, open: L01Live.clubHostingOpen)
        return L01TabState(
            symbol: "person.2.fill",
            title: titles[current],
            // Reference clubs@empty (推荐): title and 创建俱乐部 only.
            detail: current == 0 || (current == 2 && action == nil) ? nil : details[current],
            actionTitle: action.map { (shown: L01ClubHosting.EmptyAction) -> CheinCopy in
                shown == .recommended ? CheinCopy(zh: "去看推荐", en: "See recommended") : CheinCopy(zh: "创建俱乐部", en: "Create club")
            },
            action: action.map { (shown: L01ClubHosting.EmptyAction) -> () -> Void in
                return {
                    if shown == .recommended {
                        withAnimation(reduceMotion ? nil : CheinMotion.push) { session.clubsTab = 0 }
                    } else {
                        session.open("club-create")
                    }
                }
            }
        )
    }
}

/// club-links-1224: the 俱乐部 root's ways to host a club, by `L01FrameData.l01ClubHostingOpen`. Pure, so open and
/// closed are tested without a view.
enum L01ClubHosting {
    /// The ＋ menu's pages: 创建俱乐部 and 成为主理人 while open; none where closed (the ＋ is hidden then).
    static func menuPages(open: Bool) -> [String] { open ? ["club-create", "club-apply"] : [] }

    enum EmptyAction: Equatable {
        case recommended
        case create
    }

    /// The empty state's one action: 去看推荐 on 我加入的 (tab 1); 创建俱乐部 on 推荐 / 附近 only while open.
    static func emptyAction(tab: Int, open: Bool) -> EmptyAction? {
        if tab == 1 { return .recommended }
        return open ? .create : nil
    }
}

/// Prototype geometry of `.a1-clubcard` (zzz-a1-roots-1219f.js).
private enum L01ClubsMetric {
    /// `.a1-clubcard .cv{height:196px}`.
    static let cover: CGFloat = 196
    /// `.a1-clubcard+.a1-clubcard{margin-top:28px}`.
    static let cardGap: CGFloat = 28
    /// `A1.seal(…, { z: 40 })`, `right:14px;bottom:-14px`.
    static let seal: CGFloat = 40
    static let sealInset: CGFloat = 14
    static let rotations: [Double] = [-6, 5, -3]
}

enum L01ClubsTone {
    /// `tint: '#9A5B00'` on the merchant 同城 warning row.
    static let warnTile = CheinColor.strong
}

/// `.a1-clubcard`: a 196 pt cover (radius 20) with the club's 朱印 overlapping its lower-right edge, then name
/// (20 bold), members · upcoming events · join-terms dot under it. Press scale, tap zooms into club-detail,
/// long-press lifts it with the menu.
private struct L01ClubsCard: View {
    let club: L01Fixtures.Club
    let index: Int
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang



    private var membersCopy: CheinCopy {
        CheinCopy(zh: "\(club.members) 位成员", en: "\(club.members) \(club.members == 1 ? "member" : "members")")
    }

    var body: some View {
        L01Hold(make: { session.cardHoldMenu(page: "club-detail", params: ["id": club.id]) }) {
            Button {
                session.consumeTap { session.open("club-detail", params: ["id": club.id]) }
            } label: {
                VStack(alignment: .leading, spacing: 0) {
                    L01LivePicture(club.cover, sample: club.picture, title: club.name.text(lang), symbol: "person.3")
                        .frame(maxWidth: .infinity)
                        .frame(height: L01ClubsMetric.cover)
                        .background(CheinSealTone.raised)
                        .clipShape(RoundedRectangle(cornerRadius: CheinSealMetric.group, style: .continuous))
                        .overlay(alignment: .bottomTrailing) {
                            CheinSeal(
                                String(club.name.text(lang).prefix(1)),
                                size: L01ClubsMetric.seal,
                                rotation: L01ClubsMetric.rotations[index % L01ClubsMetric.rotations.count]
                            )
                            .shadow(color: Color.black.opacity(0.35), radius: 7, y: 6)
                            .offset(x: -L01ClubsMetric.sealInset, y: L01ClubsMetric.sealInset)
                        }
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                        L01Text(club.name)
                            .font(.chein(.title3, weight: .bold))
                            .foregroundStyle(CheinSealTone.ink)
                            .multilineTextAlignment(.leading)
                            .padding(.trailing, L01ClubsMetric.seal)
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: CheinRadius.s) { metaLine }
                            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) { metaLine }
                        }
                    }
                    .padding(.top, L01ClubsMetric.sealInset)
                    .padding(.horizontal, CheinRadius.xs / 2)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(L01CardTap())
            .padding(.horizontal, CheinSpace.side)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("club.card")
        .accessibilityHint(Text(CheinCopy(zh: "长按查看更多操作", en: "Touch and hold for more actions").text(lang)))
    }

    @ViewBuilder
    private var metaLine: some View {
        L01Text(membersCopy)
            .font(.chein(.subhead))
            .foregroundStyle(CheinSealTone.ink2)
        if let events = ClubsPage.eventsLine(groups: club.groups) {
            L01Text(events)
                .font(.chein(.subhead))
                .foregroundStyle(CheinSealTone.ink2)
        }
        CheinSealDot(
            (club.free ? CheinCopy(zh: "免费加入", en: "Free to join") : CheinCopy(zh: "需申请", en: "Apply to join")).text(lang),
            tone: club.free ? CheinSealTone.jade : CheinSealTone.warn
        )
    }
}
