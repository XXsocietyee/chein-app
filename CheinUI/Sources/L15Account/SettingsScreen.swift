import CheinDesign
import SwiftUI

struct SettingsScreen: View {
    @Environment(\.cheinRootTab) private var rootTab
    @EnvironmentObject private var hub: AccountHub
    @StateObject private var deck = LaneDeck()
    let state: String
    @State private var phase: String
    @State private var refreshingPermission = false
    /// Live download-cache size; nil keeps the prototype figure.
    @State private var liveCacheBytes: Int64?
    @State private var signingOut = false

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    var body: some View {
        AccountScreen(ground: .settings) {
            AccountNav()
            ScrollView {
                AccountLargeTitle(title: C("设置", "Settings"))
                if phase == "offline" {
                    AccountBanner(tone: .failure, text: C("网络未连接，显示的是上次缓存的内容", "No connection; showing content cached last time"), glyph: "wifi.slash")
                }
                AccountGroup(rise: 0) {
                    firstRow
                    identity
                    AccountRow(title: C("城瘾玩法", "How to play"), systemImage: "location.north", action: howto)
                    AccountRow(title: C("我的收藏", "Saved"), systemImage: "heart", action: { hub.go(CheinLink.to("my-likes")) })
                    AccountRow(title: C("邀请与收益", "Invites & rewards"), systemImage: "gift", action: { hub.go(CheinLink.to("invite")) })
                    AccountRow(title: C("参与人信息", "Participants"), systemImage: "person.2", action: { hub.go(CheinLink.to("address-list")) })
                }
                AccountSectionTitle(title: C("隐私与消息", "Privacy & messages"))
                AccountGroup(rise: 1) {
                    AccountRow(title: C("隐私与定位", "Privacy & location"), systemImage: "lock", action: { hub.go(CheinLink.to("privacy")) })
                    AccountRow(title: C("AI 对话记录", "AI chat history"), systemImage: "sparkles", action: {
                        hub.pulse(.light)
                        deck.sheet { AIHistorySheet() }
                    })
                    AccountRow(title: C("营销消息与优惠券", "Marketing & coupons"), systemImage: "ticket", action: { hub.go(CheinLink.to("marketing")) })
                    AccountRow(title: C("帖文处置与申诉", "Post moderation"), systemImage: "shield", action: {
                        hub.pulse(.light)
                        deck.sheet { GovernanceSheet() }
                    })
                }
                AccountSectionTitle(title: C("通知", "Notifications"))
                AccountGroup(rise: 2) {
                    AccountToggleRow(title: C("活动提醒", "Event reminders"), subtitle: C("开场前 2 小时、集合点变更", "2h before start, meeting point changes"), systemImage: "bell", isOn: $hub.notifyActivity, onText: C("已开启活动提醒", "Event reminders on"), offText: C("已关闭活动提醒", "Event reminders off"))
                    AccountToggleRow(title: C("俱乐部与频道消息", "Club & channel messages"), systemImage: "bubble.left", isOn: $hub.notifyClub, onText: C("已开启频道消息通知", "Channel notifications on"), offText: C("已关闭频道消息通知", "Channel notifications off"))
                    AccountToggleRow(title: C("订单与票券", "Orders & tickets"), systemImage: "bag", isOn: $hub.notifyOrder, onText: C("已开启订单通知", "Order notifications on"), offText: C("已关闭订单通知", "Order notifications off"))
                    AccountToggleRow(title: C("系统公告", "Announcements"), systemImage: "megaphone", isOn: $hub.notifySystem, onText: C("已开启系统公告", "Announcements on"), offText: C("已关闭系统公告", "Announcements off"))
                    AccountToggleRow(title: C("触感反馈", "Haptics"), subtitle: C("盖印、打卡和到达时轻震一下", "A light tap when you stamp, check in or arrive"), systemImage: "bolt", isOn: $hub.notifySound, onText: C("已开启触感反馈", "Haptics on"), offText: C("已关闭触感反馈", "Haptics off"))
                }
                AccountFoot(text: C("系统通知权限可在 iPhone 设置中修改", "System permission is managed in iPhone Settings"))
                AccountSectionTitle(title: C("通用", "General"))
                AccountGroup(rise: 3) {
                    AccountRow(title: C("语言", "Language"), value: hub.lang == .en ? C("English", "English") : C("简体中文", "简体中文"), systemImage: "globe", action: language)
                    AccountRow(title: C("外观", "Appearance"), value: C("深色", "Dark"), systemImage: "moon", action: {
                        hub.say(C("城瘾玩家端仅提供深色外观", "The player app is dark-only"), haptic: .light)
                    })
                    AccountRow(title: C("清除缓存", "Clear cache"), value: cacheValue, systemImage: "trash", action: clearCache)
                }
                AccountGroup(rise: 4) {
                    AccountRow(title: C("小组件", "Widgets"), subtitle: C("主屏幕、锁屏和待机显示", "Home Screen, Lock Screen and StandBy"), systemImage: "sparkles", action: { hub.go(CheinLink.to("widgets-gallery")) })
                    AccountRow(title: C("重新体验新手引导", "Replay the first-run tour"), systemImage: "location.north", action: { hub.go(CheinLink.to("onb-hero")) })
                }
                .padding(.top, CheinSpace.cardGap)
                AccountSectionTitle(title: C("帮助与反馈", "Help & feedback"))
                AccountGroup(rise: 5) {
                    AccountRow(title: C("投诉建议", "Feedback"), systemImage: "megaphone", action: { hub.go(CheinLink.to("complaint")) })
                    AccountRow(title: C("我的申诉", "My appeals"), systemImage: "shield", action: { hub.go(CheinLink.to("appeal")) })
                    AccountRow(title: C("我的举报", "My reports"), systemImage: "exclamationmark.triangle", action: { hub.go(CheinLink.to("report-list")) })
                    AccountRow(title: C("发票", "Invoices"), systemImage: "doc.text", action: { hub.go(CheinLink.to("invoice-list")) })
                }
                AccountGroup(rise: 6) {
                    AccountRow(title: C("用户服务协议", "Terms of Service"), systemImage: "doc.text", action: { hub.go(CheinLink.to("legal"), params: ["type": "service"]) })
                    AccountRow(title: C("账号注销", "Delete account"), systemImage: "person.crop.circle.badge.xmark", action: { hub.go(CheinLink.to("deregister")) })
                    AccountRow(title: C("关于", "About"), systemImage: "info.circle", action: { hub.go(CheinLink.to("about")) })
                }
                // proto: a 22 pt spacer before the 协议 / 注销 / 关于 group.
                .padding(.top, CheinRadius.card)
                if phase != "signed-out" {
                    Button {
                        deck.dialog(
                            C("退出账号？", "Sign out?"),
                            message: C("退出后可以随时重新登录，票夹和记录都会保留", "You can sign back in any time"),
                            confirm: C("退出", "Sign out")
                        ) {
                            signOut()
                        }
                    } label: {
                        HStack(spacing: AccountMetrics.stackGap) {
                            Image(systemName: "rectangle.portrait.and.arrow.right")
                            Text(hub.text(C("退出账号", "Sign out")))
                                .fixedSize(horizontal: false, vertical: true)
                                .multilineTextAlignment(.center)
                        }
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.secondaryFill, in: Capsule())
                    }
                    .buttonStyle(LanePressStyle())
                    .padding(.horizontal, CheinSpace.side)
                    // proto logout .pad: margin 26 0 40.
                    .padding(.top, CheinSpace.titleToContent + 2)
                    .padding(.bottom, CheinSpace.sectionTop + CheinRadius.s - 2)
                }
            }
        }
        .task {
            await loadLive()
        }
        .task(id: refreshingPermission) {
            guard refreshingPermission else { return }
            if let live = L15SettingsSource.data {
                await readAccess(live)
                refreshingPermission = false
                if phase != "no-permission" { hub.say(C("已刷新", "Refreshed")) }
                return
            }
            // proto data-busy: 900 ms spinner, success haptic, then the busy-then state + toast.
            try? await Task.sleep(for: .seconds(AccountMetrics.busy))
            guard refreshingPermission else { return }
            withAnimation(CheinMotion.pop) { phase = "normal" }
            refreshingPermission = false
            hub.say(C("已刷新", "Refreshed"))
        }
        .modifier(LaneChrome())
        .environmentObject(deck)
        .animation(CheinMotion.push, value: phase)
    }

    @ViewBuilder private var firstRow: some View {
        if phase == "signed-out" {
            AccountRow(title: C("登录后查看账号信息", "Sign in to see your account"), systemImage: "person", action: { hub.go(CheinLink.to("login")) })
        } else if phase == "no-permission" {
            ZStack(alignment: .trailing) {
                AccountRow(title: C("当前身份不能查看账号信息", "This role cannot view account info"), subtitle: C("点击刷新并确认当前账号权限", "Tap to refresh permissions"), systemImage: "person", action: {
                    guard !refreshingPermission else { return }
                    refreshingPermission = true
                })
                if refreshingPermission {
                    AccountSpinner(color: CheinColor.textSecondary, size: CheinRadius.m + 2)
                        .padding(.trailing, CheinSpace.side + CheinHit.minimum)
                        .allowsHitTesting(false)
                }
            }
        } else if phase == "normal" || phase == "offline" || phase == "club" {
            AccountRow(title: C("个人资料", "Profile"), systemImage: "person", action: { hub.go(CheinLink.to("profile-edit")) })
        }
    }

    @ViewBuilder private var identity: some View {
        if phase == "club" {
            AccountRow(title: C("俱乐部工作台", "Club workspace"), systemImage: "flag", action: openClub)
        } else {
            AccountRow(title: C("成为俱乐部主理人", "Become a club host"), systemImage: "flag", action: { hub.go(CheinLink.to("club-apply")) })
            AccountRow(title: C("成为商家", "Become a merchant"), systemImage: "storefront", action: { hub.go(CheinLink.to("merchant-intro")) })
        }
    }

    private func howto() {
        hub.pulse(.light)
        deck.sheet { HowToSheet() }
    }

    private func language() {
        hub.pulse(.light)
        deck.menu(C("选择语言", "Choose language"), [
            LaneItem(title: C("简体中文", "简体中文")) {
                withAnimation(CheinMotion.glass) { hub.lang = .zh }
                hub.say(C("已切换为简体中文", "已切换为简体中文"))
            },
            LaneItem(title: C("English", "English")) {
                withAnimation(CheinMotion.glass) { hub.lang = .en }
                hub.say(C("Language set to English", "Language set to English"))
            }
        ])
    }

    private var cacheValue: CheinCopy {
        if let liveCacheBytes {
            let text = L15SettingsFormat.bytes(liveCacheBytes)
            return C(text, text)
        }
        return hub.cacheCleared ? C("0 KB", "0 KB") : C("23.4 MB", "23.4 MB")
    }

    private func clearCache() {
        deck.dialog(
            C("清除缓存？", "Clear cache?"),
            message: C("会清除已下载的图片和地图，不影响账号数据", "Downloaded images and maps will be removed"),
            confirm: C("清除", "Clear")
        ) {
            if let live = L15SettingsSource.data {
                let before = liveCacheBytes ?? 0
                Task { @MainActor in
                    await live.settingsClearCache()
                    let after: Int64 = await live.settingsCacheBytes()
                    withAnimation(CheinMotion.pop) { liveCacheBytes = after }
                    let freed = L15SettingsFormat.bytes(max(before - after, 0))
                    hub.say(C("已清除 \(freed)", "Cleared \(freed)"))
                }
                return
            }
            withAnimation(CheinMotion.pop) { hub.cacheCleared = true }
            hub.say(C("已清除 23.4 MB", "Cleared 23.4 MB"))
        }
    }

    // MARK: Live data

    private func loadLive() async {
        guard let live = L15SettingsSource.data else { return }
        liveCacheBytes = await live.settingsCacheBytes()
        await readAccess(live)
    }

    private func readAccess(_ live: L15SettingsData) async {
        guard live.isSignedIn else {
            withAnimation(CheinMotion.pop) { phase = "signed-out" }
            return
        }
        let access: L15SettingsAccess = await live.settingsAccess()
        let next: String
        switch access {
        case .signedOut: next = "signed-out"
        case .denied: next = "no-permission"
        case .failed: next = "offline"
        case .ready(let isClubLeader): next = isClubLeader ? "club" : "normal"
        }
        withAnimation(CheinMotion.pop) { phase = next }
    }

    private func openClub() {
        guard let live = L15SettingsSource.data else {
            hub.go(CheinLink.to("club-detail"), params: ["id": "c1"])
            return
        }
        hub.pulse(.light)
        Task { @MainActor in
            let route: L15SettingsClubRoute = await live.settingsClubRoute(isClubLeader: phase == "club")
            switch route {
            case .manage(let clubID): hub.go(CheinLink.to("club-detail"), params: ["id": clubID])
            case .create: hub.go(CheinLink.to("club-create"))
            case .apply: hub.go(CheinLink.to("club-apply"))
            case .failed(let message): hub.say(C(message, message), haptic: .warning)
            }
        }
    }

    private func signOut() {
        guard let live = L15SettingsSource.data else {
            leaveSignedOut()
            return
        }
        guard !signingOut else { return }
        signingOut = true
        Task { @MainActor in
            let done: Bool = await live.settingsSignOut()
            signingOut = false
            if done {
                leaveSignedOut()
            } else {
                hub.say(C("退出失败，请稍后重试", "Couldn’t sign out. Try again later"), haptic: .warning)
            }
        }
    }

    private func leaveSignedOut() {
        if let rootTab { rootTab("me", "signed-out", nil) }
        else { hub.go(CheinLink.to("me"), state: "signed-out") }
    }
}

