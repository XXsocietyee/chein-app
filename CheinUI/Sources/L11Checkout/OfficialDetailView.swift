import CheinRoute
import SwiftUI
import CheinDesign
import CheinAssets

private struct L11InlineStatus {
    let symbol: String
    let tint: Color
    let title: String
    let sub: String?
}

private struct L11Mission: Identifiable {
    let id: Int
    let title: CheinCopy
    let topic: CheinCopy?
    let detail: CheinCopy
    let done: Bool
    let arrive: Bool
    let unsupported: Bool
}

/// proto ticketing-a/zzz-r2-1219f.js `official-detail` (H): stamp hero + seal, serif title, date / place meta,
/// stats, stamp strip, numbered tasks, leaderboard, rewards and one primary in the bottom dock.
struct OfficialDetailView: View {
    var store: L11Store
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinRootTab) private var rootTab
    @State private var joining = false
    @State private var reloading = false
    @State private var policyOn = false

    private var state: String { store.officialState }
    private var joined: Bool { ["joined", "wait-start", "theme", "explore", "unsupported"].contains(state) }
    private var ended: Bool { state == "ended" || state == "offline" }
    private var shell: Bool { ["loading", "error", "missing", "unavailable", "network", "data"].contains(state) }
    private var showsContent: Bool { !shell }

    private var missions: [L11Mission] {
        [
            L11Mission(id: 0, title: CheinCopy(zh: "到达外滩源集合点", en: "Reach the Rockbund meeting point"), topic: CheinCopy(zh: "外滩夜行档案", en: "Bund Night Files"), detail: CheinCopy(zh: "到达后自动验证", en: "Verified on arrival"), done: true, arrive: false, unsupported: false),
            L11Mission(id: 1, title: CheinCopy(zh: "点亮老码头街区", en: "Light up the Old Dock block"), topic: nil, detail: CheinCopy(zh: "在漫游中点亮该街区", en: "Light it up while roaming"), done: false, arrive: true, unsupported: false),
            L11Mission(id: 2, title: CheinCopy(zh: "完成外滩夜行档案", en: "Finish Bund Night Files"), topic: CheinCopy(zh: "外滩夜行档案", en: "Bund Night Files"), detail: CheinCopy(zh: "完成全部 5 个节点", en: "Finish all 5 stops"), done: false, arrive: false, unsupported: false),
            L11Mission(id: 3, title: CheinCopy(zh: "上传一张夜景照片", en: "Post a night photo"), topic: nil, detail: CheinCopy(zh: "暂不支持", en: "Not supported yet"), done: false, arrive: false, unsupported: true)
        ]
    }

    var body: some View {
        L11Scroll {
            if state == "loading" {
                L11Skeleton()
            } else if shell {
                L11Status(
                    systemImage: shellSymbol,
                    title: shellTitle,
                    detail: shellDetail,
                    actionTitle: state == "missing" || state == "unavailable" ? t("看看其他活动", "Browse events") : t("重试", "Try again"),
                    busy: reloading,
                    action: {
                        if state == "missing" || state == "unavailable" {
                            store.go(CheinLink.to("activity-list"))
                            return
                        }
                        guard reloading == false else { return }
                        reloading = true
                        Task {
                            try? await Task.sleep(for: .milliseconds(900))
                            reloading = false
                            store.officialState = "normal"
                        }
                    }
                )
            } else {
                content
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if showsContent { dock }
        }
        .l11Nav(title: shell ? t("官方活动", "Official event") : "", showsTitle: shell, back: { store.pop() }) {
            if showsContent {
                L11GlassIcon(systemImage: "square.and.arrow.up", label: t("分享", "Share")) {
                    store.openShare()
                }
            }
        }
    }

    private var shellTitle: String {
        switch state {
        case "missing": t("链接已失效", "This link has expired")
        case "unavailable": t("活动内容不可用", "Event unavailable")
        case "network": t("网络没连上", "You’re offline")
        case "data": t("活动内容没加载成功", "Event didn’t load")
        default: t("活动详情加载失败", "Couldn’t load this event")
        }
    }

    private var shellDetail: String? {
        switch state {
        case "unavailable": t("活动可能已下线", "It may have been taken down")
        case "data": t("服务暂时不可用", "The service is unavailable")
        case "missing": nil
        default: t("检查网络后重试", "Check your connection and try again")
        }
    }

    /// `R2.error` is wifi.slash; `data` swaps in the warning, `missing` / `unavailable` are `R2.empty` presets.
    private var shellSymbol: String {
        switch state {
        case "missing": "link"
        case "unavailable": "tray"
        case "data": "exclamationmark.triangle"
        default: "wifi.slash"
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            if state == "refreshing" {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                        .tint(CheinPaper.ink2)
                    Text(t("正在更新活动详情", "Updating"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink2)
                }
                .padding(.horizontal, CheinPaperMetric.side)
                .padding(.bottom, 8)
                .accessibilityElement(children: .combine)
            }
            hero
            if let inline {
                L11StatusRow(symbol: inline.symbol, tint: inline.tint, title: inline.title, sub: inline.sub)
                    .padding(.top, 22)
            }
            if state == "recovery" { recovery }
            stats
            chapters
            tasks
            board
            rewards
            if state == "collective" || state == "collective-plain" { collective }
            if state == "organizer" { organizer }
            if state == "policy" { policy }
        }
    }

    // MARK: hero + stats

    private var statusWord: (word: String, tone: Color) {
        switch state {
        case "ended": return (t("已结束", "Ended"), CheinPaper.ink3)
        case "offline": return (t("已下线", "Offline"), CheinPaper.ink3)
        case "paused": return (t("已暂停", "Paused"), CheinPaper.warn)
        case "settling": return (t("待结算", "Settling"), CheinPaper.ink3)
        case "soon": return (t("即将开放", "Opening soon"), CheinPaper.warn)
        default:
            if joined { return (t("已报名", "Signed up"), CheinPaper.coral) }
            return (t("报名中", "Open"), CheinPaper.jade)
        }
    }

    private var hero: some View {
        L11PaperHero(
            picture: "fe-night.jpg",
            seal: "夜",
            title: t("外滩夜行档案", "Bund Night Files"),
            sub: t("一个月内，沿黄浦江完成四项城市任务", "Four city tasks along the Huangpu in one month")
        ) {
            L11Kicker(status: statusWord.word, tone: statusWord.tone, words: [t("城瘾官方", "Chein official"), t("城市探索", "City exploring")])
        } meta: {
            HStack(spacing: 16) {
                Label {
                    Text("12.01 – 12.31").monospacedDigit()
                } icon: {
                    Image(systemName: "calendar").foregroundStyle(CheinPaper.ink2)
                }
                Button {
                    store.go(CheinLink.to("roam-map"))
                } label: {
                    Label {
                        Text(t("上海 · 外滩", "Shanghai · the Bund"))
                    } icon: {
                        Image(systemName: "mappin").foregroundStyle(CheinPaper.ink2)
                    }
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L11PressStyle())
                .accessibilityHint(t("在地图中打开", "Opens the map"))
            }
            .labelStyle(L11MetaLabelStyle())
            .font(.chein(.subhead, weight: .medium))
            .foregroundStyle(CheinPaper.ink)
            .padding(.top, 4)
        }
    }

    private var inline: L11InlineStatus? {
        switch state {
        case "paused": return L11InlineStatus(symbol: "pause.circle", tint: CheinPaper.warn, title: t("活动已暂停", "Event paused"), sub: t("恢复前不能报名", "Sign-up reopens when it resumes"))
        case "settling": return L11InlineStatus(symbol: "clock", tint: CheinPaper.ink3, title: t("活动待结算", "Settling"), sub: t("奖励结算后发放", "Rewards arrive after settlement"))
        case "offline": return L11InlineStatus(symbol: "tray", tint: CheinPaper.ink3, title: t("活动已下线", "Event offline"), sub: nil)
        case "invalid": return L11InlineStatus(symbol: "exclamationmark.triangle", tint: CheinPaper.danger, title: t("参与资格已失效", "Your entry is no longer valid"), sub: t("可联系主办方", "Contact the host"))
        case "blocked": return L11InlineStatus(symbol: "lock", tint: CheinPaper.danger, title: t("暂时不能报名这一场", "You can’t sign up for this one"), sub: t("按平台规则", "Per platform rules"))
        case "ended": return L11InlineStatus(symbol: "flag", tint: CheinPaper.ink3, title: t("本期已于 12月8日 结束", "Ended on Dec 8"), sub: t("下一期开放会通知你", "We’ll tell you when the next one opens"))
        case "soon": return L11InlineStatus(symbol: "clock", tint: CheinPaper.warn, title: t("报名即将开放", "Sign-up opens soon"), sub: t("开放后通知你", "We’ll let you know"))
        case "wait-start": return L11InlineStatus(symbol: "clock", tint: CheinPaper.coral, title: t("已报名 · 待开始", "Signed up · starts soon"), sub: t("12月20日 19:00 集合", "Meet Dec 20, 19:00"))
        case "topic-miss": return L11InlineStatus(symbol: "exclamationmark.triangle", tint: CheinPaper.warn, title: t("绑定的主题未找到", "The bound topic is missing"), sub: t("点任务仍可前往绑定主题", "Tap the task to open the bound topic"))
        default: return nil
        }
    }

    private var stats: some View {
        CheinPaperStats([
            CheinPaperStat(t("参与", "Joined"), value: "1,284") {
                store.toast(t("已有 1,284 人参与", "1,284 people have joined"))
            },
            joined
                ? CheinPaperStat(t("我的进度", "My progress"), value: "1/4")
                : CheinPaperStat(t("任务", "Tasks"), value: "4"),
            ended
                ? CheinPaperStat(t("活动周期", "Duration"), value: "30", unit: t("天", "d"))
                : CheinPaperStat(t("剩余", "Left"), value: "20", unit: t("天", "d"))
        ])
        // The meta row above already carries a 44 pt hit height, so the gap to the stats is shorter than 22.
        .padding(.top, 10)
    }

    // MARK: sections

    private var chapters: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(t("活动介绍", "Highlights"))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 14) {
                    chapter(0, t("沿江线索", "Riverside clues"), "fe-night.jpg")
                    chapter(1, t("老码头", "Old Dock"), "shanghai-slice.jpg")
                    chapter(2, t("终点热饮", "Hot drink finish"), "flavor-tour.jpg")
                }
                .padding(.horizontal, CheinPaperMetric.side)
                .padding(.vertical, 8)
            }
            .scrollClipDisabled()
        }
    }

    private func chapter(_ index: Int, _ title: String, _ picture: String) -> some View {
        Button {
            store.toast(title)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                CheinPaperStamp(border: 7, hole: 3.2, pitch: 9) {
                    Color.clear
                        .aspectRatio(4 / 3, contentMode: .fit)
                        .overlay { CheinPicture(picture) }
                }
                .padding(.bottom, 8)
                Text(title)
                    .font(.chein(.subhead, weight: .bold))
                    .foregroundStyle(CheinPaper.ink)
                    .lineLimit(1)
                Text(t("第 \(index + 1) 段 · 约 30 分钟", "Part \(index + 1) · about 30 min"))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinPaper.ink3)
                    .lineLimit(1)
            }
            .frame(width: 156, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L11PressStyle())
        .accessibilityElement(children: .combine)
    }

    private var tasks: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(t("我的任务", "My tasks")) {
                Text(joined ? "1/4" : t("报名后计入", "Counts after sign-up"))
                    .foregroundStyle(CheinPaper.ink3)
            }
            CheinPaperList {
                ForEach(missions) { mission in
                    CheinPaperRow(
                        mission.title.text(lang),
                        subtitle: missionSub(mission),
                        chevron: false,
                        separator: mission.id == 0 ? nil : 70,
                        titleWeight: .semibold,
                        action: { open(mission) }
                    ) {
                        missionLead(mission)
                    } trailing: {
                        CheinPaperDot(status(mission).text(lang), color: missionTone(mission))
                    }
                }
            }
        }
    }

    private func missionSub(_ mission: L11Mission) -> String {
        if state == "topic-miss" && mission.id == 2 { return t("点此前往绑定主题", "Tap to open the bound topic") }
        if let topic = mission.topic { return t("主题 · \(topic.zh)", "Topic · \(topic.en)") }
        return mission.detail.text(lang)
    }

    @ViewBuilder
    private func missionLead(_ mission: L11Mission) -> some View {
        let done = joined && mission.done
        Text(done ? "✓" : "\(mission.id + 1)")
            .font(.chein(.subhead, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(done ? CheinPaper.onSeal : CheinPaper.ink)
            .frame(minWidth: 40, minHeight: 40)
            .background(done ? CheinPaper.jade : CheinPaper.raised, in: Circle())
            .accessibilityHidden(true)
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
            store.toast(t("暂不支持该任务", "This task isn’t supported yet"), haptic: .warning)
            return
        }
        if mission.arrive {
            openRoam(params: ["from": "official-detail"])
            return
        }
        store.go(CheinLink.to("topic-detail"), params: ["id": "t1"])
    }

    private func openRoam(params: [String: String] = [:]) {
        if let rootTab {
            store.pulse(.medium)
            rootTab("roam", nil, nil)
        } else {
            store.go(CheinLink.to("roam"), params: params)
        }
    }

    private func status(_ mission: L11Mission) -> CheinCopy {
        if joined && mission.done { return CheinCopy(zh: "已验证", en: "Verified") }
        if state == "topic-miss" && mission.id == 2 { return CheinCopy(zh: "主题未找到", en: "Topic missing") }
        if mission.unsupported { return CheinCopy(zh: "暂不支持", en: "Not supported") }
        if mission.arrive { return CheinCopy(zh: "去验证", en: "Verify") }
        return CheinCopy(zh: "自动同步", en: "Auto-sync")
    }

    private func missionTone(_ mission: L11Mission) -> Color {
        if joined && mission.done { return CheinPaper.jade }
        if state == "topic-miss" && mission.id == 2 { return CheinPaper.warn }
        if mission.arrive { return CheinPaper.coral }
        return CheinPaper.ink3
    }

    private var board: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(t("榜单", "Leaderboard"))
            CheinPaperList {
                rank(1, CheinCopy(zh: "北岛", en: "Beidao"), CheinCopy(zh: "4 项 · 2 天", en: "4 tasks · 2 d"))
                rank(2, CheinCopy(zh: "橘子", en: "Juzi"), CheinCopy(zh: "4 项 · 3 天", en: "4 tasks · 3 d"))
                rank(3, CheinCopy(zh: "小满", en: "Xiaoman"), CheinCopy(zh: "3 项", en: "3 tasks"))
            }
        }
    }

    private func rank(_ place: Int, _ name: CheinCopy, _ value: CheinCopy) -> some View {
        CheinPaperRow(
            name.text(lang),
            subtitle: value.text(lang),
            separator: place == 1 ? nil : 70,
            titleWeight: .semibold,
            action: { store.go(CheinLink.to("friend-profile"), params: ["id": "u\(place + 2)"]) }
        ) {
            L11Avatar(name: name.text(lang), index: place + 2)
                .scaleEffect(40 / CheinHit.minimum)
                .frame(width: 40, height: 40)
        } trailing: {
            Text("\(place)")
                .font(.chein(.subhead, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(place == 1 ? CheinPaper.ground : CheinPaper.ink2)
                .frame(minWidth: 28, minHeight: 28)
                .background(place == 1 ? CheinPaper.gold : CheinPaper.raised, in: Circle())
                .accessibilityLabel(t("第 \(place) 名", "Rank \(place)"))
        }
    }

    private var rewards: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(t("奖励", "Rewards"))
            CheinPaperList {
                CheinPaperRow(
                    t("参与纪念徽章", "Participation badge"),
                    subtitle: t("完成任意 1 项任务", "Finish any task"),
                    titleWeight: .semibold,
                    action: {
                        store.dialog = .reward(0)
                        store.pulse(.light)
                    }
                ) {
                    CheinPaperLeadIcon("medal.fill", tint: CheinPaper.gold)
                }
                CheinPaperRow(
                    t("80 成长值", "80 growth points"),
                    subtitle: t("完成全部任务", "Finish every task"),
                    separator: 70,
                    titleWeight: .semibold,
                    action: {
                        store.dialog = .reward(1)
                        store.pulse(.light)
                    }
                ) {
                    CheinPaperLeadIcon("sparkles", tint: CheinPaper.coral)
                }
            }
        }
    }

    private var recovery: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(t("报名结果待确认", "Sign-up result pending"))
            CheinPaperList {
                CheinPaperRow(t("查询原请求", "Check the request"), titleWeight: .semibold, action: {
                    store.toast(t("已查询原请求", "Checked"))
                }) { CheinPaperLeadIcon("magnifyingglass") }
                CheinPaperRow(t("按原输入重试", "Retry with the same input"), separator: 70, titleWeight: .semibold, action: {
                    store.toast(t("已按原输入重试", "Retried"))
                }) { CheinPaperLeadIcon("arrow.clockwise") }
                CheinPaperRow(t("复制请求号", "Copy request ID"), separator: 70, titleWeight: .semibold, action: {
                    store.toast(t("请求号已复制", "Request ID copied"))
                }) { CheinPaperLeadIcon("doc.on.doc") }
                CheinPaperRow(t("终止尚未执行的请求", "Stop the pending request"), separator: 70, titleWeight: .semibold, action: {
                    store.toast(t("已终止尚未执行的请求", "Stopped"))
                }) { CheinPaperLeadIcon("stop.circle", tint: CheinPaper.danger) }
            }
            L11PaperNote(
                title: t("说明", "Details"),
                text: t("输入已保留。终止只针对未执行的原请求；已经提交的业务不会撤销。", "Your input is kept. Stopping only affects a request that hasn’t run; anything already submitted is not undone.")
            )
        }
    }

    private var collective: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(t("全城点亮", "City lit up"))
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("37")
                        .font(.cheinNumber(40, relativeTo: .largeTitle))
                    Text("%")
                        .font(.chein(.title3, weight: .bold))
                }
                .foregroundStyle(CheinPaper.ink)
                Text("128 / 400")
                    .font(.chein(.subhead))
                    .monospacedDigit()
                    .foregroundStyle(CheinPaper.ink2)
            }
            .padding(.horizontal, CheinPaperMetric.side)
            ProgressView(value: 128, total: 400)
                .tint(CheinPaper.coral)
                .padding(.horizontal, CheinPaperMetric.side)
                .padding(.top, 10)
            if state == "collective" {
                L11PaperNote(
                    title: t("集体奖励规则", "Group reward rules"),
                    text: t("开启且集体达标、本人保持有效报名并完成全部任务后发放集体奖励。", "Group rewards are paid when the city goal is met, your sign-up is valid and you finish every task.")
                )
            } else {
                Text(t("未配置集体奖励", "No group reward is set"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink3)
                    .padding(.horizontal, CheinPaperMetric.side)
                    .padding(.top, 10)
            }
        }
    }

    private var organizer: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(t("主办", "Host"))
            CheinPaperList {
                CheinPaperRow(
                    t("主办控制台", "Host console"),
                    subtitle: t("发布 · 暂停 · 恢复", "Publish · pause · resume"),
                    titleWeight: .semibold,
                    action: { store.go(CheinLink.to("official-organizer")) }
                ) {
                    CheinPaperLeadIcon("gearshape")
                }
            }
        }
    }

    private var policy: some View {
        CheinPaperList {
            L11PickRow(
                title: t("我已阅读并同意《外滩夜行安全须知》", "I’ve read the Bund Night safety notes"),
                isOn: policyOn,
                action: {
                    policyOn.toggle()
                    store.pulse(.selection)
                }
            ) {
                EmptyView()
            }
            .accessibilityAddTraits(.isToggle)
        }
        .padding(.top, 22)
    }

    // MARK: dock

    @ViewBuilder
    private var dock: some View {
        L11Dock {
            if let locked = lockedCTA {
                L11DockButton(title: locked, enabled: false) {}
            } else if state == "theme" {
                L11DockButton(title: t("去绑定主题", "Open the bound topic")) {
                    store.go(CheinLink.to("topic-detail"), params: ["id": "t1"])
                }
            } else if state == "explore" {
                L11DockButton(title: t("去探索", "Go explore")) { openRoam() }
            } else if joined {
                L11DockButton(title: t("去漫游 · 验证到达", "Roam to verify arrival")) { openRoam() }
            } else {
                L11DockButton(title: t("报名", "Sign up"), busy: joining) { signUp() }
                    .accessibilityIdentifier("activity.signup")
            }
        }
    }

    private func signUp() {
        guard CheinAgeGate.featureAllowed(.eventRegistration) else { return } // AgePolicy: no-op for adults
        if state == "policy", policyOn == false {
            store.toast(t("请先勾选安全须知", "Check the safety notes first"), haptic: .warning)
            return
        }
        guard joining == false else { return }
        joining = true
        Task {
            try? await Task.sleep(for: .milliseconds(900))
            joining = false
            store.officialState = "joined"
            store.toast(t("报名成功", "You’re signed up"), haptic: .success)
        }
    }

    private var lockedCTA: String? {
        switch state {
        case "ended": t("活动已结束", "Ended")
        case "offline": t("活动已下线", "Offline")
        case "settling": t("活动待结算", "Settling")
        case "paused": t("活动已暂停", "Paused")
        case "invalid": t("参与资格已失效", "Entry invalid")
        case "soon": t("报名即将开放", "Opens soon")
        case "blocked": t("暂不可报名", "Can’t sign up")
        case "wait-start": t("已报名 · 待开始", "Signed up · starts soon")
        case "unsupported": t("任务暂不支持核验", "Task can’t be verified yet")
        default: nil
        }
    }

    private func t(_ zh: String, _ en: String) -> String {
        L11TextPair.text(lang, zh: zh, en: en)
    }
}

/// `.r2-hero-meta>span`: 15 pt icon beside the words, 6 pt apart.
private struct L11MetaLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon
            configuration.title
        }
    }
}

#Preview("Official") {
    L11CheckoutRoot(pageID: "official-detail", state: "normal")
        .l11CheckoutPreview(true)
}

#Preview("Official ended") {
    L11CheckoutRoot(pageID: "official-detail", state: "ended")
        .l11CheckoutPreview(true)
        .environment(\.cheinLang, .en)
}

#Preview("Official joined") {
    L11CheckoutRoot(pageID: "official-detail", state: "joined")
        .l11CheckoutPreview(true)
}
