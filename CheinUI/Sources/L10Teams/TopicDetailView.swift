import SwiftUI
import CheinDesign
import CheinAssets

struct TopicDetailView: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.l10Router) private var router
    @EnvironmentObject private var session: L10Session

    @ScaledMetric(relativeTo: .title2) private var headingSize: CGFloat = 24
    @State private var phase: String
    @State private var coopOpen = true
    @State private var pinned = false
    @State private var memberOnly = false
    @State private var boardOn = true
    @State private var filter = 0
    @State private var chapter = 0
    @State private var incident = -1
    @State private var mode = -1
    @State private var broadcast = ""
    @State private var audience = 0
    @State private var day = 0
    @State private var hour = 1
    @State private var minute = 2
    @State private var reason = ""
    @State private var roleMember = 0
    @State private var role = 0
    @State private var busy = false
    @State private var reloading = false
    @State private var unlocking = false
    @State private var assigning = false
    @State private var handling = false
    @State private var copying = false
    @State private var settling = false
    @State private var scanDown = false
    @State private var pile: [TopicSheet] = []
    @State private var dialog: TopicDialog?

    init(state: String) { _phase = State(initialValue: state) }

    private var live: Bool {
        !["loading", "error", "missing-param"].contains(phase)
    }

    var body: some View {
        L10Scaffold(share: false, bleeds: live) {
            Group {
                if phase == "loading" {
                    detailLoading
                } else if phase == "error" {
                    outcomeStatus(
                        title: CheinCopy(zh: "活动无法打开", en: "Event can't be opened"),
                        detail: CheinCopy(zh: "网络开小差了，请稍后重试", en: "Connection hiccup. Try again in a moment."),
                        systemImage: "exclamationmark.triangle",
                        primary: CheinCopy(zh: "重新加载", en: "Reload"),
                        spinning: reloading
                    ) {
                        guard !reloading else { return }
                        reloading = true
                        hold {
                            reloading = false
                            phase = "normal"
                        }
                    }
                } else if phase == "missing-param" {
                    L10Status(
                        title: CheinCopy(zh: "链接已失效", en: "Link has expired"),
                        detail: CheinCopy(zh: "请从俱乐部页面重新进入", en: "Re-enter from the club page"),
                        systemImage: "exclamationmark.triangle",
                        primary: CheinCopy(zh: "返回", en: "Back"),
                        primaryKind: .secondary
                    ) { router.back() }
                } else {
                    running
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if live { ctaBar }
        }
        .topicSwipeBack(enabled: pile.isEmpty && dialog == nil) { router.back() }
        .overlay(alignment: .topTrailing) {
            TopicShareButton(glass: live) { present(.share) }
                .padding(.trailing, CheinRadius.xs)
        }
        .overlay {
            TopicDeck(items: $pile, sunk: dialog != nil, full: { $0.full }, onRelease: { gone in
                session.feel(gone ? .light : .selection)
            }) { item in
                sheetBody(item)
            }
        }
        .overlay {
            if case .start = dialog {
                dialogBody(.start)
            }
            if case .phone(let target) = dialog {
                dialogBody(.phone(target))
            }
        }
        .animation(CheinMotion.pop, value: startOpen)
        .animation(CheinMotion.sheet, value: phoneOpen)
    }

    private var startOpen: Bool {
        if case .start = dialog { return true }
        return false
    }

    private var phoneOpen: Bool {
        if case .phone = dialog { return true }
        return false
    }

    private func present(_ item: TopicSheet) {
        withAnimation(CheinMotion.sheet) {
            guard pile.last != item else { return }
            pile.append(item)
        }
    }

    private func closeAll() {
        withAnimation(CheinMotion.sheet) { pile.removeAll() }
    }

    private var spec: TopicSpec { TopicSpec.of(phase) }

    private var running: some View {
        VStack(alignment: .leading, spacing: 0) {
            hero
            quickActions
            if spec.reject { rejectBanner }
            if spec.verify { verifyBlock }
            themeCard
            if spec.sessions { sessions } else {
                L10Foot(copy: CheinCopy(zh: "暂无场次 · 审核通过后可以在「场次管理」里开场", en: "No sessions yet · After approval, open one in \"Session management\""))
            }
            director
            if phase == "confirmed" {
                L10Foot(copy: CheinCopy(zh: "暂未开售 · 开始准备后玩家可以看到集合信息", en: "Not on sale yet · Players see meetup info once prep begins"))
            }
            Color.clear.frame(height: CheinSpace.sectionTop)
        }
    }

    /// Sticky bottom bar (prototype `.cta`: position sticky, fades from clear into the ground).
    private var ctaBar: some View {
        VStack(spacing: 0) {
            Button { present(.rules) } label: {
                HStack(spacing: CheinRadius.xs) {
                    Image(systemName: "info.circle")
                    L10Text(copy: CheinCopy(zh: "退出与暂停规则", en: "Leave and pause rules"), style: .footnote, color: CheinColor.textSecondary)
                    Image(systemName: "chevron.right")
                }
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(L10Press())
            .accessibilityLabel(Text(CheinCopy(zh: "查看退出与暂停规则", en: "View leave and pause rules").text(lang)))
            cta
                .padding(.horizontal, CheinSpace.side)
                .animation(CheinMotion.glass, value: phase)
        }
        .padding(.top, CheinRadius.s)
        .frame(maxWidth: .infinity)
        .background {
            LinearGradient(
                stops: [
                    .init(color: CheinColor.ground.opacity(0), location: 0),
                    .init(color: CheinColor.ground, location: 0.4)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            // Prototype: `T.cover` (assets/fe-night.jpg) center/cover under a 0.25 → 0.1 (40 %) → black scrim.
            // Prototype hero is 258 pt tall (234 + 24).
            CheinPicture("fe-night.jpg")
                .frame(maxWidth: .infinity)
                .frame(height: L10Layout.hero + CheinSpace.titleToContent)
                .overlay {
                    LinearGradient(
                        stops: [
                            .init(color: CheinColor.ground.opacity(0.25), location: 0),
                            .init(color: CheinColor.ground.opacity(0.1), location: 0.4),
                            .init(color: CheinColor.ground, location: 1)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .allowsHitTesting(false)
                }
                .clipped()
                .overlay(alignment: .bottomLeading) {
                    // Prototype: 承接商家 photo `clubs-b/mer1.jpg`, round, 3 pt black ring + 1 pt hairline.
                    // 68 pt photo, bottom edge 30 pt below the cover.
                    CheinPicture("clubs-b/mer1.jpg")
                        .frame(width: CheinSpace.rowHeight + CheinRadius.xs * 0.75, height: CheinSpace.rowHeight + CheinRadius.xs * 0.75)
                        .clipShape(Circle())
                        .padding(CheinRadius.xs * 0.375)
                        .background(CheinColor.ground, in: Circle())
                        .overlay(Circle().strokeBorder(CheinColor.textPrimary.opacity(0.3)))
                        .padding(.leading, CheinSpace.side - CheinRadius.xs * 0.375)
                        .offset(y: CheinSpace.sectionTop + CheinRadius.xs * 0.375)
                        .accessibilityLabel(Text(CheinCopy(zh: "承接商家", en: "Taking merchant").text(lang)))
                }
                .overlay(alignment: .bottomTrailing) {
                    HStack(spacing: CheinRadius.xs) {
                        Circle().fill(spec.dot).frame(width: CheinRadius.xs, height: CheinRadius.xs)
                        L10Text(copy: spec.label, style: .caption, weight: .semibold)
                    }
                    .padding(.horizontal, CheinRadius.s)
                    .padding(.vertical, 5)
                    .background(Color.black.opacity(0.6), in: Capsule())
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, 14)
                    .accessibilityLabel(Text(eventStatus(spec.label).text(lang)))
                }
            VStack(alignment: .leading, spacing: 6) {
                Text(L10Word.topicName.text(lang))
                    .font(.system(size: headingSize, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                FlowRow(spacing: CheinRadius.s) {
                    Label { L10Text(copy: CheinCopy(zh: "8月2日 — 8月16日", en: "Aug 2 — Aug 16"), style: .footnote, color: CheinColor.textSecondary) } icon: {
                        Image(systemName: "calendar")
                    }
                    Label { L10Text(copy: CheinCopy(zh: "玩家可到店核销", en: "Players can redeem in store"), style: .footnote, color: CheinColor.textSecondary) } icon: {
                        Image(systemName: "clock")
                    }
                }
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                FlowRow(spacing: CheinRadius.xs) {
                    metaChip(CheinCopy(zh: "经典定向", en: "Classic orienteering"))
                    metaChip(CheinCopy(zh: "本场 24 人", en: "This session: 24 people"))
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
        }
    }

    private var quickActions: some View {
        HStack(alignment: .top, spacing: 0) {
            round("bag", CheinCopy(zh: "商家", en: "Merchant")) { present(.merchants) }
            round("person.2", CheinCopy(zh: "报名参与者", en: "Participants")) { present(.customers) }
            round("qrcode", CheinCopy(zh: "团码", en: "Group code")) { router.to(CheinLink.to("club-group-code")) }
            round("ellipsis", CheinCopy(zh: "更多", en: "More")) { present(.more) }
        }
        .padding(.horizontal, CheinRadius.xs)
        // Prototype quick-action row: margin 22 pt above.
        .padding(.top, CheinSpace.side + CheinRadius.xs * 0.75)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(CheinCopy(zh: "活动快捷入口", en: "Event shortcut").text(lang)))
    }

    private var detailLoading: some View {
        VStack(alignment: .leading, spacing: 0) {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Rectangle()
                .fill(CheinColor.surface)
                .frame(height: L10Layout.hero)
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                    .fill(CheinColor.surface)
                    .frame(height: CheinSpace.titleToContent)
                    .padding(.trailing, CheinSpace.sectionTop)
                RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                    .fill(CheinColor.surface)
                    .frame(height: CheinRadius.s)
                    .padding(.trailing, L10Layout.mark)
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                    .fill(CheinColor.surface)
                    .frame(height: L10Layout.poster)
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                    .fill(CheinColor.surface)
                    .frame(height: L10Layout.poster)
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .accessibilityLabel(Text(CheinCopy(zh: "正在加载活动详情", en: "Loading event details").text(lang)))
        L10Foot(copy: CheinCopy(zh: "正在加载活动详情", en: "Loading event details"))
        }
    }

    private var rejectBanner: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L10Text(copy: CheinCopy(zh: "未通过原因", en: "Reason for rejection"), style: .body, weight: .bold, color: CheinColor.destructive)
            L10Text(
                copy: CheinCopy(
                    zh: "第二章的集合点位于施工区域，请更换到可安全聚集的地点后重新提交。",
                    en: "The meet-up point for Chapter 2 is in a construction zone. Please change it to a place where people can gather safely and resubmit."
                ),
                style: .subhead,
                color: CheinColor.destructive
            )
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.destructive.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .accessibilityElement(children: .combine)
    }

    private var verifyBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionLink(
                CheinCopy(zh: "核销", en: "Redeem"),
                trailing: CheinCopy(zh: "台账", en: "Ledger"),
                label: CheinCopy(zh: "打开核销台账", en: "Open redemption ledger")
            ) { router.to(CheinLink.to("club-checkin")) }
            HStack(spacing: CheinRadius.s) {
                stat("13", CheinCopy(zh: "待核销", en: "Awaiting redemption"))
                stat("11", CheinCopy(zh: "我已核销", en: "I've redeemed"))
                stat("24", CheinCopy(zh: "本场总人数", en: "Total people this session"))
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var themeCard: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            L10SectionTitle(title: CheinCopy(zh: "主题", en: "Themes"))
            Button { router.to(CheinLink.to("club-topic-story")) } label: {
                VStack(alignment: .leading, spacing: 0) {
                    CheinPicture("fe-night.jpg")
                        .frame(maxWidth: .infinity)
                        .frame(height: 120)
                    VStack(alignment: .leading, spacing: CheinRadius.s) {
                        L10Text(copy: L10Word.topicName, style: .body, weight: .semibold)
                        L10Text(
                            copy: CheinCopy(zh: "3 章 · 7 站 · 经典定向", en: "3 chapters · 7 stops · Classic orienteering"),
                            style: .footnote,
                            color: CheinColor.textSecondary
                        )
                        HStack(spacing: CheinRadius.xs) {
                            L10Badge(text: CheinCopy(zh: "剧情已写", en: "Story written").text(lang), tone: .ok)
                            L10Badge(text: CheinCopy(zh: "7 站已配置", en: "7 stops configured").text(lang))
                        }
                        HStack {
                            Spacer(minLength: 0)
                            L10Text(copy: CheinCopy(zh: "打开剧情与玩法", en: "Open story & gameplay"), style: .footnote, color: CheinColor.textSecondary)
                            Image(systemName: "chevron.right")
                                .font(.chein(.caption, weight: .semibold))
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, 14)
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .clipShape(CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, CheinSpace.side)
            }
            .buttonStyle(L10Press())
            .accessibilityLabel(Text(CheinCopy(zh: "打开剧情与玩法", en: "Open story & gameplay").text(lang)))
        }
    }

    private var sessions: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionLink(
                CheinCopy(zh: "接下来", en: "Up next"),
                trailing: CheinCopy(zh: "管理场次", en: "Manage sessions"),
                label: CheinCopy(zh: "管理场次", en: "Manage sessions")
            ) { router.to(CheinLink.to("club-event-ops")) }
            L10Card {
                VStack(spacing: 0) {
                    sessionRow(
                        CheinCopy(zh: "12月13日 周六 19:30", en: "Sat, Dec 13 19:30"),
                        CheinCopy(zh: "林夏 负责 · 已报 8 人", en: "Lin Xia in charge · 8 signed up"),
                        CheinCopy(zh: "还有 2 天", en: "2 days left")
                    )
                    sessionRow(
                        CheinCopy(zh: "12月20日 周六 19:30", en: "Sat, Dec 20 19:30"),
                        CheinCopy(zh: "主理人 负责 · 已报 0 人", en: "Club host in charge · 0 signed up"),
                        CheinCopy(zh: "还有 9 天", en: "9 days left")
                    )
                }
            }
        }
    }

    @ViewBuilder
    private var director: some View {
        if phase == "preparing" { prep }
        if phase == "normal" || phase == "selfrun" { liveDesk }
        if phase == "ended" { recap }
    }

    private var prep: some View {
        VStack(alignment: .leading, spacing: 0) {
            L10SectionTitle(title: CheinCopy(zh: "准备总览", en: "Prep overview"))
            L10Foot(copy: CheinCopy(zh: "节点状态 · 6/7 站已就绪", en: "Stop status · 6/7 stops ready"))
            L10Card {
                valueRow(CheinCopy(zh: "和平饭店门廊", en: "Peace Hotel porch"), CheinCopy(zh: "已就绪", en: "Ready"), .ok, note: .text(CheinCopy(zh: "和平饭店门廊 · 已就绪", en: "Peace Hotel porch · Ready")))
                valueRow(CheinCopy(zh: "外滩观景平台", en: "Bund viewing deck"), CheinCopy(zh: "已就绪", en: "Ready"), .ok, note: .text(CheinCopy(zh: "外滩观景平台 · 已就绪", en: "Bund viewing deck · Ready")))
                valueRow(CheinCopy(zh: "外白渡桥", en: "Garden Bridge"), CheinCopy(zh: "商家未确认", en: "Merchant hasn't confirmed"), .warn, note: .text(CheinCopy(zh: "外白渡桥 · 商家未确认", en: "Garden Bridge · Merchant hasn't confirmed")))
            }
            L10Foot(copy: CheinCopy(zh: "队伍进度 · 3 支队伍已签到", en: "Team progress · 3 teams checked in"))
            L10Card {
                valueRow(CheinCopy(zh: "霓虹一队", en: "Neon Team 1"), CheinCopy(zh: "4/4 人已签到", en: "4/4 checked in"), .neutral, note: .none) { present(.teams) }
                valueRow(CheinCopy(zh: "夜航小分队", en: "Night Flight Squad"), CheinCopy(zh: "3/4 人已签到", en: "3/4 checked in"), .neutral, note: .none) { present(.teams) }
            }
            L10Foot(
                copy: CheinCopy(zh: "外白渡桥的商家还没确认承接，开始前请联系商家", en: "The Waibaidu Bridge merchant hasn't confirmed yet. Contact the merchant before starting"),
                tone: .warn
            )
            L10Card {
                Button { present(.merchants) } label: {
                    labeled(CheinCopy(zh: "联系商家", en: "Contact merchant"), chevron: true)
                }
                .buttonStyle(L10Press())
            }
            .padding(.top, CheinRadius.s)
        }
    }

    private var liveDesk: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L10Card {
                Button { present(.opsTime) } label: {
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        HStack {
                            L10Text(copy: CheinCopy(zh: "集合时间", en: "Meetup time"), style: .body, weight: .semibold)
                            Spacer(minLength: CheinRadius.xs)
                            L10Text(copy: CheinCopy(zh: "修改", en: "Edit"), style: .body, color: CheinColor.textSecondary)
                            Image(systemName: "chevron.right")
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                        L10Text(
                            copy: CheinCopy(zh: "12月13日 周六 19:30 · 外滩信号台", en: "Sat, Dec 13 19:30 · Bund Signal Tower"),
                            style: .footnote,
                            color: CheinColor.textSecondary
                        )
                    }
                    .padding(CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                }
                .buttonStyle(L10Press())
            }
            .padding(.top, CheinSpace.side)
            FlowRow(spacing: CheinRadius.s) {
                desk("手动放行", "Manual release") { present(.unlock) }
                desk("队伍进度", "Team progress") { present(.teams) }
                desk("角色分配", "Role assignment") { present(.roles) }
                desk("现场事件", "On-site events") { present(.incidents) }
                desk("定向广播", "Targeted broadcast") { present(.broadcast) }
            }
            .padding(.horizontal, CheinSpace.side)
            HStack {
                L10Text(copy: CheinCopy(zh: "排行榜", en: "Leaderboard"), style: .title3, weight: .bold)
                Spacer(minLength: CheinRadius.xs)
                L10MiniButton(
                    title: (boardOn
                        ? CheinCopy(zh: "隐藏榜单", en: "Hide leaderboard")
                        : CheinCopy(zh: "显示榜单", en: "Show leaderboard")).text(lang)
                ) {
                    boardOn.toggle()
                    session.say(
                        boardOn
                            ? CheinCopy(zh: "榜单已对玩家显示", en: "Leaderboard shown to players")
                            : CheinCopy(zh: "榜单已对玩家隐藏", en: "Leaderboard hidden from players"),
                        lang
                    )
                }
                .accessibilityLabel(Text(CheinCopy(zh: "调整排行榜可见性", en: "Adjust leaderboard visibility").text(lang)))
            }
            .padding(.horizontal, CheinSpace.side)
            L10Card {
                VStack(spacing: 0) {
                    rank("1", CheinCopy(zh: "霓虹一队", en: "Neon Team 1"), "6/7 站 · 01:12:08", "6/7 stops · 01:12:08")
                    rank("2", CheinCopy(zh: "夜航小分队", en: "Night Flight Squad"), "5/7 站 · 01:20:44", "5/7 stops · 01:20:44")
                    rank("3", CheinCopy(zh: "江边慢慢走", en: "Walk slowly by the river"), "3/7 站 · 00:58:10", "3/7 stops · 00:58:10")
                }
            }
            .opacity(boardOn ? 1 : 0.4)
            if !boardOn {
                L10Foot(copy: CheinCopy(zh: "榜单已对玩家隐藏", en: "Leaderboard hidden from players"))
            }
        }
    }

    private var recap: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                L10Text(copy: CheinCopy(zh: "活动复盘", en: "Event recap"), style: .title3, weight: .bold)
                Spacer(minLength: CheinRadius.xs)
                Button {
                    guard !copying else { return }
                    copying = true
                    hold {
                        copying = false
                        session.say(CheinCopy(zh: "复盘数据已复制", en: "Recap data copied"), lang)
                    }
                } label: {
                    HStack(spacing: CheinRadius.xs) {
                        if copying {
                            ProgressView().tint(CheinColor.textPrimary)
                        }
                        Text(CheinCopy(zh: "复制复盘数据", en: "Copy recap data").text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(L10Press())
                .disabled(copying)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
            HStack(spacing: CheinRadius.s) {
                stat("24", CheinCopy(zh: "参与玩家", en: "Participating players"), outcome: CheinCopy(zh: "参与玩家 24", en: "Participating players 24"))
                stat("6", CheinCopy(zh: "完赛队伍", en: "Finished teams"), outcome: CheinCopy(zh: "完赛队伍 6", en: "Finished teams 6"))
                stat("1:14", CheinCopy(zh: "平均用时", en: "Average time"), outcome: CheinCopy(zh: "平均用时 1:14", en: "Average time 1:14"))
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)
            L10Foot(copy: CheinCopy(zh: "节点完成", en: "Stop complete"))
            L10Card {
                doneRow(CheinCopy(zh: "和平饭店门廊", en: "Peace Hotel porch"), CheinCopy(zh: "24/24", en: "24/24"), CheinCopy(zh: "和平饭店门廊 完成 24/24", en: "Peace Hotel porch Done 24/24"))
                doneRow(CheinCopy(zh: "外滩观景平台", en: "Bund viewing deck"), CheinCopy(zh: "22/24", en: "22/24"), CheinCopy(zh: "外滩观景平台 完成 22/24", en: "Bund viewing deck Done 22/24"))
                doneRow(CheinCopy(zh: "外白渡桥", en: "Garden Bridge"), CheinCopy(zh: "19/24", en: "19/24"), CheinCopy(zh: "外白渡桥 完成 19/24", en: "Garden Bridge Done 19/24"))
            }
            L10Foot(copy: CheinCopy(zh: "榜单", en: "Leaderboard"))
            L10Card {
                valueRow(CheinCopy(zh: "1  霓虹一队", en: "1  Neon Team 1"), CheinCopy(zh: "01:12:08", en: "01:12:08"), .neutral, note: .text(CheinCopy(zh: "霓虹一队", en: "Neon Team 1")))
                valueRow(CheinCopy(zh: "2  夜航小分队", en: "2  Night Flight Squad"), CheinCopy(zh: "01:20:44", en: "01:20:44"), .neutral, note: .text(CheinCopy(zh: "夜航小分队", en: "Night Flight Squad")))
            }
        }
    }

    @ViewBuilder
    private var cta: some View {
        if busy {
            SpinButton(title: spec.primary.text(lang), spinning: true) {}
        } else if spec.disabled {
            CheinButton(spec.primary.text(lang), enabled: false) {}
                .opacity(0.38)
        } else {
            CheinButton(spec.primary.text(lang)) { primaryTap() }
        }
    }

    private func primaryTap() {
        switch phase {
        case "rejected":
            router.to(CheinLink.to("publish-topic"))
        case "confirmed":
            busy = true
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 900_000_000)
                busy = false
                phase = "preparing"
                session.feel(.success)
                session.say(CheinCopy(zh: "已进入准备", en: "Preparing"), lang)
            }
        case "preparing":
            dialog = .start
        case "normal":
            present(.endSession)
        case "selfrun":
            present(.scan)
        case "ended":
            router.to(CheinLink.to("club-settlement"))
        default:
            break
        }
    }

    private func hold(_ work: @escaping () -> Void) {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            session.feel(.success)
            work()
        }
    }

    private func finish(_ copy: CheinCopy) {
        settling = false
        phase = "ended"
        closeAll()
        session.say(copy, lang)
    }

    private func sectionLink(_ title: CheinCopy, trailing: CheinCopy, label: CheinCopy, action: @escaping () -> Void) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.s) {
            L10Text(copy: title, style: .title3, weight: .bold)
            Spacer(minLength: CheinRadius.xs)
            Button(action: action) {
                HStack(spacing: CheinRadius.xs) {
                    L10Text(copy: trailing, style: .footnote, color: CheinColor.textSecondary)
                    Image(systemName: "chevron.right")
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(L10Press())
            .accessibilityLabel(Text(label.text(lang)))
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }

    private func outcomeStatus(
        title: CheinCopy,
        detail: CheinCopy,
        systemImage: String,
        primary: CheinCopy,
        spinning: Bool,
        action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: CheinSpace.side) {
            Image(systemName: systemImage)
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                .background(CheinColor.secondaryFill, in: Circle())
            L10Text(copy: title, style: .title3, weight: .bold, alignment: .center)
            L10Text(copy: detail, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
            SpinButton(title: primary.text(lang), spinning: spinning, action: action)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity)
    }

    private func dangerSheet(
        title: CheinCopy,
        message: CheinCopy?,
        rows: [(String, CheinCopy)],
        confirm: CheinCopy,
        onConfirm: @escaping () -> Void
    ) -> some View {
        TopicDanger(title: title, message: message, rows: rows, confirm: confirm, spinning: settling, onConfirm: onConfirm)
    }

    @ViewBuilder
    private func dialogBody(_ kind: TopicDialog) -> some View {
        switch kind {
        case .start:
            L10Dialog(
                title: CheinCopy(zh: "开始这场活动？", en: "Start this event?"),
                message: CheinCopy(zh: "开始后玩家可以签到并进入第一章，商家可以核销。", en: "Once started, players can check in and enter chapter one, and merchants can redeem."),
                confirm: CheinCopy(zh: "开始活动", en: "Start event"),
                onConfirm: {
                    dialog = nil
                    phase = "normal"
                    session.feel(.success)
                    session.say(CheinCopy(zh: "活动已开始", en: "Event started"), lang)
                },
                onCancel: { dialog = nil }
            )
        case .phone(let target):
            TopicActionCard(
                title: contactTitle(target.name),
                rows: [
                    callButton(target.phone),
                    CheinCopy(zh: "复制号码", en: "Copy number")
                ],
                onRow: { index in
                    dialog = nil
                    if index == 0 {
                        session.say(CheinCopy(zh: "正在拨号…", en: "Dialing…"), lang)
                    } else {
                        session.feel(.success)
                        session.say(CheinCopy(zh: "号码已复制", en: "Number copied"), lang)
                    }
                },
                onCancel: { dialog = nil }
            )
        }
    }

    @ViewBuilder
    private func sheetBody(_ item: TopicSheet) -> some View {
        switch item {
        case .more: moreSheet
        case .merchants: merchantsSheet
        case .customers: customersSheet
        case .broadcast: broadcastSheet
        case .rules: rulesSheet
        case .endSession: endSessionSheet
        case .endTopic: endTopicSheet
        case .scan: scanSheet
        case .opsTime: timeSheet
        case .unlock: unlockSheet
        case .teams: teamsSheet
        case .roles: rolesSheet
        case .incidents: incidentsSheet
        case .share: TopicShareBody()
        }
    }

    private var moreSheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                TopicSheetTitle(title: CheinCopy(zh: "更多", en: "More"))
                L10Card(raised: true) {
                    linkRow(CheinCopy(zh: "剧情与玩法", en: "Story and gameplay")) { router.to(CheinLink.to("club-topic-story")); closeAll() }
                    if phase == "selfrun" {
                        linkRow(CheinCopy(zh: "结束活动", en: "End event")) { present(.endSession) }
                    }
                    linkRow(CheinCopy(zh: "核销记录", en: "Redemption history")) { router.to(CheinLink.to("club-checkin")); closeAll() }
                    linkRow(CheinCopy(zh: "场次管理", en: "Manage sessions")) { router.to(CheinLink.to("club-event-ops")); closeAll() }
                    linkRow(CheinCopy(zh: "退出与暂停规则", en: "Leave and pause rules")) { present(.rules) }
                }
                HStack(spacing: CheinRadius.s) {
                    L10Text(copy: L10Word.topicName, style: .body, weight: .semibold)
                    L10Badge(text: CheinCopy(zh: "已上架", en: "Listed").text(lang), tone: .ok)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
                L10Card(raised: true) {
                    linkRow(CheinCopy(zh: "编辑主题内容", en: "Edit theme content")) { router.to(CheinLink.to("project-edit")); closeAll() }
                    linkRow(CheinCopy(zh: "确认终价", en: "Confirm final price")) { router.to(CheinLink.to("topic-pricing")); closeAll() }
                    linkRow(CheinCopy(zh: "承接审核", en: "Taker review")) { router.to(CheinLink.to("project-detail")); closeAll() }
                }
                .padding(.top, CheinRadius.s)
                L10Foot(copy: CheinCopy(zh: "开放商家对接", en: "Open merchant partnerships"))
                L10Card(raised: true) {
                    L10ToggleRow(title: CheinCopy(zh: "开放商家承接", en: "Open to merchants"), isOn: $coopOpen) { on in
                        session.feel(.selection)
                        session.say(on ? CheinCopy(zh: "已开启", en: "On") : CheinCopy(zh: "已关闭", en: "Off"), lang)
                    }
                    merchantLine(CheinCopy(zh: "第一章 · 外滩起点", en: "Chapter 1 · Bund starting point"), CheinCopy(zh: "巷屿咖啡 已承接", en: "Xiangyu Coffee taken"), .neutral, CheinCopy(zh: "第一章 · 外滩起点 · 巷屿咖啡 已承接", en: "Chapter 1 · Bund starting point · Xiangyu Coffee taken"))
                    merchantLine(CheinCopy(zh: "第二章 · 霓虹段", en: "Chapter 2 · Neon stretch"), CheinCopy(zh: "待招商", en: "Awaiting merchants"), .warn, CheinCopy(zh: "第二章 · 霓虹段 · 待招商", en: "Chapter 2 · Neon stretch · Awaiting merchants"))
                    merchantLine(CheinCopy(zh: "第三章 · 江边终点", en: "Chapter 3 · Riverside finish"), CheinCopy(zh: "和平饭店 已承接", en: "Peace Hotel Claimed"), .neutral, CheinCopy(zh: "第三章 · 江边终点 · 和平饭店 已承接", en: "Chapter 3 · Riverside finish · Peace Hotel Claimed"))
                }
                L10Foot(copy: CheinCopy(zh: "在俱乐部页的展示", en: "Shown on the club page"))
                L10Card(raised: true) {
                    L10ToggleRow(title: CheinCopy(zh: "置顶在俱乐部主页", en: "Pin to club home"), isOn: $pinned) { on in
                        session.feel(.selection)
                        session.say(on ? CheinCopy(zh: "已开启", en: "On") : CheinCopy(zh: "已关闭", en: "Off"), lang)
                    }
                    L10ToggleRow(title: CheinCopy(zh: "只对成员可见", en: "Visible to members only"), isOn: $memberOnly) { on in
                        session.feel(.selection)
                        session.say(on ? CheinCopy(zh: "已开启", en: "On") : CheinCopy(zh: "已关闭", en: "Off"), lang)
                    }
                }
                L10Card(raised: true) {
                    Button { present(.endTopic) } label: {
                        HStack(alignment: .center, spacing: CheinRadius.s) {
                            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                L10Text(copy: CheinCopy(zh: "结束主题", en: "End theme"), style: .body, weight: .semibold, color: CheinColor.destructive)
                                L10Text(copy: CheinCopy(zh: "未核销票原价退回", en: "Unredeemed tickets refunded at full price"), style: .footnote, color: CheinColor.textSecondary)
                            }
                            Spacer(minLength: CheinRadius.xs)
                            Image(systemName: "chevron.right")
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                        .padding(CheinSpace.side)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L10Press())
                }
                .padding(.top, CheinSpace.side)
                L10Foot(copy: CheinCopy(zh: "已核销订单转平台处理", en: "Redeemed orders go to platform handling"))
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .background(CheinColor.ground)
    }

    private var merchantsSheet: some View {
        VStack(alignment: .leading, spacing: 0) {
            TopicSheetTitle(title: CheinCopy(zh: "商家", en: "Merchant"))
            L10Card(raised: true) {
                merchantContact(
                    CheinCopy(zh: "巷屿咖啡", en: "Xiangyu Coffee"),
                    CheinCopy(zh: "第 1 站 · 和平饭店门廊", en: "Stop 1 · Peace Hotel portico"),
                    "138****2201"
                )
                merchantContact(
                    CheinCopy(zh: "和平饭店", en: "Peace Hotel"),
                    CheinCopy(zh: "第 7 站 · 外滩观景平台", en: "Stop 7 · Bund Observation Deck"),
                    nil
                )
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
    }

    private var customersSheet: some View {
        let chips = [
            CheinCopy(zh: "全部", en: "All"),
            CheinCopy(zh: "待核销", en: "Awaiting redemption"),
            CheinCopy(zh: "已接洽", en: "Contacted"),
            CheinCopy(zh: "已核销", en: "Redeemed")
        ]
        let rows = Guest.sample.filter { filter == 0 || $0.bucket == filter }
        return ScrollView {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                TopicSheetTitle(title: CheinCopy(zh: "报名参与者", en: "Participants"))
                HStack(spacing: CheinSpace.side) {
                    L10Text(copy: CheinCopy(zh: "已售 24", en: "Sold 24"), style: .subhead)
                    L10Text(copy: CheinCopy(zh: "待核销 11", en: "Awaiting redemption 11"), style: .subhead, color: CheinColor.warning)
                    L10Text(copy: CheinCopy(zh: "已核销 13", en: "Redeemed 13"), style: .subhead, color: CheinColor.success)
                }
                .padding(.horizontal, CheinSpace.side)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinRadius.s) {
                        ForEach(chips.indices, id: \.self) { index in
                            CheinChip(chips[index].text(lang), isOn: filter == index) {
                                filter = index
                                session.feel(.selection)
                            }
                            .accessibilityLabel(Text(onlyShow(chips[index]).text(lang)))
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                L10Card(raised: true) {
                    if rows.isEmpty {
                        VStack(spacing: CheinRadius.xs) {
                            L10Text(copy: CheinCopy(zh: "这一档还没有人", en: "No one in this tier yet"), style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                            L10Text(copy: CheinCopy(zh: "换个筛选试试", en: "Try other filters"), style: .caption, color: CheinColor.textTertiary, alignment: .center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(CheinSpace.side)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(rows) { guest in
                                guestRow(guest)
                            }
                        }
                    }
                }
                L10Card(raised: true) {
                    linkRow(CheinCopy(zh: "定向广播", en: "Targeted broadcast")) { present(.broadcast) }
                }
                L10Foot(copy: CheinCopy(zh: "按参与日期 · 报名人数", en: "By participation date · sign-ups"))
                L10Card(raised: true) {
                    valueRow(CheinCopy(zh: "12月13日", en: "Dec 13"), CheinCopy(zh: "8 人", en: "8 people"), .neutral, note: .text(CheinCopy(zh: "12月13日 · 8 人", en: "Dec 13 · 8 people")), closes: true)
                    valueRow(CheinCopy(zh: "12月20日", en: "Dec 20"), CheinCopy(zh: "0 人", en: "0 people"), .neutral, note: .text(CheinCopy(zh: "12月20日 · 0 人", en: "Dec 20 · 0 people")), closes: true)
                    valueRow(CheinCopy(zh: "12月6日", en: "Dec 6"), CheinCopy(zh: "16 人", en: "16 people"), .neutral, note: .text(CheinCopy(zh: "12月6日 · 16 人", en: "Dec 6 · 16 people")), closes: true)
                }
            }
            .padding(.bottom, CheinSpace.side)
        }
        .background(CheinColor.ground)
    }

    private var broadcastSheet: some View {
        let audiences = [
            CheinCopy(zh: "全部玩家", en: "All players"),
            CheinCopy(zh: "按队伍", en: "By team"),
            CheinCopy(zh: "指定的人", en: "Specific people")
        ]
        return ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                TopicSheetTitle(title: CheinCopy(zh: "定向广播", en: "Targeted broadcast"))
                L10Segment(titles: audiences, index: $audience)
                L10Text(copy: CheinCopy(zh: "将发送给 24 人", en: "Will be sent to 24 people"), style: .footnote, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                ZStack(alignment: .topLeading) {
                    TextEditor(text: $broadcast)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: CheinSpace.fieldHeight + CheinSpace.rowHeight)
                        .padding(CheinRadius.s)
                    if broadcast.isEmpty {
                        L10Text(
                            copy: CheinCopy(zh: "写给玩家的现场通知，例如：集合点改到外滩信号台北侧", en: "An on-site notice for players, e.g., meeting point moved to the north side of the Bund Signal Tower"),
                            style: .body,
                            color: CheinColor.textTertiary
                        )
                        .padding(CheinSpace.side)
                        .allowsHitTesting(false)
                    }
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .padding(.horizontal, CheinSpace.side)
                .onChange(of: broadcast) { _, next in
                    if next.count > broadcastLimit { broadcast = String(next.prefix(broadcastLimit)) }
                }
                L10FormButton(
                    title: CheinCopy(zh: "发送给 24 人", en: "Send to 24 people"),
                    isComplete: !broadcast.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    missing: CheinCopy(zh: "先写广播内容", en: "Write the broadcast first")
                ) {
                    broadcast = ""
                    closeAll()
                    session.feel(.success)
                    session.say(CheinCopy(zh: "已发送给 24 人", en: "Sent to 24 people"), lang)
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .background(CheinColor.ground)
    }

    private var rulesSheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                TopicSheetTitle(title: CheinCopy(zh: "退出与暂停规则", en: "Leave and pause rules"))
                ForEach(TopicRule.groups) { group in
                    L10Foot(copy: group.title)
                    L10Card(raised: true) {
                        VStack(alignment: .leading, spacing: CheinSpace.side) {
                            ForEach(group.rows) { row in
                                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                    L10Text(copy: row.title, style: .body, weight: .semibold, color: row.tone == .danger ? CheinColor.destructive : row.tone == .warn ? CheinColor.warning : CheinColor.textPrimary)
                                    L10Text(copy: row.detail, style: .footnote, color: CheinColor.textSecondary)
                                }
                            }
                        }
                        .padding(CheinSpace.side)
                    }
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .background(CheinColor.ground)
    }

    private var endSessionSheet: some View {
        dangerSheet(
            title: CheinCopy(zh: "结束这场活动？", en: "End this event?"),
            message: CheinCopy(zh: "结束后不能再核销、不能再改队伍与角色；已产生的结算事实会保留。此操作不可撤销。", en: "After it ends, you can no longer redeem, or change teams and roles; settlement facts already generated are kept. This can’t be undone."),
            rows: [],
            confirm: CheinCopy(zh: "结束活动", en: "End event")
        ) {
            guard !settling else { return }
            settling = true
            hold { finish(CheinCopy(zh: "活动已结束", en: "Event ended")) }
        }
    }

    private var endTopicSheet: some View {
        dangerSheet(
            title: CheinCopy(zh: "结束「外滩夜行 · 霓虹拾光」？", en: "End “Bund Night Walk · Neon Glow”?"),
            message: nil,
            rows: [
                ("ticket", CheinCopy(zh: "主题下架停售，未核销的票原价退回", en: "When a theme is unpublished, unredeemed tickets are refunded in full")),
                ("info.circle", CheinCopy(zh: "已核销订单转平台处理", en: "Redeemed orders go to platform handling")),
                ("exclamationmark.triangle", CheinCopy(zh: "此操作不可撤销", en: "This can't be undone"))
            ],
            confirm: CheinCopy(zh: "结束主题", en: "End theme")
        ) {
            guard !settling else { return }
            settling = true
            hold { finish(CheinCopy(zh: "主题已结束 · 退款处理中", en: "Theme ended · Refund in progress")) }
        }
    }

    private var scanSheet: some View {
        VStack(spacing: CheinSpace.side) {
            TopicSheetTitle(title: CheinCopy(zh: "扫码核销", en: "Scan to redeem"))
            ZStack {
                Image(systemName: "qrcode")
                    .font(.chein(.largeTitle))
                    .foregroundStyle(CheinColor.textSecondary)
                Rectangle()
                    .fill(CheinColor.success)
                    .frame(height: CheinRadius.xs / 2)
                    .shadow(color: CheinColor.success, radius: CheinRadius.s / 2)
                    .padding(.horizontal, CheinSpace.side)
                    .offset(y: scanDown ? L10Layout.mark / 2 - CheinSpace.side : -(L10Layout.mark / 2 - CheinSpace.side))
                    .animation(CheinMotion.push.repeatForever(autoreverses: true), value: scanDown)
            }
            .onAppear { scanDown = true }
            .frame(width: L10Layout.mark, height: L10Layout.mark)
            .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.textSecondary))
            L10Text(copy: CheinCopy(zh: "对准玩家票夹里的核销码", en: "Scan the redemption code in the player's ticket wallet"), style: .subhead, color: CheinColor.textSecondary, alignment: .center)
            CheinButton(CheinCopy(zh: "模拟扫到：林夏 · 标准单人票", en: "Simulated scan: Lin Xia · Standard single ticket").text(lang)) {
                closeAll()
                router.to(CheinLink.to("club-checkin"))
            }
            .padding(.horizontal, CheinSpace.side)
            CheinButton(CheinCopy(zh: "手动输入核销码", en: "Enter redemption code manually").text(lang), kind: .secondary) {
                closeAll()
                session.say(CheinCopy(zh: "已打开输码核销", en: "Enter-code redemption opened"), lang)
            }
            .padding(.horizontal, CheinSpace.side)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
    }

    private var timeSheet: some View {
        let days = [
            CheinCopy(zh: "12月13日", en: "Dec 13"),
            CheinCopy(zh: "12月14日", en: "Dec 14"),
            CheinCopy(zh: "12月15日", en: "Dec 15")
        ]
        let hours = ["18", "19", "20", "21"]
        let minutes = ["00", "15", "30", "45"]
        return VStack(spacing: CheinSpace.side) {
            TopicSheetTitle(title: CheinCopy(zh: "修改集合时间", en: "Change meetup time"))
            HStack {
                Picker(days[day].text(lang), selection: $day) {
                    ForEach(days.indices, id: \.self) { Text(days[$0].text(lang)).tag($0) }
                }
                Picker(hours[hour], selection: $hour) {
                    ForEach(hours.indices, id: \.self) { Text(hours[$0]).tag($0) }
                }
                Picker(minutes[minute], selection: $minute) {
                    ForEach(minutes.indices, id: \.self) { Text(minutes[$0]).tag($0) }
                }
            }
            #if os(iOS)
            .pickerStyle(.wheel)
            #else
            .pickerStyle(.menu)
            #endif
            CheinButton(CheinCopy(zh: "确定", en: "OK").text(lang)) {
                closeAll()
                session.say(meetupChanged(days[day], hours[hour], minutes[minute]), lang)
            }
            .padding(.horizontal, CheinSpace.side)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
    }

    private var unlockSheet: some View {
        let chapters = [
            CheinCopy(zh: "第二章 · 霓虹段", en: "Chapter 2 · Neon stretch"),
            CheinCopy(zh: "第三章 · 江边终点", en: "Chapter 3 · Riverside finish")
        ]
        return ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                TopicSheetTitle(title: CheinCopy(zh: "手动放行章节", en: "Manually release chapter"))
                ForEach(chapters.indices, id: \.self) { index in
                    Button {
                        chapter = index
                        session.feel(.selection)
                    } label: {
                        HStack {
                            L10Text(copy: chapters[index], style: .body)
                            Spacer(minLength: CheinRadius.xs)
                            L10Text(copy: picked(chapter == index), style: .footnote, color: chapter == index ? CheinColor.textPrimary : CheinColor.textTertiary)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight)
                    }
                    .buttonStyle(L10Press())
                }
                L10Text(copy: CheinCopy(zh: "现场原因（选填）", en: "On-site reason (optional)"), style: .footnote, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                ZStack(alignment: .topLeading) {
                    TextEditor(text: $reason)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: CheinSpace.fieldHeight)
                        .padding(CheinRadius.s)
                    if reason.isEmpty {
                        L10Text(copy: CheinCopy(zh: "写明放行原因", en: "State the reason for approval"), style: .body, color: CheinColor.textTertiary)
                            .padding(CheinSpace.side)
                            .allowsHitTesting(false)
                    }
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .padding(.horizontal, CheinSpace.side)
                .onChange(of: reason) { _, next in
                    if next.count > broadcastLimit { reason = String(next.prefix(broadcastLimit)) }
                }
                L10Foot(copy: CheinCopy(zh: "玩家进度与发放状态保持不变", en: "Player progress and reward status stay unchanged"))
                SpinButton(title: CheinCopy(zh: "放行", en: "Allow").text(lang), spinning: unlocking) {
                    guard !unlocking else { return }
                    unlocking = true
                    hold {
                        unlocking = false
                        session.say(CheinCopy(zh: "已放行 · 全部队伍可进入下一章", en: "Released · All teams can move on to the next chapter"), lang)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .background(CheinColor.ground)
    }

    private var teamsSheet: some View {
        let teams: [(CheinCopy, CheinCopy, CheinCopy)] = [
            (CheinCopy(zh: "霓虹一队", en: "Neon Team 1"), CheinCopy(zh: "第二章 · 第 4 站 · 卡点节点 外白渡桥 · 提示层级 2", en: "Chapter 2 · Stop 4 · Checkpoint node Waibaidu Bridge · Hint level 2"), CheinCopy(zh: "霓虹一队 · 第二章 · 第 4 站", en: "Neon Team 1 · Chapter 2 · Stop 4")),
            (CheinCopy(zh: "夜航小分队", en: "Night Flight Squad"), CheinCopy(zh: "第一章 · 第 3 站 · 最近有效事件 2 分钟前", en: "Chapter 1 · Stop 3 · Last valid event 2 min ago"), CheinCopy(zh: "夜航小分队 · 第一章 · 第 3 站", en: "Night Flight Squad · Chapter 1 · Stop 3")),
            (CheinCopy(zh: "江边慢慢走", en: "Walk slowly by the river"), CheinCopy(zh: "第一章 · 第 1 站 · 提示层级 待确认", en: "Chapter 1 · Stop 1 · Hint level TBD"), CheinCopy(zh: "江边慢慢走 · 第一章 · 第 1 站", en: "Walk slowly by the river · Chapter 1 · Stop 1"))
        ]
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                TopicSheetTitle(title: CheinCopy(zh: "队伍进度", en: "Team progress"))
                L10Card(raised: true) {
                    ForEach(teams.indices, id: \.self) { index in
                        let team = teams[index]
                        Button {
                            closeAll()
                            session.say(team.2, lang)
                        } label: {
                            HStack(alignment: .center, spacing: CheinRadius.s) {
                                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                    L10Text(copy: team.0, style: .body, weight: .semibold)
                                    L10Text(copy: team.1, style: .footnote, color: CheinColor.textSecondary)
                                }
                                Spacer(minLength: CheinRadius.xs)
                                Image(systemName: "chevron.right")
                                    .font(.chein(.footnote, weight: .semibold))
                                    .foregroundStyle(CheinColor.textTertiary)
                            }
                            .padding(CheinSpace.side)
                            .frame(minHeight: CheinSpace.rowHeight)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(L10Press())
                    }
                }
                L10Foot(copy: CheinCopy(zh: "队伍协作", en: "Team collaboration"))
                L10Card(raised: true) {
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        L10Text(copy: CheinCopy(zh: "霓虹一队 → 全场：「第二站门口排队较长」", en: "Neon Team 1 → Everyone: \"Long line at stop 2's entrance\""), style: .body)
                        L10Text(copy: CheinCopy(zh: "19:52", en: "19:52"), style: .footnote, color: CheinColor.textSecondary)
                    }
                    .padding(CheinSpace.side)
                }
            }
        }
        .background(CheinColor.ground)
    }

    private var rolesSheet: some View {
        let people = [
            CheinCopy(zh: "林夏", en: "Lin Xia"),
            CheinCopy(zh: "阿柚", en: "A-You"),
            CheinCopy(zh: "周一一", en: "Mon Mon")
        ]
        let roles = [
            CheinCopy(zh: "侦探", en: "Detective"),
            CheinCopy(zh: "记录员", en: "Recorder"),
            CheinCopy(zh: "向导", en: "Guide"),
            CheinCopy(zh: "摄影师", en: "Photographer")
        ]
        return ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                TopicSheetTitle(title: CheinCopy(zh: "角色分配", en: "Role assignment"))
                L10Foot(copy: CheinCopy(zh: "选择成员", en: "Choose members"))
                ForEach(people.indices, id: \.self) { index in
                    Button {
                        roleMember = index
                        session.say(selectedMember(people[index]), lang)
                    } label: {
                        HStack {
                            L10Avatar(name: people[index].text(lang), diameter: CheinHit.minimum)
                            L10Text(copy: people[index], style: .body)
                            Spacer(minLength: CheinRadius.xs)
                            L10Text(copy: picked(roleMember == index), style: .footnote, color: roleMember == index ? CheinColor.textPrimary : CheinColor.textTertiary)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight)
                    }
                    .buttonStyle(L10Press())
                }
                L10Foot(copy: CheinCopy(zh: "分配角色", en: "Assign role"))
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinRadius.s) {
                        ForEach(roles.indices, id: \.self) { index in
                            CheinChip(roles[index].text(lang), isOn: role == index) {
                                role = index
                                session.feel(.selection)
                            }
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                SpinButton(title: CheinCopy(zh: "确认分配", en: "Confirm assignment").text(lang), spinning: assigning) {
                    guard !assigning else { return }
                    assigning = true
                    hold {
                        assigning = false
                        session.say(CheinCopy(zh: "已分配：林夏 · 侦探", en: "Assigned: Lin Xia · Detective"), lang)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .background(CheinColor.ground)
    }

    private var incidentsSheet: some View {
        let events = [
            (CheinCopy(zh: "霓虹一队 · 第 4 站", en: "Neon Team 1 · Stop 4"), CheinCopy(zh: "商家临时闭店，玩家无法核验", en: "Merchant closed temporarily. Players can't verify")),
            (CheinCopy(zh: "夜航小分队 · 第 3 站", en: "Night Flight Squad · Stop 3"), CheinCopy(zh: "玩家申请跳过本题", en: "Player requests to skip this question"))
        ]
        let modes = [
            CheinCopy(zh: "启用备用方案", en: "Use backup plan"),
            CheinCopy(zh: "记为保底完成", en: "Mark as guaranteed complete"),
            CheinCopy(zh: "暂不处理，继续观察", en: "Don't act yet, keep watching")
        ]
        let ready = incident >= 0 && mode >= 0
        return ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                TopicSheetTitle(title: CheinCopy(zh: "现场事件", en: "On-site events"))
                ForEach(events.indices, id: \.self) { index in
                    Button { incident = index } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                L10Text(copy: events[index].0, style: .body)
                                L10Text(copy: events[index].1, style: .footnote, color: CheinColor.textSecondary)
                            }
                            Spacer(minLength: CheinRadius.xs)
                            L10Text(copy: picked(incident == index), style: .footnote, color: incident == index ? CheinColor.textPrimary : CheinColor.textTertiary)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight)
                    }
                    .buttonStyle(L10Press())
                }
                L10Foot(copy: CheinCopy(zh: "处理方式", en: "Resolution"))
                ForEach(modes.indices, id: \.self) { index in
                    Button { mode = index } label: {
                        HStack {
                            L10Text(copy: modes[index], style: .body)
                            Spacer(minLength: CheinRadius.xs)
                            L10Text(copy: picked(mode == index), style: .footnote, color: mode == index ? CheinColor.textPrimary : CheinColor.textTertiary)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight)
                    }
                    .buttonStyle(L10Press())
                }
                if handling {
                    SpinButton(title: CheinCopy(zh: "确认处理", en: "Confirm handling").text(lang), spinning: true) {}
                        .padding(.horizontal, CheinSpace.side)
                } else {
                    L10FormButton(
                        title: CheinCopy(zh: "确认处理", en: "Confirm handling"),
                        isComplete: ready,
                        missing: incident < 0
                            ? CheinCopy(zh: "先选择一件现场事件", en: "Select an on-site event first")
                            : CheinCopy(zh: "先选择处理方式", en: "Select a resolution first")
                    ) {
                        handling = true
                        hold {
                            handling = false
                            session.say(CheinCopy(zh: "现场事件已处理", en: "On-site event handled"), lang)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
            }
        }
        .background(CheinColor.ground)
    }

    private func round(_ system: String, _ title: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: CheinRadius.xs) {
                Image(systemName: system)
                    .font(.chein(.body, weight: .semibold))
                    .frame(width: 56, height: 56)
                    .background(.ultraThinMaterial, in: Circle())
                L10Text(copy: title, style: .footnote, alignment: .center)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L10Press())
        .foregroundStyle(CheinColor.textPrimary)
    }

    private func metaChip(_ copy: CheinCopy) -> some View {
        L10Text(copy: copy, style: .caption)
            .padding(.horizontal, CheinRadius.s)
            .frame(minHeight: 28)
            .overlay(Capsule().strokeBorder(CheinColor.textTertiary))
    }

    private func eventStatus(_ label: CheinCopy) -> CheinCopy {
        switch label.zh {
        case "审核中": CheinCopy(zh: "活动状态 审核中", en: "Event status Under review")
        case "未通过": CheinCopy(zh: "活动状态 未通过", en: "Event status Didn't pass")
        case "已确认": CheinCopy(zh: "活动状态 已确认", en: "Event status Confirmed")
        case "准备中": CheinCopy(zh: "活动状态 准备中", en: "Event status Preparing")
        case "进行中": CheinCopy(zh: "活动状态 进行中", en: "Event status In progress")
        case "已结束": CheinCopy(zh: "活动状态 已结束", en: "Event status Ended")
        default: label
        }
    }

    private func onlyShow(_ chip: CheinCopy) -> CheinCopy {
        switch chip.zh {
        case "全部": CheinCopy(zh: "只看全部", en: "Only show All")
        case "待核销": CheinCopy(zh: "只看待核销", en: "Only show Awaiting redemption")
        case "已接洽": CheinCopy(zh: "只看已接洽", en: "Only show Contacted")
        case "已核销": CheinCopy(zh: "只看已核销", en: "Only show Redeemed")
        default: chip
        }
    }

    private func selectedMember(_ name: CheinCopy) -> CheinCopy {
        switch name.zh {
        case "林夏": CheinCopy(zh: "已选择 林夏", en: "Selected Lin Xia")
        case "阿柚": CheinCopy(zh: "已选择 阿柚", en: "Selected A-You")
        case "周一一": CheinCopy(zh: "已选择 周一一", en: "Selected Mon Mon")
        default: name
        }
    }

    private func contactTitle(_ name: CheinCopy) -> CheinCopy {
        switch name.zh {
        case "林夏": CheinCopy(zh: "联系 林夏", en: "Contact Lin Xia")
        case "阿柚": CheinCopy(zh: "联系 阿柚", en: "Contact A-You")
        case "Momo": CheinCopy(zh: "联系 Momo", en: "Contact Momo")
        default: name
        }
    }

    private func callButton(_ phone: CheinCopy) -> CheinCopy {
        switch phone.zh {
        case "138****5621": CheinCopy(zh: "呼叫 138****5621", en: "Call 138****5621")
        case "139****0218": CheinCopy(zh: "呼叫 139****0218", en: "Call 139****0218")
        case "186****3321": CheinCopy(zh: "呼叫 186****3321", en: "Call 186****3321")
        default: phone
        }
    }

    private func dialLabel(_ name: CheinCopy) -> CheinCopy {
        switch name.zh {
        case "林夏": CheinCopy(zh: "拨打 林夏 的电话", en: "Call Lin Xia")
        case "阿柚": CheinCopy(zh: "拨打 阿柚 的电话", en: "Call A-You’s phone")
        case "Momo": CheinCopy(zh: "拨打 Momo 的电话", en: "Call Momo’s phone")
        default: name
        }
    }

    private func meetupChanged(_ day: CheinCopy, _ hour: String, _ minute: String) -> CheinCopy {
        switch (day.zh, hour, minute) {
        case ("12月13日", "19", "30"): CheinCopy(zh: "集合时间已改为 12月13日 19:30", en: "Meetup time changed to Dec 13 19:30")
        case ("12月13日", "18", "00"): CheinCopy(zh: "集合时间已改为 12月13日 18:00", en: "Meetup time changed to Dec 13 18:00")
        case ("12月13日", "18", "15"): CheinCopy(zh: "集合时间已改为 12月13日 18:15", en: "Meetup time changed to Dec 13 18:15")
        case ("12月13日", "18", "30"): CheinCopy(zh: "集合时间已改为 12月13日 18:30", en: "Meetup time changed to Dec 13 18:30")
        case ("12月13日", "18", "45"): CheinCopy(zh: "集合时间已改为 12月13日 18:45", en: "Meetup time changed to Dec 13 18:45")
        case ("12月13日", "19", "00"): CheinCopy(zh: "集合时间已改为 12月13日 19:00", en: "Meetup time changed to Dec 13 19:00")
        case ("12月13日", "19", "15"): CheinCopy(zh: "集合时间已改为 12月13日 19:15", en: "Meetup time changed to Dec 13 19:15")
        case ("12月13日", "19", "45"): CheinCopy(zh: "集合时间已改为 12月13日 19:45", en: "Meetup time changed to Dec 13 19:45")
        case ("12月13日", "20", "00"): CheinCopy(zh: "集合时间已改为 12月13日 20:00", en: "Meetup time changed to Dec 13 20:00")
        case ("12月13日", "20", "15"): CheinCopy(zh: "集合时间已改为 12月13日 20:15", en: "Meetup time changed to Dec 13 20:15")
        case ("12月13日", "20", "30"): CheinCopy(zh: "集合时间已改为 12月13日 20:30", en: "Meetup time changed to Dec 13 20:30")
        case ("12月13日", "20", "45"): CheinCopy(zh: "集合时间已改为 12月13日 20:45", en: "Meetup time changed to Dec 13 20:45")
        case ("12月13日", "21", "00"): CheinCopy(zh: "集合时间已改为 12月13日 21:00", en: "Meetup time changed to Dec 13 21:00")
        case ("12月13日", "21", "15"): CheinCopy(zh: "集合时间已改为 12月13日 21:15", en: "Meetup time changed to Dec 13 21:15")
        case ("12月13日", "21", "30"): CheinCopy(zh: "集合时间已改为 12月13日 21:30", en: "Meetup time changed to Dec 13 21:30")
        case ("12月13日", "21", "45"): CheinCopy(zh: "集合时间已改为 12月13日 21:45", en: "Meetup time changed to Dec 13 21:45")
        case ("12月14日", "18", "00"): CheinCopy(zh: "集合时间已改为 12月14日 18:00", en: "Meetup time changed to Dec 14 18:00")
        case ("12月14日", "18", "15"): CheinCopy(zh: "集合时间已改为 12月14日 18:15", en: "Meetup time changed to Dec 14 18:15")
        case ("12月14日", "18", "30"): CheinCopy(zh: "集合时间已改为 12月14日 18:30", en: "Meetup time changed to Dec 14 18:30")
        case ("12月14日", "18", "45"): CheinCopy(zh: "集合时间已改为 12月14日 18:45", en: "Meetup time changed to Dec 14 18:45")
        case ("12月14日", "19", "00"): CheinCopy(zh: "集合时间已改为 12月14日 19:00", en: "Meetup time changed to Dec 14 19:00")
        case ("12月14日", "19", "15"): CheinCopy(zh: "集合时间已改为 12月14日 19:15", en: "Meetup time changed to Dec 14 19:15")
        case ("12月14日", "19", "30"): CheinCopy(zh: "集合时间已改为 12月14日 19:30", en: "Meetup time changed to Dec 14 19:30")
        case ("12月14日", "19", "45"): CheinCopy(zh: "集合时间已改为 12月14日 19:45", en: "Meetup time changed to Dec 14 19:45")
        case ("12月14日", "20", "00"): CheinCopy(zh: "集合时间已改为 12月14日 20:00", en: "Meetup time changed to Dec 14 20:00")
        case ("12月14日", "20", "15"): CheinCopy(zh: "集合时间已改为 12月14日 20:15", en: "Meetup time changed to Dec 14 20:15")
        case ("12月14日", "20", "30"): CheinCopy(zh: "集合时间已改为 12月14日 20:30", en: "Meetup time changed to Dec 14 20:30")
        case ("12月14日", "20", "45"): CheinCopy(zh: "集合时间已改为 12月14日 20:45", en: "Meetup time changed to Dec 14 20:45")
        case ("12月14日", "21", "00"): CheinCopy(zh: "集合时间已改为 12月14日 21:00", en: "Meetup time changed to Dec 14 21:00")
        case ("12月14日", "21", "15"): CheinCopy(zh: "集合时间已改为 12月14日 21:15", en: "Meetup time changed to Dec 14 21:15")
        case ("12月14日", "21", "30"): CheinCopy(zh: "集合时间已改为 12月14日 21:30", en: "Meetup time changed to Dec 14 21:30")
        case ("12月14日", "21", "45"): CheinCopy(zh: "集合时间已改为 12月14日 21:45", en: "Meetup time changed to Dec 14 21:45")
        case ("12月15日", "18", "00"): CheinCopy(zh: "集合时间已改为 12月15日 18:00", en: "Meetup time changed to Dec 15 18:00")
        case ("12月15日", "18", "15"): CheinCopy(zh: "集合时间已改为 12月15日 18:15", en: "Meetup time changed to Dec 15 18:15")
        case ("12月15日", "18", "30"): CheinCopy(zh: "集合时间已改为 12月15日 18:30", en: "Meetup time changed to Dec 15 18:30")
        case ("12月15日", "18", "45"): CheinCopy(zh: "集合时间已改为 12月15日 18:45", en: "Meetup time changed to Dec 15 18:45")
        case ("12月15日", "19", "00"): CheinCopy(zh: "集合时间已改为 12月15日 19:00", en: "Meetup time changed to Dec 15 19:00")
        case ("12月15日", "19", "15"): CheinCopy(zh: "集合时间已改为 12月15日 19:15", en: "Meetup time changed to Dec 15 19:15")
        case ("12月15日", "19", "30"): CheinCopy(zh: "集合时间已改为 12月15日 19:30", en: "Meetup time changed to Dec 15 19:30")
        case ("12月15日", "19", "45"): CheinCopy(zh: "集合时间已改为 12月15日 19:45", en: "Meetup time changed to Dec 15 19:45")
        case ("12月15日", "20", "00"): CheinCopy(zh: "集合时间已改为 12月15日 20:00", en: "Meetup time changed to Dec 15 20:00")
        case ("12月15日", "20", "15"): CheinCopy(zh: "集合时间已改为 12月15日 20:15", en: "Meetup time changed to Dec 15 20:15")
        case ("12月15日", "20", "30"): CheinCopy(zh: "集合时间已改为 12月15日 20:30", en: "Meetup time changed to Dec 15 20:30")
        case ("12月15日", "20", "45"): CheinCopy(zh: "集合时间已改为 12月15日 20:45", en: "Meetup time changed to Dec 15 20:45")
        case ("12月15日", "21", "00"): CheinCopy(zh: "集合时间已改为 12月15日 21:00", en: "Meetup time changed to Dec 15 21:00")
        case ("12月15日", "21", "15"): CheinCopy(zh: "集合时间已改为 12月15日 21:15", en: "Meetup time changed to Dec 15 21:15")
        case ("12月15日", "21", "30"): CheinCopy(zh: "集合时间已改为 12月15日 21:30", en: "Meetup time changed to Dec 15 21:30")
        case ("12月15日", "21", "45"): CheinCopy(zh: "集合时间已改为 12月15日 21:45", en: "Meetup time changed to Dec 15 21:45")
        default: CheinCopy(zh: "集合时间已改为 \(day.zh) \(hour):\(minute)", en: "Meetup time changed to \(day.en) \(hour):\(minute)")
        }
    }

    private func stat(_ value: String, _ label: CheinCopy, outcome: CheinCopy? = nil) -> some View {
        Button {
            if let outcome {
                session.say(outcome, lang)
            } else {
                present(.customers)
            }
        } label: {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text(value)
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                L10Text(copy: label, style: .caption, color: CheinColor.textTertiary)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            .padding(CheinRadius.s)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L10Press())
    }

    private func sessionRow(_ when: CheinCopy, _ who: CheinCopy, _ eta: CheinCopy) -> some View {
        Button { router.to(CheinLink.to("club-event-ops")) } label: {
            HStack(alignment: .top, spacing: CheinRadius.s) {
                Circle().fill(CheinColor.success).frame(width: CheinRadius.xs, height: CheinRadius.xs).padding(.top, CheinRadius.s)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L10Text(copy: when, style: .body)
                    L10Text(copy: who, style: .footnote, color: CheinColor.textSecondary)
                    L10Text(copy: eta, style: .caption, color: CheinColor.success)
                }
                Spacer(minLength: CheinRadius.xs)
                L10Badge(text: CheinCopy(zh: "每周", en: "Weekly").text(lang))
            }
            .padding(CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
        }
        .buttonStyle(L10Press())
    }

    private func labeled(_ title: CheinCopy, chevron: Bool) -> some View {
        HStack {
            L10Text(copy: title, style: .body)
            Spacer(minLength: CheinRadius.xs)
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
        .contentShape(Rectangle())
    }

    private func linkRow(_ title: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) { labeled(title, chevron: true) }
            .buttonStyle(L10Press())
    }

    private func doneRow(_ title: CheinCopy, _ value: CheinCopy, _ outcome: CheinCopy) -> some View {
        valueRow(title, value, .neutral, note: .text(outcome))
    }

    private func picked(_ on: Bool) -> CheinCopy {
        on ? CheinCopy(zh: "已选", en: "Selected") : CheinCopy(zh: "选择", en: "Select")
    }

    private var broadcastLimit: Int { 200 }

    /// `closes`: prototype `run()` closes the sheet stack before a declarative toast fired from inside a sheet.
    private func valueRow(_ title: CheinCopy, _ value: CheinCopy, _ tone: L10Badge.Tone, note: RowNote = .pair, closes: Bool = false, action: @escaping () -> Void = {}) -> some View {
        Button {
            if closes { closeAll() }
            switch note {
            case .pair:
                session.say(CheinCopy(zh: "\(title.zh) · \(value.zh)", en: "\(title.en) · \(value.en)"), lang)
            case .text(let copy):
                session.say(copy, lang)
            case .none:
                break
            }
            action()
        } label: {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                L10Text(copy: title, style: .body)
                Spacer(minLength: CheinRadius.xs)
                L10Text(copy: value, style: .body, color: tone == .ok ? CheinColor.success : tone == .warn ? CheinColor.warning : CheinColor.textSecondary)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(L10Press())
    }

    private func merchantLine(_ title: CheinCopy, _ value: CheinCopy, _ tone: L10Badge.Tone, _ outcome: CheinCopy) -> some View {
        valueRow(title, value, tone, note: .text(outcome), closes: true)
    }

    private func merchantContact(_ name: CheinCopy, _ sub: CheinCopy, _ phone: String?) -> some View {
        HStack(alignment: .center, spacing: CheinRadius.s) {
            L10Avatar(name: name.text(lang), diameter: CheinHit.minimum)
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                L10Text(copy: name, style: .body, weight: .semibold)
                L10Text(copy: sub, style: .footnote, color: CheinColor.textSecondary)
                L10Text(
                    copy: phone == nil
                        ? CheinCopy(zh: "商家未公开联系方式", en: "Merchant hasn't made contact info public")
                        : CheinCopy(zh: phone ?? "", en: phone ?? ""),
                    style: .footnote,
                    color: CheinColor.textTertiary
                )
            }
            Spacer(minLength: CheinRadius.xs)
            if phone != nil {
                L10MiniButton(title: CheinCopy(zh: "复制", en: "Copy").text(lang)) {
                    L10Pasteboard.copy(phone ?? "")
                    session.say(CheinCopy(zh: "手机号已复制", en: "Phone number copied"), lang)
                    session.feel(.success)
                }
                .accessibilityLabel(Text(CheinCopy(zh: "复制 巷屿咖啡 的手机号", en: "Copy Xiangyu Coffee ’s phone number").text(lang)))
            }
        }
        .padding(CheinSpace.side)
    }

    private func guestRow(_ guest: Guest) -> some View {
        HStack(alignment: .center, spacing: CheinRadius.s) {
            L10Avatar(name: guest.name.text(lang), diameter: CheinHit.minimum)
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                L10Text(copy: guest.name, style: .body, weight: .semibold)
                L10Text(copy: guest.session, style: .footnote, color: CheinColor.textSecondary)
                L10Text(copy: guest.phone, style: .footnote, color: CheinColor.textTertiary)
            }
            if guest.callable {
                Button {
                    dialog = .phone(PhoneTarget(name: guest.name, phone: guest.phone))
                } label: {
                    Image(systemName: "phone")
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.success)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Circle())
                }
                .buttonStyle(L10Press())
                .accessibilityLabel(Text(dialLabel(guest.name).text(lang)))
            }
            VStack(alignment: .trailing, spacing: CheinRadius.xs) {
                L10Badge(text: guest.status.text(lang), tone: guest.tone)
                if let extra = guest.extra {
                    L10Text(copy: extra, style: .caption, color: CheinColor.textTertiary)
                }
            }
        }
        .padding(CheinSpace.side)
    }

    private func desk(_ zh: String, _ en: String, action: @escaping () -> Void) -> some View {
        L10MiniButton(title: CheinCopy(zh: zh, en: en).text(lang), action: action)
    }

    private func rank(_ place: String, _ name: CheinCopy, _ zh: String, _ en: String) -> some View {
        Button { present(.teams) } label: {
            HStack(spacing: CheinRadius.s) {
                Text(place)
                    .font(.chein(.title3, weight: .bold).italic())
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinRadius.l)
                L10Text(copy: name, style: .body, weight: .semibold)
                Spacer(minLength: CheinRadius.xs)
                Text(lang == .en ? en : zh)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
        }
        .buttonStyle(L10Press())
    }
}

private struct TopicSpec {
    let label: CheinCopy
    let primary: CheinCopy
    let disabled: Bool
    let verify: Bool
    let reject: Bool
    let sessions: Bool
    let dot: Color

    static func of(_ phase: String) -> TopicSpec {
        switch phase {
        case "reviewing":
            return TopicSpec(label: CheinCopy(zh: "审核中", en: "Under review"), primary: CheinCopy(zh: "等待审核中", en: "Under review"), disabled: true, verify: false, reject: false, sessions: false, dot: CheinColor.warning)
        case "rejected":
            return TopicSpec(label: CheinCopy(zh: "未通过", en: "Didn't pass"), primary: CheinCopy(zh: "修改并重新提交", en: "Edit and resubmit"), disabled: false, verify: false, reject: true, sessions: true, dot: CheinColor.destructive)
        case "confirmed":
            return TopicSpec(label: CheinCopy(zh: "已确认", en: "Confirmed"), primary: CheinCopy(zh: "开始准备", en: "Start preparing"), disabled: false, verify: false, reject: false, sessions: true, dot: CheinColor.accent)
        case "preparing":
            return TopicSpec(label: CheinCopy(zh: "准备中", en: "Preparing"), primary: CheinCopy(zh: "开始活动", en: "Start event"), disabled: false, verify: false, reject: false, sessions: true, dot: CheinColor.warning)
        case "selfrun":
            return TopicSpec(label: CheinCopy(zh: "进行中", en: "In progress"), primary: CheinCopy(zh: "去核销", en: "Redeem"), disabled: false, verify: true, reject: false, sessions: true, dot: CheinColor.success)
        case "ended":
            return TopicSpec(label: CheinCopy(zh: "已结束", en: "Ended"), primary: CheinCopy(zh: "查看结算报告", en: "View settlement report"), disabled: false, verify: true, reject: false, sessions: true, dot: CheinColor.textTertiary)
        default:
            return TopicSpec(label: CheinCopy(zh: "进行中", en: "In progress"), primary: CheinCopy(zh: "结束活动", en: "End event"), disabled: false, verify: true, reject: false, sessions: true, dot: CheinColor.success)
        }
    }
}

private struct Guest: Identifiable {
    let id = UUID()
    let name: CheinCopy
    let session: CheinCopy
    let phone: CheinCopy
    let status: CheinCopy
    let tone: L10Badge.Tone
    let extra: CheinCopy?
    let bucket: Int
    let callable: Bool

    static let sample: [Guest] = [
        Guest(name: CheinCopy(zh: "林夏", en: "Lin Xia"), session: CheinCopy(zh: "12月13日 19:30 场", en: "Dec 13 19:30"), phone: CheinCopy(zh: "138****5621", en: "138****5621"), status: CheinCopy(zh: "已核销", en: "Redeemed"), tone: .ok, extra: CheinCopy(zh: "核销 14:08", en: "Redeemed 14:08"), bucket: 3, callable: true),
        Guest(name: CheinCopy(zh: "阿柚", en: "A-You"), session: CheinCopy(zh: "12月13日 19:30 场", en: "Dec 13 19:30"), phone: CheinCopy(zh: "139****0218", en: "139****0218"), status: CheinCopy(zh: "待核销", en: "Awaiting redemption"), tone: .warn, extra: nil, bucket: 1, callable: true),
        Guest(name: CheinCopy(zh: "周一一", en: "Mon Mon"), session: CheinCopy(zh: "12月13日 19:30 场", en: "Dec 13 19:30"), phone: CheinCopy(zh: "无号码查看权限", en: "No permission to view the number"), status: CheinCopy(zh: "已接洽", en: "Contacted"), tone: .warn, extra: nil, bucket: 2, callable: false),
        Guest(name: CheinCopy(zh: "Momo", en: "Momo"), session: CheinCopy(zh: "12月20日 19:30 场", en: "Dec 20 19:30"), phone: CheinCopy(zh: "186****3321", en: "186****3321"), status: CheinCopy(zh: "待核销", en: "Awaiting redemption"), tone: .warn, extra: nil, bucket: 1, callable: true)
    ]
}

private struct PhoneTarget: Equatable {
    let name: CheinCopy
    let phone: CheinCopy
}

private enum TopicDialog: Equatable {
    case start
    case phone(PhoneTarget)
}

private struct TopicRule: Identifiable {
    let id: String
    let title: CheinCopy
    let rows: [RuleRow]
    struct RuleRow: Identifiable {
        let id: String
        let title: CheinCopy
        let detail: CheinCopy
        var tone: L10Badge.Tone = .neutral
    }

    static let groups: [TopicRule] = [
        TopicRule(id: "club", title: CheinCopy(zh: "退出俱乐部", en: "Leave club"), rows: [
            RuleRow(id: "a", title: CheinCopy(zh: "主理人不能直接退出", en: "The club host can't leave directly"), detail: CheinCopy(zh: "要先在成员治理里转让主理人，或解散俱乐部。", en: "Transfer club host in Member management first, or disband the club.")),
            RuleRow(id: "b", title: CheinCopy(zh: "退出会一并终止会籍", en: "Leaving also ends membership"), detail: CheinCopy(zh: "会一并处理未到期的会籍：列出已取消的期数、被拦下的账单、待审条数与不可退条数。", en: "Unexpired memberships are handled together: lists canceled periods, blocked bills, pending items and non-refundable items.")),
            RuleRow(id: "c", title: CheinCopy(zh: "群聊清理与退出一起完成", en: "Group cleanup and leaving complete together"), detail: CheinCopy(zh: "群聊权限没清理干净就不会退出，不会出现「退了但群还在」。", en: "If group permissions aren’t fully cleaned up, you won’t leave, so you’ll never be left in a state where you’ve left but the group still shows."), tone: .warn)
        ]),
        TopicRule(id: "team", title: CheinCopy(zh: "退出队伍", en: "Leave team"), rows: [
            RuleRow(id: "d", title: CheinCopy(zh: "最后一人退出 = 队伍解散", en: "Last person leaving = team disbands"), detail: CheinCopy(zh: "同时关闭队伍群聊。", en: "Also closes the team group chat.")),
            RuleRow(id: "e", title: CheinCopy(zh: "队长退出会自动移交", en: "Captain is handed off automatically when they leave"), detail: CheinCopy(zh: "移交给最早加入的其他在队成员，并通知他已成为队长。", en: "Handed to the earliest-joined remaining team member, who will be notified they’re now captain.")),
            RuleRow(id: "f", title: CheinCopy(zh: "不在队里就退不了", en: "You can't get a refund unless you're on the team"), detail: CheinCopy(zh: "只有当前在队的成员能退出。", en: "Only current team members can leave."))
        ]),
        TopicRule(id: "money", title: CheinCopy(zh: "退出以后的钱", en: "Money after leaving"), rows: [
            RuleRow(id: "g", title: CheinCopy(zh: "已核销不退", en: "Redeemed, non-refundable"), detail: CheinCopy(zh: "已核销的报名不可退款；自由探索是唯一例外，需人工核实，请联系客服。", en: "Redeemed sign-ups can't be refunded; Free Explore is the only exception and needs manual verification, so contact Support."), tone: .danger),
            RuleRow(id: "h", title: CheinCopy(zh: "过了时点不退", en: "Non-refundable after the deadline"), detail: CheinCopy(zh: "城市定向按集合时间、自由探索按主题有效期、活动按开始时间，各有一个截止时点。", en: "City Orienteering uses the meeting time, Free Explore uses the theme's validity period, and events use the start time. Each has one deadline.")),
            RuleRow(id: "i", title: CheinCopy(zh: "进了履约窗不退", en: "Non-refundable once in the fulfillment window"), detail: CheinCopy(zh: "已进入履约窗的报名不可退款。", en: "Sign-ups in the fulfillment window aren't refundable.")),
            RuleRow(id: "j", title: CheinCopy(zh: "算不出来 ≠ 不该退", en: "Can’t calculate ≠ shouldn’t refund"), detail: CheinCopy(zh: "退款截止时间缺失时转人工核实，不由系统自行决定。", en: "If the refund deadline is missing, it goes to manual review rather than a system decision."), tone: .warn)
        ]),
        TopicRule(id: "pause", title: CheinCopy(zh: "暂停一个节点", en: "Pause a node"), rows: [
            RuleRow(id: "k", title: CheinCopy(zh: "原因和预计恢复时间都必填", en: "Reason and estimated recovery time are both required"), detail: CheinCopy(zh: "两个都要填，否则提交不了。", en: "Both are required, or you can't submit.")),
            RuleRow(id: "l", title: CheinCopy(zh: "必须绑一个已批准的备用方案", en: "Must be tied to an approved backup plan"), detail: CheinCopy(zh: "不能直接指定备用节点。", en: "A backup node can't be specified directly.")),
            RuleRow(id: "m", title: CheinCopy(zh: "暂停期间这一站停摆", en: "This stop is on hold while paused"), detail: CheinCopy(zh: "玩家提交不了，商家也核验不了。", en: "Players can’t submit, and merchants can’t verify it.")),
            RuleRow(id: "n", title: CheinCopy(zh: "「保底完成」是自动的", en: "\"Guaranteed completion\" is automatic"), detail: CheinCopy(zh: "节点暂停并绑好备用方案后，玩家到达备用节点会自动记为保底完成", en: "After a stop is paused and a backup is linked, players reaching the backup stop are automatically counted as a fallback completion"), tone: .warn)
        ]),
        TopicRule(id: "cancel", title: CheinCopy(zh: "取消一整场", en: "Cancel the whole session"), rows: [
            RuleRow(id: "o", title: CheinCopy(zh: "会下架本场、处理退款并终止候补", en: "This unpublishes the session, processes refunds and ends the waitlist"), detail: CheinCopy(zh: "取消原因 2–255 字必填，会随通知一起发给已报名的人。", en: "Cancellation reason required, 2–255 characters. It will be sent with the notice to people who signed up."), tone: .danger)
        ])
    ]
}

private enum RowNote {
    case pair
    case none
    case text(CheinCopy)
}

private struct SpinButton: View {
    let title: String
    var spinning = false
    var danger = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: CheinRadius.xs) {
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(danger ? CheinColor.textPrimary : CheinColor.primaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if spinning {
                    ProgressView()
                        .tint(danger ? CheinColor.textPrimary : CheinColor.primaryText)
                }
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(danger ? CheinColor.destructive : CheinColor.primaryFill, in: Capsule())
        }
        .buttonStyle(L10Press())
        .disabled(spinning)
    }
}

private struct TopicDanger: View {
    let title: CheinCopy
    var message: CheinCopy?
    var rows: [(String, CheinCopy)]
    let confirm: CheinCopy
    var spinning: Bool
    let onConfirm: () -> Void

    @Environment(\.cheinLang) private var lang
    @Environment(\.topicClose) private var topicClose
    @State private var confirms = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                TopicSheetTitle(title: title)
                if let message {
                    L10Text(copy: message, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, CheinSpace.side)
                }
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                        HStack(alignment: .top, spacing: CheinRadius.s) {
                            Image(systemName: row.0)
                                .font(.chein(.body))
                                .foregroundStyle(row.0 == "exclamationmark.triangle" ? CheinColor.destructive : CheinColor.textTertiary)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            L10Text(copy: row.1, style: .subhead, color: CheinColor.textSecondary)
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                VStack(spacing: CheinRadius.s) {
                    SpinButton(title: confirm.text(lang), spinning: spinning, danger: true) {
                        confirms += 1
                        onConfirm()
                    }
                    .cheinHaptic(.light, trigger: confirms)
                    Button {
                        topicClose()
                    } label: {
                        L10Text(copy: CheinCopy(zh: "取消", en: "Cancel"), style: .body, color: CheinColor.textSecondary, alignment: .center)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L10Press())
                }
                .padding(CheinSpace.side)
            }
        }
        .background(CheinColor.ground)
    }
}

private struct TopicActionCard: View {
    let title: CheinCopy
    let rows: [CheinCopy]
    let onRow: (Int) -> Void
    let onCancel: () -> Void

    @Environment(\.cheinLang) private var lang
    @State private var drag: CGFloat = 0
    @State private var dragging = false
    @State private var snapArmed = false
    @State private var snapTick = 0

    var body: some View {
        GeometryReader { geo in
            let fade = max(0, 1 - max(drag, 0) / max(geo.size.height * 0.5, 1))
            ZStack(alignment: .bottom) {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .opacity(fade)
                    .ignoresSafeArea()
                    .onTapGesture(perform: onCancel)
                VStack(spacing: CheinRadius.s) {
                    Capsule()
                        .fill(CheinColor.textTertiary)
                        .frame(width: CheinSpace.side + CheinRadius.s, height: CheinRadius.xs / 2)
                        .padding(.top, CheinRadius.s)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                        .gesture(pull(geo.size.height))
                        .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
                    L10Text(copy: title, style: .title3, weight: .bold, alignment: .center)
                        .frame(maxWidth: .infinity)
                    ForEach(rows.indices, id: \.self) { index in
                        CheinButton(rows[index].text(lang), kind: .secondary) { onRow(index) }
                    }
                    Button(action: onCancel) {
                        L10Text(copy: CheinCopy(zh: "取消", en: "Cancel"), style: .body, color: CheinColor.textSecondary, alignment: .center)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L10Press())
                }
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
                .padding(CheinRadius.s)
                .offset(y: drag)
                .gesture(pull(geo.size.height))
            }
        }
        .animation(dragging ? nil : CheinMotion.sheet, value: drag)
        .animation(CheinMotion.glass, value: dragging)
        .cheinHaptic(.selection, trigger: snapTick)
        .accessibilityAddTraits(.isModal)
    }

    private func pull(_ height: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 1).onChanged { value in
            dragging = true
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                drag = L10Feel.resist(value.translation.height, range: 0...CGFloat.greatestFiniteMagnitude)
            }
            let inZone = value.translation.height > height * 0.5
            if inZone, snapArmed == false {
                snapArmed = true
                snapTick += 1
            } else if inZone == false {
                snapArmed = false
            }
        }.onEnded { value in
            dragging = false
            let projected = value.predictedEndTranslation.height
            if projected > height * 0.5 {
                if snapArmed == false { snapTick += 1 }
                snapArmed = false
                withAnimation(L10Feel.release(CheinMotion.sheet, response: 0.33, dampingFraction: 1, velocity: value.velocity.height)) {
                    drag = height
                }
                onCancel()
            } else {
                snapArmed = false
                withAnimation(L10Feel.release(CheinMotion.sheet, response: 0.33, dampingFraction: 1, velocity: value.velocity.height)) {
                    drag = 0
                }
            }
        }
    }
}

private struct FlowRow: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? 0
        var x: CGFloat = 0
        var y: CGFloat = 0
        var row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + spacing + size.width > maxWidth {
                y += row + spacing
                x = 0
                row = 0
            }
            row = max(row, size.height)
            x += (x > 0 ? spacing : 0) + size.width
        }
        return CGSize(width: maxWidth, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + spacing + size.width > bounds.maxX {
                y += row + spacing
                x = bounds.minX
                row = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: size.width, height: size.height))
            row = max(row, size.height)
            x += size.width + spacing
        }
    }
}

