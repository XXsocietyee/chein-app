import CheinRoute
import CheinAssets
import CheinDesign
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
#if canImport(AppKit)
import AppKit
#endif

/// The two-line cell used by privacy and participant forms in v36.
struct AccountDetailCell: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.dynamicTypeSize) private var typeSize
    let title: CheinCopy
    let subtitle: CheinCopy
    let systemImage: String
    /// `ui.cell({ tint })`: a 40 pt rounded tile in that colour; nil keeps the neutral well, same shape.
    var tint: Color? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: CheinSpace.side) {
                // QA-387: stacked at accessibility sizes; the chevron stays at the trailing edge, as in `AccountRow`.
                AccountRowLayout.line(typeSize, spacing: CheinSpace.side).callAsFunction {
                    if let tint {
                        Image(systemName: systemImage)
                            .font(.chein(.body, weight: .semibold))
                            .cheinBarText()
                            .foregroundStyle(Color.white)
                            .frame(width: AccountMetrics.tile, height: AccountMetrics.tile)
                            .background(tint, in: RoundedRectangle(cornerRadius: AccountMetrics.tileRadius, style: .continuous))
                            .accessibilityHidden(true)
                    } else {
                        // Same rounded tile and the same grey as every other row of the list (pictures 27: `leadWell`).
                        Image(systemName: systemImage)
                            .font(.chein(.body, weight: .semibold))
                            .cheinBarText()
                            .frame(width: AccountMetrics.tile, height: AccountMetrics.tile)
                            .background(CheinPaper.leadWell, in: RoundedRectangle(cornerRadius: AccountMetrics.tileRadius, style: .continuous))
                            .accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        // `.r5a .cell b`: 17 pt medium over 15 pt.
                        AccountRowTitle(text: hub.text(title))
                            .font(.chein(.body, weight: .medium))
                        Text(hub.text(subtitle))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textPrimary.opacity(0.72))
                            .lineSpacing(2)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                Image(systemName: "chevron.right")
                    .font(.chein(.caption))
                    .cheinBarText()
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(width: CheinSpace.side - 2)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .multilineTextAlignment(.leading)
            .padding(.horizontal, CheinSpace.side + 2)
            .padding(.vertical, AccountMetrics.tight)
            .contentShape(Rectangle())
        }
        .buttonStyle(AccountPressStyle())
    }
}

/// 隐私保护 as the approved page renders it (402 pt wide).
enum PrivacyMetrics {
    /// A row with two lines is 70 pt high; the kit's switch row with two lines is 66.
    static let twoLine: CGFloat = 2
    /// The rows drawn here stand on 62 pt.
    static let rowPad: CGFloat = 4
    /// `.member-media .btn.small`: 36 pt capsules, 18 pt at the sides.
    static let smallButton: CGFloat = 36
    static let smallSide: CGFloat = 18
    /// `.r5a .chip`: 26 pt high, 12 pt at the sides.
    static let chipHeight: CGFloat = 26
    static let chipSide: CGFloat = 12
    /// `.member-cbox`: the 22 pt ring starts at the page margin, inside its 44 pt target.
    static let ringInset: CGFloat = 11
}

