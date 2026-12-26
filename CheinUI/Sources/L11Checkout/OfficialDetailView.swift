import CheinRoute
import SwiftUI
import CheinDesign
import CheinAssets
#if canImport(CoreImage)
import CoreImage
import CoreImage.CIFilterBuiltins
#endif
#if canImport(UIKit)
import UIKit
#endif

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
    /// Re-read every 15 s so 18:30 开放 turns into 可签到 (and 可签到 into 已截止) while the page is open.
    @State private var clock = Date()
    @Environment(\.openURL) private var openURL

    private var state: String { store.officialState }
    private var joined: Bool {
        ["joined", "wait-start", "theme", "explore", "unsupported"].contains(state) || L11CheckIn.states.contains(state)
    }
    /// The check-in phase from the event's window, the user's record and the clock; nil before sign-up.
    private var phase: L11CheckIn.Phase? {
        store.checkIn?.phase(at: clock.addingTimeInterval(store.clockShift))
    }
    /// `sealSteps(ckStep)`: 报名 done → 签到; checked in → 开局; once the host was called → 联系主办.
    private var checkInStep: Int {
        guard phase == .done else { return 1 }
        return store.contactedHost ? 3 : 2
    }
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
            VStack(spacing: 0) {
                if showsContent { dock }
            }
        }
        .l11Nav(title: shell ? t("官方活动", "Official event") : "", showsTitle: shell, back: { store.pop() }) {
            if showsContent {
                L11GlassIcon(systemImage: "square.and.arrow.up", label: t("分享", "Share")) {
                    store.openShare()
                }
            }
        }
        .sheet(isPresented: Binding(get: { store.showsCheckInCode }, set: { store.showsCheckInCode = $0 })) {
            L11CheckInCodeSheet(store: store)
        }
        .alert("", isPresented: Binding(get: { store.callingHost }, set: { store.callingHost = $0 })) {
            Button(t("取消", "Cancel"), role: .cancel) {}
            Button(t("拨打", "Call")) { dialHost() }
        } message: {
            Text(t("拨打「\(hostName.zh)」的电话？", "Call 「\(hostName.en)」?"))
        }
        .task {
            guard store.opensCheckInCodeOnAppear else { return }
            store.opensCheckInCodeOnAppear = false
            try? await Task.sleep(nanoseconds: 450_000_000)
            store.showsCheckInCode = true
        }
        .task(id: store.checkIn != nil) {
            guard store.checkIn != nil else { return }
            clock = Date()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(15))
                clock = Date()
            }
        }
    }

    private var hostName: CheinCopy { store.checkIn?.host ?? CheinCopy(zh: "城瘾官方", en: "Chein official") }

    // MARK: check-in

    /// 联系主办 · 拨打: the system confirmation first; the dialler opens only for a host number on file.
    private func callHost() {
        store.contactedHost = true
        store.callingHost = true
        store.pulse(.light)
    }

    private func dialHost() {
        if let phone = store.checkIn?.hostPhone, let url = URL(string: "tel:\(phone)") {
            openURL(url)
        }
        store.toast(t("正在打开拨号；平台无法判断接听或救援是否受理", "Opening the dialler; the platform can’t tell whether the call is answered or help accepted"))
    }

    private func showCode() {
        store.checkInSeed += 1
        store.showsCheckInCode = true
        store.pulse(.medium)
    }

    @ViewBuilder
    private func checkInSections(_ checkIn: L11CheckIn, _ phase: L11CheckIn.Phase) -> some View {
        CheinPaperSection(t("活动流程", "Event steps"))
        L11SealSteps(done: checkInStep, items: [
            (glyph: "报", label: t("报名", "Sign up")),
            (glyph: "签", label: t("签到", "Check in")),
            (glyph: "开", label: t("开局", "Start")),
            (glyph: "联", label: t("联系主办", "Contact"))
        ], current: checkInStep)
        CheinPaperSection(t("到场签到", "Check-in")) {
            checkInChip(checkIn, phase)
        }
        checkInTicket(checkIn, phase)
            .padding(.horizontal, CheinPaperMetric.side)
        L11PaperNote(
            title: t("签到规则", "Check-in rules"),
            text: t(
                "签到仅记录到场，不影响计时、成绩或奖励。\n签到窗口：\(checkIn.day.zh) \(checkIn.opensText) 至 \(checkIn.closesText)（北京时间）。\n开局不需要先签到。",
                "Check-in only records that you were there; it never changes timing, score or rewards.\nWindow: \(checkIn.day.en), \(checkIn.opensText)–\(checkIn.closesText) (Beijing time).\nYou can start without checking in."
            )
        )
        .padding(.top, 6)
        CheinPaperSection(t("集合与联系", "Meet and contact"))
        CheinPaperList {
            CheinPaperRow(
                checkIn.place.text(lang),
                subtitle: t("\(checkIn.dayShort.zh) \(checkIn.meetText) 集合", "Meet \(checkIn.dayShort.en), \(checkIn.meetText)"),
                titleWeight: .semibold,
                action: { store.toast(t("打开地图导航到\(checkIn.place.zh)", "Opening Maps to \(checkIn.place.en)")) }
            ) {
                L11PinLeadIcon()
            } trailing: {
                Text(t("导航", "Directions"))
                    .font(.chein(.subhead, weight: .medium))
                    .foregroundStyle(CheinPaper.coral)
            }
            CheinPaperRow(
                checkIn.host.text(lang),
                subtitle: t("主办方", "Organizer"),
                separator: 70,
                titleWeight: .semibold,
                action: callHost
            ) {
                CheinPaperLeadIcon("phone")
            } trailing: {
                Text(t("拨打", "Call"))
                    .font(.chein(.subhead, weight: .medium))
                    .foregroundStyle(CheinPaper.coral)
            }
        }
        L11PaperNote(
            title: t("拨号说明", "About calling"),
            text: t("拨号不代表已接听或救援已受理；不上传你的位置。", "Dialling doesn’t mean the call was answered or help is on the way. Your location isn’t uploaded.")
        )
        .padding(.top, 6)
    }

    @ViewBuilder
    private func checkInChip(_ checkIn: L11CheckIn, _ phase: L11CheckIn.Phase) -> some View {
        switch phase {
        case .done: CheinPaperDot(t("已签到", "Checked in"), color: CheinPaper.jade)
        case .closed: CheinPaperDot(t("已截止", "Closed"), color: CheinPaper.ink3)
        case .soon: CheinPaperDot(t("\(checkIn.opensText) 开放", "Opens \(checkIn.opensText)"), color: CheinPaper.warn)
        case .open: CheinPaperDot(t("可签到", "Open"), color: CheinPaper.jade)
        }
    }

    private func checkInRows(_ checkIn: L11CheckIn) -> [(String, String)] {
        [(t("签到窗口", "Window"), "\(checkIn.opensText)–\(checkIn.closesText)"), (t("集合", "Meet"), checkIn.meetText)]
    }

    @ViewBuilder
    private func checkInTicket(_ checkIn: L11CheckIn, _ phase: L11CheckIn.Phase) -> some View {
        let title = t("号码布 \(checkIn.bib)", "Bib \(checkIn.bib)")
        let sub = "\(checkIn.day.text(lang)) · \(checkIn.place.text(lang))"
        switch phase {
        case .done:
            Button {
                store.toast(t("已签到 · \(checkIn.doneText(.zh))", "Checked in · \(checkIn.doneText(.en))"))
            } label: {
                L11CheckInTicket(
                    kicker: t("已签到", "Checked in"),
                    title: title,
                    sub: "\(checkIn.doneText(lang)) · \(checkIn.place.text(lang))",
                    rows: checkInRows(checkIn),
                    stubbed: false
                ) { EmptyView() }
                .overlay(alignment: .topTrailing) {
                    CheinPaperSeal("到", size: 64, angle: -9)
                        .shadow(color: .black.opacity(0.35), radius: 8, y: 6)
                        .padding(18)
                }
            }
            .buttonStyle(L11PressStyle())
        case .closed, .soon:
            Button {
                store.toast(phase == .closed ? t("签到已截止", "Check-in has closed") : t("签到 \(checkIn.opensText) 开放", "Check-in opens at \(checkIn.opensText)"))
            } label: {
                L11CheckInTicket(kicker: t("到场签到", "Check-in"), title: title, sub: sub, rows: checkInRows(checkIn)) {
                    VStack(spacing: 6) {
                        Image(systemName: "clock")
                            .font(.chein(.title2))
                            .foregroundStyle(CheinPaper.ink2)
                        Text(phase == .closed ? t("签到已截止", "Check-in closed") : t("\(checkIn.opensText) 开放", "Opens at \(checkIn.opensText)"))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink)
                        Text(phase == .closed ? t("不影响继续玩和领奖", "You can still play and earn rewards") : t("到集合点给主办扫一下", "The host scans it at the meeting point"))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinPaper.ink2)
                    }
                    .multilineTextAlignment(.center)
                    .padding(.vertical, 6)
                }
            }
            .buttonStyle(L11PressStyle())
        case .open:
            Button(action: showCode) {
                L11CheckInTicket(kicker: t("到场签到", "Check-in"), title: title, sub: sub, rows: checkInRows(checkIn)) {
                    VStack(spacing: 10) {
                        L11QRCode(message: "chein-checkin-preview:\(checkIn.bib)", size: 120)
                        Text(t("点按出示签到码", "Tap to show the code"))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink)
                    }
                }
            }
            .buttonStyle(L11PressStyle())
            .accessibilityLabel(Text(t("出示我的签到码", "Show my check-in code")))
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
            if let checkIn = store.checkIn, let phase {
                checkInSections(checkIn, phase)
            }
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
        case "settling": return (t("待结算", "Results pending"), CheinPaper.ink3)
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
            L11Kicker(status: statusWord.word, tone: statusWord.tone, words: [t("城瘾官方", "Chein official"), t("城市探索", "City exploring")],
                      stacksAtAccessibilitySize: true)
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
                        CheinPin(style: .subhead).foregroundStyle(CheinPaper.ink2)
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
        case "settling": return L11InlineStatus(symbol: "clock", tint: CheinPaper.ink3, title: t("活动待结算", "Results pending"), sub: t("奖励结算后发放", "Rewards arrive after the results"))
        case "offline": return L11InlineStatus(symbol: "tray", tint: CheinPaper.ink3, title: t("活动已下线", "Event offline"), sub: nil)
        case "invalid": return L11InlineStatus(symbol: "exclamationmark.triangle", tint: CheinPaper.danger, title: t("参与资格已失效", "Your entry is no longer valid"), sub: t("可联系主办方", "Contact the organizer"))
        case "blocked": return L11InlineStatus(symbol: "lock", tint: CheinPaper.danger, title: t("暂时不能报名这一场", "You can’t sign up for this one"), sub: t("按平台规则", "Per platform rules"))
        case "ended": return L11InlineStatus(symbol: "flag", tint: CheinPaper.ink3, title: t("本期已于 12月8日 结束", "Ended on Dec 8"), sub: t("下一期开放会通知你", "We’ll tell you when the next one opens"))
        case "soon": return L11InlineStatus(symbol: "clock", tint: CheinPaper.warn, title: t("报名即将开放", "Sign-up opens soon"), sub: t("开放后通知你", "We’ll let you know"))
        case "wait-start": return L11InlineStatus(symbol: "clock", tint: CheinPaper.coral, title: t("已报名 · 待开始", "Signed up · starts soon"), sub: t("12月20日 19:00 集合", "Meet Dec 20, 19:00"))
        case "topic-miss": return L11InlineStatus(symbol: "exclamationmark.triangle", tint: CheinPaper.warn, title: t("绑定的主题未找到", "Linked theme not found"), sub: t("点任务仍可前往绑定主题", "Tap the task to open the linked theme"))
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
        if state == "topic-miss" && mission.id == 2 { return t("点此前往绑定主题", "Tap to open the linked theme") }
        if let topic = mission.topic { return t("主题 · \(topic.zh)", "Theme · \(topic.en)") }
        return mission.detail.text(lang)
    }

    @ViewBuilder
    private func missionLead(_ mission: L11Mission) -> some View {
        let done = joined && mission.done
        Text(done ? "✓" : "\(mission.id + 1)")
            .font(.chein(.subhead, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(done ? CheinPaper.onAccent : CheinPaper.ink)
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
        if state == "topic-miss" && mission.id == 2 { return CheinCopy(zh: "主题未找到", en: "Theme not found") }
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
                CheinPaperRow(t("查询报名结果", "Check sign-up result"), titleWeight: .semibold, action: {
                    store.toast(t("已查询报名结果", "Checked"))
                }) { CheinPaperLeadIcon("magnifyingglass") }
                CheinPaperRow(t("重新提交", "Submit again"), separator: 70, titleWeight: .semibold, action: {
                    store.toast(t("已重新提交", "Submitted again"))
                }) { CheinPaperLeadIcon("arrow.clockwise") }
                // The sample request has no number to copy: previews only.
                if CheinData.samplesAllowed {
                    CheinPaperRow(t("复制编号", "Copy reference number"), separator: 70, titleWeight: .semibold, action: {
                        store.toast(t("编号已复制", "Reference number copied"))
                    }) { CheinPaperLeadIcon("doc.on.doc") }
                }
                CheinPaperRow(t("取消请求", "Cancel request"), separator: 70, titleWeight: .semibold, action: {
                    store.toast(t("请求已取消", "Request canceled"))
                }) { CheinPaperLeadIcon("stop.circle", tint: CheinPaper.danger) }
            }
            L11PaperNote(
                title: t("说明", "Details"),
                text: t("填写的内容已保留，已生效的内容不会撤销", "Your input is saved. Changes already made are not undone.")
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
            CheinPaperSection(t("主办", "Organizer"))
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
                L11DockButton(title: t("去绑定主题", "Open the linked theme")) {
                    store.go(CheinLink.to("topic-detail"), params: ["id": "t1"])
                }
            } else if state == "explore" {
                L11DockButton(title: t("去探索", "Go explore")) { openRoam() }
            } else if let phase, let checkIn = store.checkIn, !(phase == .soon && state == "joined") {
                switch phase {
                case .done, .closed:
                    L11DockButton(title: t("开局", "Start")) {
                        store.go(CheinLink.to("play-session"))
                    }
                case .open:
                    L11DockButton(title: t("出示签到码", "Show check-in code"), systemImage: "qrcode", action: showCode)
                case .soon:
                    L11DockButton(title: t("签到 \(checkIn.opensText) 开放", "Check-in opens \(checkIn.opensText)"), enabled: false) {}
                }
            } else if joined {
                L11DockButton(title: t("去漫游 · 验证到达", "Roam to verify arrival")) { openRoam() }
            } else {
                L11DockButton(title: t("报名", "Sign up"), busy: joining) { signUp() }
                    .accessibilityIdentifier("activity.signup")
            }
        }
    }

    private func signUp() {
        guard CheinAgeGate.enter(.eventRegistration) else { return } // AgePolicy: no-op for adults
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
            store.seedCheckIn("joined")
            store.toast(t("报名成功", "You’re signed up"), haptic: .success)
        }
    }

    private var lockedCTA: String? {
        switch state {
        case "ended": t("活动已结束", "Ended")
        case "offline": t("活动已下线", "Offline")
        case "settling": t("活动待结算", "Results pending")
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

// MARK: - check-in model

/// The user's check-in for an official event (proto ticketing-a/activity.js `CK`, zzz-r2-1219f.js official-detail):
/// the event's window and meeting time, the host, and the user's record once the host scanned the code.
struct L11CheckIn: Equatable {
    enum Phase: Equatable { case soon, open, done, closed }

    /// The prototype states that are phases of this model.
    static let states: Set<String> = ["checkin-soon", "checkin-open", "checkin-code", "checked-in", "checkin-closed", "contact-host"]
    static let zone = TimeZone(identifier: "Asia/Shanghai") ?? .current

    var opens: Date
    var closes: Date
    var meet: Date
    var checkedInAt: Date?
    var bib: String
    var day: CheinCopy
    var dayShort: CheinCopy
    var place: CheinCopy
    var host: CheinCopy
    /// The host's number when the event publishes one; the mini-program never shows it (only 拨打「name」的电话？).
    var hostPhone: String?

    func phase(at now: Date) -> Phase {
        if checkedInAt != nil { return .done }
        if now < opens { return .soon }
        if now <= closes { return .open }
        return .closed
    }

    var opensText: String { Self.time(opens) }
    var closesText: String { Self.time(closes) }
    var meetText: String { Self.time(meet) }

    func doneText(_ lang: CheinLang) -> String {
        guard let checkedInAt else { return dayShort.text(lang) }
        return "\(dayShort.text(lang)) \(Self.time(checkedInAt))"
    }

    static func time(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = zone
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    /// The prototype event: Dec 20, check-in 18:30–19:30, meet 19:00 (Beijing time), bib A-128 at 老码头广场.
    static var fixture: L11CheckIn {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        func at(_ hour: Int, _ minute: Int) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: hour, minute: minute)) ?? Date()
        }
        return L11CheckIn(
            opens: at(18, 30),
            closes: at(19, 30),
            meet: at(19, 0),
            checkedInAt: nil,
            bib: "A-128",
            day: CheinCopy(zh: "12月20日 周六", en: "Sat, Dec 20"),
            dayShort: CheinCopy(zh: "12月20日", en: "Dec 20"),
            place: CheinCopy(zh: "老码头广场", en: "Old Dock Square"),
            host: CheinCopy(zh: "城瘾官方", en: "Chein official"),
            hostPhone: nil
        )
    }
}