enum L15SettingsFormat {
    static func bytes(_ value: Int64) -> String {
        let kb = Double(max(value, 0)) / 1024
        if kb < 1024 { return String(format: "%.0f KB", kb) }
        return String(format: "%.1f MB", kb / 1024)
    }
}

private struct HowToSheet: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.laneDismiss) private var dismiss

    private var stepToasts: [CheinCopy] {
        [
            C("第 1 步：选一条主题路线", "Step 1: Pick a themed route"),
            C("第 2 步：报名并拿到票", "Step 2: Sign up and get your ticket"),
            C("第 3 步：到点打卡、解谜", "Step 3: Check in and solve puzzles on time"),
            C("第 4 步：点亮城市", "Step 4: Light up the city")
        ]
    }

    private var steps: [(String, CheinCopy, CheinCopy)] {
        [
            ("point.topleft.down", C("选一条主题路线", "Pick a themed route"), C("在模板或附近活动里挑一条感兴趣的城市路线", "Pick a city route you like from templates or nearby events")),
            ("ticket", C("报名并拿到票", "Sign up and get your ticket"), C("票夹里的票就是你的入场凭证", "The tickets in your wallet are your entry pass")),
            ("location.north", C("到点打卡、解谜", "Check in and solve puzzles on time"), C("按线索走到地点，完成任务获得积分", "Follow the clues to each place and complete tasks to earn points")),
            ("medal", C("点亮城市", "Light up the city"), C("收集徽章与邮票，在成长中心查看足迹", "Collect badges and stamps. See your footprints in Growth Center"))
        ]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                LaneSheetTitle(title: C("城瘾玩法", "How CHEIN works"))
                ForEach(steps.indices, id: \.self) { index in
                    let step = steps[index]
                    Button {
                        dismiss()
                        hub.say(stepToasts[index])
                    } label: {
                        HStack(alignment: .top, spacing: AccountMetrics.tight) {
                            Image(systemName: step.0)
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .background(CheinColor.secondaryFill, in: Circle())
                            VStack(alignment: .leading, spacing: AccountMetrics.hair) {
                                Text(hub.text(step.1))
                                    .font(.chein(.body, weight: .semibold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(hub.text(step.2))
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(minHeight: CheinSpace.rowHeight)
                    }
                    .buttonStyle(LanePressStyle())
                }
                CheinButton(hub.text(C("开始探索", "Start exploring"))) {
                    dismiss()
                    hub.go(CheinLink.to("roam"))
                }
                .padding(.horizontal, CheinSpace.side)
            }
            .padding(.top, CheinSpace.side)
        }
    }
}

private struct AIHistorySheet: View {
    @EnvironmentObject private var hub: AccountHub
    @EnvironmentObject private var deck: LaneDeck

    private var rows: [(CheinCopy, CheinCopy, CheinCopy)] {
        [
            (C("外滩夜行 · 线索助手", "Bund Night Walk · Clue helper"), C("12月10日 21:40 · 6 条对话", "Dec 10 21:40 · 6 messages"), C("打开：外滩夜行 · 线索助手", "Open: Bund Night Walk · Clue helper")),
            (C("寻味城市 · 店铺推荐", "Taste the City · Shop picks"), C("12月6日 13:12 · 3 条对话", "Dec 6 13:12 · 3 messages"), C("打开：寻味城市 · 店铺推荐", "Open: Taste the City · Shop picks")),
            (C("发布主题 · 文案润色", "Publish theme · Copy polish"), C("11月29日 18:03 · 9 条对话", "Nov 29 18:03 · 9 messages"), C("打开：发布主题 · 文案润色", "Open: Publish theme · Copy polish"))
        ]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                LaneSheetTitle(title: C("AI 对话记录", "AI chat history"))
                if hub.aiCleared {
                    AccountStatus(systemImage: "sparkles", title: C("还没有 AI 对话记录", "No AI chats yet"))
                } else {
                    AccountGroup {
                        ForEach(rows.indices, id: \.self) { index in
                            AccountRow(title: rows[index].0, subtitle: rows[index].1, systemImage: "sparkles", action: {
                                hub.say(rows[index].2, haptic: .light)
                            })
                        }
                    }
                    AccountFoot(text: C("AI 生成内容仅供参考，记录保留 90 天", "AI-generated content is for reference only; records kept for 90 days"))
                    Button {
                        deck.dialog(
                            C("清空全部 AI 对话记录？", "Clear all AI chats?"),
                            message: C("清空后无法恢复", "This can’t be undone once cleared"),
                            confirm: C("清空", "Clear"),
                            destructive: true
                        ) {
                            withAnimation(CheinMotion.pop) { hub.aiCleared = true }
                            hub.say(C("已清空", "Cleared"))
                        }
                    } label: {
                            Text(hub.text(C("清空全部记录", "Clear all records")))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.destructive)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                            .background(CheinColor.destructive.opacity(AccountMetrics.dim), in: Capsule())
                    }
                    .buttonStyle(LanePressStyle())
                    .padding(.horizontal, CheinSpace.side)
                }
            }
            .padding(.top, CheinSpace.side)
        }
    }
}