private enum TopicSheet: String, Identifiable {
    case more, merchants, customers, broadcast, rules
    case endSession, endTopic, scan, opsTime, unlock, teams, roles, incidents, share
    var id: String { rawValue }
    var full: Bool {
        switch self {
        case .more, .customers, .rules, .broadcast, .unlock, .incidents, .roles: true
        default: false
        }
    }
}

struct TopicCloseKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

struct TopicDragHandlers {
    var changed: (CGFloat) -> Void
    /// Translation, predicted end, and velocity of the vertical drag.
    var ended: (CGFloat, CGFloat, CGFloat) -> Void
}

struct TopicDragKey: EnvironmentKey {
    static let defaultValue = TopicDragHandlers(changed: { _ in }, ended: { _, _, _ in })
}

extension EnvironmentValues {
    var topicClose: () -> Void {
        get { self[TopicCloseKey.self] }
        set { self[TopicCloseKey.self] = newValue }
    }

    var topicDrag: TopicDragHandlers {
        get { self[TopicDragKey.self] }
        set { self[TopicDragKey.self] = newValue }
    }
}

struct TopicSheetTitle: View {
    let title: CheinCopy

    @Environment(\.cheinLang) private var lang
    @Environment(\.topicClose) private var topicClose
    @Environment(\.topicDrag) private var topicDrag

