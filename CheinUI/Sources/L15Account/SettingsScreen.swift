import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
#if canImport(AppKit)
import AppKit
#endif

struct SettingsScreen: View {
    @Environment(\.cheinRootTab) private var rootTab
    @Environment(\.cheinSetLang) private var setLang
    @Environment(\.cheinFrameOpen) private var frameOpen
    @EnvironmentObject private var hub: AccountHub
    @StateObject private var deck = LaneDeck()
    let state: String
    @State private var phase: String
    @State private var refreshingPermission = false
    /// Live download-cache size; nil keeps the prototype figure.
    @State private var liveCacheBytes: Int64?
    @State private var clubBusy = false
    /// QA-160: 成为商家 vs 切换到商家端, from the live account role (prototype: 成为商家).
    @State private var merchantEntry: L15SettingsMerchantEntry = .become
    @State private var presentedAudit = false
    @State private var choosingLanguage = false
    /// 添加小组件: the short how-to sheet (U3WidgetHowto.swift).
    @State private var widgetHowtoShown = false
    /// 护照 · N 枚印章 · Lv.N on the account row; nil until the live read returns (prototype figures without a source).
    @State private var passport: L15SettingsPassport? = L15SettingsSource.data == nil ? .prototype : nil
    /// st-update D2: 登录的设备 and 客服记录, hidden until the server offers them.
    @State private var entries = L15SettingsEntries()
    /// AI 对话记录: what is known about the account's own records.
    @State private var chatRow = L15SettingsChatRowState()
    /// 登录密码: nil hides the row.
    @State private var loginPassword: L15LoginPasswordStatus?
    /// 触感反馈 on this phone (live; the review host keeps the HTML's sample switch).
    @State private var hapticsOn = CheinHapticSetting.isOn()

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    var body: some View {
        AccountScreen(ground: .settings) {
            AccountNav()
            ScrollViewReader { scroller in
                ScrollView {
                    VStack(spacing: 0) {
                        AccountLargeTitle(title: C("设置", "Settings"))
                        if phase == "offline" {
                            AccountBanner(tone: .plain, text: C("网络未连接，显示的是上次缓存的内容", "No connection. Showing what was saved last time"), glyph: "wifi.slash")
                                .padding(.bottom, CheinRadius.s)
                        }
                        if phase != "signed-out" && phase != "no-permission" {
                            // R5 · Telegram-style account header row: avatar, name, one line → 编辑资料.
                            SettingsMeHeader(passport: passport) { hub.go(CheinLink.to("profile-edit")) }
                                .padding(.bottom, 38)
                        }
                        AccountGroup(rise: 0) {
                            firstRow
                            identity
                            AccountRow(title: C("城瘾玩法", "How to play"), systemImage: "safari", action: howto)
                            AccountRow(title: C("我的收藏", "Saved"), systemImage: "heart.fill", action: { hub.go(CheinLink.to("my-likes")) })
                            AccountRow(title: C("邀请与收益", "Invites & rewards"), systemImage: "gift.fill", action: { hub.go(CheinLink.to("invite")) })
                            AccountRow(title: C("参与人信息", "Participant info"), systemImage: "person.2.fill", action: { hub.go(CheinLink.to("address-list")) })
                        }
                        AccountSectionTitle(title: C("隐私与消息", "Privacy & messages"), top: 28, bottom: 10)
                        AccountGroup(rise: 1) {
                            AccountRow(title: C("隐私与定位", "Privacy & location"), systemImage: "lock.fill", action: { openPrivacySheet(failed: phase == "privacy-error") })
                            // Order decided by the review lead: 隐私与定位, 登录密码, 登录的设备.
                            if let loginPassword, showsAccountEntry {
                                AccountRow(title: LoginPasswordCopy.title, value: loginPassword.isSet ? LoginPasswordCopy.set : LoginPasswordCopy.notSet, systemImage: "key.fill", action: { hub.go(L15LoginPassword.page) })
                                    .accessibilityIdentifier("settings.loginPassword")
                                    .id(L15SettingsHostSheet.passwordRow)
                            }
                            if showsEntry(entries.devices, L15SettingsEntries.devicesPage) {
                                AccountRow(title: C("登录的设备", "Signed-in devices"), value: L15SettingsEntries.countText(entries.devices).map { C($0, $0) }, systemImage: "iphone", action: { hub.go(CheinLink.to(L15SettingsEntries.devicesPage)) })
                                    .accessibilityIdentifier("settings.signedInDevices")
                            }
                            // A person's own records, also from the mini-program: only for an account that has some, whether
                            // or not the app offers AI.
                            if showsChats {
                                AccountRow(title: C("AI 对话记录", "AI chat history"), systemImage: "sparkles", action: {
                                    hub.pulse(.light)
                                    deck.sheet { AIHistorySheet() }
                                })
                            }
                            // Only where the merchants' consents can be read; elsewhere the page could only fail.
                            if L15SettingsSource.data?.settingsHelpAvailable("marketing") ?? true {
                                AccountRow(title: C("营销消息与优惠券", "Marketing & coupons"), systemImage: "ticket.fill", action: { hub.go(CheinLink.to("marketing")) })
                            }
                            AccountRow(title: C("帖文处置与申诉", "Post actions & appeals"), systemImage: "shield.fill", action: {
                                hub.pulse(.light)
                                deck.sheet { GovernanceSheet(mode: phase) }
                            })
                        }
                        AccountSectionTitle(title: C("通知", "Notifications"), top: 28, bottom: 10)
                        AccountGroup(rise: 2) {
                            if L15SettingsSource.data != nil {
                                // Live: only switches with a real setting behind them. 活动提醒, 订单与票券 and 系统公告
                                // have no server preference; 俱乐部与频道消息 would save to api/im/notify-pref, which the
                                // server does not serve. 触感反馈 is a setting of this phone that every kit haptic obeys.
                                // 通知设置 (system permission) stays the last row.
                                AccountToggleRow(title: C("触感反馈", "Haptics"), hint: C("盖印、打卡和到达时轻震一下", "A light tap when you stamp, check in or arrive"), systemImage: "bolt.fill", isOn: $hapticsOn, onText: C("已开启触感反馈", "Haptics on"), offText: C("已关闭触感反馈", "Haptics off"), save: { on in
                                    CheinHapticSetting.set(on)
                                    return CheinHapticSetting.isOn() == on
                                })
                                    .accessibilityIdentifier("settings.haptics")
                                AccountRow(title: C("通知设置", "Notification settings"), systemImage: "bell.fill", action: { hub.go(CheinLink.to("notify-settings")) })
                                    .accessibilityIdentifier("settings.notifySettings")
                            } else {
                                sampleNotificationRows
                            }
                        }
                        AccountFoot(text: C("系统通知权限可在 iPhone 设置中修改", "System permission is managed in iPhone Settings"))
                        AccountSectionTitle(title: C("通用", "General"), top: 28, bottom: 10)
                        AccountGroup(rise: 3) {
                            AccountRow(title: C("语言", "Language"), value: hub.lang == .en ? C("English", "English") : C("简体中文", "简体中文"), systemImage: "globe", action: language)
                                // At the row, so the dialog points at it (QA-378).
                                .cheinActions(
                                    hub.text(C("选择语言", "Choose language")),
                                    isPresented: $choosingLanguage,
                                    actions: languageActions,
                                    cancel: hub.text(C("取消", "Cancel"))
                                )
                            AccountRow(title: C("清除缓存", "Clear cache"), value: cacheValue, systemImage: "trash.fill", action: clearCache)
                        }
                        AccountGroup(rise: 4) {
                            AccountRow(title: C("小组件", "Widgets"), systemImage: "sparkles", action: { hub.go(CheinLink.to("widgets-gallery")) })
                            // The tour (onb-hero … onb-account) has no live district, no stamp sync and no permission step yet:
                            // in Release it would show sample districts and promise a backup that does not exist (page standard 12-22, E).
                            if L15SettingsSource.data == nil {
                                AccountRow(title: C("重新体验新手引导", "Replay the first-run tour"), systemImage: "location.north.fill", action: { hub.go(CheinLink.to("onb-hero")) })
                            }
                        }
                        .padding(.top, CheinSpace.cardGap)
                        AccountSectionTitle(title: C("帮助与反馈", "Help & feedback"), top: 28, bottom: 10)
                        AccountGroup(rise: 5) {
                            AccountRow(title: C("投诉建议", "Feedback"), systemImage: "megaphone.fill", action: { hub.go(CheinLink.to("complaint")) })
                            if showsEntry(entries.support, L15SettingsEntries.supportPage) {
                                AccountRow(title: C("客服记录", "Support requests"), systemImage: "tray.full.fill", action: { hub.go(CheinLink.to(L15SettingsEntries.supportPage)) })
                                    .accessibilityIdentifier("settings.supportRequests")
                            }
                            if L15SettingsSource.data?.settingsHelpAvailable("appeal") ?? true {
                                AccountRow(title: C("我的申诉", "My appeals"), systemImage: "shield.fill", action: { hub.go(CheinLink.to("appeal")) })
                            }
                            // proto member/settings.js g3: 未成年模式 between 我的申诉 and 我的举报.
                            // Hidden while no minor-mode provider is registered: the page (and 监护授权, 确认年龄
                            // behind it) would always end in the unavailable state.
                            if L15SettingsMinorValue.isOffered {
                                AccountRow(title: C("未成年模式", "Minor mode"), value: L15SettingsMinorValue.value(sample: L15SettingsMinorValue.isSample), systemImage: "person.2.fill", action: { hub.go("minor-mode") })
                            }
                            if L15SettingsSource.data?.settingsHelpAvailable("report-list") ?? true {
                                AccountRow(title: C("我的举报", "My reports"), systemImage: "exclamationmark.triangle.fill", action: { hub.go(CheinLink.to("report-list")) })
                            }
                            // Only where the invoice pages open; never for a US player (L15SettingsLive).
                            if L15SettingsSource.data?.settingsHelpAvailable("invoice-list") ?? true {
                                AccountRow(title: C("发票", "Invoices"), systemImage: "doc.text.fill", action: { hub.go(CheinLink.to("invoice-list")) })
                            }
                        }
                        AccountGroup(rise: 6) {
                            AccountRow(title: C("用户服务协议", "Terms of Service"), systemImage: "doc.text.fill", action: { hub.go(CheinLink.to("legal"), params: ["type": "service"]) })
                            AccountRow(title: C("账号注销", "Delete account"), systemImage: "person.crop.circle.badge.xmark", action: { hub.go(CheinLink.to("deregister")) })
                            AccountRow(title: C("关于", "About"), systemImage: "info", action: { hub.go(CheinLink.to("about")) })
                        }
                        // 38 pt before the 协议 / 注销 / 关于 group.
                        .padding(.top, 38)
                        if phase != "signed-out" {
                            // `.group.r5-out`: one destructive row, 48 pt below.
                            AccountGroup(rise: 7) {
                                signOutRow
                            }
                            .padding(.top, CheinSpace.cardGap)
                            .padding(.bottom, 48)
                        } else {
                            Color.clear.frame(height: 40).accessibilityHidden(true)
                        }
                    }
                }
                // CheinHost `password-set` / `password-unset`: once the page is on screen and its rows have risen (the
                // howto wait), the list jumps to 登录密码 without animation. The app never scrolls here by itself.
                .task {
                    guard let wait = L15SettingsHostSheet.passwordRowWait(state: state) else { return }
                    try? await Task.sleep(for: .seconds(wait))
                    guard !Task.isCancelled else { return }
                    var jump = Transaction()
                    jump.disablesAnimations = true
                    withTransaction(jump) {
                        scroller.scrollTo(L15SettingsHostSheet.passwordRow, anchor: .center)
                    }
                }
            }
        }
        .task {
            await loadLive()
        }
        .task(id: phase == "signed-out") {
            await loadChatRow()
        }
        // After a confirmed delete the row goes when the sheet closes, not while it is open.
        .onChange(of: deck.layers.isEmpty) { _, closed in
            guard closed, let live = L15SettingsSource.data else { return }
            withAnimation(CheinMotion.pop) { chatRow.sheetClosed(last: live.settingsChatsLast) }
        }
        // Read again when the page is back on top, so 登录的设备 follows devices signed out there.
        .task(id: "\(phase == "signed-out")|\(hub.stack.last?.pageID ?? "")") {
            guard hub.stack.last.map({ $0.pageID == "settings" }) ?? true else { return }
            let read = await L15SettingsEntriesSource.load()
            guard !Task.isCancelled else { return }
            withAnimation(CheinMotion.pop) { entries = read }
        }
        // Read again when the page is back on top, so the value follows a new password.
        .task(id: "\(phase == "signed-out")|\(hub.stack.last?.pageID == L15LoginPassword.page)") {
            guard hub.stack.last?.pageID != L15LoginPassword.page else { return }
            let read = await L15LoginPassword.status(state: state)
            guard !Task.isCancelled else { return }
            withAnimation(CheinMotion.pop) { loginPassword = read }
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
        .u3WidgetHowtoSheet(isPresented: $widgetHowtoShown)
        .onAppear(perform: presentAuditIfNeeded)
        .onAppear {
            if state == "widget-howto" { widgetHowtoShown = true }
        }
        // CheinHost `howto`: the sheet opens once the page is pushed and its rows have risen, never in the update of
        // the first appearance (a presentation started there, during the push, left the page without rows or sheet).
        .task {
            guard let wait = L15SettingsHostSheet.howtoWait(state: state) else { return }
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled else { return }
            howto()
        }
        .animation(CheinMotion.push, value: phase)
    }

    /// `.r5-out .cell`: the red title in the middle of a 62 pt row.
    private var signOutRow: some View {
        Button(action: askSignOut) {
            Text(hub.text(C("退出登录", "Sign out")))
                .font(.chein(.body, weight: .medium))
                .foregroundStyle(CheinPaper.danger)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, AccountMetrics.tight)
                .padding(.horizontal, 18)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(AccountPressStyle())
        .accessibilityIdentifier("settings.signOut")
    }

    /// The HTML's five notification switches: preview and review host only (they save nowhere).
    @ViewBuilder private var sampleNotificationRows: some View {
        AccountToggleRow(title: C("活动提醒", "Event reminders"), hint: C("开场前 2 小时、集合点变更", "2h before start, meeting point changes"), systemImage: "bell.fill", isOn: $hub.notifyActivity, onText: C("已开启活动提醒", "Event reminders on"), offText: C("已关闭活动提醒", "Event reminders off"))
        AccountToggleRow(title: C("俱乐部与频道消息", "Club & channel messages"), systemImage: "bubble.left.fill", isOn: $hub.notifyClub, onText: C("已开启频道消息通知", "Channel notifications on"), offText: C("已关闭频道消息通知", "Channel notifications off"))
        AccountToggleRow(title: C("订单与票券", "Orders & tickets"), systemImage: "bag.fill", isOn: $hub.notifyOrder, onText: C("已开启订单通知", "Order notifications on"), offText: C("已关闭订单通知", "Order notifications off"))
        AccountToggleRow(title: C("系统公告", "Announcements"), systemImage: "megaphone.fill", isOn: $hub.notifySystem, onText: C("已开启系统公告", "Announcements on"), offText: C("已关闭系统公告", "Announcements off"))
        AccountToggleRow(title: C("触感反馈", "Haptics"), hint: C("盖印、打卡和到达时轻震一下", "A light tap when you stamp, check in or arrive"), systemImage: "bolt.fill", isOn: $hub.notifySound, onText: C("已开启触感反馈", "Haptics on"), offText: C("已关闭触感反馈", "Haptics off"))
    }

    @ViewBuilder private var firstRow: some View {
        if phase == "signed-out" {
            AccountRow(title: C("登录后查看账号信息", "Sign in to see your account"), systemImage: "person.fill", action: openSignIn)
        } else if phase == "no-permission" {
            ZStack(alignment: .trailing) {
                AccountRow(title: C("当前身份不能查看账号信息", "This role cannot view account info"), subtitle: C("点击刷新并确认当前账号权限", "Tap to refresh permissions"), systemImage: "person.fill", action: {
                    guard !refreshingPermission else { return }
                    refreshingPermission = true
                })
                if refreshingPermission {
                    AccountSpinner(color: CheinColor.textSecondary, size: CheinRadius.m + 2)
                        .padding(.trailing, CheinSpace.side + CheinHit.minimum)
                        .allowsHitTesting(false)
                }
            }
        }
    }

    @ViewBuilder private var identity: some View {
        if phase == "club" {
            AccountRow(title: C("俱乐部工作台", "Club workspace"), systemImage: "flag.fill", action: openClub)
        } else if case .merchant(let inApp) = merchantEntry {
            // QA-160 (OWNER-DECISIONS-1219 #3, MP shezhi hides both apply rows for a merchant): the merchant side, light.
            // Without the in-app merchant side the intro says the back-office is in the mini-program (not for the US).
            if inApp || merchantIntroOffered {
                AccountRow(title: C("切换到商家端", "Switch to merchant side"), systemImage: "storefront.fill", action: {
                    guard CheinAgeGate.enter(.merchantSide) else { return } // AgePolicy: no-op for adults
                    hub.go(CheinLink.to(inApp ? "merchant-home" : "merchant-intro"))
                })
                    .accessibilityIdentifier("settings.switchToMerchant")
            }
        } else {
            // club-links-1224: where a club can be neither applied for nor created (US market), no row.
            if clubHostingOffered {
                ZStack(alignment: .trailing) {
                    AccountRow(title: C("成为俱乐部主理人", "Become a club host"), systemImage: "flag.fill", action: openClubApply)
                    if clubBusy {
                        AccountSpinner(color: CheinColor.textSecondary, size: CheinRadius.m + 2)
                            .padding(.trailing, CheinSpace.side + CheinHit.minimum)
                            .allowsHitTesting(false)
                    }
                }
            }
            // QA-160 (OWNER-DECISIONS-1219 #3): 成为商家 opens the intro that links to the mini-program (merchant-intro).
            // A US player has no mini-program: the row is hidden there.
            if merchantIntroOffered {
                AccountRow(title: C("成为商家", "Become a merchant"), systemImage: "storefront.fill", action: { hub.go(CheinLink.to("merchant-intro")) })
                    .accessibilityIdentifier("settings.becomeMerchant")
            }
        }
    }

    /// club-links-1224: 成为俱乐部主理人 leads to applying (`club-apply`) or creating (`club-create`); the live adapter
    /// answers false for both where they are closed (US market). Without a provider: as drawn.
    private var clubHostingOffered: Bool {
        Self.clubHostingOffered(apply: Self.clubPageOpen("club-apply"), create: Self.clubPageOpen("club-create"))
    }

    /// The row leads to applying first, then to creating: it stays while either is open.
    static func clubHostingOffered(apply: Bool, create: Bool) -> Bool { apply || create }

    @MainActor static func clubPageOpen(_ page: String) -> Bool {
        L15SettingsSource.data?.settingsHelpAvailable(page) ?? true
    }

    /// The merchant intro leads to the mini-program; the live adapter answers false for a US player.
    private var merchantIntroOffered: Bool {
        L15SettingsSource.data?.settingsHelpAvailable("merchant-intro") ?? true
    }

    /// Live: the app's club host route (apply, create or the owned club), spinner while it reads.
    /// Without a provider: a fixture stand-in for /api/club/my, then the apply page, or a toast when that read fails.
    private func openClubApply() {
        guard !clubBusy else { return }
        clubBusy = true
        hub.pulse(.light)
        Task { @MainActor in
            if let live = L15SettingsSource.data {
                let route: L15SettingsClubRoute = await live.settingsClubRoute(isClubLeader: false)
                clubBusy = false
                goClub(route)
                return
            }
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

    private func openPrivacySheet(failed: Bool) {
        hub.pulse(.light)
        deck.sheet { PrivacyLocationSheet(failed: failed) }
    }

    private func openGovernance(_ mode: String) {
        hub.pulse(.light)
        deck.sheet { GovernanceSheet(mode: mode) }
    }

    private func askSignOut() {
        let fail: CheinCopy? = phase == "logout-failed"
            ? C("退出没有完成，请重试", "Sign-out didn't finish, please try again")
            : nil
        deck.danger(.logout(failOnce: fail) {
            await self.performSignOut()
        })
    }

    /// Nil when this device is signed out. The done card stays up, then the Me tab takes the signed-out state.
    @MainActor private func performSignOut() async -> CheinCopy? {
        guard let live = L15SettingsSource.data else {
            scheduleLeave()
            return nil
        }
        let done: Bool = await live.settingsSignOut()
        if done {
            scheduleLeave()
            return nil
        }
        return C("退出失败，请重试", "Couldn’t sign out. Try again")
    }

    private func scheduleLeave() {
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.2))
            leaveSignedOut()
        }
    }