private struct GovernanceSheet: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.laneDismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                LaneSheetTitle(title: C("帖文处置与申诉", "Post actions & appeals"))
                AccountGroup {
                    AccountRow(
                        title: C("「昨晚的外滩夜行…」", "“Last night's Bund Night Walk…”"),
                        subtitle: C("12月3日 · 限制展示 · 可申诉至 12月10日", "Dec 3 · limited visibility · appeal by Dec 10"),
                        action: {
                            dismiss()
                            hub.go(CheinLink.to("appeal"))
                        }
                    )
                    AccountRow(
                        title: C("「胶片第二站…」", "“Film, stop two…”"),
                        subtitle: C("11月20日 · 申诉已通过，已恢复展示", "Nov 20 · appeal approved, listing restored"),
                        action: {
                            dismiss()
                            hub.go(CheinLink.to("post-detail"), params: ["id": "p2"])
                        }
                    )
                }
                AccountFoot(text: C("帖文被限制展示或删除后，7 天内可以申诉", "If a post is restricted or removed, you can appeal within 7 days"))
                CheinButton(hub.text(C("查看我的申诉", "View my appeals"))) {
                    dismiss()
                    hub.go(CheinLink.to("appeal"))
                }
                .padding(.horizontal, CheinSpace.side)
            }
            .padding(.top, CheinSpace.side)
        }
    }
}
