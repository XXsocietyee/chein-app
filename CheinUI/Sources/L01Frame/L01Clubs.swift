import CheinDesign
import Combine
import SwiftUI

private func clubLine(_ club: L01Fixtures.Club) -> CheinCopy {
    let groups = club.groups == 1 ? "upcoming group" : "upcoming groups"
    return CheinCopy(
        zh: "\(club.members) 位成员 · \(club.groups) 个近期团",
        en: "\(club.members) members · \(club.groups) \(groups)"
    )
}

/// Stand-in for each club's cover photo; the blurred page background follows it.
private func clubTint(_ club: L01Fixtures.Club) -> Color {
    switch club.id {
    case "c1": CheinColor.accent
    case "c2": CheinColor.warning
    case "c3": CheinColor.success
    default: CheinColor.accent
    }
}

/// 俱乐部 root (`proto/pages/core/roots.js` id 'clubs', backgrounds from zz-bg.js, long-press from zz-ix.js,
/// pull-to-refresh from zz-flow.js, card zoom from proto.js).
struct ClubsPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    private var tab: Int { min(max(session.clubsTab, 0), 2) }

    private func clubs(for tab: Int) -> [L01Fixtures.Club] {
        switch tab {
        case 1: return Array(L01Fixtures.clubs.prefix(1))
        case 2: return Array(L01Fixtures.clubs.reversed())
        default: return L01Fixtures.clubs
        }
    }

    /// zz-bg.js: the background is the visible tab's top club; loading/empty/signed-out keep the page default (first club).
    private var ambientTint: Color {
        if state == "normal", let top = clubs(for: tab).first { return clubTint(top) }
        return clubTint(L01Fixtures.clubs[0])
    }

    var body: some View {
        L01ClubsPullScroll {
            VStack(alignment: .leading, spacing: 0) {
                L01RootChrome(title: CheinCopy(zh: "俱乐部", en: "Clubs")) {
                    L01IconButton(system: "bell", label: CheinCopy(zh: "通知", en: "Notifications")) { session.open("notifications") }
                    L01IconButton(system: "magnifyingglass", label: CheinCopy(zh: "搜索", en: "Search")) { session.open("search") }
                }
                if state == "signed-out" {
                    L01ClubsSignedOut(detail: CheinCopy(zh: "登录后加入俱乐部、参加近期团", en: "Sign in to join clubs and upcoming groups"))
                } else {
                    L01ClubsTabs(
                        titles: [
                            CheinCopy(zh: "推荐", en: "Recommended"),
                            CheinCopy(zh: "我加入的", en: "Joined"),
                            CheinCopy(zh: "附近", en: "Nearby")
                        ],
                        index: $session.clubsTab
                    )
                    .padding(.top, CheinRadius.xs)
                    createRow
                    pane
                        .id(tab)
                        .transition(.opacity)
                }
            }
        }
        .background(alignment: .top) { ambient }
    }

    // MARK: sections

    private var ambient: some View {
        GeometryReader { geo in
            RadialGradient(
                colors: [ambientTint.opacity(0.42), ambientTint.opacity(0.12), Color.clear],
                center: .top,
                startRadius: 0,
                endRadius: max(geo.size.width, 1) * 1.1
            )
            .blur(radius: CheinSpace.sectionTop)
            .frame(height: geo.size.height * 0.7)
            .animation(CheinMotion.sheet, value: tab)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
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
        .padding(.top, CheinSpace.side + CheinRadius.xs / 2)
        .padding(.bottom, CheinRadius.s + CheinRadius.xs / 4)
    }

    @ViewBuilder
    private var pane: some View {
        VStack(alignment: .leading, spacing: 0) {
            if tab == 1 && state != "empty" && state != "loading" {
                HStack(alignment: .center, spacing: CheinSpace.side) {
                    L01Text(CheinCopy(zh: "已加入 1 个俱乐部", en: "In 1 club"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                    Spacer(minLength: CheinSpace.side)
                    L01InlineButton(title: CheinCopy(zh: "管理我的俱乐部", en: "Manage my clubs")) { session.open("club-mine") }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinRadius.s)
            }
            if state == "loading" {
                L01ClubsSkeleton(kind: .cards)
            } else if state == "empty" {
                empty
            } else {
                VStack(spacing: CheinRadius.s + CheinRadius.xs / 4) {
                    ForEach(clubs(for: tab)) { club in
                        L01ClubsCard(club: club)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L01Hold(make: { session.cardHoldMenu(page: "club-detail") }) {
            Button {
                session.consumeTap { session.open("club-detail", fromCard: true) }
            } label: {
                ZStack(alignment: .bottomLeading) {
                    cover
                    VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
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
                        .foregroundStyle(CheinColor.textSecondary)
                        L01Text(club.free ? CheinCopy(zh: "免费加入", en: "Free to join") : CheinCopy(zh: "需申请", en: "Apply to join"))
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
                .overlay(alignment: .topTrailing) { cityChip }
                .clipShape(CheinRadius.continuous(CheinRadius.card))
                .contentShape(CheinRadius.continuous(CheinRadius.card))
            }
            .buttonStyle(L01PressStyle(scale: 0.98))
            .padding(.horizontal, CheinSpace.side)
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text(CheinCopy(zh: "长按查看更多操作", en: "Touch and hold for more actions").text(lang)))
    }

    private var cover: some View {
        let tint = clubTint(club)
        return ZStack {
            LinearGradient(
                colors: [tint.opacity(0.75), tint.opacity(0.28), CheinColor.surface],
                startPoint: .topTrailing,
                endPoint: .bottomLeading
            )
            LinearGradient(
                stops: [
                    .init(color: Color.clear, location: 0.45),
                    .init(color: CheinColor.ground.opacity(0.42), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .accessibilityHidden(true)
    }

    private var cityChip: some View {
        HStack(spacing: CheinRadius.xs / 2) {
            Image(systemName: "mappin")
                .font(.chein(.caption))
                .accessibilityHidden(true)
            L01Text(club.city)
        }
        .font(.chein(.caption, weight: .semibold))
        .foregroundStyle(CheinColor.textPrimary)
        .padding(.horizontal, CheinRadius.s)
        .padding(.vertical, CheinRadius.xs / 2)
        .background(.ultraThinMaterial, in: Capsule())
        .padding(CheinRadius.s)
    }
}