    var body: some View {
        VStack(spacing: CheinRadius.xs) {
            Capsule()
                .fill(CheinColor.textTertiary)
                .frame(width: CheinSpace.side + CheinRadius.s, height: CheinRadius.xs / 2)
                .padding(.top, CheinRadius.s)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
                .gesture(pull)
                .accessibilityLabel(Text(CheinCopy(zh: "调整高度", en: "Adjust height").text(lang)))
            HStack(alignment: .center, spacing: CheinRadius.s) {
                L10Text(copy: title, style: .title3, weight: .bold)
                Spacer(minLength: CheinRadius.xs)
                Button(action: topicClose) {
                    Image(systemName: "xmark")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .buttonStyle(L10Press())
                .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
            }
            .padding(.horizontal, CheinSpace.side)
            .contentShape(Rectangle())
            .gesture(pull)
        }
        .animation(CheinMotion.glass, value: title.zh)
    }

    private var pull: some Gesture {
        DragGesture(minimumDistance: 1).onChanged { value in
            topicDrag.changed(value.translation.height)
        }.onEnded { value in
            topicDrag.ended(value.translation.height, value.predictedEndTranslation.height, value.velocity.height)
        }
    }
}

struct TopicShareButton: View {
    /// Glass disc while the button floats over the hero picture (prototype `nav.clear`).
    var glass: Bool = false
    let action: () -> Void

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: "square.and.arrow.up")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background {
                    if glass { Circle().fill(.ultraThinMaterial) }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(L10Press())
        .accessibilityLabel(Text(L10Word.share.text(lang)))
        .cheinHaptic(.light, trigger: taps)
    }
}