struct PrivacyScreen: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var hub: AccountHub
    @StateObject private var deck = LaneDeck()
    let state: String
    @State private var phase: String
    @State private var agreed = false
    @State private var consentNote: String?
    @State private var busyID: String?
    /// Live switches and media; nil keeps the prototype values.
    @State private var livePrivacy: L15SettingsPrivacy?
    /// 你的数据: loaded here, by the page, because the group is empty until its answers arrive.
    @StateObject private var yourData = PrivacyYourDataModel()
    @State private var liveMedia: [L15SettingsMedia]?
    @State private var liveCursor: String?
    /// Live: what the media read answered. Kept apart from `phase`, so a list that did not load never says 保存失败 and a
    /// location error does not hide it.
    @State private var liveMediaState: PrivacyMediaState = .loading
    /// Live: one write per switch at a time, and a count of them, so a read that began earlier never puts an old value back.
    @State private var savingHomeCity = false
    @State private var savingNearby = false
    @State private var writes = 0
    /// Live: the 首页城市自动定位 change that did not go through; 重试 sends it again.
    @State private var wantedHomeCity: Bool?

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    private var consent: Bool { phase == "pending" || phase == "submitting" || phase == "agree-error" }

    private var showsManage: Bool {
        switch phase {
        case "normal", "error", "media-empty", "home-city-error", "presence-error", "roam-error", "location-read-error", "media-error", "media-denied",
             "usage-on", "usage-failed", "copy-off", "consent-off", "data-server-off":
            return true
        default:
            return false
        }
    }

    var body: some View {
        AccountScreen(ground: .settings) {
            AccountNav(showsBack: !consent)
            ScrollView {
                VStack(spacing: 0) {
                    AccountLargeTitle(
                        title: C("隐私保护", "Privacy protection"),
                        subtitle: consent ? C("我们只在你使用相关功能时处理必要信息。", "We only process necessary information when you use the related features.") : nil
                    )
                    if consent {
                        consentBody
                        if phase == "agree-error" {
                            AccountBanner(
                                tone: .plain,
                                text: C("同意记录失败，请检查网络后重试", "Couldn't record your consent. Check your network and try again"),
                                detail: C("保存失败，请重试", "Save failed. Please try again"),
                                actionTitle: C("重试", "Retry"),
                                glyph: "wifi.slash"
                            ) {
                                withAnimation(CheinMotion.glass) { phase = "submitting" }
                            }
                            .padding(.horizontal, CheinSpace.side)
                            .padding(.top, CheinRadius.xs)
                        }
                        // At the accessibility sizes the agreement and its buttons end the page, as on 账号注销.
                        if typeSize.isAccessibilitySize { consentBar }
                    } else if phase == "signed-out" {
                        AccountStatus(
                            systemImage: "person",
                            title: C("登录后查看", "Sign in to view"),
                            detail: C("登录后管理定位与媒体授权", "Sign in to manage location and media permissions"),
                            actionTitle: C("登录", "Sign in")
                        ) { hub.go(CheinLink.to("login")) }
                        // A guest can agree at first launch, so a guest can withdraw here too.
                        if L15SettingsSource.data?.privacyConsentGranted == true {
                            AccountGroup(rise: 1) { withdrawRow }
                        }
                        // st-privacy: a signed-out choice for 使用数据 is kept on the phone.
                        // The group's title counts on the 16 pt gaps of `manageBody`.
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) { PrivacyYourDataGroup(model: yourData, state: phase) }
                    } else if showsManage {
                        manageBody
                    }
                }
            }
            // `.dock-legal`: the agreement and the two buttons stay at the bottom.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if consent && !typeSize.isAccessibilitySize {
                    consentBar
                        .cheinBottomFade(overlapping: CheinFormMetrics.buttonGap)
                }
            }
        }
        .task {
            await loadLive()
        }
        // On the page, which is always on screen: the group's own `.task` never ran while it was empty.
        .task(id: phase) { await yourData.load(state: phase) }
        .task(id: phase) {
            guard phase == "submitting" else { return }
            if let data = L15SettingsSource.data {
                guard data.privacyAgree() else {
                    withAnimation(CheinMotion.pop) { phase = "pending" }
                    hub.say(C("暂时无法记录同意，请稍后重试", "Couldn’t record your agreement. Try again later"), haptic: .warning)
                    return
                }
                hub.say(C("已同意，可以正常使用了", "Agreed. You can use it now"))
                // Its own task: the read changes `phase`, which ends this one before the media list is read.
                Task { @MainActor in await loadLive() }
                return
            }
            // proto privacy bind: 同意并继续 resolves after 1.1 s.
            try? await Task.sleep(for: .seconds(1.1))
            guard !Task.isCancelled, phase == "submitting" else { return }
            withAnimation(CheinMotion.pop) { phase = "normal" }
            hub.say(C("已同意，可以正常使用了", "Agreed. You can use it now"))
        }
        .modifier(LaneChrome())
        .environmentObject(deck)
        .animation(CheinMotion.push, value: phase)
    }

    private func toggleAgreement() {
        agreed.toggle()
        if agreed { consentNote = nil }
        if !agreed && phase == "submitting" { phase = "pending" }
        hub.pulse(.selection)
    }

    private var consentBody: some View {
        AccountGroup(rise: 0) {
            purpose(C("位置信息", "Location info"), C("首页城市、附近内容、到点打卡、现场玩法和漫游记录", "Home city, nearby results, check-ins, on-site play and roam records"), C("使用相关功能时才申请。漫游或城市定向进行中，锁屏后仍会记录；漫游暂停或结束、定向结束后停止。只有你开启共享，其他玩家才能看到你的位置。", "Requested when you use a related feature. A roam or City Orienteering game you started keeps recording with the screen locked, until you pause or finish the roam or the game ends. Other players see your location only if you turn on sharing."), C("已了解位置信息用途", "Got it: how location info is used"), "mappin.circle.fill")
            purpose(C("相机与相册", "Camera and photos"), C("上传头像、探索作品和打卡照片", "Upload avatars, showcase and check-in photos"), C("只读取你选中的照片", "Reads only the photos you select"), C("已了解相机与相册用途", "Got it: how camera and photos are used"), "camera.fill")
            purpose(C("手机号", "Phone number"), C("账号登录与活动联系", "Sign-in and event contact"), C("不会向其他玩家展示", "Won't be shown to other players"), C("已了解手机号用途", "Got it: how your phone number is used"), "iphone.gen3")
        }
        .padding(.top, 4)
    }

    /// `.member-cbox`: the ring at the page margin, the sentence with its two links beside it.
    private var agreementRow: some View {
        HStack(alignment: .top, spacing: 0) {
            Button {
                toggleAgreement()
            } label: {
                // proto .member-cbox i: 22 pt ring at 35 % white; on = link-blue disc with a white tick.
                ZStack {
                    Circle()
                        .stroke(CheinColor.textPrimary.opacity(agreed ? 0 : 0.35), lineWidth: 1.5)
                    Circle()
                        .fill(CheinColor.accent)
                        .scaleEffect(agreed ? 1 : 0.4)
                        .opacity(agreed ? 1 : 0)
                    Image(systemName: "checkmark")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .scaleEffect(agreed ? 1 : 0.4)
                        .opacity(agreed ? 1 : 0)
                }
                .frame(width: CheinRadius.card, height: CheinRadius.card)
                .animation(CheinMotion.pop, value: agreed)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            .buttonStyle(LanePressStyle())
            .accessibilityLabel(Text(hub.text(C("我已阅读并同意", "I have read and agree"))))
            .accessibilityAddTraits(agreed ? .isSelected : [])
            WrappingRow(spacing: 4, rowSpacing: 0) {
                Button(action: toggleAgreement) {
                    Text(hub.text(C("我已阅读并同意", "I have read and agree")))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(LanePressStyle())
                // The box before it says the same words and its state: VoiceOver reads one of the two.
                .accessibilityHidden(true)
                Button { hub.go(CheinLink.to("legal"), params: ["type": "service"]) } label: {
                    Text(hub.text(C("《用户服务协议》", "“Terms of Service”")))
                        .font(.chein(.caption))
                        .underline()
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(minHeight: CheinHit.minimum, alignment: .leading)
                }
                .buttonStyle(LanePressStyle())
                Button(action: openGuide) {
                    Text(hub.text(C("《隐私保护指引》", "“Privacy Guidelines”")))
                        .font(.chein(.caption))
                        .underline()
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(minHeight: CheinHit.minimum, alignment: .leading)
                }
                .buttonStyle(LanePressStyle())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        // The ring starts at the page margin inside its 44 pt target.
        .padding(.leading, -PrivacyMetrics.ringInset)
    }

    private func purpose(_ title: CheinCopy, _ sub: CheinCopy, _ detail: CheinCopy, _ outcome: CheinCopy, _ icon: String) -> some View {
        AccountDetailCell(title: title, subtitle: sub, systemImage: icon) {
            deck.dialog(title, message: detail, confirm: C("知道了", "Got it"), cancel: nil) {
                hub.say(outcome, haptic: .light)
            }
        }
    }

    private var manageBody: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            if phase == "error" {
                AccountBanner(tone: .plain, text: C("保存失败，请重试", "Save failed. Please try again"), actionTitle: C("重试", "Retry"), glyph: "wifi.slash") {
                    if L15SettingsSource.data != nil {
                        Task { @MainActor in await loadLive() }
                    } else {
                        withAnimation(CheinMotion.pop) { phase = "normal" }
                    }
                }
            }
            // 附近可见 has no live page in 1.0 (it answers 此功能暂不可用), so the live app shows no row that leads there.
            // The switch 附近的人位置分享 below is live and stays.
            if L15SettingsSource.data == nil {
                AccountGroup(rise: 0) {
                    AccountDetailCell(
                        title: C("附近的人与位置模糊", "Nearby & location blur"),
                        subtitle: C("默认关闭；开启后只显示约 200 米范围", "Off by default; when on, only a ~200 m area is shown"),
                        systemImage: "person.2.fill",
                        action: { hub.go(CheinLink.to("privacy-nearby")) }
                    )
                    .padding(.vertical, AccountMetrics.stackGap)
                }
                .padding(.bottom, CheinRadius.s + 2)
            }
            AccountGroup(rise: 1) {
                if showsHomeCitySwitch {
                    AccountToggleRow(title: C("首页城市自动定位", "Home city auto-location"), subtitle: C("用当前位置确定首页城市", "Set your home city from your location"), systemImage: "mappin", isOn: homeCityBinding, onText: C("已开启首页城市自动定位", "Auto-location for home city turned on"), offText: C("已关闭首页城市自动定位", "Auto-location for home city turned off"), requestEnable: { askHomeCity() }, reading: livePrivacyUnread, locked: savingHomeCity, save: homeCitySave)
                        .fontWeight(.medium)
                        .lineSpacing(3)
                        .padding(.vertical, PrivacyMetrics.twoLine)
                        .l15SpokenSwitch(
                            C("首页城市自动定位", "Home city auto-location"), hint: C("用当前位置确定首页城市", "Set your home city from your location"),
                            isOn: livePrivacyUnread || savingHomeCity ? nil : hub.homeCity,
                            waiting: savingHomeCity ? L15SpokenSwitch.saving : L15SpokenSwitch.loading, lang: hub.lang, set: speakHomeCity)
                        .disabled(!homeCityReady)
                }
                if showsNearbySwitch {
                    AccountToggleRow(title: C("附近的人位置分享", "Location sharing with people nearby"), subtitle: C("关闭后，附近的玩家看不到你", "When off, nearby players can't see you"), systemImage: "person.2.fill", isOn: nearbyBinding, onText: C("已开启位置分享", "Location sharing on"), offText: C("已关闭附近的人位置分享", "Location sharing with people nearby off"), reading: livePrivacyUnread, locked: savingNearby, save: nearbySave)
                        .fontWeight(.medium)
                        .lineSpacing(3)
                        .padding(.vertical, PrivacyMetrics.twoLine)
                        .l15SpokenSwitch(
                            C("附近的人位置分享", "Location sharing with people nearby"), hint: C("关闭后，附近的玩家看不到你", "When off, nearby players can't see you"),
                            isOn: savingNearby ? nil : hub.nearby, waiting: L15SpokenSwitch.saving, lang: hub.lang, set: speakNearby)
                        .disabled(!nearbyReady)
                }
                roamRow
                    .padding(.vertical, PrivacyMetrics.rowPad)
            }
            if let locationError {
                AccountBanner(tone: .plain, text: locationError, actionTitle: C("重试", "Retry"), busy: ["loc", "nearby", "roam"].contains(busyID ?? ""), glyph: "exclamationmark.triangle") {
                    // Live: 重试 sends the change that failed once more; it never only hides the message.
                    if phase == "presence-error", L15SettingsSource.data != nil {
                        turnNearbyOff()
                    } else if phase == "roam-error", let data = L15SettingsSource.data {
                        withdrawRoam(data)
                    } else if phase == "home-city-error", L15SettingsSource.data != nil {
                        retryHomeCity()
                    } else if phase == "location-read-error", L15SettingsSource.data != nil {
                        // A failed read: 重试 reads the settings again.
                        Task { @MainActor in await loadLive() }
                    } else {
                        afterSettle("loc") {
                            withAnimation(CheinMotion.pop) { phase = "normal" }
                        }
                    }
                }
                // `.pad > .banner`: 32 pt from the edge.
                .padding(.horizontal, CheinSpace.side)
            }
            // proto privacy `.group-foot`: 16 pt under the rows, 8 under a message.
            AccountFoot(text: C("仅在你使用地图、打卡或轨迹时申请", "Asked only when you use maps, check-ins or tracks"))
                .padding(.top, locationError == nil ? -CheinSpace.cardGap : -CheinSpace.cardGap - AccountMetrics.hair)
            PrivacyYourDataGroup(model: yourData, state: phase)
            if showsMedia {
                AccountSectionTitle(title: C("我的照片审核", "Photo review"))
                    .padding(.vertical, -CheinSpace.cardGap)
            }
            if !showsMedia {
                EmptyView()
            } else if mediaPhase == "media-error" {
                // In the media card, as the HTML draws it.
                AccountGroup(rise: 2) {
                    AccountBanner(
                        tone: .plain,
                        text: C("媒体列表加载失败，请重试", "Couldn't load your media. Try again"),
                        actionTitle: C("刷新", "Refresh"),
                        busy: busyID == "media",
                        glyph: "exclamationmark.triangle"
                    ) {
                        if L15SettingsSource.data != nil {
                            reloadLiveMedia()
                            return
                        }
                        afterSettle("media") {
                            withAnimation(CheinMotion.pop) { phase = "normal" }
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, AccountMetrics.tight)
                }
            } else if mediaPhase == "media-denied" {
                mediaLine(C("当前账号暂不能读取本人媒体，请刷新重试", "Can't show your media right now. Refresh to try again"))
            } else if mediaPhase == "media-empty" {
                mediaLine(C("暂无已上传媒体", "No media uploaded"))
            } else if mediaPhase == "media-loading" {
                AccountGroup(rise: 2) {
                    AccountSpinner()
                        .frame(maxWidth: .infinity)
                        .padding(CheinSpace.side)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(hub.text(C("正在加载", "Loading"))))
            } else if !media.isEmpty {
                // QA-477: the card comes with its rows. An empty card has no width, so it grew sideways and cut every status.
                AccountGroup(rise: 2) {
                    // Lazy: a row asks for its picture when it comes on screen, not all of them at once.
                    LazyVStack(spacing: 0) {
                        ForEach(media) { item in
                            if item.id != media.first?.id {
                                // `.member-media + .member-media::before`: a hairline from the row's own margin.
                                Rectangle().fill(CheinPaper.line).frame(height: AccountMetrics.rule / 2)
                                    .padding(.leading, CheinSpace.side)
                                    .accessibilityHidden(true)
                            }
                            mediaRow(item)
                                .transition(.opacity.combined(with: .move(edge: .bottom)))
                        }
                    }
                }
                if liveMedia == nil ? !hub.mediaMore : liveCursor != nil {
                    Button {
                        if L15SettingsSource.data != nil {
                            loadMoreLive()
                            return
                        }
                        afterSettle("more", wait: 0.8) {
                            withAnimation(CheinMotion.push) { hub.mediaMore = true }
                            hub.pulse(.light)
                        }
                    } label: {
                        HStack(spacing: AccountMetrics.tight) {
                            Text(hub.text(C("加载更早媒体", "Load earlier media")))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                            if busyID == "more" {
                                AccountSpinner(color: CheinColor.textPrimary, size: CheinRadius.m + 2)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.secondaryFill, in: Capsule())
                    }
                    .buttonStyle(LanePressStyle())
                    .disabled(busyID == "more")
                    .padding(.horizontal, CheinSpace.side)
                }
            }
            AccountGroup(rise: 3) {
                AccountRow(title: C("查看《隐私保护指引》", "View “Privacy Guidelines”"), systemImage: "doc.text", action: openGuide)
                AccountRow(title: C("系统权限设置", "System permission settings"), subtitle: C("定位、相机、通知", "Location, camera, notifications"), systemImage: "lock", action: openSystemSettings)
                withdrawRow
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    /// `.member-end` in the media card: one centred 12 pt line.
    private func mediaLine(_ copy: CheinCopy) -> some View {
        AccountGroup(rise: 2) {
            Text(hub.text(copy))
                .font(.chein(.caption))
                .foregroundStyle(CheinPaper.ink3)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(CheinSpace.side)
        }
    }

    /// The agreement itself: what 同意并继续 gave, taken back on this phone.
    private var withdrawRow: some View {
        AccountRow(title: C("撤回同意", "Withdraw agreement"), systemImage: "hand.raised", showsChevron: false, destructive: true) {
            deck.dialog(
                C("撤回同意？", "Withdraw your agreement?"),
                message: C("撤回后，除紧急求助外，App 不再读取你的位置，进行中的漫游会暂停，也不再发送使用统计。账号和内容不变；下次使用定位或登录时会再次询问。", "The app stops reading your location, except in an emergency request, pauses a roam in progress and stops sending usage statistics. Your account and content stay as they are. You'll be asked again when you use location or sign in."),
                confirm: C("撤回", "Withdraw"),
                destructive: true
            ) {
                L15SettingsSource.data?.privacyDecline()
                hub.say(C("已撤回同意", "Agreement withdrawn"))
                hub.back()
            }
        }
    }

    private func turnNearbyOff() {
        guard let data = L15SettingsSource.data, busyID == nil else { return }
        busyID = "nearby"
        hub.pulse(.light)
        Task { @MainActor in
            let done: Bool = await data.privacyDisableNearby()
            busyID = nil
            writes += 1
            guard done else {
                withAnimation(CheinMotion.pop) { phase = "presence-error" }
                hub.pulse(.warning)
                return
            }
            // The server confirmed: off is known now.
            hub.nearby = false
            withAnimation(CheinMotion.pop) {
                if let known = livePrivacy {
                    livePrivacy = L15SettingsPrivacy(homeCity: known.homeCity, nearby: false, roam: known.roam,
                                                     homeCityReadFailed: known.homeCityReadFailed, roamCollecting: known.roamCollecting)
                }
                if phase == "presence-error" { phase = "normal" }
            }
            hub.say(C("已关闭附近的人位置分享", "Location sharing with people nearby off"))
        }
    }

    /// 已撤回 only when the server confirmed; otherwise the page says so and 重试 comes back here.
    private func withdrawRoam(_ data: L15SettingsData) {
        guard busyID != "roam" else { return }
        busyID = "roam"
        Task { @MainActor in
            let done: Bool = await data.privacyWithdrawRoam()
            busyID = nil
            writes += 1
            guard done else {
                withAnimation(CheinMotion.pop) { phase = "roam-error" }
                hub.pulse(.warning)
                return
            }
            withAnimation(CheinMotion.pop) {
                hub.roamWithdrawn = true
                if phase == "roam-error" { phase = "normal" }
            }
            hub.say(C("已撤回漫游定位授权", "Roam location authorization withdrawn"))
        }
    }

    /// Sends the last 首页城市自动定位 change again. Without one the settings are read again.
    private func retryHomeCity() {
        guard busyID == nil else { return }
        guard let wanted = wantedHomeCity else {
            Task { @MainActor in await loadLive() }
            return
        }
        busyID = "loc"
        hub.pulse(.light)
        Task { @MainActor in
            let done: Bool = await saveHomeCity(wanted)
            if busyID == "loc" { busyID = nil }
            guard done else {
                hub.pulse(.warning)
                return
            }
            hub.say(wanted ? C("已开启首页城市自动定位", "Auto-location for home city turned on")
                : C("已关闭首页城市自动定位", "Auto-location for home city turned off"))
        }
    }

    private var roamRow: some View {
        Button {
            if hub.roamWithdrawn {
                hub.say(C("开始漫游时会再次询问", "We'll ask again when you start Roam"), haptic: .light)
            } else {
                deck.dialog(
                    C("撤回漫游定位授权？", "Withdraw Roam location access?"),
                    message: C("撤回后，漫游不再记录轨迹，已记录的轨迹仍保留在漫游护照里", "After withdrawing, Roam stops recording routes. Recorded routes stay in your roam passport"),
                    confirm: C("撤回", "Withdraw"),
                    destructive: true
                ) {
                    if let data = L15SettingsSource.data {
                        withdrawRoam(data)
                        return
                    }
                    withAnimation(CheinMotion.pop) { hub.roamWithdrawn = true }
                    hub.say(C("已撤回漫游定位授权", "Roam location authorization withdrawn"))
                }
            }
        } label: {
            // QA-387: stacked at accessibility sizes, as the switch rows above it.
            AccountRowLayout.line(typeSize, spacing: AccountMetrics.tight).callAsFunction {
                // `M.rcell` without a tint: the neutral 40 pt rounded well.
                Image(systemName: "point.topleft.down.curvedto.point.bottomright.up")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityHidden(true)
                    .cheinBarText()
                    .frame(width: AccountMetrics.tile, height: AccountMetrics.tile)
                    .background(CheinPaper.leadWell, in: RoundedRectangle(cornerRadius: AccountMetrics.tileRadius, style: .continuous))
                VStack(alignment: .leading, spacing: AccountMetrics.hair) {
                    Text(hub.text(C("漫游定位", "Roam location")))
                        .font(.chein(.body, weight: .medium))
                        .foregroundStyle(CheinColor.textPrimary)
                    Text(hub.text(roamLine
                        ?? C("本机未在为漫游采集位置", "This device isn't collecting location for Roam")))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.72))
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if hub.roamWithdrawn {
                    Text(hub.text(roamNeverAgreed ? C("未同意", "Not agreed") : C("已撤回", "Withdrawn")))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(hub.text(C("撤回", "Withdraw")))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        // `.btn.small`: 36 pt high, 18 pt at the sides; the whole row takes the tap.
                        .frame(minHeight: PrivacyMetrics.smallButton)
                        .padding(.horizontal, PrivacyMetrics.smallSide)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
            }
            .frame(minHeight: CheinSpace.rowHeight)
            // The 18 pt inset of `AccountToggleRow` above it (pictures 27: the tile stood 2 pt further left).
            .padding(.horizontal, 18)
            .contentShape(Rectangle())
        }
        .buttonStyle(LanePressStyle())
    }

    /// What this phone does now. The server's answer has one value for "withdrawn" and "never agreed", so 已撤回 stands only
    /// for a withdrawal the server confirmed on this page; and a roam that is running is not "未在采集".
    private var roamLine: CheinCopy? {
        if hub.roamWithdrawn, !roamNeverAgreed {
            return C("已撤回，本机不再采集漫游位置", "Withdrawn; this device no longer collects Roam location")
        }
        guard livePrivacy?.roamCollecting == true else { return nil }
        return C("漫游进行中，本机正在记录位置", "Roam in progress; this device is recording your location")
    }

    /// Live: the server holds no agreement, and nothing was withdrawn on this page.
    private var roamNeverAgreed: Bool { livePrivacy?.roam == .withdrawn }

    private var media: [MediaItem] {
        if let liveMedia { return liveMedia.map(MediaItem.init(live:)) }
        if L15SettingsSource.data != nil { return [] }
        var items = [
            MediaItem(id: "1", line: C("图片 · 12月10日 21:02", "Image · Dec 10 21:02"), status: C("待审核", "Pending review"), statusToast: C("当前状态：待审核", "Current status: Pending review"), tone: .warning, picture: "fe-night.jpg", reason: nil),
            MediaItem(id: "3d", line: C("3D 模型 · 12月8日 16:44", "3D model · Dec 8 16:44"), status: C("审核暂不可用", "Review unavailable"), statusToast: C("当前状态：审核暂不可用", "Current status: Review unavailable"), tone: .muted, picture: nil, reason: nil, symbol: "cube", canResubmit: true),
            MediaItem(id: "2", line: C("图片 · 12月6日 13:40", "Image · Dec 6 13:40"), status: C("未通过", "Didn't pass"), statusToast: C("当前状态：未通过", "Current status: Didn't pass"), tone: .failure, picture: "flavor-tour.jpg", reason: C("图片中含有他人清晰面部，请打码后重新提审", "The image shows someone else's clear face. Blur it and resubmit for review")),
            MediaItem(id: "3", line: C("音频 · 11月30日 19:22", "Audio · Nov 30 19:22"), status: C("已通过", "Approved"), statusToast: C("当前状态：已通过", "Current status: Approved"), tone: .success, picture: nil, reason: nil)
        ]
        if hub.mediaMore {
            items.append(MediaItem(id: "4", line: C("图片 · 11月12日 10:05", "Image · Nov 12 10:05"), status: C("已通过", "Approved"), statusToast: C("当前状态：已通过", "Current status: Approved"), tone: .success, picture: "shanghai-slice.jpg", reason: nil))
        }
        return items
    }

    private func mediaRow(_ item: MediaItem) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AccountMetrics.tight))
            : AnyLayout(HStackLayout(spacing: AccountMetrics.tight))
        return layout {
            Group {
                if let picture = item.picture {
                    PrivacyPhoto(id: picture)
                } else if item.live, item.symbol == PrivacyMediaPicture.symbol {
                    PrivacyMediaPicture(id: item.id)
                } else {
                    // The row text names the type (3D 模型 / 照片 / 音频).
                    Image(systemName: item.symbol)
                        .font(.chein(.title3))
                        .cheinBarText()
                        .foregroundStyle(CheinColor.textSecondary)
                        .accessibilityHidden(true)
                }
            }
            .frame(width: CheinSpace.cta + 2, height: CheinSpace.cta + 2)
            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
            .clipShape(CheinRadius.continuous(CheinRadius.xs))
            VStack(alignment: .leading, spacing: 4) {
                // At accessibility sizes the status stands under the line; beside it both had a few characters per line.
                AccountRowLayout.line(typeSize, spacing: 4).callAsFunction {
                    Text(hub.text(item.line))
                        .font(.chein(.footnote, weight: .bold))
                        .foregroundStyle(CheinPaper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    // `.r5a .chip`: one neutral look for every status; the word tells them apart.
                    Text(hub.text(item.status))
                        .font(.chein(.caption, weight: .medium))
                        .foregroundStyle(CheinPaper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, PrivacyMetrics.chipSide)
                        .padding(.vertical, 4)
                        .frame(minHeight: PrivacyMetrics.chipHeight)
                        .background(CheinPaper.fill, in: Capsule())
                }
                .accessibilityElement(children: .combine)
                // Why it was refused; no other status has a reason to show.
                if item.tone == .failure, let reason = item.reason {
                    Text(hub.text(reason))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.destructive)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // 36 pt capsules in 44 pt targets, so the lines need no room of their own between them.
                WrappingRow(spacing: AccountMetrics.stackGap, rowSpacing: 0) {
                    if !item.live {
                    small(C("本人预览", "Your preview"), of: item) {
                        if item.symbol == "cube" {
                            hub.say(C("已打开 3D 模型预览，可转动模型", "3D model preview opened — you can rotate it"), haptic: .light)
                        } else if let picture = item.picture {
                            hub.pulse(.light)
                            deck.sheet(.medium) { MediaPreviewSheet(picture: picture) }
                        } else {
                            hub.say(C("正在播放音频预览", "Playing audio preview"), haptic: .light)
                        }
                    }
                    }
                    // Only a waiting row can still change.
                    if item.tone == .warning {
                        small(C("查询状态", "Check status"), of: item, busy: "status-\(item.id)") {
                            if item.live {
                                checkLiveStatus(item.id)
                                return
                            }
                            afterSettle("status-\(item.id)") {
                                hub.say(item.statusToast)
                            }
                        }
                    }
                    if (item.tone == .failure || item.canResubmit) && !item.live {
                        small(C("重新提审", "Resubmit for review"), of: item, busy: "resubmit-\(item.id)") {
                            afterSettle("resubmit-\(item.id)") {
                                hub.say(C("已重新提交审核", "Resubmitted for review"))
                            }
                        }
                    }
                    // The sample row has no link to copy: previews only.
                    if item.tone == .success && !item.live && CheinData.samplesAllowed {
                        small(C("复制已审链接", "Copy approved link"), of: item) {
                            hub.say(C("已复制已审链接", "Copied approved link"))
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        // QA-477: the row always asks for the card's whole width.
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, AccountMetrics.tight)
    }

    /// `item`: every row has the same buttons, so VoiceOver names the row with them.
    private func small(_ title: CheinCopy, of item: MediaItem, busy: String? = nil, action: @escaping () -> Void) -> some View {
        let spinning = busy != nil && busyID == busy
        let spoken = C("\(title.zh)，\(item.line.zh)", "\(title.en), \(item.line.en)")
        return Button(action: action) {
            HStack(spacing: AccountMetrics.hair) {
                Text(hub.text(title))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if spinning {
                    AccountSpinner(color: CheinColor.textPrimary, size: CheinRadius.s + 2)
                }
            }
            .padding(.horizontal, PrivacyMetrics.smallSide)
            .frame(minHeight: PrivacyMetrics.smallButton)
            .background(CheinColor.secondaryFill, in: Capsule())
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(LanePressStyle())
        .disabled(spinning)
        .accessibilityLabel(Text(hub.text(spoken)))
    }

    /// proto data-busy: a 900 ms spinner (800 ms for 加载更早媒体), then the outcome.
    private func afterSettle(_ id: String, wait: TimeInterval = AccountMetrics.busy, _ action: @escaping () -> Void) {
        guard busyID == nil else { return }
        busyID = id
        hub.pulse(.light)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(wait))
            guard busyID == id else { return }
            busyID = nil
            action()
        }
    }

    /// `.dock-legal`: the agreement, 同意并继续, and 暂不同意 under it.
    private var consentBar: some View {
        let ready = agreed && phase != "submitting"
        return VStack(alignment: .leading, spacing: CheinRadius.xs) {
            agreementRow
            if phase == "submitting" {
                AccountSpinner(color: CheinColor.primaryText, size: CheinRadius.m + 2)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.primaryFill.opacity(AccountMetrics.dim), in: Capsule())
            } else {
                CheinButton(hub.text(C("同意并继续", "Agree and continue"))) {
                    guard phase == "pending" || phase == "agree-error" else { return }
                    if agreed {
                        consentNote = nil
                        withAnimation(CheinMotion.glass) { phase = "submitting" }
                    } else {
                        consentNote = hub.text(C("请先阅读并同意《用户服务协议》和《隐私保护指引》", "Read and agree to the Terms of Service and the Privacy Guidelines first"))
                        hub.pulse(.warning)
                    }
                }
                .opacity(ready ? 1 : AccountMetrics.dim)
            }
            Button {
                if phase == "submitting" { phase = "pending" }
                deck.dialog(
                    C("暂不同意？", "Decline for now?"),
                    message: C("不同意将无法使用定位、上传等功能，你可以稍后在设置中重新授权", "If you decline, location, upload and similar features won't work. You can re-authorize later in Settings"),
                    confirm: C("暂不同意", "Not now")
                ) {
                    L15SettingsSource.data?.privacyDecline()
                    hub.back()
                }
            } label: {
                Text(hub.text(C("暂不同意", "Not now")))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .padding(.horizontal, AccountMetrics.tight)
                    .background(CheinColor.secondaryFill, in: Capsule())
            }
            .buttonStyle(LanePressStyle())
            if let consentNote {
                Text(consentNote)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinFormMetrics.buttonGap)
        .padding(.bottom, CheinFormMetrics.dockBottom)
    }

    private var locationError: CheinCopy? {
        switch phase {
        case "home-city-error":
            return C("首页城市定位设置未保存，请重试", "Home city location setting not saved. Try again")
        case "location-read-error":
            return C("定位设置加载失败，请重试", "Couldn’t load location settings. Try again")
        case "presence-error":
            return C("附近的人位置分享未能关闭，请重试", "Couldn't turn off location sharing with people nearby. Try again")
        case "roam-error":
            return C("系统停止定位及撤回记录尚未确认，请重试", "Couldn't confirm that location has stopped and your withdrawal was recorded. Try again")
        default:
            return nil
        }
    }

    /// Turning 首页城市自动定位 on asks first. The switch stays off until 同意定位.
    private func askHomeCity() {
        deck.dialog(
            C("首页城市定位", "Home city location"),
            message: C("开启后，可在首页的城市菜单里用当前位置确定城市。位置只在本机匹配，不会上传，也不用于附近排序。", "When this is on, the city menu on Home can use your current location to set your city. Your location is matched on this iPhone, never uploaded, and not used to sort nearby results."),
            confirm: C("同意定位", "Allow location"),
            cancel: C("暂不定位", "Not now")
        ) {
            if savesLive {
                // Live: the switch turns on now, the receipt waits for the server.
                hub.homeCity = true
                Task { @MainActor in
                    guard await saveHomeCity(true) else { return }
                    hub.say(C("已开启首页城市自动定位", "Auto-location for home city turned on"), haptic: .selection)
                }
                return
            }
            homeCityBinding.wrappedValue = true
            hub.say(C("已开启首页城市自动定位", "Auto-location for home city turned on"), haptic: .selection)
        }
    }

    /// VoiceOver's switch: the same steps as a tap on the row.
    private func speakHomeCity(_ on: Bool) {
        guard homeCityReady, !savingHomeCity, on != hub.homeCity else { return }
        if on { askHomeCity(); return }
        homeCityBinding.wrappedValue = false
        Task { @MainActor in
            if savesLive { guard await saveHomeCity(false) else { return } }
            hub.say(C("已关闭首页城市自动定位", "Auto-location for home city turned off"), haptic: .selection)
        }
    }

    private func speakNearby(_ on: Bool) {
        guard nearbyReady, !savingNearby, on != hub.nearby else { return }
        nearbyBinding.wrappedValue = on
        guard !on else { return }
        Task { @MainActor in
            if savesLive { guard await saveNearbyOff() else { return } }
            hub.say(C("已关闭附近的人位置分享", "Location sharing with people nearby off"), haptic: .selection)
        }
    }

    /// iPhone 设置 › 城瘾 itself, as the notification settings page does (SavedNotify.swift).
    private func openSystemSettings() {
        #if canImport(UIKit)
        if let url = URL(string: UIApplication.openSettingsURLString) {
            hub.pulse(.light)
            UIApplication.shared.open(url)
            return
        }
        #endif
        hub.say(C("打开 iPhone 设置 › 城瘾", "Open iPhone Settings › Chein"), haptic: .light)
    }

    private func openGuide() {
        if L15SettingsSource.data != nil {
            hub.go(CheinLink.to("legal"), params: ["type": "privacy"])
            return
        }
        deck.dialog(
            C("隐私保护指引", "Privacy Guidelines"),
            message: C("将以系统网页打开《城瘾隐私保护指引》", "Will open the “Chein Privacy Guidelines” in the system browser"),
            confirm: C("打开", "Open")
        ) { hub.say(C("已在浏览器中打开", "Opened in browser")) }
    }
}

/// The live answer for 我的照片审核.
enum PrivacyMediaState: Equatable {
    case loading, rows, empty, failed
}

private struct MediaItem: Identifiable {
    enum Tone { case warning, failure, success, muted }
    let id: String
    let line: CheinCopy
    let status: CheinCopy
    let statusToast: CheinCopy
    let tone: Tone
    let picture: String?
    let reason: CheinCopy?
    /// Live rows only offer 查询状态; preview, resubmit and approved links stay on the prototype rows.
    var live = false
    var symbol = "waveform"
    /// 审核暂不可用 can be sent again, same as 未通过.
    var canResubmit = false
}

extension MediaItem {
    /// The automatic check's one sentence (`AppMediaAssetService.applyMachineResult`). A reviewer's own words stay as sent.
    static let reasonEnglish: [String: String] = ["媒体未通过内容安全检测": "It didn't pass the content safety check"]

    init(live row: L15SettingsMedia) {
        let kind: CheinCopy
        let symbol: String
        switch row.kind {
        case .image: kind = C("图片", "Image"); symbol = PrivacyMediaPicture.symbol
        case .audio: kind = C("音频", "Audio"); symbol = "waveform"
        case .model: kind = C("3D 模型", "3D model"); symbol = "cube"
        case .other: kind = C("媒体", "Media"); symbol = "doc"
        }
        let date = row.date.isEmpty ? "" : " · \(row.date)"
        let status: CheinCopy
        let tone: Tone
        switch row.status {
        case .reviewing: status = C("待审核", "Pending review"); tone = .warning
        case .rejected: status = C("未通过", "Didn't pass"); tone = .failure
        case .approved: status = C("已通过", "Approved"); tone = .success
        case .unavailable: status = C("审核暂不可用", "Review unavailable"); tone = .muted
        }
        let reason: CheinCopy? = row.reason.flatMap { $0.isEmpty ? nil : C($0, Self.reasonEnglish[$0] ?? $0) }
        self.init(
            id: row.id,
            line: C("\(kind.zh)\(date)", "\(kind.en)\(date)"),
            status: status,
            statusToast: C("当前状态：\(status.zh)", "Current status: \(status.en)"),
            tone: tone,
            picture: nil,
            reason: reason,
            live: true,
            symbol: symbol
        )
    }
}

extension PrivacyScreen {
    fileprivate var homeCityBinding: Binding<Bool> {
        guard L15SettingsSource.data != nil, livePrivacy != nil else { return $hub.homeCity }
        return Binding(
            get: { hub.homeCity },
            set: { next in
                // The write runs from the row (`save`), so its receipt waits for the server.
                hub.homeCity = next
            }
        )
    }

    fileprivate var nearbyBinding: Binding<Bool> {
        guard L15SettingsSource.data != nil, livePrivacy != nil else { return $hub.nearby }
        return Binding(
            get: { hub.nearby },
            set: { next in
                if next {
                    // This page never turns sharing on.
                    hub.nearby = true
                    Task { @MainActor in
                        try? await Task.sleep(for: .seconds(0.3))
                        withAnimation(CheinMotion.pop) { hub.nearby = false }
                        hub.say(C("暂不支持开启位置分享", "Location sharing can't be turned on right now"), haptic: .light)
                    }
                    return
                }
                // The write runs from the row (`save`), so its receipt waits for the server.
                hub.nearby = false
            }
        )
    }

    fileprivate func loadLive() async {
        guard let data = L15SettingsSource.data else { return }
        guard data.privacyConsentGranted else {
            withAnimation(CheinMotion.pop) { phase = "pending" }
            return
        }
        guard data.isSignedIn else {
            withAnimation(CheinMotion.pop) { phase = "signed-out" }
            return
        }
        // No prototype rows while the first live read is in flight.
        if liveMedia == nil {
            liveMedia = []
            liveCursor = nil
        }
        let before = writes
        let settings: L15SettingsPrivacy = await data.privacySettings()
        guard !Task.isCancelled else { return }
        // A switch that was saved while this read was on its way holds the newer value: read again.
        guard before == writes, !savingHomeCity, !savingNearby else {
            guard livePrivacy != nil else { return await loadLive() }
            // The media list still needs its own answer, or it would wait for ever.
            if liveMediaState == .loading { await loadLiveMedia(data) }
            return
        }
        livePrivacy = settings
        hub.homeCity = settings.homeCity ?? false
        hub.nearby = settings.nearby ?? false
        hub.roamWithdrawn = settings.roam == .withdrawn
        withAnimation(CheinMotion.pop) {
            phase = "normal"
            // The home city could not be read: its switch stays, disabled, and the page offers 重试. An unread 附近的人位置分享
            // is no error of the page: it has no row (`showsNearbySwitch`).
            if settings.homeCityReadFailed {
                phase = "location-read-error"
            }
        }
        await loadLiveMedia(data)
    }

    /// 我的照片审核. A failure is told in the media list itself, with 刷新; the switches above keep their own message.
    fileprivate func loadLiveMedia(_ data: L15SettingsData) async {
        guard data.privacyMediaOffered else { return }
        let page: CheinLoad<L15SettingsMediaPage> = await data.privacyMedia(before: nil)
        guard !Task.isCancelled else { return }
        withAnimation(CheinMotion.pop) {
            switch page {
            case .loaded(let value):
                liveMedia = value.items
                liveCursor = value.nextCursor
                liveMediaState = value.items.isEmpty ? .empty : .rows
            case .empty:
                liveMedia = []
                liveCursor = nil
                liveMediaState = .empty
            case .loading:
                break
            case .failed:
                liveMedia = []
                liveCursor = nil
                liveMediaState = .failed
            }
        }
    }

    fileprivate func reloadLiveMedia() {
        guard let data = L15SettingsSource.data, busyID == nil else { return }
        busyID = "media"
        hub.pulse(.light)
        Task { @MainActor in
            await loadLiveMedia(data)
            if busyID == "media" { busyID = nil }
        }
    }

    /// The state the media list draws: the live read's, or the review state of the page.
    fileprivate var mediaPhase: String {
        guard L15SettingsSource.data != nil else { return phase }
        switch liveMediaState {
        case .failed: return "media-error"
        case .empty: return "media-empty"
        case .loading: return "media-loading"
        case .rows: return "normal"
        }
    }

    /// Where this account can't read its media at all (another market, no approval), no list and no error that never ends.
    fileprivate var showsMedia: Bool { L15SettingsSource.data?.privacyMediaOffered ?? true }

    fileprivate func loadMoreLive() {
        guard let data = L15SettingsSource.data, let cursor = liveCursor, busyID == nil else { return }
        busyID = "more"
        hub.pulse(.light)
        Task { @MainActor in
            let page: CheinLoad<L15SettingsMediaPage> = await data.privacyMedia(before: cursor)
            busyID = nil
            switch page {
            case .loaded(let value):
                withAnimation(CheinMotion.push) {
                    liveMedia = (liveMedia ?? []) + value.items
                    liveCursor = value.nextCursor
                }
            case .empty:
                liveCursor = nil
            case .loading:
                break
            case .failed:
                hub.say(C("加载失败，请重试", "Couldn’t load. Try again"), haptic: .warning)
            }
        }
    }

    fileprivate func checkLiveStatus(_ id: String) {
        guard let data = L15SettingsSource.data, busyID == nil else { return }
        busyID = "status-\(id)"
        hub.pulse(.light)
        let shown = liveMedia?.count ?? 0
        Task { @MainActor in
            let fresh: L15SettingsMedia? = await Self.freshMedia(id, shown: shown) { cursor in await data.privacyMedia(before: cursor) }
            busyID = nil
            // 当前状态 only from an answer that holds this row; an old value is not an answer.
            guard let fresh else {
                hub.say(C("查询失败，请重试", "Couldn’t check. Try again"), haptic: .warning)
                return
            }
            if var rows = liveMedia, let index = rows.firstIndex(where: { $0.id == id }) {
                rows[index] = fresh
                withAnimation(CheinMotion.pop) { liveMedia = rows }
            }
            hub.say(MediaItem(live: fresh).statusToast)
        }
    }

    /// The row as the server has it now, read page by page as far as the page already shows rows (`shown`). Nil when a read
    /// failed or the row is not there any more.
    static func freshMedia(_ id: String, shown: Int,
                           read: (String?) async -> CheinLoad<L15SettingsMediaPage>) async -> L15SettingsMedia? {
        var cursor: String?
        var seen = 0
        while true {
            guard case .loaded(let page) = await read(cursor) else { return nil }
            if let row = page.items.first(where: { $0.id == id }) { return row }
            seen += page.items.count
            guard let next = page.nextCursor, next != cursor, !page.items.isEmpty, seen <= shown else { return nil }
            cursor = next
        }
    }

    /// Live switches write through the server before the row says 已开启 / 已关闭 (`AccountToggleRow.save`).
    fileprivate var savesLive: Bool { L15SettingsSource.data != nil && livePrivacy != nil }

    /// The write behind each live switch; nil keeps the prototype's switch. Typed here, because inside the row's call the
    /// compiler can't infer these closures.
    fileprivate var homeCitySave: (@MainActor (Bool) async -> Bool)? {
        guard savesLive else { return nil }
        return { (on: Bool) async -> Bool in await saveHomeCity(on) }
    }

    fileprivate var nearbySave: (@MainActor (Bool) async -> Bool)? {
        guard savesLive else { return nil }
        return { (on: Bool) async -> Bool in
            // Sharing is never turned on here (the binding explains it).
            guard !on else { return false }
            return await saveNearbyOff()
        }
    }

    /// Live, before the first answer: no value is known, so the row shows a spinner in place of a switch position.
    fileprivate var livePrivacyUnread: Bool { L15SettingsSource.data != nil && livePrivacy == nil }

    /// Live: a switch takes no tap until the first `privacySettings()` read has ended (no receipt without a save), nor
    /// after its read failed (the page shows 重试 instead).
    fileprivate var switchesReady: Bool { L15SettingsSource.data == nil || livePrivacy != nil }

    fileprivate var homeCityReady: Bool { switchesReady && livePrivacy?.homeCityReadFailed != true }

    fileprivate var nearbyReady: Bool { switchesReady && livePrivacy?.nearby != nil || L15SettingsSource.data == nil }

    /// Live: with nothing to read (no account record) no switch claims to work and the group closes up. A failed read
    /// keeps the switch, disabled, under the page's error with 重试.
    fileprivate var showsHomeCitySwitch: Bool { livePrivacy.map { $0.homeCity != nil || $0.homeCityReadFailed } ?? true }

    /// Live: only once the server answered the read. Release admits neither the read nor 关闭 (`roamPresenceDisableAllowed`),
    /// and nothing there turns sharing on, so a row without an answer could only fail.
    fileprivate var showsNearbySwitch: Bool { L15SettingsSource.data == nil || livePrivacy?.nearby != nil }


    /// True when the server saved `on`; otherwise the switch shows what the server holds (or goes back) and the page errors.
    @MainActor fileprivate func saveHomeCity(_ on: Bool) async -> Bool {
        guard let data = L15SettingsSource.data, !savingHomeCity else { return false }
        savingHomeCity = true
        let confirmed: Bool? = await data.privacySetHomeCity(on)
        savingHomeCity = false
        writes += 1
        if let confirmed {
            // A refusal: the switch shows what the server holds and the page says the setting was not saved.
            withAnimation(CheinMotion.pop) {
                hub.homeCity = confirmed
                if confirmed != on { phase = "home-city-error" }
                else if phase == "home-city-error" { phase = "normal" }
            }
            wantedHomeCity = confirmed == on ? nil : on
            return confirmed == on
        }
        wantedHomeCity = on
        withAnimation(CheinMotion.pop) {
            hub.homeCity = !on
            phase = "home-city-error"
        }
        return false
    }

    /// True when the server turned sharing off; otherwise the switch goes back on and the page errors.
    @MainActor fileprivate func saveNearbyOff() async -> Bool {
        guard let data = L15SettingsSource.data, !savingNearby else { return false }
        savingNearby = true
        let done: Bool = await data.privacyDisableNearby()
        savingNearby = false
        writes += 1
        withAnimation(CheinMotion.pop) {
            if !done {
                hub.nearby = true
                phase = "presence-error"
            } else if phase == "presence-error" {
                phase = "normal"
            }
        }
        return done
    }
}

private struct MediaPreviewSheet: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.laneDismiss) private var dismiss
    let picture: String

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            PrivacyPhoto(id: picture)
                .frame(maxWidth: .infinity)
                .frame(height: AccountMetrics.hero)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .clipShape(CheinRadius.continuous(CheinRadius.m))
                .padding(.horizontal, CheinSpace.side)
            Text(hub.text(C("仅你本人可见，审核通过后才会公开", "Visible only to you; it goes public after approval")))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
            Button {
                dismiss()
            } label: {
                Text(hub.text(C("关闭本人预览", "Close preview")))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.secondaryFill, in: Capsule())
            }
            .buttonStyle(LanePressStyle())
            .padding(.horizontal, CheinSpace.side)
        }
        .padding(.bottom, CheinSpace.side)
        .cheinSheetBody()
        .cheinSheetBar(hub.text(C("本人预览", "Your preview")), close: dismiss)
    }
}

private struct PrivacyPhoto: View {
    let id: String

    var body: some View {
        CheinPicture(id)
    }
}

struct WrappingRow: Layout {
    var spacing: CGFloat
    var rowSpacing: CGFloat? = nil

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let limit = proposal.width ?? .greatestFiniteMagnitude
        var x: CGFloat = 0
        var y: CGFloat = 0
        var row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(ProposedViewSize(width: limit, height: nil))
            let width = min(size.width, limit)
            if x > 0, x + width > limit {
                x = 0
                y += row + (rowSpacing ?? spacing)
                row = 0
            }
            row = max(row, size.height)
            x += width + spacing
        }
        return CGSize(width: limit == .greatestFiniteMagnitude ? x : limit, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            let width = min(size.width, bounds.width)
            if x > bounds.minX, x + width > bounds.maxX {
                x = bounds.minX
                y += row + (rowSpacing ?? spacing)
                row = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: width, height: size.height))
            row = max(row, size.height)
            x += width + spacing
        }
    }
}