extension L11Store {
    /// The clock the check-in phase is read against (the review host shifts it into a seeded state's phase).
    var checkInNow: Date { Date().addingTimeInterval(clockShift) }

    /// Sample path only (review host / previews): the fixture window, with the clock and record placed so the page
    /// derives the named phase. States without a sign-up have no check-in.
    func seedCheckIn(_ state: String) {
        let window = L11CheckIn.fixture
        var record: Date?
        let now: Date?
        switch state {
        case "joined", "wait-start", "checkin-soon":
            now = window.opens.addingTimeInterval(-30 * 60)
        case "checkin-open", "checkin-code":
            now = window.opens.addingTimeInterval(10 * 60)
        case "checked-in", "contact-host":
            now = window.opens.addingTimeInterval(25 * 60)
            record = window.opens.addingTimeInterval(22 * 60)
        case "checkin-closed":
            now = window.closes.addingTimeInterval(30 * 60)
        default:
            now = nil
        }
        guard let now else {
            checkIn = nil
            return
        }
        var value = window
        value.checkedInAt = record
        checkIn = value
        clockShift = now.timeIntervalSinceNow
        showsCheckInCode = false
        opensCheckInCodeOnAppear = state == "checkin-code"
        callingHost = state == "contact-host"
        contactedHost = state == "contact-host"
    }
}