struct TopicShareBody: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.topicClose) private var topicClose
    @EnvironmentObject private var session: L10Session

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                TopicSheetTitle(title: L10Word.share)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: CheinSpace.side) {
                        ForEach(L10Share.targets) { target in
                            Button {
                                session.feel(target.haptic)
                                session.say(target.outcome, lang)
                                topicClose()
                            } label: {
                                VStack(spacing: CheinRadius.xs) {
                                    Image(systemName: target.system)
                                        .font(.chein(.title3))
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                        .background(CheinColor.secondaryFill, in: Circle())
                                    L10Text(copy: target.title, style: .caption, alignment: .center)
                                        .frame(width: CheinSpace.rowHeight + CheinSpace.side)
                                }
                                .frame(minHeight: CheinHit.minimum)
                            }
                            .buttonStyle(L10Press())
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .background(CheinColor.ground.opacity(0.94))
    }
}

struct TopicDeck<Item: Identifiable, Content: View>: View {
    @Binding var items: [Item]
    var sunk: Bool
    var full: (Item) -> Bool
    var onRelease: (Bool) -> Void
    @ViewBuilder var content: (Item) -> Content

    @State private var drag: CGFloat = 0
    @State private var dragging = false
    /// Prototype sheet drag: flicking a half sheet up past 40 pt raises it to the large detent.
    @State private var raised = false
    @State private var snapArmed = false
    @State private var snapTick = 0
    @State private var settleTask: Task<Void, Never>?

