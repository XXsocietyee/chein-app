import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// MARK: - 主页, signed in
//
// Visual spec: handoff/parity-ref-1220/me.png, rendered from proto/integrated-1218 core/zzz-a1-roots-1219f.js `me`
// (Direction A 朱印). Order, top to bottom: centred 96 pt avatar with the coral ring and the 探 seal, 28 pt name,
// `Lv.N 城市探索者 · 城市`, four stat columns (关注 / 粉丝 / 连续探索 天 / 印章 枚), the season stamp strip, the cream 票夹
// capsule, the 我的 / 成就 / 帖文 / 关于 segmented track, then 订单 and 项目 as inset `.a1-list` rows.
// Numbers the server did not send read "—"; the page never paints sample values (those live in #Preview only).

struct L01MeLive: View {
    let account: L01CurrentAccount
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @State private var live: CheinLoad<L01LiveProfile> = .loading
    @State private var ticketTaps = 0

    /// #Preview only: a loaded profile so the canvas shows the reference state without a provider.
    var previewProfile: L01LiveProfile?

    private var profile: L01LiveProfile? {
        if case .loaded(let value) = live { return value }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            CheinPaperStats(stats)
            if let book = profile?.stampBook {
                strip(book).padding(.top, 20)
            }
            ticketButton.padding(.top, 16)
            CheinPaperSegmented(
                [t("我的", "Profile"), t("成就", "Achievements"), t("帖文", "Posts"), t("关于", "About")],
                index: $session.meTab
            )
            .padding(.top, 24)
            Group {
                if case .failed = live {
                    CheinPaperUnavailable(
                        symbol: "wifi.slash",
                        title: t("主页没有加载出来", "Profile didn’t load"),
                        detail: t("检查网络后重试", "Check your connection and retry"),
                        actionTitle: t("重试", "Retry")
                    ) { Task { await load() } }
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
        .task(id: account.id) {
            if let previewProfile {
                live = .loaded(previewProfile)
            } else {
                await load()
            }
        }
    }

    private func t(_ zh: String, _ en: String) -> String { CheinCopy(zh: zh, en: en).text(lang) }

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

    private func number(_ value: Int?) -> String {
        if case .loading = live { return "…" }
        return value.map { "\($0)" } ?? "—"
    }

    // MARK: header (`.a1-me-h`)

    private var subtitle: String {
        let level = t("Lv.\(number(profile?.level)) 城市探索者", "Lv.\(number(profile?.level)) City explorer")
        guard let city = profile?.city else { return level }
        return "\(level) · \(city)"
    }

    private var header: some View {
        VStack(spacing: 0) {
            Button { session.open("profile-edit") } label: {
                L01CurrentAvatar(size: 96)
                    // box-shadow 0 0 0 3px var(--bg), 0 0 0 4.5px rgba(255,111,97,.7)
                    .padding(3)
                    .overlay(Circle().strokeBorder(CheinPaper.coral.opacity(0.7), lineWidth: 1.5).padding(-1.5))
                    .overlay(alignment: .bottomTrailing) {
                        if (profile?.stampBook?.stamped ?? 0) > 0 {
                            CheinPaperSeal("探", size: 30, angle: -8)
                                .offset(x: 6 - 3, y: 2 - 3)
                        }
                    }
                    .padding(1.5)
                    .contentShape(Circle())
            }
            .buttonStyle(L01PressStyle())
            .accessibilityLabel(Text(t("编辑资料", "Edit profile")))
            Button { session.open("user-profile-self") } label: {
                VStack(spacing: 2) {
                    Text(verbatim: account.displayName.text(lang))
                        .font(.chein(.title1, weight: .bold))
                        .foregroundStyle(CheinPaper.ink)
                    Text(verbatim: subtitle)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .padding(.top, 14 - 1.5)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinPaper.side)
        .padding(.bottom, 22)
    }

    /// `A1.stats(…, { cols: 4 })`. 关注 / 粉丝 stay counts: the server has no follow-list route yet.
    private var stats: [CheinPaperStat] {
        let day = lang == .en ? "d" : "天"
        let piece = lang == .en ? "" : "枚"
        let stamps = profile?.stampBook.map { "\($0.stamped)" } ?? number(nil)
        return [
            CheinPaperStat(t("关注", "Following"), value: number(profile?.following)),
            CheinPaperStat(t("粉丝", "Followers"), value: number(profile?.followers)),
            CheinPaperStat(t("连续探索", "Streak"), value: number(profile?.streakDays), unit: day) { session.open("growth") },
            CheinPaperStat(t("印章", "Stamps"), value: stamps, unit: piece) { session.open("roam-passport") }
        ]
    }

    /// `.a1-me-strip`: the first eight seals of the season book, 冬季 · 老城 + n / 12, chevron.
    private func strip(_ book: L01LiveStampBook) -> some View {
        let angles: [Double] = [-6, 4, -3, 7, -4, 3, -7, 5]
        return Button { session.open("roam-passport") } label: {
            HStack(spacing: 12) {
                HStack(spacing: 4) {
                    ForEach(Array(book.seals.prefix(8).enumerated()), id: \.offset) { i, seal in
                        CheinPaperSeal(seal.glyph, size: 24, angle: seal.stamped ? angles[i % angles.count] : 0, stamped: seal.stamped)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: book.title)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                    Text(verbatim: "\(book.stamped) / \(book.seals.count)")
                        .font(.chein(.footnote))
                        .monospacedDigit()
                        .foregroundStyle(CheinPaper.ink2)
                }
                .fixedSize()
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(L01PressStyle(scale: 0.97))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(book.title) \(book.stamped) / \(book.seals.count)"))
        .accessibilityAddTraits(.isButton)
        .padding(.horizontal, CheinPaper.side)
    }

    /// `A1.cta('票夹', …, { icon: 'ticket' })`: the one primary capsule, 54 pt, cream on ink.
    private var ticketButton: some View {
        Button {
            ticketTaps += 1
            session.open("ticket-wallet")
        } label: {
            Label(t("票夹", "Tickets"), systemImage: "ticket.fill")
                .labelStyle(.titleAndIcon)
        }
        .buttonStyle(CheinDockButtonStyle(.primary))
        .frame(minHeight: 54)
        .cheinHaptic(.medium, trigger: ticketTaps)
        .accessibilityIdentifier("me.tickets")
        .padding(.horizontal, CheinPaper.side)
    }

    // MARK: 我的

    private var mine: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperHead(t("订单", "Orders"), more: t("全部", "All")) { session.open("order-list") }
            orders
            CheinPaperHead(t("项目", "Projects"), more: t("管理", "Manage")) { session.open("my-projects") }
                .padding(.top, 32)
            CheinPaperList(radius: CheinPaperMetric.a1Radius) {
                CheinPaperA1Row(lead: .icon("folder.fill", tint: CheinPaper.leadWell), title: t("我的项目", "My projects"),
                              sub: t("主题、模板与草稿", "Themes, templates and drafts"),
                              action: { session.open("my-projects") })
            }
        }
        .padding(.top, 24)
    }

    @ViewBuilder
    private var orders: some View {
        switch live {
        case .loading:
            CheinPaperList(radius: CheinPaperMetric.a1Radius) {
                HStack(spacing: 14) {
                    RoundedRectangle(cornerRadius: 12).fill(CheinPaper.raised).frame(width: 56, height: 56)
                    VStack(alignment: .leading, spacing: 8) {
                        Capsule().fill(CheinPaper.raised).frame(width: 150, height: 15)
                        Capsule().fill(CheinPaper.raised).frame(width: 96, height: 12)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 72)
                .accessibilityLabel(Text(t("正在加载", "Loading")))
            }
        case .loaded(let value) where !(value.orders ?? []).isEmpty:
            CheinPaperList(radius: CheinPaperMetric.a1Radius) {
                ForEach(Array((value.orders ?? []).prefix(3).enumerated()), id: \.element.id) { index, order in
                    orderRow(order, divider: index > 0)
                }
            }
        default:
            CheinPaperUnavailable(
                symbol: "ticket",
                title: t("还没有订单和项目", "No orders or projects yet"),
                actionTitle: t("去逛逛", "Browse")
            ) { session.open("topic-list") }
        }
    }

    private func orderRow(_ order: L01LiveOrderCard, divider: Bool) -> some View {
        CheinPaperA1Row(
            lead: .picture(AnyView(L01LiveCoverOverlay(url: order.coverURL))),
            title: order.title.isEmpty ? "—" : order.title,
            sub: L01MeFormat.orderLine(order, lang: lang),
            divider: divider,
            action: { session.open("order-detail", params: ["id": order.id], fromCard: true) }
        ) {
            if let status = order.status {
                CheinStatusDot(status.text(lang), tone: L01MeFormat.tone(order.tone))
            }
        }
    }

    // MARK: 成就

    private var achievements: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperList(radius: CheinPaperMetric.a1Radius) {
                CheinPaperA1Row(lead: .icon("point.topleft.down.to.point.bottomright.curvepath", tint: CheinPaper.tintJade),
                              title: t("本月足迹", "This month"), action: { session.open("impact-month") })
                CheinPaperA1Row(lead: .icon("seal.fill", tint: CheinPaper.seal), title: t("城市点亮", "City lit"),
                              divider: true, action: { session.open("roam-passport") }) { EmptyView() }
                CheinPaperA1Row(lead: .icon("medal.fill", tint: CheinPaper.tintGold), title: t("徽章墙", "Badge wall"),
                              divider: true, action: { session.open("badges") }) {
                    if let badges = profile?.badgeCount { Text(verbatim: lang == .en ? "\(badges)" : "\(badges) 枚") }
                }
                CheinPaperA1Row(lead: .icon("sparkles", tint: CheinPaper.tintSlate), title: t("成长中心", "Growth"),
                              divider: true, action: { session.open("growth") }) {
                    Text(verbatim: "Lv.\(number(profile?.level))")
                }
            }
            HStack(alignment: .top, spacing: 10) {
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
            .padding(.horizontal, CheinPaper.side)
            .padding(.top, 16)
        }
        .padding(.top, 24)
    }

    // MARK: 帖文

    private var posts: some View {
        CheinPaperUnavailable(
            symbol: "bubble.left.and.bubble.right",
            title: t("我的帖文", "My posts"),
            detail: t("草稿和已发布的帖文", "Drafts and published posts"),
            actionTitle: t("查看", "View")
        ) { session.open("my-posts") }
    }

    // MARK: 关于

    private var about: some View {
        let intro = profile?.intro ?? ""
        return CheinPaperList(radius: CheinPaperMetric.a1Radius) {
            CheinPaperA1Row(title: t("个人简介", "Bio"), sub: intro.isEmpty ? t("还没有填写简介", "No bio yet") : intro, dense: true,
                          action: { session.open("profile-edit") })
            CheinPaperA1Row(title: t("常驻城市", "Home city"), dense: true, divider: true, action: { session.open("city-picker") }) {
                Text(verbatim: profile?.city ?? "—")
            }
            if let joined = L01MeFormat.joined(profile?.joinDate, lang: lang) {
                CheinPaperA1Row(title: t("加入城瘾", "Joined Chein"), dense: true, chevron: false, divider: true,
                              action: nil, value: { Text(verbatim: joined) })
            }
        }
        .padding(.top, 24)
    }
}

enum L01MeFormat {
    /// "2026-12-12…" → "12月12日" / "Dec 12".
    static func day(_ raw: String?, lang: CheinLang) -> String? {
        guard let raw, raw.count >= 10,
              let month = Int(raw.dropFirst(5).prefix(2)), let day = Int(raw.dropFirst(8).prefix(2)),
              (1...12).contains(month) else { return nil }
        if lang == .en {
            let names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
            return "\(names[month - 1]) \(day)"
        }
        return "\(month)月\(day)日"
    }

    static func price(_ amount: Decimal?) -> String? {
        guard let amount else { return nil }
        let value = NSDecimalNumber(decimal: amount).doubleValue
        return value.rounded() == value ? "¥\(Int(value))" : String(format: "¥%.2f", value)
    }

    /// `12月12日 · ¥68`
    static func orderLine(_ order: L01LiveOrderCard, lang: CheinLang) -> String? {
        let parts = [day(order.startDate, lang: lang), price(order.amount)].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    static func joined(_ raw: String?, lang: CheinLang) -> String? {
        guard let raw, raw.count >= 7,
              let year = Int(raw.prefix(4)), let month = Int(raw.dropFirst(5).prefix(2)) else { return nil }
        return lang == .en ? "\(month)/\(year)" : "\(year) 年 \(month) 月"
    }

    static func tone(_ tone: L01LiveOrderCard.Tone) -> CheinStatusDot.Tone {
        switch tone {
        case .ok: .ok
        case .warn: .warn
        case .off: .off
        }
    }
}

#if DEBUG
#Preview("主页 · signed in") {
    let profile = L01LiveProfile(
        level: 6, city: "上海", following: 12, followers: 34, intro: "喜欢在城市里慢慢走的人。", joinDate: "2026-08-01",
        streakDays: 5, experience: 2_480, points: 1_260, pointsRank: 18, badgeCount: 6,
        orders: [L01LiveOrderCard(id: "o1", title: "外滩夜行路线", coverURL: nil, startDate: "2026-12-12 19:30:00",
                                  amount: 68, status: CheinCopy(zh: "已完成", en: "Completed"), tone: .off)],
        stampBook: L01LiveStampBook(id: "winter-old-town", title: "冬季 · 老城", seals: [
            .init(glyph: "园", stamped: true), .init(glyph: "庙", stamped: true), .init(glyph: "门", stamped: false),
            .init(glyph: "文", stamped: true), .init(glyph: "渡", stamped: true), .init(glyph: "铺", stamped: true),
            .init(glyph: "浜", stamped: false), .init(glyph: "南", stamped: false), .init(glyph: "阁", stamped: false),
            .init(glyph: "香", stamped: false), .init(glyph: "乔", stamped: false), .init(glyph: "书", stamped: false)
        ])
    )
    ScrollView {
        L01MeLive(account: L01CurrentAccount(id: 9001, nickname: "探索者"), previewProfile: profile)
    }
    .background(CheinPaper.ground)
    .environmentObject(L01Session())
    .preferredColorScheme(.dark)
}
#endif