    private func howto() {
        hub.pulse(.light)
        deck.sheet(.medium) { HowToSheet() }
    }

    private func language() {
        hub.pulse(.light)
        choosingLanguage = true
    }

    private var languageActions: [CheinPopupAction] {
        [
            CheinPopupAction(hub.text(C("简体中文", "简体中文"))) { choose(.zh) },
            CheinPopupAction(hub.text(C("English", "English"))) { choose(.en) }
        ]
    }

    private func choose(_ lang: CheinLang) {
        withAnimation(CheinMotion.glass) { hub.lang = lang }
        setLang?(lang)
        hub.say(lang == .en ? C("Language set to English", "Language set to English") : C("已切换为简体中文", "已切换为简体中文"))
    }

    private var cacheValue: CheinCopy {
        if let liveCacheBytes {
            let text = L15SettingsFormat.bytes(liveCacheBytes)
            return C(text, text)
        }
        if L15SettingsSource.data != nil { return C("—", "—") }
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

    /// st-update D2: signed in (this page's phase and the live session) and the server offers the feature.
    private func showsEntry(_ offer: L15SettingsEntryOffer, _ page: String) -> Bool {
        L15SettingsEntries.shows(offer, signedIn: showsAccountEntry, pageRegistered: L15SettingsEntriesSource.registered(page))
    }

    /// AI 对话记录 (`L15SettingsChatRowState`), never for a guest. Previews without live data show the sample row.
    private var showsChats: Bool {
        guard L15NotInV1.aiChats, phase != "signed-out" else { return false }
        guard let live = L15SettingsSource.data else { return CheinData.samplesAllowed }
        return live.isSignedIn && chatRow.shows
    }

    private func loadChatRow() async {
        guard L15NotInV1.aiChats, let live = L15SettingsSource.data, live.isSignedIn else {
            chatRow = L15SettingsChatRowState()
            return
        }
        chatRow = L15SettingsChatRowState(answer: nil, last: live.settingsChatsLast)
        let answer: L15SettingsChatAnswer = await live.settingsChatsAnswer()
        guard !Task.isCancelled else { return }
        withAnimation(CheinMotion.pop) { chatRow.answer = answer }
    }

    private var showsAccountEntry: Bool {
        phase != "signed-out" && phase != "no-permission" && (L15SettingsSource.data?.isSignedIn ?? true)
    }

    private func loadLive() async {
        guard let live = L15SettingsSource.data else { return }
        liveCacheBytes = await live.settingsCacheBytes()
        await readAccess(live)
        if live.isSignedIn, let read = await live.settingsPassport() {
            withAnimation(CheinMotion.pop) { passport = read }
        }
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
        merchantEntry = live.settingsMerchantEntry()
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
            goClub(route)
        }
    }