    var body: some View {
        GeometryReader { geo in
            let height = max(geo.size.height, 1)
            let fade = max(0, 1 - max(drag, 0) / height)
            ZStack(alignment: .bottom) {
                if !items.isEmpty {
                    CheinColor.ground.opacity(0.55 * fade)
                        .background(Material.ultraThin)
                        .ignoresSafeArea()
                        .onTapGesture { dismissTop(height) }
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        let top = index == items.count - 1
                        let behind = !top || sunk
                        panel(item, height: height, top: top)
                            .scaleEffect(behind ? 0.92 : 1)
                            .offset(y: top ? drag : CGFloat(items.count - 1 - index) * 8)
                            .allowsHitTesting(top && !sunk)
                    }
                }
            }
            .environment(\.topicClose, { dismissTop(height) })
            .environment(\.topicDrag, TopicDragHandlers(
                changed: { value in
                    settleTask?.cancel()
                    dragging = true
                    var transaction = Transaction()
                    transaction.disablesAnimations = true
                    withTransaction(transaction) {
                        drag = L10Feel.resist(value, range: -40...CGFloat.greatestFiniteMagnitude)
                    }
                    let inZone = value > height * 0.5
                    if inZone, snapArmed == false {
                        snapArmed = true
                        snapTick += 1
                    } else if inZone == false {
                        snapArmed = false
                    }
                },
                ended: { _, predicted, velocity in
                    dragging = false
                    let spring = L10Feel.release(CheinMotion.sheet, response: 0.33, dampingFraction: 1, velocity: velocity)
                    if predicted > height * 0.5 {
                        if snapArmed == false { snapTick += 1 }
                        snapArmed = false
                        withAnimation(spring) { drag = height }
                        onRelease(true)
                        let snapshot = items.count
                        settleTask?.cancel()
                        settleTask = Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 280_000_000)
                            guard Task.isCancelled == false else { return }
                            drag = 0
                            if items.count == snapshot, !items.isEmpty { items.removeLast() }
                        }
                    } else {
                        snapArmed = false
                        withAnimation(spring) {
                            drag = 0
                            if predicted < -(CheinSpace.titleToContent + CheinRadius.m), let last = items.last, !full(last) { raised = true }
                        }
                        onRelease(false)
                    }
                }
            ))
        }
        .cheinHaptic(.selection, trigger: snapTick)
        .animation(dragging ? nil : CheinMotion.sheet, value: drag)
        .animation(CheinMotion.sheet, value: items.count)
        .animation(CheinMotion.sheet, value: sunk)
        .animation(CheinMotion.glass, value: items.isEmpty)
        .animation(CheinMotion.sheet, value: raised)
        .onChange(of: items.count) { _, _ in raised = false }
        .ignoresSafeArea()
        .allowsHitTesting(!items.isEmpty)
    }

    private func panel(_ item: Item, height: CGFloat, top: Bool) -> some View {
        content(item)
            .frame(maxWidth: .infinity, maxHeight: full(item) || (top && raised) ? height : height * 0.62, alignment: .top)
            .background(Material.ultraThin)
            .background(CheinColor.ground.opacity(0.94))
            .clipShape(CheinRadius.continuous(CheinRadius.sheet))
            .onAppear {
                guard top, drag == 0 else { return }
                drag = height * 0.2
                withAnimation(CheinMotion.sheet) { drag = 0 }
            }
    }

    private func dismissTop(_ height: CGFloat) {
        settleTask?.cancel()
        withAnimation(CheinMotion.sheet) { drag = height }
        onRelease(true)
        let snapshot = items.count
        settleTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 280_000_000)
            guard Task.isCancelled == false else { return }
            drag = 0
            if items.count == snapshot, !items.isEmpty { items.removeLast() }
        }
    }
}

