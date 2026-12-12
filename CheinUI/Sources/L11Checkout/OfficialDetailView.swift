import SwiftUI
import CheinDesign

private struct L11Mission: Identifiable {
    let id: Int
    let title: CheinCopy
    let topic: CheinCopy?
    let detail: CheinCopy
    let done: Bool
    let arrive: Bool
    let unsupported: Bool
}

struct OfficialDetailView: View {
    var store: L11Store
    @Environment(\.cheinLang) private var lang
    @State private var joining = false

    private var state: String { store.officialState }
    private var joined: Bool { state == "joined" }
    private var ended: Bool { state == "ended" }

    private var missions: [L11Mission] {
        [
            L11Mission(id: 0, title: CheinCopy(zh: "到达外滩源集合点", en: "Reach the Rockbund meeting point"), topic: CheinCopy(zh: "外滩夜行档案", en: "Bund Night Walk archive"), detail: CheinCopy(zh: "到达后自动验证", en: "Auto-verify on arrival"), done: true, arrive: false, unsupported: false),
            L11Mission(id: 1, title: CheinCopy(zh: "点亮老码头街区", en: "Light up the Old Dock district"), topic: nil, detail: CheinCopy(zh: "在漫游中点亮该街区", en: "Light up this block while roaming"), done: false, arrive: true, unsupported: false),
            L11Mission(id: 2, title: CheinCopy(zh: "完成外滩夜行档案", en: "Complete the Bund Night Walk file"), topic: CheinCopy(zh: "外滩夜行档案", en: "Bund Night Walk archive"), detail: CheinCopy(zh: "完成全部 5 个节点", en: "Complete all 5 nodes"), done: false, arrive: false, unsupported: false),
            L11Mission(id: 3, title: CheinCopy(zh: "上传一张夜景照片", en: "Upload a night photo"), topic: nil, detail: CheinCopy(zh: "小程序暂不支持该任务", en: "The mini program doesn't support this task yet"), done: false, arrive: false, unsupported: true)
        ]
    }

    var body: some View {
        L11Scroll {
            if state == "loading" {
                L11Skeleton()
            } else if state == "error" {
                L11Status(
                    systemImage: "wifi.exclamationmark",
                    title: t("活动详情加载失败", "Couldn’t load event details"),
                    actionTitle: t("重新读取", "Reload"),
                    action: { store.officialState = "normal" }
                )
            } else {
                content
            }
        }
        .safeAreaInset(edge: .bottom) {
            if state == "loading" || state == "error" { EmptyView() } else { bar }
        }
        .l11Nav(title: "", showsTitle: false, back: { store.pop() }) {
            if state == "loading" || state == "error" {
                EmptyView()
            } else {
                L11GlassIcon(systemImage: "square.and.arrow.up", label: t("分享", "Share")) {
                    store.openShare()
                }
            }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            hero
            stats
            intro
            chapters
            tasks
            board
            rewards
        }
    }