    private func goClub(_ route: L15SettingsClubRoute) {
        if case .failed(let message) = route {
            // Core's own lines are Chinese only.
            hub.say(L15ALive.serverCopy(message, or: C("俱乐部信息加载失败", "Couldn't load your clubs. Try again.")), haptic: .warning)
            return
        }
        guard let target = Self.clubTarget(route, createOpen: Self.clubPageOpen("club-create"),
                                           applyOpen: Self.clubPageOpen("club-apply")) else { return }
        hub.go(CheinLink.to(target.page), params: target.params)
    }

    /// club-links-1224: where creating (or applying) is closed, the route opens 我的俱乐部 instead of a closed page;
    /// 我的俱乐部 itself hides its 创建俱乐部. nil only for `.failed` (a message, no page).
    static func clubTarget(_ route: L15SettingsClubRoute, createOpen: Bool, applyOpen: Bool) -> (page: String, params: [String: String])? {
        switch route {
        case .manage(let clubID): return ("club-detail", ["id": clubID])
        case .create: return createOpen ? ("club-create", [:]) : ("club-mine", [:])
        case .apply: return applyOpen ? ("club-apply", [:]) : ("club-mine", [:])
        case .failed: return nil
        }
    }

    /// QA-195: 登录 is the frame's page. Pushing it into this lane's stack built a second shell inside 设置 (and that shell
    /// replayed the stale cold-launch link); the app shell opens it on its own stack, so a successful sign-in comes back here.
    private func openSignIn() {
        if let frameOpen {
            hub.pulse(.selection)
            frameOpen(CheinLink.to("login"))
        } else {
            hub.go(CheinLink.to("login"))
        }
    }

