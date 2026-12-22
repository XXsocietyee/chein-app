import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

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
    @Environment(\.cheinRootTab) private var rootTab
    @State private var joining = false
    @State private var reloading = false
    @State private var policyOn = false
    @Environment(\.openURL) private var openURL
    // v4 check-in flow (CheinFeature.v4Review1219): 我的签到码 C sheet, 联系主办 A alert, live attendance.
    @State private var showsCode = false
    @State private var asksCall = false
    @State private var liveAttendance: L11Attendance?

    private var state: String { store.officialState }
    private var joined: Bool { ["joined", "wait-start", "theme", "explore", "unsupported"].contains(state) || L11CheckinV4.isCheckinState(state) }
    private var ended: Bool { state == "ended" || state == "offline" }
    private var shell: Bool { ["loading", "error", "missing", "unavailable", "network", "data"].contains(state) }
    private var showsContent: Bool { !shell }

    private var missions: [L11Mission] {
        [
            L11Mission(id: 0, title: CheinCopy(zh: "到达外滩源集合点", en: "Reach the Rockbund meeting point"), topic: CheinCopy(zh: "外滩夜行档案", en: "Bund Night Walk archive"), detail: CheinCopy(zh: "到达后自动验证", en: "Auto-verify on arrival"), done: true, arrive: false, unsupported: false),
            L11Mission(id: 1, title: CheinCopy(zh: "点亮老码头街区", en: "Light up the Old Dock district"), topic: nil, detail: CheinCopy(zh: "在漫游中点亮该街区", en: "Light up this block while roaming"), done: false, arrive: true, unsupported: false),
            L11Mission(id: 2, title: CheinCopy(zh: "完成外滩夜行档案", en: "Complete the Bund Night Walk file"), topic: CheinCopy(zh: "外滩夜行档案", en: "Bund Night Walk archive"), detail: CheinCopy(zh: "完成全部 5 个节点", en: "Complete all 5 stops"), done: false, arrive: false, unsupported: false),
            L11Mission(id: 3, title: CheinCopy(zh: "上传一张夜景照片", en: "Upload a night photo"), topic: nil, detail: CheinCopy(zh: "小程序暂不支持该任务", en: "The mini program doesn't support this task yet"), done: false, arrive: false, unsupported: true)
        ]
    }

    var body: some View {
        L11Scroll {
            if state == "loading" {
                L11Skeleton()
            } else if shell {
                L11Status(
                    systemImage: "exclamationmark.triangle",
                    title: shellTitle,
                    detail: shellDetail,
                    actionTitle: state == "missing" || state == "unavailable" ? t("返回", "Back") : t("重试", "Retry"),
                    busy: reloading,
                    action: {
                        if state == "missing" || state == "unavailable" {
                            if state == "unavailable" { store.go("activity-list") } else { store.pop() }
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
        .modifier(L11TopBleed(active: showsContent))
        .l11ClearTopEdge(showsContent)
        .safeAreaInset(edge: .bottom) {
            if showsContent { bar } else { EmptyView() }
        }
        .sheet(isPresented: $showsCode) {
            if let attendance {
                L11CheckinCodeSheet(
                    attendance: attendance,
                    refresh: { await loadAttendance() },
                    rotate: { await rotateCode() },
                    simulateScan: liveProvider == nil ? simulateScan : nil,
                    toast: { store.toast($0) }
                )
                .cheinOwnsNavigation()
            }
        }
        .alert("", isPresented: $asksCall) {
            Button(t("取消", "Cancel"), role: .cancel) {}
            Button(t("拨打", "Call")) { Task { await dialHost() } }
        } message: {
            Text(t("拨打「\(attendance?.hostName ?? "城瘾官方")」的电话？", "Call 「\(attendance?.hostName ?? "Chein Official")」?"))
        }
        .task(id: "\(state)|\(store.officialEventID ?? "")") {
            guard L11CheckinV4.shows(state) else { return }
            await loadAttendance()
            if state == "checkin-code" { showsCode = true }
            if state == "contact-host" { asksCall = true }
        }
        .l11Nav(title: "", showsTitle: false, overImage: showsContent, back: { store.pop() }) {
            if showsContent {
                L11GlassIcon(systemImage: "square.and.arrow.up", label: t("分享", "Share")) {
                    store.openShare()
                }
            } else {
                EmptyView()
            }
        }
    }

    private var shellTitle: String {
        switch state {
        case "missing": t("链接已失效", "Link has expired")
        case "unavailable": t("活动内容不可用", "Event content unavailable")
        case "network": t("网络没连上", "Not connected to the network")
        case "data": t("活动内容没加载成功", "Event content didn't load")
        default: t("活动详情加载失败", "Couldn’t load event details")
        }
    }

    private var shellDetail: String {
        switch state {
        case "network": t("活动详情加载失败，连接恢复后可以重试。", "Couldn't load the event. Retry when the connection is back.")
        case "data": t("服务暂时不可用，请稍后重试。", "The service is unavailable. Try again later.")
        case "missing": t("返回", "Back")
        default: t("活动详情加载失败，连接恢复后可以重试。", "Couldn't load the event. Retry when the connection is back.")
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            if state == "refreshing" {
                Text(t("正在更新活动详情…", "Updating event details…"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.s)
            }
            hero
            stats
            intro
            if L11CheckinV4.shows(state), let attendance {
                L11EventFlowStrip(step: L11CheckinV4.step(state))
                L11AttendanceSections(
                    attendance: attendance,
                    onNavigate: navigateToMeeting,
                    onCall: { asksCall = true },
                    onCheckinRow: { tapCheckinRow(attendance) }
                )
            }
            if state == "recovery" { recoveryCard }
            if state == "collective" || state == "collective-plain" { collectiveCard }
            if state == "organizer" { organizerCard }
            if state == "policy" { policyCard }
            if state == "blocked" {
                Text(t("按平台规则，你暂时不能报名这一场。", "Under the platform rules, you can't sign up for this one right now."))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.destructive)
                    .padding(.horizontal, CheinSpace.side)
            }
            if state == "topic-miss" {
                Text(t("点任务仍可前往绑定主题", "You can still open the linked theme from the task"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
            }
            chapters
            tasks
            board
            rewards
        }
    }

    private var recoveryCard: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            Text(t("报名活动", "Sign up for the event")).font(.chein(.subhead, weight: .bold))
            Text(t("原请求结果待确认；输入已保留，请查询或按原请求重试", "The original request result is unconfirmed. Your input is kept. Look it up or retry the original request."))
                .font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            CheinButton(t("复制请求号", "Copy request number"), kind: .secondary) { store.toast(t("请求号已复制", "Request number copied")) }
            CheinButton(t("查询原请求", "Look up the original request"), kind: .secondary) { store.toast(t("已查询原请求", "Looked up the original request")) }
            CheinButton(t("按原输入重试", "Retry with the original input"), kind: .secondary) { store.toast(t("已按原输入重试", "Retried with the original input")) }
            CheinButton(t("终止尚未执行的请求", "Stop the request that has not run"), kind: .secondary) { store.toast(t("已终止尚未执行的请求", "Stopped the request that had not run")) }
            Text(t("终止只针对未执行的原请求；已经提交的业务不会撤销。", "Stopping applies only to the original request that has not run. Work already submitted is not undone."))
                .font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
        }
        .padding(CheinSpace.side)
    }

    private var collectiveCard: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Text("37%").font(.chein(.title2, weight: .bold))
            Text("128 / 400").font(.chein(.subhead))
            Text(t("全城已点亮", "Whole city lit")).font(.chein(.footnote))
            Text(state == "collective-plain"
                 ? t("未配置集体奖励", "No group reward is set")
                 : t("开启且集体达标、本人保持有效报名并完成全部任务后发放集体奖励", "The group reward is issued when it is enabled, the city goal is met, your sign-up stays valid, and you finish every task"))
                .font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var organizerCard: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            Text(t("你参与主办这场活动，可以在控制台里发布、暂停或恢复活动（只有本场有效主办能提交）。", "You are hosting this event. From the console you can publish, pause, or resume it. Only the current host can submit."))
                .font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            CheinButton(t("打开主办控制台", "Open the host console"), kind: .secondary) {
                store.go(CheinLink.to("official-organizer"))
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var policyCard: some View {
        Button {
            policyOn.toggle()
        } label: {
            HStack(alignment: .top, spacing: CheinRadius.s) {
                Image(systemName: policyOn ? "checkmark.circle.fill" : "circle")
                Text(t("我已阅读并同意《外滩夜行安全须知》", "I have read and agree to the Bund Night Walk safety notice"))
                    .font(.chein(.footnote))
                    .multilineTextAlignment(.leading)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, CheinSpace.side)
    }

    private var hero: some View {
        ZStack(alignment: .bottom) {
            CheinPicture("fe-night.jpg")
            LinearGradient(
                colors: [CheinColor.primaryText.opacity(0.2), CheinColor.primaryText.opacity(0.75)],
                startPoint: .top,
                endPoint: .bottom
            )
            HStack(alignment: .bottom, spacing: CheinRadius.s) {
                Text(t("城市探索", "City exploration"))
                    .font(.chein(.caption, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, 9)
                    .frame(minHeight: 26)
                    .background(CheinColor.textPrimary.opacity(0.12), in: Capsule())
                Spacer(minLength: CheinRadius.s)
                Button {
                    store.toast(t("城瘾官方发起的活动", "Events hosted by Chein Official"))
                } label: {
                    officialMark
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(minHeight: CheinHit.minimum, alignment: .bottomTrailing)
                }
                .buttonStyle(L11PressStyle())
            }
            // Prototype: left/right 16, bottom 12.
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinRadius.s)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 250)
        .clipped()
    }

    private var officialMark: Text {
        let mark = lang == .en
            ? (Text("Hosted by ") + Text("Chein Official").fontWeight(.bold))
            : (Text("城瘾官方").fontWeight(.bold) + Text(" 发起"))
        return mark
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textPrimary)
    }

    private var stats: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 0) {
                stat(t("参与", "Participate"), "1,284") {
                    store.toast(t("已有 1,284 人参与", "1,284 people have joined"))
                }
                hairline
                if joined {
                    stat(t("我的进度", "My progress"), "1 / 4", caption: t("有效任务", "Valid tasks"))
                    hairline
                }
                stat(t("活动周期", "Event period"), t("30 天", "30 days"))
                hairline
                stat(t("开放时间", "Opening hours"), "12.01 – 12.31")
                hairline
                stat(t("活动范围", "Event area"), t("上海", "Shanghai"), caption: ended ? t("活动已结束", "Event ended") : t("还剩 20 天", "20 days left"))
                hairline
                stat(t("活动任务", "Event tasks"), "4")
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, CheinRadius.s)
        }
        .background(CheinColor.surface)
    }

    private var hairline: some View {
        Rectangle()
            .fill(CheinColor.textTertiary.opacity(0.35))
            .frame(width: 0.5)
            .frame(maxHeight: .infinity)
    }

    private func stat(_ title: String, _ value: String, caption: String? = nil, action: (() -> Void)? = nil) -> some View {
        // Prototype `.ticketing-a-stats>div`: 12 pt label, 15 pt semibold value, 4 pt gap, 14 pt sides, min 92 pt.
        let column = VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
            Text(value)
                .font(.chein(.subhead, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            if let caption {
                Text(caption)
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 14)
        .frame(minWidth: 92, alignment: .topLeading)
        .contentShape(Rectangle())

        return Group {
            if let action {
                Button(action: action) { column }
                    .buttonStyle(L11PressStyle())
            } else {
                column
            }
        }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            Text(t("外滩夜行档案", "Bund Night Walk archive"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(t("一个月内，沿着黄浦江完成四项城市任务，点亮属于你的外滩。", "Within one month, complete four city tasks along the Huangpu River and light up your own Bund."))
                .font(.chein(.subhead))
                .lineSpacing(6)
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            mapRow
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
    }

    /// Prototype `.ticketing-a-row` with `padding:12px 0`: pin + place in secondary ink flush with the
    /// section margin, "查看地图 ›" in primary ink on the right.
    private var mapRow: some View {
        Button {
            store.go(CheinLink.to("roam-map"))
        } label: {
            HStack(alignment: .center, spacing: CheinRadius.xs) {
                Image(systemName: "mappin")
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                Text(t("上海 · 外滩", "Shanghai · the Bund"))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinRadius.xs)
                Text(t("查看地图", "View map"))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary)
                Image(systemName: "chevron.right")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.vertical, CheinRadius.s)
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L11PressStyle())
    }

    private var chapters: some View {
        L11Section(title: t("活动介绍", "Event description")) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinSpace.cardGap) {
                    chapter(0, t("沿江线索", "River clues"), "fe-night.jpg")
                    chapter(1, t("老码头", "Old Dock"), "shanghai-slice.jpg")
                    chapter(2, t("终点热饮", "Hot drink at the finish"), "flavor-tour.jpg")
                }
            }
        }
    }

    private func chapter(_ index: Int, _ title: String, _ picture: String) -> some View {
        Button {
            store.toast(title)
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                CheinPicture(picture)
                    .frame(maxWidth: .infinity)
                    .frame(height: 100)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(title)
                        .font(.chein(.subhead, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(chapterLine(index))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, CheinRadius.s)
                .padding(.vertical, 10)
            }
            .frame(width: 200, alignment: .leading)
            .background(CheinColor.surface)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L11PressStyle())
        .l11Settle()
    }

    private var tasks: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.s) {
                Text(t("我的活动任务", "My event tasks"))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinRadius.s)
                Text(joined ? t("1 / 4 已完成", "1 / 4 Completed") : t("报名后计入", "Counts after sign-up"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if joined == false {
                Text(t("报名后的到达才计入活动", "Only arrivals after signing up count toward the event"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            L11Card {
                ForEach(Array(missions.enumerated()), id: \.element.id) { index, mission in
                    if index > 0 {
                        Rectangle()
                            .fill(CheinColor.textTertiary.opacity(0.35))
                            .frame(height: 0.5)
                            .padding(.leading, CheinSpace.side + CheinRadius.l + CheinRadius.s)
                    }
                    Button {
                        open(mission)
                    } label: {
                        HStack(alignment: .center, spacing: CheinRadius.s) {
                            ZStack {
                                Circle().fill(joined && mission.done ? CheinColor.success : CheinColor.secondaryFill)
                                if joined && mission.done {
                                    Image(systemName: "checkmark")
                                        .font(.chein(.caption, weight: .bold))
                                        .foregroundStyle(CheinColor.primaryText)
                                } else {
                                    Text("\(mission.id + 1)")
                                        .font(.chein(.footnote, weight: .semibold))
                                        .foregroundStyle(CheinColor.textPrimary)
                                }
                            }
                            .frame(width: CheinRadius.l, height: CheinRadius.l)
                            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                Text(mission.title.text(lang))
                                    .font(.chein(.body, weight: .semibold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                                if mission.topic != nil {
                                    Text(t("绑定主题：外滩夜行档案", "Linked theme: Bund Night Walk archive"))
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
                                .foregroundStyle(missionTone(mission))
                                .multilineTextAlignment(.trailing)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L11PressStyle())
                    .l11Settle()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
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
        if mission.unsupported { return CheinCopy(zh: "暂不支持", en: "Not supported yet") }
        if mission.arrive { return CheinCopy(zh: "去验证", en: "Verify") }
        return CheinCopy(zh: "自动同步", en: "Auto sync")
    }

    private func missionTone(_ mission: L11Mission) -> Color {
        if joined && mission.done { return CheinColor.success }
        if mission.arrive { return CheinColor.accent }
        return CheinColor.textTertiary
    }

    private var board: some View {
        L11Section(title: t("赛事榜单", "Event leaderboard")) {
            L11Card {
                rank(1, CheinCopy(zh: "北岛", en: "Bei Dao"), CheinCopy(zh: "4 项 · 2 天", en: "4 items · 2 days"), tone: CheinColor.warning)
                boardLine
                rank(2, CheinCopy(zh: "橘子", en: "Tangerine"), CheinCopy(zh: "4 项 · 3 天", en: "4 items · 3 days"), tone: CheinColor.textTertiary)
                boardLine
                rank(3, CheinCopy(zh: "小满", en: "Xiao Man"), CheinCopy(zh: "3 项", en: "3 items"), tone: CheinColor.textTertiary)
            }
        }
    }

    private var boardLine: some View {
        Rectangle()
            .fill(CheinColor.textTertiary.opacity(0.35))
            .frame(height: 0.5)
            .padding(.leading, CheinSpace.side)
    }

    private func rank(_ place: Int, _ name: CheinCopy, _ value: CheinCopy, tone: Color) -> some View {
        Button {
            store.go(CheinLink.to("friend-profile"), params: ["id": "u\(place + 2)"])
        } label: {
            HStack(spacing: CheinRadius.s) {
                Text("\(place)")
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(tone)
                    .frame(width: CheinSpace.titleToContent, alignment: .leading)
                L11Avatar(name: name.text(lang), index: place + 2)
                Text(name.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinRadius.xs)
                Text(value.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
        }
        .buttonStyle(L11PressStyle())
    }

    private var rewards: some View {
        L11Section(title: t("活动奖励", "Event rewards")) {
            reward(0, t("🥇 参与纪念徽章", "🥇 Participation badge"))
            reward(1, t("✨ 80 成长值", "✨ 80 XP"))
        }
    }

    private func reward(_ index: Int, _ title: String) -> some View {
        Button {
            store.dialog = .reward(index)
            store.pulse(.light)
        } label: {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinRadius.xs)
                Image(systemName: "gift")
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
            .overlay {
                CheinRadius.continuous(CheinRadius.s)
                    .strokeBorder(CheinColor.textTertiary.opacity(0.35))
            }
        }
        .buttonStyle(L11PressStyle())
        .l11Settle()
    }

    @ViewBuilder
    private var bar: some View {
        HStack(alignment: .center, spacing: CheinRadius.s) {
            L11GlassIcon(systemImage: "square.and.arrow.up", label: t("分享", "Share")) {
                store.openShare()
            }
            if let locked = lockedCTA {
                VStack(alignment: .center, spacing: CheinRadius.xs) {
                    CheinButton(locked, enabled: false) {}
                    if ended {
                    Text(t("本期活动已于 12月8日 结束，下一期开放后会通知你", "This round ended on Dec 8. We'll let you know when the next one opens."))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                    }
                }
            } else if L11CheckinV4.isCheckinState(state) {
                checkinCTA
            } else if state == "theme" {
                CheinButton(t("完成绑定主题后自动同步", "Syncs automatically after the linked theme is done")) {
                    store.go(CheinLink.to("topic-detail"))
                }
            } else if state == "explore" {
                CheinButton(t("去探索 · 完成任务", "Go explore · finish the task")) {
                    if let rootTab { rootTab("roam", nil, nil) } else { openRoam() }
                }
            } else if joined {
                CheinButton(state == "wait-start" ? t("已报名 · 待开始", "Signed up · waiting to start") : (state == "unsupported" ? t("任务暂不支持核验", "This task can't be verified yet") : t("去漫游 · 验证到达", "Go Roam · Verify arrival")), enabled: state != "unsupported" && state != "wait-start") {
                    openRoam()
                }
            } else {
                L11Pill(title: t("立即报名", "Sign up now"), busy: joining) {
                    if state == "policy", policyOn == false {
                        store.toast(t("请先勾选安全须知", "Check the safety notice first"))
                        return
                    }
                    if state == "blocked" {
                        store.toast(t("按平台规则，你暂时不能报名这一场。", "Under the platform rules, you can't sign up for this one right now."))
                        return
                    }
                    guard joining == false else { return }
                    joining = true
                    Task {
                        try? await Task.sleep(for: .milliseconds(900))
                        joining = false
                        store.officialState = "joined"
                        store.pulse(.success)
                    }
                }
                .accessibilityIdentifier("activity.signup")
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        .padding(.bottom, CheinSpace.sectionTop)
        .background(
            LinearGradient(colors: [Color.clear, CheinColor.ground], startPoint: .top, endPoint: .center)
        )
    }

    // MARK: v4 check-in flow

    private var liveProvider: L11AttendanceData? {
        guard L11CheckinV4.enabled, store.officialEventID?.isEmpty == false else { return nil }
        return CheinData.resolve(L11AttendanceData.self)
    }

    /// Live rows when the event id and provider exist; the Debug sample otherwise (never in Release: the flag is off).
    private var attendance: L11Attendance? {
        if liveProvider != nil { return liveAttendance }
        return CheinData.showsSample("official-detail") ? L11Attendance.sample(state) : nil
    }

    private func loadAttendance() async {
        guard let provider = liveProvider, let id = store.officialEventID else { return }
        if case .loaded(let value) = await provider.attendance(eventID: id) { liveAttendance = value }
    }

    private func rotateCode() async -> L11AttendanceWrite {
        guard let provider = liveProvider, let id = store.officialEventID else { return .applied }
        let result = await provider.rotateCode(eventID: id)
        await loadAttendance()
        return result
    }

    private func dialHost() async {
        guard let provider = liveProvider, let id = store.officialEventID else {
            store.toast(t("正在打开拨号；平台无法判断接听或救援是否受理", "Opening the dialler; the platform cannot tell whether the call is answered or help accepted"))
            return
        }
        guard let url = await provider.dialURL(eventID: id) else {
            store.toast(t("拨号未完成，请重试", "The call did not start. Try again."), haptic: .warning)
            return
        }
        openURL(url)
    }

    private func navigateToMeeting() {
        if let url = attendance?.mapsURL {
            openURL(url)
        } else {
            store.toast(t("打开地图导航到老码头广场", "Opening Maps to Old Dock Square"))
        }
    }

    private func tapCheckinRow(_ attendance: L11Attendance) {
        switch attendance.chip {
        case .open?: openCode()
        case .opensAt(let at)?: store.toast(t("签到 \(at) 开放", "Check-in opens at \(at)"))
        case .closed?: store.toast(t("签到已截止", "Check-in has closed"))
        case .done(let at)?: store.toast(t("已签到 · \(at)", "Checked in · \(at)"))
        case nil: break
        }
    }

    /// Debug sample only (prototype 「模拟主办已扫码」).
    private func simulateScan() {
        showsCode = false
        store.officialState = "checked-in"
        store.toast(t("已签到", "Checked in"), haptic: .success)
    }

    /// MP `showCode`: claim the credential first when there is none (the MP's own `attendance-claim` command).
    private func openCode() {
        if let provider = liveProvider, let id = store.officialEventID, liveAttendance?.hasCredential == false {
            Task {
                _ = await provider.claimCode(eventID: id)
                await loadAttendance()
                showsCode = true
            }
            return
        }
        showsCode = true
    }

    /// Prototype CTA: 开局 after check-in or after the window closes (开局不需要先签到); 出示我的签到码 while open.
    @ViewBuilder
    private var checkinCTA: some View {
        switch state {
        case "checked-in", "checkin-closed", "contact-host":
            CheinButton(t("开局", "Start")) {
                store.go(CheinLink.to("play-session"))
            }
        case "checkin-open", "checkin-code":
            CheinButton(t("出示我的签到码", "Show my check-in code")) { openCode() }
        default:
            VStack(alignment: .center, spacing: CheinRadius.xs) {
                CheinButton(t("签到 18:30 开放", "Check-in opens at 18:30"), enabled: false) {}
                Text(t("开局不需要先签到；签到仅记录到场", "You can start without checking in; check-in only records attendance"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var lockedCTA: String? {
        switch state {
        case "offline": t("活动已下线", "Event taken down")
        case "settling": t("活动待结算", "Event awaiting settlement")
        case "paused": t("活动已暂停", "Event paused")
        case "invalid": t("参与资格已失效", "Participation is no longer valid")
        case "soon": t("报名即将开放", "Sign-up opens soon")
        case "ended": t("活动已结束", "Event ended")
        default: nil
        }
    }

    private func chapterLine(_ index: Int) -> String {
        switch index {
        case 0: t("第 1 段 · 约 30 分钟", "Part 1 · about 30 min")
        case 1: t("第 2 段 · 约 30 分钟", "Part 2 · about 30 min")
        case 2: t("第 3 段 · 约 30 分钟", "Part 3 · about 30 min")
        default: t("第 \(index + 1) 段 · 约 30 分钟", "Part \(index + 1) · about 30 min")
        }
    }

    private func t(_ zh: String, _ en: String) -> String {
        L11TextPair.text(lang, zh: zh, en: en)
    }
}

private struct L11TopBleed: ViewModifier {
    var active: Bool

    func body(content: Content) -> some View {
        if active {
            content.ignoresSafeArea(edges: .top)
        } else {
            content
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