// MARK: - check-in views

/// `c7.ticket` (bencho Ticket): event facts, a perforation with side notches, then the stub.
struct L11CheckInTicket<Stub: View>: View {
    let kicker: String
    let title: String
    let sub: String
    let rows: [(String, String)]
    var stubbed = true
    var notch: Color = CheinPaper.ground
    @ViewBuilder var stub: () -> Stub

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text(kicker)
                    .font(.chein(.footnote, weight: .medium))
                    .foregroundStyle(CheinPaper.ink2)
                Text(title)
                    .font(.chein(.title2, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(CheinPaper.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(sub)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(alignment: .top, spacing: 12) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(row.0)
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinPaper.ink2)
                            Text(row.1)
                                .font(.chein(.body, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(CheinPaper.ink)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.top, 16)
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, stubbed ? 18 : 20)
            .frame(maxWidth: .infinity, alignment: .leading)
            if stubbed {
                HStack(spacing: 0) {
                    Circle().fill(notch).frame(width: 20, height: 20).offset(x: -10)
                    L11TearLine()
                        .stroke(CheinPaper.line, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                        .frame(height: 1.5)
                    Circle().fill(notch).frame(width: 20, height: 20).offset(x: 10)
                }
                .accessibilityHidden(true)
                stub()
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 20)
            }
        }
        .background(CheinPaper.card)
        .clipShape(RoundedRectangle(cornerRadius: CheinPaperMetric.listRadius, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: CheinPaperMetric.listRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// The ticket's horizontal tear line.
struct L11TearLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

/// A Core Image QR code (`CIFilter.qrCodeGenerator`), scaled without smoothing, on a white quiet zone.
struct L11QRCode: View {
    let message: String
    let size: CGFloat
    var label: String?
    @State private var image: CGImage?

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .interpolation(.none)
                    .scaledToFit()
            } else {
                Color.clear
            }
        }
        .frame(width: size, height: size)
        .padding(size * 0.08)
        .background(Color.white, in: RoundedRectangle(cornerRadius: size * 0.12, style: .continuous))
        .accessibilityElement()
        .accessibilityLabel(Text(label ?? ""))
        .accessibilityHidden(label == nil)
        .onAppear { image = Self.render(message) }
        .onChange(of: message) { _, next in image = Self.render(next) }
    }

    static func render(_ message: String) -> CGImage? {
        #if canImport(CoreImage)
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(message.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        return CIContext(options: nil).createCGImage(output, from: output.extent)
        #else
        return nil
        #endif
    }
}

/// proto `od-code`: 我的签到码 on a large system sheet — the ticket with a QR that renews every 30 s (draining jade
/// bar), 仅记录到场 · 截图无效, then 更换签到码 / 刷新签到状态. Screen brightness goes to full while it is open and is
/// restored on dismiss.
struct L11CheckInCodeSheet: View {
    var store: L11Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var left = 30
    @State private var confirmRotate = false
    @State private var savedBrightness: CGFloat?

    private let period = 30

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    if let checkIn = store.checkIn {
                        L11CheckInTicket(
                            kicker: t("到场签到", "Check-in"),
                            title: t("号码布 \(checkIn.bib)", "Bib \(checkIn.bib)"),
                            sub: "\(checkIn.day.text(lang)) · \(checkIn.place.text(lang))",
                            rows: [(t("签到窗口", "Window"), "\(checkIn.opensText)–\(checkIn.closesText)"), (t("集合", "Meet"), checkIn.meetText)],
                            notch: CheinPaper.ground
                        ) {
                            VStack(spacing: 12) {
                                L11QRCode(
                                    message: "chein-checkin:\(checkIn.bib):\(store.checkInSeed)",
                                    size: 180,
                                    label: t("我的签到码", "My check-in code")
                                )
                                .id(store.checkInSeed)
                                .transition(.opacity)
                                countdown
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                    Text(t("仅记录到场 · 截图无效", "Attendance only · screenshots don’t work"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink3)
                        .padding(.top, 14)
                        .padding(.bottom, 12)
                    CheinPaperList(side: CheinSpace.side) {
                        CheinPaperRow(t("更换签到码", "Change code"), titleWeight: .semibold, action: { confirmRotate = true }) {
                            CheinPaperLeadIcon("arrow.clockwise")
                        }
                        CheinPaperRow(t("刷新签到状态", "Refresh status"), separator: 70, titleWeight: .semibold, action: refreshStatus) {
                            CheinPaperLeadIcon("checkmark")
                        }
                    }
                }
                .padding(.bottom, 24)
            }
            .background(CheinPaper.ground)
            .navigationTitle(t("我的签到码", "My check-in code"))
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.chein(.body, weight: .semibold))
                    }
                    .foregroundStyle(CheinPaper.ink)
                    .accessibilityLabel(Text(t("关闭", "Close")))
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(CheinPaper.ground)
        .alert(t("更换签到码？", "Change the check-in code?"), isPresented: $confirmRotate) {
            Button(t("取消", "Cancel"), role: .cancel) {}
            Button(t("更换", "Change")) { rotate(manual: true) }
        } message: {
            Text(t("旧码会失效，签到记录保留。", "The old code stops working; your check-in record stays."))
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                left -= 1
                if left <= 0 { rotate(manual: false) }
            }
        }
        .onAppear(perform: brighten)
        .onDisappear(perform: restoreBrightness)
    }