    private func leaveSignedOut() {
        if let rootTab { rootTab("me", "signed-out", nil) }
        else { hub.go(CheinLink.to("me"), state: "signed-out") }
    }
}

/// CheinHost states of 设置 that open a lane sheet by themselves.
enum L15SettingsHostSheet {
    /// A little after the rows' entrance is over (`AccountRiseTiming.settled`), so the sheet starts on a settled page.
    static let afterEntrance: TimeInterval = 0.2

    /// Seconds to wait before opening 城瘾玩法 for `state`; nil when the state opens nothing. A real tap on the row
    /// opens it at once: the page is on screen and its rows have risen by then.
    static func howtoWait(state: String) -> TimeInterval? {
        state == "howto" ? entranceWait : nil
    }

    /// The scroll id of the 登录密码 row (the same name as its accessibility identifier).
    static let passwordRow = "settings.loginPassword"

    /// Seconds to wait before the sample states `password-set` / `password-unset` scroll to 登录密码; nil for every
    /// other state. The same wait as `howtoWait`, so the jump happens on a settled page.
    static func passwordRowWait(state: String) -> TimeInterval? {
        LoginPasswordSample.settingsStates.contains(state) ? entranceWait : nil
    }

    private static var entranceWait: TimeInterval { AccountRiseTiming.settled + afterEntrance }
}

/// The value of 未成年模式. 设置 holds no minor-mode state of its own: 未成年模式 reads it with its own request
/// (`L15MinorData.minorStatus`), so the live row shows no value rather than a guess. Only the sample shows the HTML's 关闭 / Off.
@MainActor enum L15SettingsMinorValue {
    static let off = C("关闭", "Off")

    /// The row leads somewhere: a live provider, or the sample where the build shows samples.
    static var isOffered: Bool {
        if case .unavailable = L15MinorSource.source("minor-mode") { return false }
        return true
    }

    /// True only without a live minor provider where the build shows samples.
    static var isSample: Bool {
        if case .sample = L15MinorSource.source("minor-mode") { return true }
        return false
    }

    static func value(sample: Bool) -> CheinCopy? {
        sample ? off : nil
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
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.laneDismiss) private var dismiss

    private var steps: [(String, CheinCopy, CheinCopy)] {
        [
            ("point.topleft.down.to.point.bottomright.curvepath", C("选一条路线", "Pick a route"), C("主题或附近活动", "Themes or nearby events")),
            ("ticket", C("报名拿票", "Get a ticket"), C("票夹里出示入场", "Show it from your ticket wallet at entry")),
            ("location.north", C("到点打卡", "Check in"), C("按线索走、解谜得分", "Follow clues, solve puzzles, score")),
            ("medal", C("盖下城市印章", "Collect city stamps"), C("护照里收集每一枚", "Keep each one in your passport"))
        ]
    }