struct TopicSwipeBack: ViewModifier {
    var enabled: Bool
    var back: () -> Void

    @State private var offset: CGFloat = 0
    @State private var dragging = false
    @State private var snapArmed = false
    @State private var snapTick = 0
    @State private var popTask: Task<Void, Never>?

    func body(content: Content) -> some View {
        GeometryReader { geo in
            content
                .offset(x: offset)
                .gesture(
                    DragGesture(minimumDistance: 8).onChanged { value in
                        guard enabled, value.startLocation.x < 24 else { return }
                        if dragging == false, abs(value.translation.width) < 12 || abs(value.translation.width) < abs(value.translation.height) * 1.4 {
                            return
                        }
                        if dragging == false {
                            popTask?.cancel()
                        }
                        dragging = true
                        var transaction = Transaction()
                        transaction.disablesAnimations = true
                        withTransaction(transaction) {
                            offset = L10Feel.resist(value.translation.width, range: 0...CGFloat.greatestFiniteMagnitude)
                        }
                        let inZone = value.translation.width > geo.size.width * 0.5
                        if inZone, snapArmed == false {
                            snapArmed = true
                            snapTick += 1
                        } else if inZone == false {
                            snapArmed = false
                        }
                    }.onEnded { value in
                        let was = dragging
                        dragging = false
                        guard enabled, was else { return }
                        let projected = value.predictedEndTranslation.width
                        let go = projected > geo.size.width * 0.5
                        if go, snapArmed == false { snapTick += 1 }
                        snapArmed = false
                        let fallback = go ? CheinMotion.swipeBackFinish : CheinMotion.swipeBackCancel
                        let response = go ? 0.32 : 0.36
                        let damping = go ? 1.0 : 0.84
                        withAnimation(L10Feel.release(fallback, response: response, dampingFraction: damping, velocity: value.velocity.width)) {
                            offset = go ? geo.size.width : 0
                        }
                        if go {
                            popTask?.cancel()
                            popTask = Task { @MainActor in
                                try? await Task.sleep(nanoseconds: 280_000_000)
                                guard Task.isCancelled == false else { return }
                                back()
                                offset = 0
                            }
                        }
                    }
                )
                .cheinHaptic(.selection, trigger: snapTick)
        }
    }
}

extension View {
    func topicSwipeBack(enabled: Bool, back: @escaping () -> Void) -> some View {
        modifier(TopicSwipeBack(enabled: enabled, back: back))
    }
}
