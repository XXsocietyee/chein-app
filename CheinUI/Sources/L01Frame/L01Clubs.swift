import CheinDesign
import Combine
import SwiftUI

private func clubLine(_ club: L01Fixtures.Club) -> CheinCopy {
    switch club.id {
    case "c1": CheinCopy(zh: "26 位成员 · 3 个近期团", en: "26 members · 3 upcoming groups")
    case "c2": CheinCopy(zh: "58 位成员 · 1 个近期团", en: "58 members · 1 upcoming group")
    case "c3": CheinCopy(zh: "12 位成员 · 0 个近期团", en: "12 members · 0 upcoming groups")
    default: club.name
    }
}

struct ClubsPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L01RootChrome(title: CheinCopy(zh: "俱乐部", en: "Clubs")) {
                    L01IconButton(system: "bell", label: CheinCopy(zh: "通知", en: "Notifications")) { session.open("notifications") }
                    L01IconButton(system: "magnifyingglass", label: CheinCopy(zh: "搜索", en: "Search")) { session.open("search") }
                }
                if state == "signed-out" {
                    L01SignedOut(detail: CheinCopy(zh: "登录后加入俱乐部、参加近期团", en: "Sign in to join clubs and upcoming groups"))
                } else {
                    L01WideTabs(
                        titles: [
                            CheinCopy(zh: "推荐", en: "Recommended"),
                            CheinCopy(zh: "我加入的", en: "Joined"),
                            CheinCopy(zh: "附近", en: "Nearby")
                        ],
                        index: $session.clubsTab
                    )
                    HStack(alignment: .center, spacing: CheinSpace.side) {
                        L01Text(CheinCopy(zh: "创建你自己的俱乐部", en: "Start your own club"))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                        Spacer(minLength: CheinSpace.side)
                        L01InlineButton(title: CheinCopy(zh: "创建俱乐部", en: "Create club")) { session.open("club-create") }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    list
                }
            }
        }
    }

    @ViewBuilder
    private var list: some View {
        if state == "loading" {
            L01Skeleton()
        } else if state == "empty" {
            empty
        } else if session.clubsTab == 1 {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    L01Text(CheinCopy(zh: "已加入 1 个俱乐部", en: "In 1 club"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                    Spacer(minLength: CheinSpace.side)
                    L01InlineButton(title: CheinCopy(zh: "管理我的俱乐部", en: "Manage my clubs")) { session.open("club-mine") }
                }
                .padding(.horizontal, CheinSpace.side)
                if let club = L01Fixtures.clubs.first { card(club) }
            }
        } else {
            let clubs: [L01Fixtures.Club] = session.clubsTab == 2 ? Array(L01Fixtures.clubs.reversed()) : L01Fixtures.clubs
            ForEach(clubs) { club in card(club) }
        }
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
        let tab = min(session.clubsTab, 2)
        return L01Empty(title: titles[tab], detail: details[tab], actionTitle: tab == 1 ? CheinCopy(zh: "去看推荐", en: "See recommended") : CheinCopy(zh: "创建俱乐部", en: "Create club")) {
            if tab == 1 {
                session.toast(CheinCopy(zh: "切到推荐", en: "Switched to Recommended"))
            } else {
                session.open("club-create")
            }
        }
    }

    private func card(_ club: L01Fixtures.Club) -> some View {
        L01Hold(make: { session.cardHoldMenu(page: "club-detail") }) {
            Button { session.consumeTap { session.open("club-detail", fromCard: true) } } label: {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L01Text(club.city)
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.vertical, CheinRadius.xs)
                        .background(.ultraThinMaterial, in: Capsule())
                    Spacer(minLength: CheinSpace.side)
                    L01Text(club.name).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                    L01Text(clubLine(club))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    L01Text(club.free ? CheinCopy(zh: "免费加入", en: "Free to join") : CheinCopy(zh: "需申请", en: "Apply to join"))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.vertical, CheinRadius.xs)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3, alignment: .leading)
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
            .buttonStyle(L01PressStyle())
            .padding(.horizontal, CheinSpace.side)
        }
    }
}