    /// proto member/settings.js sheet `howto`: four 40 pt tiles with a title and one line, then the primary.
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(steps.indices, id: \.self) { index in
                let step = steps[index]
                // A step tile says what to do; it is no button (a tap only closed the sheet and repeated the title).
                // At accessibility sizes the tile stands over the words, as in `AccountRow`.
                AccountRowLayout.line(typeSize, spacing: 12).callAsFunction {
                    CheinPaperLeadIcon(step.0, tint: CheinPaper.ink2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(hub.text(step.1))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinPaper.ink)
                        Text(hub.text(step.2))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinPaper.ink2)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(12)
                .accessibilityElement(children: .combine)
                .padding(.horizontal, 8)
            }
            CheinButton(hub.text(C("开始探索", "Start exploring"))) {
                dismiss()
                hub.go(CheinLink.to("roam"))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.side)
        .cheinSheetBody()
        .cheinSheetBar(hub.text(C("城瘾玩法", "How to play")), close: dismiss)
    }
}

private struct AIHistorySheet: View {
    @EnvironmentObject private var hub: AccountHub
    @EnvironmentObject private var deck: LaneDeck
    @Environment(\.laneDismiss) private var dismiss
    @StateObject private var model = L15SettingsChatModel(source: L15SettingsSource.data?.settingsChats(), samplesAllowed: CheinData.samplesAllowed)

    /// Prototype rows, only drawn in the model's `.sample` phase.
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
                switch model.phase {
                case .loading:
                    VStack(spacing: AccountMetrics.tight) {
                        AccountSpinner()
                        Text(hub.text(C("正在加载…", "Loading…")))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, CheinSpace.side)
                case .failed:
                    AccountBanner(tone: .failure, text: SupportRequestsCopy.loadFailed, actionTitle: C("重试", "Retry")) {
                        Task { await model.load() }
                    }
                case .empty:
                    empty
                case .sample:
                    if hub.aiCleared {
                        empty
                    } else {
                        AccountGroup {
                            ForEach(rows.indices, id: \.self) { index in
                                AccountRow(title: rows[index].0, subtitle: rows[index].1, systemImage: "sparkles", action: {
                                    hub.say(rows[index].2, haptic: .light)
                                })
                            }
                        }
                        foot(days: 90)
                        actions
                    }
                case .list(let records):
                    // Lazy: an account can have thousands of records.
                    LazyVStack(spacing: 0) {
                        ForEach(records) { record in
                            L15SettingsChatRow(record: record)
                        }
                    }
                    .padding(.vertical, 6)
                    .background(CheinPaper.raised, in: RoundedRectangle(cornerRadius: AccountMetrics.groupRadius, style: .continuous))
                    .padding(.horizontal, CheinPaper.side)
                    .privacySensitive()
                    foot(days: model.retentionDays)
                    actions
                }
            }
            .padding(.bottom, CheinSpace.side)
        }
        .cheinSheetBar(hub.text(C("AI 对话记录", "AI chat history")), close: dismiss)
        .task { await model.load() }
    }

    private var empty: some View {
        AccountStatus(systemImage: "sparkles", title: C("还没有 AI 对话记录", "No AI chats yet"))
    }

    /// The number of days is the server's; without one the second half is left out.
    private func foot(days: Int?) -> some View {
        AccountFoot(text: days.map { C("AI 生成内容仅供参考，记录保留 \($0) 天", "AI-generated content is for reference only; records kept for \($0) days") }
            ?? C("AI 生成内容仅供参考", "AI-generated content is for reference only"))
            .padding(.top, -CheinSpace.side)
    }

    @ViewBuilder private var actions: some View {
        Button(action: exportChats) {
            Text(hub.text(C("导出对话记录", "Export chat history")))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(LanePressStyle())
        .padding(.horizontal, CheinSpace.side)
        Button(action: clearChats) {
            Text(hub.text(C("清除对话记录", "Clear chat history")))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.destructive.opacity(AccountMetrics.dim), in: Capsule())
        }
        .buttonStyle(LanePressStyle())
        .padding(.horizontal, CheinSpace.side)
    }

    private func clearChats() {
        deck.danger(.clearChats {
            guard model.phase == .sample else { return await model.clear() }
            withAnimation(CheinMotion.pop) { hub.aiCleared = true }
            return nil
        })
    }

    private func exportChats() {
        guard model.phase == .sample else {
            if model.copy() { hub.say(C("内容已复制", "Copied")) }
            else { hub.say(C("还没有 AI 对话记录", "No AI chats yet"), haptic: .warning) }
            return
        }
        let transcript = rows.map { hub.text($0.0) + "\n" + hub.text($0.1) }.joined(separator: "\n\n")
        #if canImport(UIKit)
        UIPasteboard.general.string = transcript
        #elseif canImport(AppKit)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(transcript, forType: .string)
        #endif
        hub.say(C("内容已复制", "Copied"))
    }
}

private enum GovTone {
    case alert, pending, reversed, expired
}

private struct GovRecord: Identifiable {
    let id: String
    let type: CheinCopy
    var label: CheinCopy
    let meta: CheinCopy
    var note: CheinCopy?
    var reason: CheinCopy?
    var canAppeal: Bool
    var tone: GovTone

    /// A live record (`L15SettingsData.governanceRecords`); server text stays as it is in both languages.
    init(live: L15SettingsGovernanceRecord) {
        id = live.id
        type = C(live.typeZh, live.typeEn)
        label = C(live.labelZh, live.labelEn)
        meta = C(live.metaZh, live.metaEn)
        note = live.noteZh.map { C($0, live.noteEn ?? $0) }
        reason = live.reason.map { C($0, $0) }
        canAppeal = live.canAppeal
        switch live.tone {
        case .alert: tone = .alert
        case .pending: tone = .pending
        case .reversed: tone = .reversed
        case .expired: tone = .expired
        }
    }

    init(id: String, type: CheinCopy, label: CheinCopy, meta: CheinCopy, note: CheinCopy?, reason: CheinCopy?, canAppeal: Bool, tone: GovTone) {
        self.id = id
        self.type = type
        self.label = label
        self.meta = meta
        self.note = note
        self.reason = reason
        self.canAppeal = canAppeal
        self.tone = tone
    }

