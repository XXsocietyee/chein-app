import CheinAssets
import CheinDesign
import CheinRoute
import Combine
import SwiftUI

private func clubLine(_ club: L01Fixtures.Club) -> CheinCopy {
    let groups = club.groups == 1 ? "upcoming group" : "upcoming groups"
    return CheinCopy(
        zh: "\(club.members) 位成员 · \(club.groups) 个近期团",
        en: "\(club.members) \(club.members == 1 ? "member" : "members") · \(club.groups) \(groups)"
    )
}

/// 俱乐部 root (`proto/pages/core/roots.js` id 'clubs', backgrounds from zz-bg.js, long-press from zz-ix.js,
/// pull-to-refresh from zz-flow.js, card zoom from proto.js).
struct ClubsPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    /// Live clubs (L01FrameData); nil while no provider is registered (previews, CheinHost, tests).
    @State private var live: CheinLoad<L01LiveClubs>? = nil
    @State private var liveSignedIn = true
    @State private var reloads = 0

    private var tab: Int { min(max(session.clubsTab, 0), 2) }

    /// The prototype state, or the one the live read answers.
    private var shown: String {
        guard let live else { return state }
        if !liveSignedIn { return "signed-out" }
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
            city: club.city.isEmpty ? L01Fixtures.city : CheinCopy(zh: club.city, en: club.city),
            members: club.members,
            groups: club.groups,
            free: club.free
        )
        card.coverURL = club.coverURL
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

    /// zz-bg.js: the background is the visible tab's top club picture; loading/empty/signed-out keep the page
    /// default (`bg: data.clubs[0].img`).
    private var ambientPicture: String {
        if shown == "normal", let top = clubs(for: tab).first { return top.picture }
        return L01Fixtures.clubs[0].picture
    }

    private func load() async {
        guard let provider = L01Live.provider else {
            live = nil
            return
        }
        liveSignedIn = provider.l01IsSignedIn
        guard liveSignedIn else {
            live = .empty
            return
        }
        if live == nil { live = .loading }
        let result = await provider.l01Clubs()
        guard !Task.isCancelled else { return }
        live = result
    }

    var body: some View {
        L01ClubsPullScroll(onRefresh: { reloads += 1 }) {
            VStack(alignment: .leading, spacing: 0) {
                L01RootChrome(title: CheinCopy(zh: "俱乐部", en: "Clubs")) {
                    L01IconButton(system: "bell", label: CheinCopy(zh: "通知", en: "Notifications")) { session.open("notifications") }
                        .background(.ultraThinMaterial, in: Circle())
                    L01IconButton(system: "magnifyingglass", label: CheinCopy(zh: "搜索", en: "Search")) { session.open("search") }
                        .background(.ultraThinMaterial, in: Circle())
                }
                if shown == "signed-out" {
                    L01ClubsSignedOut(
                        title: CheinCopy(zh: "登录后查看我的俱乐部", en: "Log in to view my clubs"),
                        detail: CheinCopy(zh: "登录后可查看我的俱乐部", en: "Log in to view my clubs")
                    )
                } else if shown == "denied" {
                    L01ClubsStateBox(
                        symbol: "lock.fill",
                        title: CheinCopy(zh: "当前身份不能查看俱乐部", en: "Your current role can't view the club"),
                        actionTitle: CheinCopy(zh: "重试", en: "Retry")
                    ) { session.setState("clubs", "normal") }
                } else if shown == "error" {
                    // State gap (create area): the club list request can fail; one forward action.
                    L01ClubsTabs(
                        titles: [
                            CheinCopy(zh: "推荐", en: "Recommended"),
                            CheinCopy(zh: "我加入的", en: "Joined"),
                            CheinCopy(zh: "附近", en: "Nearby")
                        ],
                        index: $session.clubsTab
                    )
                    .padding(.top, CheinSpace.side)
                    if live != nil {
                        // Live read failed: same layout as the prototype error (tabs + error, no create row).
                        failed
                    } else {
                        L01ClubsStateBox(
                            symbol: "exclamationmark.triangle",
                            title: CheinCopy(zh: "俱乐部列表加载失败", en: "Club list failed to load"),
                            detail: CheinCopy(zh: "俱乐部列表加载失败，请重试", en: "Couldn't load the club list. Retry."),
                            actionTitle: CheinCopy(zh: "重试", en: "Retry")
                        ) {
                            session.setState("clubs", "normal")
                        }
                    }
                } else {
                    L01ClubsTabs(
                        titles: [
                            CheinCopy(zh: "推荐", en: "Recommended"),
                            CheinCopy(zh: "我加入的", en: "Joined"),
                            CheinCopy(zh: "附近", en: "Nearby")
                        ],
                        index: $session.clubsTab
                    )
                    .padding(.top, CheinSpace.side)
                    if shown == "refreshing" {
                        L01HomeNotice(
                            text: CheinCopy(zh: "正在更新俱乐部", en: "Updating clubs"),
                            symbol: "arrow.triangle.2.circlepath",
                            tone: CheinColor.textSecondary
                        )
                        .padding(.horizontal, CheinSpace.side)
                    }
                    if shown == "merchant-city" {
                        L01HomeNotice(
                            text: CheinCopy(zh: "同城范围暂未确认", en: "The same-city range isn't confirmed yet"),
                            symbol: "exclamationmark.triangle.fill",
                            tone: CheinColor.warning,
                            actionTitle: CheinCopy(zh: "重试", en: "Retry")
                        ) { session.setState("clubs", "merchant") }
                        .padding(.horizontal, CheinSpace.side)
                        L01Text(CheinCopy(zh: "网络异常，同城范围暂未确认", en: "Network error. The same-city range isn't confirmed yet."))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .padding(.horizontal, CheinSpace.side)
                            .padding(.bottom, CheinRadius.s)
                    }
                    if !merchantPane { createRow }
                    pane
                        .id(tab)
                        .transition(.opacity)
                }
            }
        }
        .padding(.top, -15)
        .background(alignment: .top) { ambient }
        .task(id: reloads) { await load() }
    }

    // MARK: sections

    private var ambient: some View {
        L01BAmbient(picture: ambientPicture)
    }

    private var merchantPane: Bool {
        live == nil && (shown == "merchant" || shown == "merchant-empty" || shown == "merchant-city")
    }

    private var listedClubs: [L01Fixtures.Club] {
        if merchantPane { return shown == "merchant-empty" ? [] : clubs(for: 2) }
        return clubs(for: tab)
    }

    private var createRow: some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            L01Text(CheinCopy(zh: "创建你自己的俱乐部", en: "Start your own club"))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            Spacer(minLength: CheinSpace.side)
            L01InlineButton(title: CheinCopy(zh: "创建俱乐部", en: "Create club")) { session.open("club-create") }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .padding(.bottom, 10)
    }

    @ViewBuilder
    private var pane: some View {
        VStack(alignment: .leading, spacing: 0) {
            if tab == 1 && shown == "normal" && !merchantPane && !clubs(for: 1).isEmpty {
                HStack(alignment: .center, spacing: CheinSpace.side) {
                    L01Text(joinedLine(clubs(for: 1).count))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                    Spacer(minLength: CheinSpace.side)
                    L01InlineButton(title: CheinCopy(zh: "管理我的俱乐部", en: "Manage my clubs")) { session.open("club-mine") }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinRadius.s)
            }
            if shown == "loading" {
                L01ClubsSkeleton(kind: .cards)
            } else if shown == "error" {
                failed
            } else if shown == "merchant-empty" {
                L01ClubsStateBox(
                    symbol: "person.2",
                    title: CheinCopy(zh: "本城还没有俱乐部", en: "No clubs in this city yet")
                )
            } else if shown == "empty" || listedClubs.isEmpty {
                empty
            } else {
                VStack(spacing: CheinRadius.s + CheinRadius.xs / 4) {
                    ForEach(listedClubs) { club in
                        L01ClubsCard(club: club, joined: tab == 1)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func joinedLine(_ count: Int) -> CheinCopy {
        CheinCopy(zh: "已加入 \(count) 个俱乐部", en: count == 1 ? "In 1 club" : "In \(count) clubs")
    }

    /// A failed live read: one forward action, retry.
    private var failed: some View {
        let message: String
        if case .failed(let text)? = live { message = text } else { message = "" }
        let copy = L01Live.failedCopy(message)
        return L01ClubsStateBox(
            symbol: "wifi.exclamationmark",
            title: CheinCopy(zh: "俱乐部加载失败", en: "Couldn't load clubs"),
            detail: CheinCopy(zh: copy.zh, en: copy.en),
            actionTitle: CheinCopy(zh: "重试", en: "Retry")
        ) { reloads += 1 }
    }

    private var empty: some View {
        let titles = [
            CheinCopy(zh: "还没有推荐的俱乐部", en: "No recommended clubs yet"),
            CheinCopy(zh: "你还没加入俱乐部", en: "You haven't joined a club yet"),
            CheinCopy(zh: "附近还没有俱乐部", en: "No clubs nearby yet")
        ]
        let details = [
            CheinCopy(zh: "换个城市看看，或者自己创建一个", en: "Try another city, or create your own"),
            CheinCopy(zh: "去推荐里找一个感兴趣的加入", en: "Find one you like in Recommended"),
            CheinCopy(zh: "创建一个，邀请朋友一起玩", en: "Create one and invite friends to play")
        ]
        let current = tab
        return L01ClubsStateBox(
            symbol: "person.2",
            title: titles[current],
            detail: details[current],
            actionTitle: current == 1 ? CheinCopy(zh: "去看推荐", en: "See recommended") : CheinCopy(zh: "创建俱乐部", en: "Create club")
        ) {
            if current == 1 {
                withAnimation(CheinMotion.push) { session.clubsTab = 0 }
                session.toast(CheinCopy(zh: "切到推荐", en: "Switched to Recommended"))
            } else {
                session.open("club-create")
            }
        }
    }
}

/// `ui.seg(…, 'wide')` (cy-tabs wide): equal cells, 15 pt labels, a 44 pt bar with a hairline under it and an
/// underline that hugs the selected label and slides across with an overshooting spring (roots.js placeThumb).
private struct L01ClubsTabs: View {
    let titles: [CheinCopy]
    @Binding var index: Int
    @Environment(\.cheinLang) private var lang
    @Namespace private var underline

    var body: some View {
        HStack(spacing: 0) {
            ForEach(titles.indices, id: \.self) { i in
                Button {
                    guard index != i else { return }
                    withAnimation(CheinMotion.pop) { index = i }
                } label: {
                    Text(titles[i].text(lang))
                        .font(.chein(.subhead, weight: index == i ? .bold : .semibold))
                        .foregroundStyle(index == i ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.center)
                        .padding(.vertical, CheinRadius.s)
                        .overlay(alignment: .bottom) {
                            if index == i {
                                Capsule()
                                    .fill(CheinColor.textPrimary)
                                    .frame(height: CheinRadius.xs * 0.375)
                                    .matchedGeometryEffect(id: "bar", in: underline)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .bottom)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L01ClubsTabPress())
                .accessibilityAddTraits(index == i ? .isSelected : [])
            }
        }
        .overlay(alignment: .bottom) { L01ClubsHairline() }
        .cheinHaptic(.selection, trigger: index)
    }
}

/// `.seg button:active { opacity: .62 }`.
private struct L01ClubsTabPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.62 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// `.pcard.club-card`: 204 pt photo card, city chip top-right, caption bottom-left over a bottom shade,
/// press scale .98, tap zooms into club-detail, long-press lifts it with the glass menu.
private struct L01ClubsCard: View {
    let club: L01Fixtures.Club
    /// 我加入的: the viewer is already a member, so the join terms chip is not shown.
    var joined = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L01Hold(make: { session.cardHoldMenu(page: "club-detail", params: ["id": club.id]) }) {
            Button {
                session.consumeTap { session.open("club-detail", params: ["id": club.id], fromCard: true) }
            } label: {
                ZStack(alignment: .bottomLeading) {
                    cover
                    VStack(alignment: .leading, spacing: 5) {
                        if typeSize.isAccessibilitySize {
                            cityChip
                                .frame(maxWidth: .infinity, alignment: .trailing)
                                .padding(.top, CheinRadius.s)
                        }
                        L01Text(club.name)
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .multilineTextAlignment(.leading)
                        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs / 2) {
                            Image(systemName: "person.2")
                                .font(.chein(.caption))
                                .accessibilityHidden(true)
                            L01Text(clubLine(club))
                                .multilineTextAlignment(.leading)
                        }
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.8))
                        L01Text(joined ? CheinCopy(zh: "已加入", en: "Joined") : club.free ? CheinCopy(zh: "免费加入", en: "Free to join") : CheinCopy(zh: "需申请", en: "Apply to join"))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .padding(.horizontal, CheinRadius.s)
                            .padding(.vertical, CheinRadius.xs / 2)
                            .background(.ultraThinMaterial, in: Capsule())
                            .padding(.top, CheinRadius.xs)
                    }
                    .padding(.horizontal, CheinRadius.s + CheinRadius.xs / 4)
                    .padding(.bottom, CheinRadius.s)
                }
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3 + CheinSpace.side + 2, alignment: .bottomLeading)
                .overlay(alignment: .topTrailing) {
                    if !typeSize.isAccessibilitySize { cityChip }
                }
                .clipShape(CheinRadius.continuous(CheinRadius.card))
                .contentShape(CheinRadius.continuous(CheinRadius.card))
            }
            .buttonStyle(L01CardTap())
            .padding(.horizontal, CheinSpace.side)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("club.card")
        .accessibilityHint(Text(CheinCopy(zh: "长按查看更多操作", en: "Touch and hold for more actions").text(lang)))
    }

    /// `.pcard` background-image (the club's own cover, aspect-fill) under `::after` 0 → 45% clear → 42% black.
    private var cover: some View {
        ZStack {
            L01LivePicture(local: club.picture, url: club.coverURL)
            // The progressive blur redraws the bundled picture, so it only belongs over that picture.
            if L01LivePicture.remoteURL(club.coverURL) == nil {
                L01APictureBlur(picture: club.picture)
            }
            LinearGradient(
                stops: [
                    .init(color: Color.clear, location: 0.45),
                    .init(color: CheinColor.settingsGround.opacity(0.42), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .accessibilityHidden(true)
    }

    private var cityChip: some View {
        HStack(spacing: CheinRadius.xs / 2) {
            L01APin(style: .caption)
            L01Text(club.city)
        }
        .font(.chein(.caption, weight: .semibold))
        .foregroundStyle(CheinColor.textPrimary)
        // `.chip`: 3 × 9 padding on rgba(255,255,255,.12) — a faint wash, not a frosted material.
        .padding(.horizontal, 9)
        .padding(.vertical, 3)
        .background(CheinColor.textPrimary.opacity(0.12), in: Capsule())
        .padding(typeSize.isAccessibilitySize ? 0 : CheinRadius.s)
    }
}