    private var hero: some View {
        ZStack(alignment: .bottomLeading) {
            CheinColor.surface
            LinearGradient(colors: [Color.clear, CheinColor.ground], startPoint: .top, endPoint: .bottom)
            HStack(alignment: .bottom) {
                L11Badge(text: t("城市探索", "City exploration"), tone: CheinColor.textPrimary)
                Spacer()
                Button {
                    store.toast(t("城瘾官方发起的活动", "Events hosted by Chein Official"))
                } label: {
                    Text(t("城瘾官方 发起", "Hosted by Chein Official"))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
            }
            .padding(CheinSpace.side)
        }
        .frame(height: CheinSpace.rowHeight * 4)
    }

    private var stats: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                stat(t("参与", "Participate"), "1,284") {
                    store.toast(t("已有 1,284 人参与", "1,284 people have joined"))
                }
                if joined {
                    stat(t("我的进度", "My progress"), "1 / 4", caption: t("有效任务", "Valid tasks"))
                }
                stat(t("活动周期", "Event period"), t("30 天", "30 days"))
                stat(t("开放时间", "Opening hours"), "12.01 – 12.31")
                stat(t("活动范围", "Event area"), t("上海", "Shanghai"), caption: ended ? t("活动已结束", "Event ended") : t("还剩 20 天", "20 days left"))
                stat(t("活动任务", "Event tasks"), "4")
            }
            .padding(.vertical, CheinRadius.s)
        }
        .background(CheinColor.surface)
    }

    private func stat(_ title: String, _ value: String, caption: String? = nil, action: (() -> Void)? = nil) -> some View {
        Button(action: { action?() }) {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text(title)
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(value)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let caption {
                    Text(caption)
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minWidth: CheinSpace.rowHeight + CheinSpace.sectionTop, minHeight: CheinSpace.rowHeight, alignment: .leading)
        }
        .buttonStyle(.plain)
        .disabled(action == nil)
    }

    private var intro: some View {
        L11Section(title: t("外滩夜行档案", "Bund Night Walk archive")) {
            Text(t("一个月内，沿着黄浦江完成四项城市任务，点亮属于你的外滩。", "Within one month, complete four city tasks along the Huangpu River and light up your own Bund."))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            L11ValueRow(title: t("上海 · 外滩", "Shanghai · the Bund"), value: t("查看地图", "View map"), systemImage: "mappin", showsChevron: true) {
                store.go("roam-map")
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
    }

    private var chapters: some View {
        L11Section(title: t("活动介绍", "Event description")) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinSpace.cardGap) {
                    chapter(0, t("沿江线索", "River clues"))
                    chapter(1, t("老码头", "Old Dock"))
                    chapter(2, t("终点热饮", "Hot drink at the finish"))
                }
            }
        }
    }

    private func chapter(_ index: Int, _ title: String) -> some View {
        Button {
            store.toast(title)
        } label: {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                CheinColor.secondaryFill
                    .frame(height: CheinSpace.rowHeight + CheinSpace.sectionTop)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(title)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(t("第 \(index + 1) 段 · 约 30 分钟", "Part \(index + 1) · about 30 min"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(CheinRadius.s)
            }
            .frame(width: CheinSpace.rowHeight * 3, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(.plain)
    }

    private var tasks: some View {
        L11Section(title: t("我的活动任务", "My event tasks")) {
            Text(joined ? t("1 / 4 已完成", "1 / 4 done") : t("报名后计入", "Counts after sign-up"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
            if joined == false {
                Text(t("报名后的到达才计入活动", "Only arrivals after signing up count toward the event"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            L11Card {
                ForEach(missions, id: \.id) { mission in
                    Button {
                        open(mission)
                    } label: {
                        HStack(alignment: .center, spacing: CheinRadius.s) {
                            ZStack {
                                Circle().fill(joined && mission.done ? CheinColor.success : CheinColor.secondaryFill)
                                if joined && mission.done {
                                    Image(systemName: "checkmark")
                                        .font(.chein(.caption, weight: .bold))
                                        .foregroundStyle(CheinColor.textPrimary)
                                } else {
                                    Text("\(mission.id + 1)")
                                        .font(.chein(.footnote, weight: .semibold))
                                        .foregroundStyle(CheinColor.textPrimary)
                                }
                            }
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                Text(mission.title.text(lang))
                                    .font(.chein(.body, weight: .semibold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                                if let topic = mission.topic {
                                    Text(t("绑定主题：\(topic.text(lang))", "Linked theme: \(topic.text(lang))"))
                                        .font(.chein(.footnote))
                                        .foregroundStyle(CheinColor.textTertiary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Text(mission.detail.text(lang))
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.textTertiary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: CheinRadius.xs)
                            Text(status(mission).text(lang))
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(statusColor(mission))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func open(_ mission: L11Mission) {
        if joined == false {
            store.toast(t("报名后才能完成任务", "Sign up to complete tasks"), haptic: .warning)
            return
        }
        if mission.done {
            store.toast(t("已验证", "Verified"))
            return
        }
        if mission.unsupported {
            store.toast(t("小程序暂不支持该任务", "The mini program doesn't support this task yet"), haptic: .warning)
            return
        }
        if mission.arrive {
            store.go("roam")
            return
        }
        store.go("topic-detail")
    }

    private func status(_ mission: L11Mission) -> CheinCopy {
        if joined && mission.done { return CheinCopy(zh: "已验证", en: "Verified") }
        if mission.unsupported { return CheinCopy(zh: "暂不支持", en: "Not supported yet") }
        if mission.arrive { return CheinCopy(zh: "去验证", en: "Verify") }
        return CheinCopy(zh: "自动同步", en: "Auto sync")
    }

    private func statusColor(_ mission: L11Mission) -> Color {
        if joined && mission.done { return CheinColor.success }
        if mission.unsupported || mission.arrive == false && mission.done == false && joined { return CheinColor.textTertiary }
        if mission.arrive { return CheinColor.textPrimary }
        return CheinColor.textTertiary
    }

    private var board: some View {
        L11Section(title: t("赛事榜单", "Event leaderboard")) {
            L11Card {
                rank(1, CheinCopy(zh: "北岛", en: "Bei Dao"), CheinCopy(zh: "4 项 · 2 天", en: "4 tasks · 2 days"), tone: CheinColor.warning)
                rank(2, CheinCopy(zh: "橘子", en: "Tangerine"), CheinCopy(zh: "4 项 · 3 天", en: "4 tasks · 3 days"), tone: CheinColor.textTertiary)
                rank(3, CheinCopy(zh: "小满", en: "Xiao Man"), CheinCopy(zh: "3 项", en: "3 tasks"), tone: CheinColor.textTertiary)
            }
        }
    }

    private func rank(_ place: Int, _ name: CheinCopy, _ value: CheinCopy, tone: Color) -> some View {
        Button {
            store.go("friend-profile")
        } label: {
            HStack(spacing: CheinRadius.s) {
                Text("\(place)")
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(tone)
                    .frame(width: CheinSpace.titleToContent)
                L11Avatar(name: name.text(lang), index: place + 2)
                Text(name.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                Text(value.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
        }
        .buttonStyle(.plain)
    }

    private var rewards: some View {
        L11Section(title: t("活动奖励", "Event rewards")) {
            reward(0, "medal", t("参与纪念徽章", "Participation badge"), t("完成任意 1 项任务后自动发放到你的账户", "Complete any 1 task and it's credited to your account automatically"))
            reward(1, "sparkles", t("80 成长值", "80 XP"), t("完成全部任务后自动发放到你的账户", "Complete all tasks and it's credited to your account automatically"))
        }
    }

    private func reward(_ index: Int, _ icon: String, _ title: String, _ message: String) -> some View {
        Button {
            store.dialog = .reward(index)
            store.pulse(.light)
        } label: {
            HStack {
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                Image(systemName: icon)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .padding(CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(.plain)
        .accessibilityHint(message)
    }

    @ViewBuilder
    private var bar: some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            L11GlassIcon(systemImage: "square.and.arrow.up", label: t("分享", "Share")) {
                store.openShare()
            }
            if ended {
                CheinButton(
                    t("活动已结束", "Event ended"),
                    enabled: false,
                    disabledReason: t("本期活动已于 12月8日 结束，下一期开放后会通知你", "This round ended on Dec 8. We'll let you know when the next one opens.")
                ) {}
            } else if joined {
                L11Pill(title: t("去漫游 · 验证到达", "Go Roam · Verify arrival")) {
                    store.go("roam")
                }
            } else {
                L11Pill(title: t("立即报名", "Sign up now"), busy: joining) {
                    joining = true
                    Task {
                        try? await Task.sleep(for: .milliseconds(700))
                        joining = false
                        store.officialState = "joined"
                        store.pulse(.success)
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        .padding(.bottom, CheinSpace.side)
        .background(.ultraThinMaterial)
    }

    private func t(_ zh: String, _ en: String) -> String {
        L11TextPair.text(lang, zh: zh, en: en)
    }
}