    static func fixture() -> [GovRecord] {
        [
            GovRecord(
                id: "g1",
                type: C("降低推荐", "Shown less"),
                label: C("处置生效中", "Action in effect"),
                meta: C("帖文处置 · 12月3日 21:40 · 至 12月10日 21:40", "Post action · Dec 3 21:40 · until Dec 10 21:40"),
                note: C("尚未经过申诉复核，不是最终结论", "Not yet reviewed on appeal; not final"),
                reason: nil,
                canAppeal: true,
                tone: .alert
            ),
            GovRecord(
                id: "g2",
                type: C("隐藏待复核", "Hidden pending review"),
                label: C("申诉处理中", "Appeal being processed"),
                meta: C("帖文处置 · 11月28日 19:02", "Post action · Nov 28 19:02"),
                note: C("复核完成前不是最终结论", "Not final until the review is done"),
                reason: nil,
                canAppeal: false,
                tone: .pending
            ),
            GovRecord(
                id: "g3",
                type: C("暂停评论", "Comments paused"),
                label: C("维持处置", "Action upheld"),
                meta: C("账号处置 · 11月20日 10:15 · 至 11月27日 10:15", "Account action · Nov 20 10:15 · until Nov 27 10:15"),
                note: C("申诉复核后维持原处置", "Upheld after appeal review"),
                reason: C("评论中含有针对其他玩家的辱骂内容", "Comments contained abuse aimed at other players"),
                canAppeal: false,
                tone: .alert
            ),
            GovRecord(
                id: "g4",
                type: C("移除内容", "Content removed"),
                label: C("已撤销处置", "Action reversed"),
                meta: C("帖文处置 · 11月12日 08:30", "Post action · Nov 12 08:30"),
                note: C("申诉复核后原处置已撤销", "Reversed after appeal review"),
                reason: nil,
                canAppeal: false,
                tone: .reversed
            ),
            GovRecord(
                id: "g5",
                type: C("内容加标注", "Content labeled"),
                label: C("处置已到期", "Action expired"),
                meta: C("帖文处置 · 10月30日 18:20 · 至 11月6日 18:20", "Post action · Oct 30 18:20 · until Nov 6 18:20"),
                note: nil,
                reason: nil,
                canAppeal: false,
                tone: .expired
            )
        ]
    }
}