    private var countdown: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                Capsule()
                    .fill(CheinPaper.ink.opacity(0.12))
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(CheinPaper.jade)
                            .frame(width: geo.size.width * CGFloat(left) / CGFloat(period))
                    }
            }
            .frame(width: 172, height: 4)
            .animation(reduceMotion ? nil : .linear(duration: 1), value: left)
            .accessibilityHidden(true)
            Text(t("每 30 秒自动刷新 · \(left) 秒", "Refreshes every 30 s · \(left) s"))
                .font(.chein(.footnote))
                .monospacedDigit()
                .foregroundStyle(CheinPaper.ink2)
        }
    }

    private func rotate(manual: Bool) {
        withAnimation(reduceMotion ? nil : CheinMotion.glass) {
            store.checkInSeed += 1
        }
        left = period
        if manual {
            store.toast(t("已更换，旧码已失效", "Changed — the old code no longer works"), haptic: .success)
        }
    }

    /// Re-reads the check-in record. On the sample path the host's scan lands now (proto `od-ck: sim`).
    private func refreshStatus() {
        if store.checkIn?.checkedInAt == nil {
            store.checkIn?.checkedInAt = store.checkInNow
        }
        dismiss()
        store.toast(t("已签到", "Checked in"), haptic: .success)
    }

    #if canImport(UIKit)
    /// The screen of the active window scene (the sheet's screen).
    private var screen: UIScreen? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return (scenes.first { $0.activationState == .foregroundActive } ?? scenes.first)?.screen
    }
    #endif

    private func brighten() {
        #if canImport(UIKit)
        guard savedBrightness == nil, let screen else { return }
        savedBrightness = screen.brightness
        screen.brightness = 1
        #endif
    }

    private func restoreBrightness() {
        #if canImport(UIKit)
        if let savedBrightness, let screen { screen.brightness = savedBrightness }
        savedBrightness = nil
        #endif
    }

    private func t(_ zh: String, _ en: String) -> String {
        L11TextPair.text(lang, zh: zh, en: en)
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

#Preview("official-detail · checkin-soon") {
    L11CheckoutRoot(pageID: "official-detail", state: "checkin-soon")
        .l11CheckoutPreview(true)
}

