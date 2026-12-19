import SwiftUI
import CheinDesign
import CheinRoute
import TipKit

struct SettingsNotifyTip: Tip {
    var title: Text {
        Text(Self.zh ? "通知" : "Notifications")
    }
    var message: Text? {
        Text(Self.zh ? "系统权限在 iPhone 设置中修改。" : "System permission lives in iPhone Settings.")
    }

    private static var zh: Bool {
        (UserDefaults.standard.string(forKey: "preferences.language") ?? "zh-Hans").hasPrefix("zh")
    }
}

/// 我的 → 设置. System Form, large title, toggles, and standard sheet actions.
struct NativeSettingsScreen: View {
    let state: String
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.cheinSetLang) private var setLang
    @Environment(\.cheinRootTab) private var rootTab
    @Environment(\.cheinLang) private var lang
    @StateObject private var deck = LaneDeck()
    @State private var phase: String
    @State private var refreshingPermission = false
    @State private var liveCacheBytes: Int64?
    @State private var clubBusy = false
    @State private var presentedAudit = false
    @State private var toggleTick = 0
    @State private var showsLanguage = false
    @State private var showsHowTo = false
    @State private var showsSignOut = false
    @State private var languageAtOpen: CheinLang = .zh

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    var body: some View {
        Form {
            accountSection
            privacySection
            notifySection
            generalSection
            helpSection
            if phase != "signed-out" {
                Section {
                    Button(role: .destructive) { showsSignOut = true } label: {
                        Text(hub.text(C("退出账号", "Sign out")))
                            .frame(maxWidth: .infinity)
                    }
                    .accessibilityIdentifier("settings.signOut")
                }
            }
        }
        .navigationTitle(hub.text(C("设置", "Settings")))
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar(.visible, for: .navigationBar)
        .sensoryFeedback(.selection, trigger: toggleTick)
        .task { await loadLive() }
        .task { try? Tips.configure() }
        .onAppear(perform: presentAuditIfNeeded)
        .confirmationDialog(hub.text(C("退出账号", "Sign out")), isPresented: $showsSignOut, titleVisibility: .visible) {
            Button(hub.text(C("退出账号", "Sign out")), role: .destructive) {
                Task { await performSignOut() }
            }
            Button(hub.text(C("取消", "Cancel")), role: .cancel) {}
        }
        .sheet(isPresented: $showsLanguage) {
            NavigationStack {
                Form {
                    Picker(hub.text(C("语言", "Language")), selection: languageBinding) {
                        Text("简体中文").tag(CheinLang.zh)
                        Text("English").tag(CheinLang.en)
                    }
                    .pickerStyle(.inline)
                }
                .navigationTitle(hub.text(C("语言", "Language")))
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(hub.text(C("取消", "Cancel")), role: .cancel) {
                            languageBinding.wrappedValue = languageAtOpen
                            showsLanguage = false
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(hub.text(C("完成", "Done"))) { showsLanguage = false }
                    }
                }
            }
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showsHowTo) {
            NavigationStack {
                List {
                    Label(hub.text(C("选一条主题路线", "Pick a themed route")), systemImage: "map")
                    Label(hub.text(C("报名并拿到票", "Sign up and get your ticket")), systemImage: "ticket")
                    Label(hub.text(C("到点打卡、解谜", "Check in and solve puzzles")), systemImage: "location")
                    Label(hub.text(C("点亮城市", "Light up the city")), systemImage: "medal")
                }
                .navigationTitle(hub.text(C("城瘾玩法", "How to play")))
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        settingsCloseButton { showsHowTo = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(hub.text(C("开始探索", "Start exploring"))) {
                            showsHowTo = false
                            hub.go(CheinLink.to("roam"))
                        }
                    }
                }
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .modifier(LaneChrome())
        .environmentObject(deck)
    }

    @ViewBuilder
    private var accountSection: some View {
        Section {
            if phase == "signed-out" {
                Button(hub.text(C("登录", "Sign in"))) { hub.go(CheinLink.to("login")) }
            } else if phase == "no-permission" {
                Button {
                    guard !refreshingPermission else { return }
                    refreshingPermission = true
                    Task { await refreshPermission() }
                } label: {
                    HStack {
                        Text(hub.text(C("账号信息", "Account")))
                        Spacer()
                        if refreshingPermission { ProgressView() }
                    }
                }
            } else if phase == "offline" {
                Label(hub.text(C("网络未连接", "No connection")), systemImage: "wifi.slash")
                    .foregroundStyle(.secondary)
                Button(hub.text(C("个人资料", "Profile"))) { hub.go(CheinLink.to("profile-edit")) }
            } else {
                Button(hub.text(C("个人资料", "Profile"))) { hub.go(CheinLink.to("profile-edit")) }
            }
            if phase == "club" {
                Button(hub.text(C("俱乐部工作台", "Club workspace"))) { openClub() }
            } else {
                Button(hub.text(C("成为俱乐部主理人", "Become a club host"))) { openClubApply() }
                    .disabled(clubBusy)
            }
            Button(hub.text(C("城瘾玩法", "How to play"))) { showsHowTo = true }
            Button(hub.text(C("我的收藏", "Saved"))) { hub.go(CheinLink.to("my-likes")) }
            Button(hub.text(C("邀请与收益", "Invites & rewards"))) { hub.go(CheinLink.to("invite")) }
            Button(hub.text(C("参与人信息", "Participants"))) { hub.go(CheinLink.to("address-list")) }
        }
    }

    private var privacySection: some View {
        Section(hub.text(C("隐私与消息", "Privacy & messages"))) {
            Button(hub.text(C("隐私与定位", "Privacy & location"))) { openPrivacySheet(failed: phase == "privacy-error") }
            if L15SettingsSource.data == nil {
                Button(hub.text(C("AI 对话记录", "AI chat history"))) { deck.sheet { AIHistorySheet() } }
            }
            Button(hub.text(C("营销消息与优惠券", "Marketing & coupons"))) { hub.go(CheinLink.to("marketing")) }
            Button(hub.text(C("帖文处置与申诉", "Post moderation"))) { openGovernance(phase.hasPrefix("gov-") ? phase : "normal") }
        }
    }

    private var notifySection: some View {
        Section {
            TipView(SettingsNotifyTip())
            Toggle(hub.text(C("活动提醒", "Event reminders")), isOn: notifyBinding(\.notifyActivity))
            Toggle(hub.text(C("俱乐部与频道消息", "Club & channel messages")), isOn: notifyBinding(\.notifyClub))
            Toggle(hub.text(C("订单与票券", "Orders & tickets")), isOn: notifyBinding(\.notifyOrder))
            Toggle(hub.text(C("系统公告", "Announcements")), isOn: notifyBinding(\.notifySystem))
            Toggle(hub.text(C("触感反馈", "Haptics")), isOn: notifyBinding(\.notifySound))
        } header: {
            Text(hub.text(C("通知", "Notifications")))
        }
    }

    private var generalSection: some View {
        Section(hub.text(C("通用", "General"))) {
            Button {
                languageAtOpen = hub.lang
                showsLanguage = true
            } label: {
                LabeledContent(hub.text(C("语言", "Language")), value: hub.lang == .en ? "English" : "简体中文")
            }
            Button {
                clearCache()
            } label: {
                LabeledContent(hub.text(C("清除缓存", "Clear cache")), value: cacheText)
            }
            Button(hub.text(C("小组件", "Widgets"))) { hub.go(CheinLink.to("widgets-gallery")) }
            Button(hub.text(C("重新体验新手引导", "Replay the first-run tour"))) { hub.go(CheinLink.to("onb-hero")) }
        }
    }

    private var helpSection: some View {
        Section(hub.text(C("帮助与反馈", "Help & feedback"))) {
            Button(hub.text(C("投诉建议", "Feedback"))) { hub.go(CheinLink.to("complaint")) }
            Button(hub.text(C("我的申诉", "My appeals"))) { hub.go(CheinLink.to("appeal")) }
            Button(hub.text(C("我的举报", "My reports"))) { hub.go(CheinLink.to("report-list")) }
            Button(hub.text(C("发票", "Invoices"))) { hub.go(CheinLink.to("invoice-list")) }
            Button(hub.text(C("用户服务协议", "Terms of Service"))) { hub.go(CheinLink.to("legal"), params: ["type": "service"]) }
            Button(hub.text(C("账号注销", "Delete account"))) { hub.go(CheinLink.to("deregister")) }
            Button(hub.text(C("关于", "About"))) { hub.go(CheinLink.to("about")) }
        }
    }

    private var languageBinding: Binding<CheinLang> {
        Binding(
            get: { hub.lang },
            set: { next in
                hub.lang = next
                setLang?(next)
                toggleTick += 1
            }
        )
    }

    private func notifyBinding(_ keyPath: ReferenceWritableKeyPath<AccountHub, Bool>) -> Binding<Bool> {
        Binding(
            get: { hub[keyPath: keyPath] },
            set: { hub[keyPath: keyPath] = $0; toggleTick += 1 }
        )
    }

    private var cacheText: String {
        if let liveCacheBytes { return L15SettingsFormat.bytes(liveCacheBytes) }
        if L15SettingsSource.data != nil { return "—" }
        return hub.cacheCleared ? "0 KB" : "23.4 MB"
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
                    let after = await live.settingsCacheBytes()
                    liveCacheBytes = after
                    let freed = L15SettingsFormat.bytes(max(before - after, 0))
                    hub.say(C("已清除 \(freed)", "Cleared \(freed)"))
                }
                return
            }
            hub.cacheCleared = true
            hub.say(C("已清除 23.4 MB", "Cleared 23.4 MB"))
        }
    }

    private func openPrivacySheet(failed: Bool) {
        hub.pulse(.light)
        deck.sheet { PrivacyLocationSheet(failed: failed) }
    }

    private func openGovernance(_ mode: String) {
        hub.pulse(.light)
        deck.sheet { GovernanceSheet(mode: mode) }
    }

    private func openClub() {
        guard let live = L15SettingsSource.data else {
            hub.go(CheinLink.to("club-detail"), params: ["id": "c1"])
            return
        }
        Task { @MainActor in
            let route = await live.settingsClubRoute(isClubLeader: phase == "club")
            switch route {
            case .manage(let clubID): hub.go(CheinLink.to("club-detail"), params: ["id": clubID])
            case .create: hub.go(CheinLink.to("club-create"))
            case .apply: hub.go(CheinLink.to("club-apply"))
            case .failed(let message): hub.say(C(message, message), haptic: .warning)
            }
        }
    }

    private func openClubApply() {
        guard !clubBusy else { return }
        clubBusy = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(AccountMetrics.busy))
            clubBusy = false
            if phase == "club-load-error" {
                hub.say(C("俱乐部信息加载失败", "Couldn't load club info"), haptic: .warning)
                return
            }
            hub.go(CheinLink.to("club-apply"))
        }
    }

    private func presentAuditIfNeeded() {
        guard !presentedAudit else { return }
        if phase == "privacy-error" {
            presentedAudit = true
            openPrivacySheet(failed: true)
        } else if phase.hasPrefix("gov-") {
            presentedAudit = true
            openGovernance(phase)
        }
    }

    private func loadLive() async {
        guard let live = L15SettingsSource.data else { return }
        liveCacheBytes = await live.settingsCacheBytes()
        await readAccess(live)
    }

    private func refreshPermission() async {
        if let live = L15SettingsSource.data {
            await readAccess(live)
        }
        refreshingPermission = false
    }

    private func readAccess(_ live: L15SettingsData) async {
        guard live.isSignedIn else {
            phase = "signed-out"
            return
        }
        let access = await live.settingsAccess()
        switch access {
        case .signedOut: phase = "signed-out"
        case .denied: phase = "no-permission"
        case .failed: phase = "offline"
        case .ready(let isClubLeader): phase = isClubLeader ? "club" : "normal"
        }
    }

    @MainActor
    private func performSignOut() async {
        guard let live = L15SettingsSource.data else {
            leaveSignedOut()
            return
        }
        let done = await live.settingsSignOut()
        if done { leaveSignedOut() }
        else { hub.say(C("退出失败，请稍后重试", "Couldn’t sign out. Try again later"), haptic: .warning) }
    }

    private func leaveSignedOut() {
        if let rootTab { rootTab("me", "signed-out", nil) }
        else { hub.go(CheinLink.to("me"), state: "signed-out") }
    }
}

@ViewBuilder
func settingsCloseButton(_ action: @escaping () -> Void) -> some View {
    if #available(iOS 26.0, *) {
        Button(role: .close, action: action)
    } else {
        Button(action: action) {
            Text("Close")
        }
        .accessibilityLabel(Text("Close"))
    }
}
