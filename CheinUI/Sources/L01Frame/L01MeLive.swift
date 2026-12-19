import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// MARK: - 主页, signed in (proto/pages/core/roots.js `me` layout over `L01FrameData.l01Profile()`)
//
// Same order as the prototype: avatar + name + Lv + city · streak, 关注 / 粉丝 counters, the white 票夹 pill, then the
// 我的 / 成就 / 帖文 / 关于 tabs. Numbers the server did not send read "—"; the page never paints sample values.

struct L01MeLive: View {
    let account: L01CurrentAccount
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @State private var live: CheinLoad<L01LiveProfile> = .loading
    @State private var ticketTaps = 0

    private var profile: L01LiveProfile? {
        if case .loaded(let value) = live { return value }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            stats
            ticketButton
            L01MeTabs(
                titles: [
                    CheinCopy(zh: "我的", en: "Profile"),
                    CheinCopy(zh: "成就", en: "Achievements"),
                    CheinCopy(zh: "帖文", en: "Posts"),
                    CheinCopy(zh: "关于", en: "About")
                ],
                index: $session.meTab
            )
            Rectangle()
                .fill(CheinColor.textPrimary.opacity(0.1))
                .frame(height: 0.5)
                .padding(.horizontal, CheinSpace.side)
                .accessibilityHidden(true)
            Group {
                if case .failed = live {
                    L01TplStateBox(
                        symbol: "exclamationmark.triangle",
                        title: CheinCopy(zh: "加载失败", en: "Couldn't load"),
                        detail: CheinCopy(zh: "主页没有加载出来，检查网络后重试", en: "Your profile didn't load. Check your connection and try again."),
                        actionTitle: CheinCopy(zh: "重试", en: "Retry")
                    ) { Task { await load() } }
                    .padding(.top, CheinSpace.side)
                } else {
                    switch session.meTab {
                    case 1: achievements
                    case 2: posts
                    case 3: about
                    default: mine
                    }
                }
            }
            .id(session.meTab)
            .transition(.opacity)
            .padding(.bottom, CheinSpace.rowHeight * 2)
        }
        .task(id: account.id) { await load() }
    }

    private func load() async {
        guard let provider = L01Live.provider else {
            live = .failed(message: "")
            return
        }
        if profile == nil { live = .loading }
        let result = await provider.l01Profile()
        guard !Task.isCancelled else { return }
        live = result
    }

    // MARK: header

    private func number(_ value: Int?) -> String {
        if case .loading = live { return "…" }
        return value.map { "\($0)" } ?? "—"
    }

    private var levelLine: CheinCopy {
        let level = number(profile?.level)
        return CheinCopy(zh: "Lv.\(level) 城市探索者", en: "Lv.\(level) City explorer")
    }

    private var placeLine: CheinCopy? {
        let city = profile?.city
        let streak = profile?.streakDays
        switch (city, streak) {
        case let (city?, streak?): return CheinCopy(zh: "\(city) · 连续探索 \(streak) 天", en: "\(city) · \(streak)-day streak")
        case let (city?, nil): return CheinCopy(zh: city, en: city)
        case let (nil, streak?): return CheinCopy(zh: "连续探索 \(streak) 天", en: "\(streak)-day streak")
        default: return nil
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: CheinRadius.s + 2) {
            Button { session.open("profile-edit") } label: {
                L01CurrentAvatar(size: L01MeSize.avatar)
                    .overlay(Circle().stroke(CheinColor.accent, lineWidth: 2))
                    .overlay(alignment: .topTrailing) {
                        Image(systemName: "pencil")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: CheinRadius.l - 2, height: CheinRadius.l - 2)
                            .background(.ultraThinMaterial, in: Circle())
                            .offset(x: CheinRadius.xs * 0.75, y: -CheinRadius.xs * 0.75)
                            .accessibilityHidden(true)
                    }
                    .padding(CheinRadius.xs * 0.75)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L01PressStyle())
            .accessibilityLabel(Text(CheinCopy(zh: "编辑资料", en: "Edit profile").text(lang)))
            Button { session.open("user-profile-self") } label: {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    L01Text(account.displayName)
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    L01Text(levelLine)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                    if let placeLine {
                        HStack(alignment: .center, spacing: CheinRadius.xs / 2) {
                            L01APin(style: .caption)
                            L01Text(placeLine)
                        }
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                    }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs * 0.75)
        .padding(.bottom, CheinRadius.m)
    }

    private var stats: some View {
        HStack(spacing: 0) {
            stat(number(profile?.following), CheinCopy(zh: "关注", en: "Following")) { session.open("follow-list") }
            Rectangle()
                .fill(CheinColor.textPrimary.opacity(0.12))
                .frame(width: 0.5, height: CheinSpace.cta)
                .accessibilityHidden(true)
            stat(number(profile?.followers), CheinCopy(zh: "粉丝", en: "Followers")) { session.open("follow-list", params: ["tab": "1"]) }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.m)
    }

    private func stat(_ value: String, _ label: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: CheinRadius.xs / 4) {
                Text(verbatim: value)
                    .font(.chein(.title2, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
                L01Text(label)
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L01PressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(value) \(label.text(lang))"))
        .accessibilityAddTraits(.isButton)
    }

    private var ticketButton: some View {
        Button {
            ticketTaps += 1
            session.open("ticket-wallet")
        } label: {
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: "ticket.fill").accessibilityHidden(true)
                Text(CheinCopy(zh: "票夹", en: "Tickets").text(lang))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(.chein(.body, weight: .semibold))
            .foregroundStyle(CheinColor.primaryText)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(CheinColor.primaryFill, in: Capsule())
        }
        .buttonStyle(L01PressStyle(scale: 0.98))
        .cheinHaptic(.medium, trigger: ticketTaps)
        .accessibilityIdentifier("me.tickets")
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.m)
    }

    // MARK: 我的

    private var mine: some View {
        VStack(alignment: .leading, spacing: 0) {
            L01TplSectionHead(title: CheinCopy(zh: "我的订单", en: "My orders"), top: CheinSpace.titleToContent) {
                session.open("order-list")
            }
            orders
            L01MeGroup {
                L01MeCell(symbol: "qrcode.viewfinder", title: CheinCopy(zh: "扫一扫", en: "Scan code")) { session.open("scan-entry") }
                L01MeDivider()
                L01MeCell(symbol: "ticket", title: CheinCopy(zh: "优惠券", en: "Coupons")) { session.open("coupon-wallet") }
                L01MeDivider()
                L01MeCell(symbol: "folder", title: CheinCopy(zh: "我的项目", en: "My projects")) { session.open("my-projects") }
            }
            .padding(.top, CheinSpace.titleToContent)
        }
    }

    @ViewBuilder
    private var orders: some View {
        switch live {
        case .loading:
            L01TplSkeletonBlock(height: L01MeSize.orderHeight)
                .frame(width: L01MeSize.orderWidth)
                .padding(.horizontal, CheinSpace.side)
        case .loaded(let value) where !(value.orders ?? []).isEmpty:
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinRadius.s + 2) {
                    ForEach(value.orders ?? []) { order in
                        orderCard(order)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, CheinSpace.side, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
        default:
            L01TplStateBox(
                symbol: "ticket",
                title: CheinCopy(zh: "还没有订单", en: "No orders yet"),
                detail: CheinCopy(zh: "去发现一个感兴趣的主题吧", en: "Discover a theme you like"),
                actionTitle: CheinCopy(zh: "去逛逛", en: "Browse")
            ) { session.open("topic-list") }
        }
    }

    private func orderCard(_ order: L01LiveOrderCard) -> some View {
        Button { session.open("order-detail", params: ["id": order.id], fromCard: true) } label: {
            ZStack(alignment: .bottomLeading) {
                CheinColor.surface
                L01LiveCoverOverlay(url: order.coverURL)
                LinearGradient(
                    stops: [
                        .init(color: Color.clear, location: 0.45),
                        .init(color: CheinColor.settingsGround.opacity(0.42), location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .accessibilityHidden(true)
                Text(verbatim: order.title.isEmpty ? "—" : order.title)
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinRadius.s)
            }
            .frame(width: L01MeSize.orderWidth, height: L01MeSize.orderHeight)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            .contentShape(CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L01CardTap())
    }

    // MARK: 成就

    private var achievements: some View {
        VStack(alignment: .leading, spacing: 0) {
            levelCard
                .padding(.top, CheinRadius.s)
            HStack(alignment: .top, spacing: CheinRadius.s - 2) {
                L01MeTile(
                    title: CheinCopy(zh: "积分", en: "Points"),
                    value: CheinCopy(zh: number(profile?.points), en: number(profile?.points)),
                    note: CheinCopy(zh: "积分明细", en: "Points history"),
                    spoken: CheinCopy(zh: "积分 \(number(profile?.points))", en: "\(number(profile?.points)) points")
                ) { session.open("points-history") }
                L01MeTile(
                    title: CheinCopy(zh: "排行榜", en: "Leaderboard"),
                    value: profile?.pointsRank.map { CheinCopy(zh: "第 \($0) 名", en: "#\($0)") } ?? CheinCopy(zh: "未上榜", en: "Not ranked"),
                    note: CheinCopy(zh: "积分排名", en: "Points rank"),
                    spoken: profile?.pointsRank.map { CheinCopy(zh: "排行榜第 \($0) 名", en: "Leaderboard rank \($0)") } ?? CheinCopy(zh: "还没有上榜", en: "Not ranked yet")
                ) { session.open("leaderboard") }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinRadius.s + 2)
            L01MeGroup {
                L01MeCell(
                    symbol: "star",
                    title: CheinCopy(zh: "徽章墙", en: "Badge wall"),
                    sub: profile?.badgeCount.map { CheinCopy(zh: "已获得 \($0) 枚", en: "Earned \($0)") }
                ) { session.open("badges") }
                L01MeDivider()
                L01MeCell(symbol: "medal", title: CheinCopy(zh: "漫游护照", en: "Roam passport")) { session.open("roam-passport") }
                L01MeDivider()
                L01MeCell(
                    symbol: "sparkles",
                    title: CheinCopy(zh: "成长中心", en: "Growth"),
                    sub: CheinCopy(zh: "等级、经验与连续探索", en: "Level, XP, and streak")
                ) { session.open("growth") }
            }
            .padding(.top, CheinRadius.s)
        }
    }

    private var levelCard: some View {
        let streak = profile?.streakDays ?? 0
        let marks = lang == .en ? ["M", "T", "W", "T", "F", "S", "S"] : ["一", "二", "三", "四", "五", "六", "日"]
        return VStack(alignment: .leading, spacing: CheinRadius.s - 2) {
            L01Text(CheinCopy(zh: "Lv.\(number(profile?.level))", en: "Lv.\(number(profile?.level))"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            Text(verbatim: number(profile?.experience) + (lang == .en ? " XP" : " EXP"))
                .font(.chein(.caption))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textSecondary)
            HStack(spacing: CheinRadius.xs * 0.75) {
                ForEach(marks.indices, id: \.self) { i in
                    let on = i < min(7, streak)
                    VStack(spacing: CheinRadius.xs / 2) {
                        Text(on ? "✓" : "")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .frame(width: L01MeSize.day, height: L01MeSize.day)
                            .background(on ? CheinColor.warning : CheinColor.textPrimary.opacity(0.1), in: Circle())
                        Text(marks[i])
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            L01Text(CheinCopy(zh: "🔥 连续探索 \(number(profile?.streakDays)) 天", en: "🔥 \(number(profile?.streakDays))-day streak"))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [CheinColor.accent.opacity(0.32), CheinColor.accent.opacity(0.14)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: CheinRadius.continuous(CheinRadius.card)
        )
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.s + 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(
            zh: "等级 \(number(profile?.level))，\(number(profile?.experience)) 经验，连续探索 \(number(profile?.streakDays)) 天",
            en: "Level \(number(profile?.level)), \(number(profile?.experience)) XP, \(number(profile?.streakDays))-day streak"
        ).text(lang)))
    }

    // MARK: 帖文

    private var posts: some View {
        L01TplStateBox(
            symbol: "bubble.left.and.bubble.right",
            title: CheinCopy(zh: "我的帖文", en: "My posts"),
            detail: CheinCopy(zh: "发布过的帖文在个人主页里", en: "Your published posts are on your public profile"),
            actionTitle: CheinCopy(zh: "查看", en: "View")
        ) { session.open("user-profile-self") }
        .padding(.top, CheinSpace.side)
    }

    // MARK: 关于

    private var joined: CheinCopy? {
        guard let raw = profile?.joinDate, raw.count >= 7,
              let year = Int(raw.prefix(4)), let month = Int(raw.dropFirst(5).prefix(2)) else { return nil }
        return CheinCopy(zh: "\(year) 年 \(month) 月", en: "\(month)/\(year)")
    }

    private var about: some View {
        let intro = profile?.intro ?? ""
        return VStack(alignment: .leading, spacing: CheinRadius.s) {
            L01MeGroup {
                L01MeCell(
                    title: CheinCopy(zh: "个人简介", en: "Bio"),
                    sub: intro.isEmpty ? CheinCopy(zh: "还没有填写简介", en: "No bio yet") : CheinCopy(zh: intro, en: intro)
                ) { session.open("profile-edit") }
                L01MeDivider()
                L01MeCell(
                    title: CheinCopy(zh: "常驻城市", en: "Home city"),
                    value: profile?.city.map { CheinCopy(zh: $0, en: $0) } ?? CheinCopy(zh: "—", en: "—"),
                    chevron: false
                )
                if let joined {
                    L01MeDivider()
                    L01MeCell(title: CheinCopy(zh: "加入城瘾", en: "Joined Chein"), value: joined, chevron: false)
                }
            }
        }
        .padding(.top, CheinRadius.s)
    }
}