#Preview("official-detail · checkin-open") {
    L11CheckoutRoot(pageID: "official-detail", state: "checkin-open")
        .l11CheckoutPreview(true)
}

#Preview("official-detail · checkin-code") {
    L11CheckoutRoot(pageID: "official-detail", state: "checkin-code")
        .l11CheckoutPreview(true)
}

#Preview("official-detail · checked-in") {
    L11CheckoutRoot(pageID: "official-detail", state: "checked-in")
        .l11CheckoutPreview(true)
}

#Preview("official-detail · checkin-closed") {
    L11CheckoutRoot(pageID: "official-detail", state: "checkin-closed")
        .l11CheckoutPreview(true)
}

#Preview("official-detail · contact-host") {
    L11CheckoutRoot(pageID: "official-detail", state: "contact-host")
        .l11CheckoutPreview(true)
}

// MARK: - Live 榜单 · 奖励 · 全城点亮

/// The live official-detail's 榜单 (with my rank), 奖励 and 全城点亮, drawn as the approved page draws them
/// (HTML zzz-r2-1219f.js :245-250; `OfficialDetailView.board / rewards / collective`) from the server's answer only
/// (MP official-detail wxml:143-180). It reads `L11OfficialOpsData.standings`; while that is loading, without an answer
/// or with nothing configured, nothing is drawn. Placed by the live event body after the tasks.
struct L11OfficialStandingsSection: View {
    let eventID: String
    /// Counts the page's refreshes; each one reads again.
    var refreshes = 0
    @Environment(\.cheinLang) private var lang
    @State private var standings: L11OfficialStandings?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let standings {
                if let board = standings.board { boardSection(board) }
                if !standings.rewards.isEmpty { rewardSection(standings.rewards) }
                if let collective = standings.collective { collectiveSection(collective) }
            }
        }
        .task(id: "\(eventID)#\(refreshes)") { await load() }
    }

    private func load() async {
        guard let data = CheinData.resolve(L11OfficialOpsData.self) else { return }
        let read: L11OfficialStandings? = await data.standings(eventID: eventID)
        if let read, !read.isEmpty { standings = read } else { standings = nil }
    }

    @ViewBuilder private func boardSection(_ board: L11OfficialStandings.Board) -> some View {
        if let chip = L11OfficialStandingsCopy.chip(board) {
            CheinPaperSection(t("榜单", "Leaderboard")) {
                Text(chip.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink2)
            }
        } else {
            CheinPaperSection(t("榜单", "Leaderboard"))
        }
        if board.rows.isEmpty {
            Text(t("暂无成绩", "No results yet"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinPaper.ink3)
                .padding(.horizontal, CheinPaperMetric.side)
        } else {
            CheinPaperList {
                ForEach(Array(board.rows.enumerated()), id: \.element.id) { index, row in
                    rankRow(row, first: index == 0)
                }
            }
        }
    }

    private func rankRow(_ row: L11OfficialStandings.Rank, first: Bool) -> some View {
        let name: String = row.name ?? t("城瘾玩家", "Chein player")
        return CheinPaperRow(name, subtitle: row.score, chevron: false, separator: first ? nil : 70, titleWeight: .semibold) {
            L11Avatar(name: name, index: row.rank + 2)
                .scaleEffect(40 / CheinHit.minimum)
                .frame(width: 40, height: 40)
                .accessibilityHidden(true)
        } trailing: {
            Text("\(row.rank)")
                .font(.chein(.subhead, weight: .bold))
                .monospacedDigit()
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(row.rank == 1 ? CheinPaper.ground : CheinPaper.ink2)
                .frame(minWidth: 28, minHeight: 28)
                .background(row.rank == 1 ? CheinPaper.gold : CheinPaper.raised, in: Circle())
                .accessibilityHidden(true)
        }
        .accessibilityLabel(t("第 \(row.rank) 名，\(name)，\(row.score)", "Rank \(row.rank), \(name), \(row.score)"))
    }

    private func rewardSection(_ rewards: [L11OfficialStandings.Reward]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(t("奖励", "Rewards"))
            CheinPaperList {
                ForEach(Array(rewards.enumerated()), id: \.offset) { index, reward in
                    CheinPaperRow(L11OfficialStandingsCopy.title(reward).text(lang),
                                  subtitle: L11OfficialStandingsCopy.subtitle(reward)?.text(lang),
                                  chevron: false, separator: index == 0 ? nil : 70, titleWeight: .semibold) {
                        CheinPaperLeadIcon(L11OfficialStandingsCopy.symbol(reward), tint: Self.tint(reward))
                    }
                }
            }
        }
    }

    static func tint(_ reward: L11OfficialStandings.Reward) -> Color {
        switch reward {
        case .badge: return CheinPaper.gold
        case .experience: return CheinPaper.coral
        case .coupon, .collective: return CheinPaper.ink
        }
    }

    private func collectiveSection(_ collective: L11OfficialStandings.Collective) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(t("全城点亮", "City lit up"))
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 12) { collectiveFigures(collective) }
                VStack(alignment: .leading, spacing: 4) { collectiveFigures(collective) }
            }
            .padding(.horizontal, CheinPaperMetric.side)
            .accessibilityElement(children: .combine)
            if let percent = collective.percent {
                let value: Double = Double(min(100, max(0, percent)))
                ProgressView(value: value, total: 100)
                    .tint(CheinPaper.coral)
                    .padding(.horizontal, CheinPaperMetric.side)
                    .padding(.top, 10)
                    .accessibilityHidden(true)
            }
            if collective.hasReward {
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

    @ViewBuilder private func collectiveFigures(_ collective: L11OfficialStandings.Collective) -> some View {
        if let percent = collective.percent {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text("\(percent)")
                    .font(.cheinNumber(40, relativeTo: .largeTitle))
                Text("%")
                    .font(.chein(.title3, weight: .bold))
            }
            .foregroundStyle(CheinPaper.ink)
        }
        if let current = collective.current, let threshold = collective.threshold {
            Text("\(current) / \(threshold)")
                .font(.chein(.subhead))
                .monospacedDigit()
                .foregroundStyle(CheinPaper.ink2)
        }
    }

    private func t(_ zh: String, _ en: String) -> String { L11TextPair.text(lang, zh: zh, en: en) }
}