private struct GovernanceSheet: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.laneDismiss) private var dismiss
    @State private var mode: String
    /// QA-170: prototype rows only without a live provider in a samples build; live data starts empty and loads.
    @State private var rows: [GovRecord]
    /// One text per record: two open appeals never share what was typed.
    @State private var reasons: [String: String] = [:]
    /// The record whose appeal is on its way.
    @State private var appealing: String?
    /// Records whose form is open (提交申诉 opens it, 取消 closes it).
    @State private var appealOpen: Set<String> = []
    /// Records that were sent without a reason: the line stands under the field.
    @State private var appealMissing: Set<String> = []

    init(mode: String) {
        let live = L15SettingsSource.data != nil
        _mode = State(initialValue: live ? "gov-loading" : (CheinData.samplesAllowed ? mode : "gov-empty"))
        _rows = State(initialValue: !live && CheinData.samplesAllowed ? GovRecord.fixture() : [])
    }

    private var listing: Bool {
        switch mode {
        case "gov-loading", "gov-error", "gov-empty", "gov-signed-out":
            return false
        default:
            return true
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                Text(hub.text(C("复核前的处置不是最终结论", "An action is not final until it has been reviewed")))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                status
                if listing {
                    VStack(spacing: 0) {
                        ForEach(rows) { row in
                            record(row)
                        }
                    }
                    .padding(.vertical, 6)
                    .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.card))
                    .padding(.horizontal, CheinSpace.side)
                    if typeSize.isAccessibilitySize { appealsButton }
                }
            }
            .padding(.bottom, CheinSpace.side)
        }
        // `.tall-dock`: 查看我的申诉 stays at the bottom of the sheet.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if listing && !typeSize.isAccessibilitySize {
                appealsButton
                    .padding(.vertical, AccountMetrics.hair)
                    .background(CheinColor.sheet)
            }
        }
        // The appeal reason field: a scroll closes the keyboard.
        .scrollDismissesKeyboard(.interactively)
        .cheinSheetBar(hub.text(C("帖文处置与申诉", "Post actions & appeals")), close: dismiss)
        .task { await loadLive() }
    }

    @ViewBuilder private var appealsButton: some View {
        if L15SettingsSource.data?.settingsHelpAvailable("appeal") ?? true {
            CheinButton(hub.text(C("查看我的申诉", "View my appeals"))) {
                dismiss()
                hub.go(CheinLink.to("appeal"))
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    /// Live read of my dispositions; the list, the empty state, sign-in or an honest error, never sample rows.
    @MainActor private func loadLive() async {
        guard let live = L15SettingsSource.data else { return }
        let read: L15SettingsGovernanceRead = await live.governanceRecords()
        withAnimation(CheinMotion.pop) {
            switch read {
            case .signedOut:
                rows = []
                mode = "gov-signed-out"
            case .failed(let message):
                if rows.isEmpty { mode = "gov-error" } else { hub.say(L15ALive.serverCopy(message, or: C("处置记录暂未取回", "Couldn't load moderation records")), haptic: .warning) }
            case .loaded(let records):
                rows = records.map(GovRecord.init(live:))
                mode = rows.isEmpty ? "gov-empty" : "list"
            }
        }
    }

    @ViewBuilder private var status: some View {
        switch mode {
        case "gov-loading":
            VStack(spacing: AccountMetrics.tight) {
                AccountSpinner()
                Text(hub.text(C("正在加载…", "Loading…")))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, CheinSpace.side)
        case "gov-error":
            AccountBanner(
                tone: .failure,
                text: C("处置记录暂未取回", "Couldn't load moderation records"),
                detail: C("网络异常，请重试", "Network error. Please try again"),
                actionTitle: C("重试", "Retry"),
                glyph: "wifi.slash"
            ) {
                if L15SettingsSource.data != nil {
                    mode = "gov-loading"
                    Task { await loadLive() }
                } else {
                    withAnimation(CheinMotion.pop) { mode = "list" }
                }
            }
        case "gov-empty":
            Text(hub.text(C("暂无处置记录。", "No moderation records")))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, CheinSpace.side)
        case "gov-signed-out":
            Button {
                dismiss()
                hub.go(CheinLink.to("login"))
            } label: {
                Text(hub.text(C("登录后查看处置记录", "Sign in to see moderation records")))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            }
            .buttonStyle(LanePressStyle())
            .padding(.horizontal, CheinSpace.side)
        default:
            EmptyView()
        }
    }

    private func record(_ row: GovRecord) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            // At accessibility sizes the status stands under the type, and 取消 over 提交 (`appealForm`).
            AccountRowLayout.line(typeSize, spacing: AccountMetrics.tight, alignment: .firstTextBaseline).callAsFunction {
                Text(hub.text(row.type))
                    .font(.chein(.subhead, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(hub.text(row.label))
                    .font(.chein(.caption, weight: .medium))
                    .foregroundStyle(toneColor(row.tone))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, PrivacyMetrics.chipSide)
                    .padding(.vertical, 4)
                    .frame(minHeight: PrivacyMetrics.chipHeight)
                    .background(toneColor(row.tone).opacity(0.14), in: Capsule())
            }
            .padding(.bottom, 2)
            .accessibilityElement(children: .combine)
            Text(hub.text(row.meta))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
            if let note = row.note {
                Text(hub.text(note))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let reason = row.reason {
                Text(hub.text(C("复核说明：\(reason.zh)", "Review note: \(reason.en)")))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if row.canAppeal {
                if appealOpen.contains(row.id) {
                    appealForm(row.id)
                } else {
                    appealStart(row)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, AccountMetrics.tight)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// `.g5-gov-form` closed: one small 提交申诉, which opens the form in the row.
    private func appealStart(_ row: GovRecord) -> some View {
        Button {
            hub.pulse(.light)
            withAnimation(CheinMotion.pop) { _ = appealOpen.insert(row.id) }
        } label: {
            Text(hub.text(C("提交申诉", "Submit appeal")))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, PrivacyMetrics.smallSide)
                .frame(minHeight: PrivacyMetrics.smallButton)
                .background(CheinColor.secondaryFill, in: Capsule())
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(LanePressStyle())
        .accessibilityLabel(Text(hub.text(C("提交申诉，\(row.type.zh)", "Submit appeal, \(row.type.en)"))))
        .padding(.top, 4)
    }

    private func closeForm(_ id: String) {
        reasons[id] = nil
        appealMissing.remove(id)
        withAnimation(CheinMotion.pop) { _ = appealOpen.remove(id) }
    }

    private func appealForm(_ id: String) -> some View {
        let reason = Binding(get: { reasons[id] ?? "" }, set: { next in
            reasons[id] = String(next.prefix(500))
            appealMissing.remove(id)
        })
        let count = reasons[id]?.count ?? 0
        return VStack(alignment: .leading, spacing: AccountMetrics.tight) {
            TextField(hub.text(C("写下申诉理由（仅文字）", "Write your reason (text only)")), text: reason, axis: .vertical)
                .lineLimit(3...6)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(CheinRadius.s + 2)
                .background(CheinColor.textPrimary.opacity(0.07), in: CheinRadius.continuous(CheinRadius.s))
                .disabled(appealing == id)
            // `.member-hint.err` and `.member-count` under the field.
            VStack(alignment: .leading, spacing: 6) {
                if appealMissing.contains(id) {
                    Text(hub.text(C("请写下申诉理由", "Please write your reason for the appeal")))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.destructive)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(verbatim: "\(count)/500")
                    .font(.chein(.caption))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .accessibilityLabel(Text(hub.text(C("已写 \(count) 字，最多 500 字", "\(count) of 500 characters"))))
            }
            AccountRowLayout.line(typeSize, spacing: AccountMetrics.tight).callAsFunction {
                Button {
                    closeForm(id)
                } label: {
                    Text(hub.text(C("取消", "Cancel")))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(LanePressStyle())
                Button {
                    submitAppeal(id)
                } label: {
                    Text(hub.text(appealing == id ? C("提交中…", "Submitting…") : C("提交", "Submit")))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(LanePressStyle())
                .disabled(appealing != nil)
            }
        }
        .padding(.top, AccountMetrics.hair)
    }

    private func submitAppeal(_ id: String) {
        let trimmed = (reasons[id] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            withAnimation(CheinMotion.pop) { _ = appealMissing.insert(id) }
            hub.pulse(.warning)
            return
        }
        guard appealing == nil else { return }
        appealing = id
        if let live = L15SettingsSource.data {
            Task { @MainActor in
                let result: L15SettingsAppealResult = await live.governanceAppeal(recordID: id, reason: trimmed)
                appealing = nil
                switch result {
                case .submitted:
                    closeForm(id)
                    hub.say(C("申诉已提交", "Appeal submitted"))
                    await loadLive()
                case .unconfirmed(let message):
                    closeForm(id)
                    hub.say(L15ALive.serverCopy(message, or: C("提交结果暂未确认，请稍后刷新确认", "Submission not confirmed yet. Refresh later to check.")), haptic: .warning)
                    await loadLive()
                case .failed(let message):
                    hub.say(L15ALive.serverCopy(message, or: C("申诉没有提交成功，请重试", "The appeal wasn't submitted. Try again.")), haptic: .warning)
                }
            }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(AccountMetrics.busy))
            guard appealing == id else { return }
            appealing = nil
            guard let index = rows.firstIndex(where: { $0.id == id }) else { return }
            rows[index].label = C("申诉处理中", "Appeal being processed")
            rows[index].note = C("复核完成前不是最终结论", "Not final until the review is done")
            rows[index].canAppeal = false
            rows[index].tone = .pending
            closeForm(id)
            hub.say(C("申诉已提交", "Appeal submitted"))
        }
    }

    private func toneColor(_ tone: GovTone) -> Color {
        switch tone {
        case .alert: return CheinColor.destructive
        case .pending: return CheinColor.warning
        case .reversed: return CheinColor.success
        case .expired: return CheinColor.textTertiary
        }
    }
}

private struct PrivacyLocationSheet: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.laneDismiss) private var dismiss
    @State private var presenceError: Bool
    @State private var roamError: Bool
    @State private var busy: String?
    /// Live: the server answered the read of 附近的人位置分享. Without an answer 关闭 could only fail, so it is not offered.
    @State private var nearbyOffered = L15NotInV1.nearbySharing && L15SettingsSource.data == nil

    init(failed: Bool) {
        _presenceError = State(initialValue: failed)
        _roamError = State(initialValue: failed)
    }

    var body: some View {
        ScrollView {
            // `.pad.gap12`.
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                Text(hub.text(C("位置用于首页城市、附近内容、到点打卡、现场玩法和漫游记录；只有你开启共享，其他玩家才能看到", "Location is used for your home city, nearby results, check-ins, on-site play and roam records. Other players see it only if you turn on sharing.")))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                Button {
                    dismiss()
                    hub.go(CheinLink.to("legal"), params: ["type": "privacy"])
                } label: {
                    Text(hub.text(C("查看《用户隐私保护指引》", "View “Privacy Guidelines”")))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.accent)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(LanePressStyle())
                .padding(.horizontal, CheinSpace.side)
                Text(hub.text(C("更多隐私设置", "More privacy settings")))
                    .font(.chein(.footnote, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.horizontal, CheinSpace.side)
                sheetButton(C("城市定位与更多隐私设置", "City location & more privacy settings"), id: "more") {
                    dismiss()
                    hub.go(CheinLink.to("privacy"))
                }
                if managesAccount {
                    if nearbyOffered {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(hub.text(C("附近的人位置分享", "Location sharing with people nearby")))
                                .font(.chein(.footnote, weight: .bold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityAddTraits(.isHeader)
                            Text(hub.text(C("关闭后他人看不到你的位置", "When off, others can't see your location")))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textTertiary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        sheetButton(C("关闭附近的人位置分享", "Turn off location sharing with people nearby"), id: "presence") {
                            closePresence()
                        }
                        if presenceError {
                            hint(C("附近的人位置分享未能关闭，请重试", "Couldn't turn off location sharing with people nearby. Try again"), color: CheinColor.destructive)
                        }
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(hub.text(C("漫游定位", "Roam location")))
                            .font(.chein(.footnote, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        Text(hub.text(C("撤回后停止记录轨迹", "Withdrawing stops recording your track")))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    sheetButton(
                        roamError ? C("重试撤回漫游定位同意", "Retry withdrawing roam location consent") : C("撤回漫游定位同意", "Withdraw roam location consent"),
                        id: "roam"
                    ) {
                        withdrawRoam()
                    }
                    if roamError {
                        hint(C("系统停止定位及撤回记录尚未确认，请重试", "Couldn't confirm that location has stopped and your withdrawal was recorded. Try again"), color: CheinColor.textTertiary)
                    }
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .cheinSheetBar(hub.text(C("隐私与定位", "Privacy & location")), close: dismiss)
        .task {
            guard let data = L15SettingsSource.data, data.isSignedIn else { return }
            let settings: L15SettingsPrivacy = await data.privacySettings()
            guard !Task.isCancelled else { return }
            withAnimation(CheinMotion.pop) { nearbyOffered = L15NotInV1.nearbySharing && settings.nearby != nil }
        }
    }

    /// Both switches belong to the account on the server. A guest has none, so 关闭 and 撤回 could only fail.
    private var managesAccount: Bool { L15SettingsSource.data?.isSignedIn ?? true }

    /// `.member-hint`: the line under the button that failed; the button itself sends the change again.
    private func hint(_ copy: CheinCopy, color: Color) -> some View {
        Text(hub.text(copy))
            .font(.chein(.caption))
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side + 4)
    }

    private func sheetButton(_ title: CheinCopy, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: AccountMetrics.tight) {
                Text(hub.text(title))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if busy == id {
                    AccountSpinner(color: CheinColor.textPrimary, size: CheinRadius.m + 2)
                }
            }
            // Room at the ends of the capsule for a title of several lines.
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(LanePressStyle())
        .disabled(busy != nil)
        .padding(.horizontal, CheinSpace.side)
    }

    /// Live: `privacyDisableNearby()` on the server; 已关闭 only when it confirmed, else the line under the button says it failed and
    /// nothing changes. Previews and the review host keep the timed sample.
    private func closePresence() {
        run("presence", write: { data in await data.privacyDisableNearby() }) { done in
            presenceError = !done
            if done {
                hub.say(C("已关闭附近的人位置分享", "Location sharing with people nearby off"))
            }
        }
    }

    /// Live: `privacyWithdrawRoam()`, as the privacy page does; 已撤回 only when the server confirmed and tracking stopped.
    private func withdrawRoam() {
        run("roam", write: { data in await data.privacyWithdrawRoam() }) { done in
            roamError = !done
            if done {
                hub.say(C("已撤回漫游定位同意", "Roam location consent withdrawn"))
            }
        }
    }

    /// Busy while the write runs; `done` gets true only when the server confirmed. Without live data (previews,
    /// review host) the sample timer stands in and always succeeds.
    private func run(
        _ id: String,
        write: @escaping @MainActor (L15SettingsData) async -> Bool,
        _ done: @escaping (Bool) -> Void
    ) {
        guard busy == nil else { return }
        busy = id
        hub.pulse(.light)
        let live: L15SettingsData? = L15SettingsSource.data
        Task { @MainActor in
            let confirmed: Bool
            if let live {
                confirmed = await write(live)
            } else {
                try? await Task.sleep(for: .seconds(0.8))
                confirmed = true
            }
            guard busy == id else { return }
            busy = nil
            if !confirmed { hub.pulse(.warning) }
            done(confirmed)
        }
    }
}


/// `.group.r5-me`: the account header row — 56 pt avatar, the nickname in 17 pt medium 16 pt beside it, the passport line
/// (护照 · N 枚印章 · Lv.N, 15 pt), chevron; 92 pt tall, as the approved page renders it.
struct SettingsMeHeader: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cheinMe) private var me
    let passport: L15SettingsPassport?
    let action: () -> Void

    var body: some View {
        AccountGroup(rise: 0, inset: 0) {
            Button(action: action) {
                HStack(spacing: CheinSpace.side) {
                    // At accessibility sizes the picture stands over the name; beside it Passport had half a word per line.
                    AccountRowLayout.line(typeSize, spacing: CheinSpace.side).callAsFunction {
                        avatar
                            .frame(width: 56, height: 56)
                            .clipShape(Circle())
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(verbatim: nickname)
                                .font(.chein(.body, weight: .medium))
                                .foregroundStyle(CheinPaper.ink)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            if let line = passportLine {
                                Text(verbatim: line)
                                    .font(.chein(.subhead))
                                    .foregroundStyle(CheinPaper.ink2)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .contentTransition(.numericText())
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink3)
                        .accessibilityHidden(true)
                }
                .padding(.vertical, 16)
                .padding(.horizontal, 18)
                .frame(minHeight: 92)
                .contentShape(Rectangle())
            }
            .buttonStyle(AccountPressStyle())
            .accessibilityElement(children: .combine)
            .accessibilityHint(Text(hub.text(C("编辑资料与头像", "Edit profile and photo"))))
            .accessibilityIdentifier("settings.profile")
        }
    }

    private var nickname: String {
        if let name = me?.nickname, !name.isEmpty { return name }
        if let name = passport?.nickname, !name.isEmpty { return name }
        return hub.text(C("城瘾玩家", "Chein player"))
    }

    /// 护照 · 9 枚印章 · Lv.4 — unknown parts are left out; nothing known, no line.
    private var passportLine: String? {
        guard let passport, passport.stamps != nil || passport.level != nil else { return nil }
        var parts: [String] = [hub.text(C("护照", "Passport"))]
        if let stamps = passport.stamps {
            parts.append(hub.lang == .en ? "\(stamps) stamp\(stamps == 1 ? "" : "s")" : "\(stamps) 枚印章")
        }
        if let level = passport.level { parts.append("Lv.\(level)") }
        return parts.joined(separator: " · ")
    }

    @ViewBuilder private var avatar: some View {
        #if canImport(UIKit)
        if let data = me?.avatarData, let image = UIImage(data: data) {
            Image(uiImage: image).resizable().scaledToFill()
        } else {
            remoteOrPlaceholder
        }
        #else
        remoteOrPlaceholder
        #endif
    }

    @ViewBuilder private var remoteOrPlaceholder: some View {
        if let url = passport?.avatarURL, !url.isEmpty {
            L15ARemotePicture(path: url, symbol: "person.fill")
        } else if L15SettingsSource.data == nil {
            // CheinHost / previews: the prototype's account picture (proto 00-base store.profile).
            CheinPicture(AccountProfile.sample.avatar)
        } else {
            placeholder
        }
    }

    private var placeholder: some View {
        Image(systemName: "person.fill")
            .font(.chein(.title2))
            .foregroundStyle(CheinPaper.ink2)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(CheinPaper.raised)
    }
}

extension L15SettingsPassport {
    /// The prototype's account row (CheinHost catalogue without a live source only; the live app reads the account).
    static let prototype = L15SettingsPassport(stamps: 9, level: 4, avatarURL: nil)
}
