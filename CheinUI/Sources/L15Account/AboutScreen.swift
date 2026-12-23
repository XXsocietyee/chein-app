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

struct AboutScreen: View {
    @EnvironmentObject private var hub: AccountHub
    @StateObject private var deck = LaneDeck()
    let state: String
    @State private var phase: String
    @State private var taps = 0
    @State private var angle = 0.0
    @State private var updating = false
    @State private var checking = false
    /// Live bundle facts, filing number and contact; nil keeps the prototype lines.
    @State private var live: L15SettingsAbout?
    /// G3: the paused city game (its row says 继续) and the game tapped while another one is paused.
    @ObservedObject private var pausedGame = CheinPausedGame.shared
    @State private var openingGame: String?
    /// G6: 报告游戏问题 under the TestFlight games.
    @State private var reportingGame = false

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    var body: some View {
        AccountScreen(ground: .settings) {
            AccountNav()
            ScrollView {
                VStack(spacing: 0) {
                    if phase == "normal" || phase == "update" {
                    AccountLargeTitle(title: C("关于", "About"))
                    // proto .member-about: 6 pt stack, 24 pt below (its 10 pt top margin collapses into the title's).
                    VStack(spacing: AccountMetrics.stackGap) {
                        Button(action: logoTap) {
                            AboutLogo()
                                .padding(AccountMetrics.tight)
                                .frame(width: AccountMetrics.aboutLogo, height: AccountMetrics.aboutLogo)
                                .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.card))
                                .rotationEffect(.degrees(angle))
                                .animation(CheinMotion.pop, value: angle)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(LanePressStyle())
                        .accessibilityLabel(Text(hub.text(C("城瘾", "Chein"))))
                        Text(hub.text(C("城瘾", "Chein")))
                            .font(.chein(.title3, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                        Text(hub.text(versionLine))
                            .font(.chein(.subhead))
                            .monospacedDigit()
                            .foregroundStyle(CheinColor.textSecondary)
                        if let filingLine {
                            Text(hub.text(filingLine))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textTertiary)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity)
                                .padding(.horizontal, CheinSpace.side)
                                .textSelection(.enabled)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    // The 10 pt top margin collapses into the large title's 24 pt bottom margin in the prototype.
                    .padding(.bottom, CheinSpace.titleToContent)
                    .accountRise(0)
                    if phase == "update" {
                        AccountBanner(
                            tone: .info,
                            text: C("发现新版本 1.0.1", "New version 1.0.1 available"),
                            actionTitle: C("更新", "Update"),
                            busy: updating
                        ) {
                            guard !updating else { return }
                            updating = true
                            hub.pulse(.light)
                        }
                        .padding(.bottom, CheinRadius.s)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                    AccountGroup(rise: 1) {
                        AccountRow(title: C("用户服务协议", "Terms of Service"), systemImage: "doc.text.fill", tint: .gray, action: { hub.go(CheinLink.to("legal"), params: ["type": "service"]) })
                        AccountRow(title: C("隐私保护指引", "Privacy Protection Guidelines"), systemImage: "doc.text.fill", tint: CheinPaper.discBlue, action: privacy)
                        AccountRow(title: C("联系我们", "Contact us"), systemImage: "headphones", tint: CheinPaper.discGreen, action: contact)
                        // The app has no update check of its own, so a real session never claims "up to date".
                        if !isLive {
                            ZStack(alignment: .trailing) {
                                AccountRow(title: C("检查更新", "Check for updates"), value: C("已是最新", "Up to date"), systemImage: "arrow.clockwise", tint: .indigo, action: {
                                    guard !checking else { return }
                                    checking = true
                                })
                                if checking {
                                    AccountSpinner(color: CheinColor.textSecondary, size: CheinRadius.m + 2)
                                        .padding(.trailing, CheinSpace.side + CheinHit.minimum)
                                        .allowsHitTesting(false)
                                }
                            }
                        }
                        if !isLive || Self.storeReviewURL != nil {
                            AccountRow(title: C("去 App Store 评分", "Rate on the App Store"), systemImage: "star.fill", tint: .orange, action: rate)
                        }
                        if let icp = live?.icpFiling {
                            AccountRow(title: C("ICP 备案号", "ICP filing"), value: C(icp, icp), systemImage: "checkmark.seal.fill", showsChevron: false, tint: .gray, action: {
                                copyText(icp)
                            })
                        }
                    }
                    if CheinCityGames.previewBuild { cityGames }
                    VStack(alignment: .leading, spacing: AccountMetrics.tight) {
                        Text(hub.text(C("素材署名", "Asset credits")))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.textSecondary)
                        credit(
                            C("game-icons.net 游戏图标 · Creative Commons BY 3.0（要求署名）", "game-icons.net game icons · Creative Commons BY 3.0 (attribution required)"),
                            C("作者：Delapouite、Lorc、Skoll、Sbed、Quoting、Lord Berandas", "Authors: Delapouite, Lorc, Skoll, Sbed, Quoting, Lord Berandas"),
                            C("复制来源地址 · game-icons.net", "Copy source URL · game-icons.net"),
                            source: "https://game-icons.net/"
                        )
                        credit(
                            C("像素城市场景 · Luis Zuno（ansimuz）· CC0 1.0", "Pixel city scenes · Luis Zuno (ansimuz) · CC0 1.0"),
                            C("底图：Synth Cities、Warped City、Warped Miami Synth", "Base map: Synth Cities, Warped City, Warped Miami Synth"),
                            C("复制来源地址 · ansimuz.itch.io", "Copy source URL · ansimuz.itch.io"),
                            source: "https://ansimuz.itch.io/"
                        )
                        Text(hub.text(C("Lucide 图标 · ISC License", "Lucide icons · ISC License")))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(hub.text(C("Lucide Contributors；部分图形源自 Feather · Cole Bemis · MIT License。完整版权与许可声明随图标文件保留。", "Lucide Contributors; some graphics derived from Feather · Cole Bemis · MIT License. Full copyright and license notices are kept with the icon files.")))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(hub.text(C("来源：lucide.dev · 许可：lucide.dev/license", "Source: lucide.dev · License: lucide.dev/license")))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(hub.text(C("龙藏体 Long Cang · SIL Open Font License 1.1", "Long Cang font · SIL Open Font License 1.1")))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(hub.text(C("Copyright 2018 The LongCang Project Authors · 设计：ZhongQi。故事正文所用字体。", "Copyright 2018 The LongCang Project Authors · Design: ZhongQi. The font used for story text.")))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    // proto .member-attr: margin 22 16 8, 12 pt at 1.6 line height.
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.card)
                    .padding(.bottom, CheinSpace.sectionTop + CheinRadius.s - 2)
                    .lineSpacing(AccountMetrics.stackGap)
                    .accountRise(2)
                    }
                }
            }
        }
        .task {
            if let data = L15SettingsSource.data { live = await data.settingsAbout() }
        }
        .task(id: updating) {
            guard updating else { return }
            try? await Task.sleep(for: .seconds(AccountMetrics.busy))
            guard updating else { return }
            updating = false
            withAnimation(CheinMotion.pop) { phase = "normal" }
            hub.say(C("已更新到最新版本", "Updated to the latest version"))
        }
        .task(id: checking) {
            guard checking else { return }
            try? await Task.sleep(for: .seconds(AccountMetrics.busy))
            guard checking else { return }
            checking = false
            hub.say(C("已是最新版本", "Up to date"))
        }
        .modifier(LaneChrome())
        .environmentObject(deck)
        .animation(CheinMotion.push, value: phase)
    }

    /// TestFlight builds only (owner 12-22): the way into the three local games until the play pages link to them.
    @ViewBuilder private var cityGames: some View {
        AccountSectionTitle(title: C("城市游戏 · 仅测试版", "City games · TestFlight only"))
        AccountGroup(rise: 2) {
            ForEach(CheinCityGames.pages, id: \.self) { page in
                AccountRow(title: Self.gameTitle(page), value: Self.gameValue(continues: CheinGamePause.continues(page, paused: pausedGame.pageID)), systemImage: Self.gameSymbol(page), action: {
                    openingGame = page
                })
            }
            if let report = CheinGameReportEntry.sheet, CheinGameReportEntry.canSend() {
                AccountRow(title: C("报告游戏问题", "Report a game problem"), systemImage: "exclamationmark.bubble.fill", action: { reportingGame = true })
                    .sheet(isPresented: $reportingGame) { report(nil, hub.lang) }
            }
        }
        .modifier(CheinPausedGameSwitch(opening: $openingGame, lang: hub.lang) { hub.go(CheinLink.to($0)) })
        .onAppear { pausedGame.refresh() }
    }

    /// Owner decision 12-22: these rows always say 本地试玩, also while the game is paused.
    private static func gameValue(continues: Bool) -> CheinCopy {
        continues ? C("继续 · 本地试玩", "Continue · Local game") : C("本地试玩", "Local game · In Chinese")
    }

    private static func gameTitle(_ page: String) -> CheinCopy {
        switch page {
        case "monopoly": C("城市大富翁", "City Monopoly")
        case "city-fog": C("城市迷雾", "City Mist")
        default: C("城市定向", "City Orienteering")
        }
    }

    private static func gameSymbol(_ page: String) -> String {
        switch page {
        case "monopoly": "building.2.fill"
        case "city-fog": "cloud.fog.fill"
        default: "flag.fill"
        }
    }

    private func credit(_ title: CheinCopy, _ body: CheinCopy, _ button: CheinCopy, source: String) -> some View {
        VStack(alignment: .leading, spacing: AccountMetrics.hair) {
            Text(hub.text(title))
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(hub.text(body))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                copyText(source, said: C("已复制 \(source)", "Copied \(source)"))
            } label: {
                // `.member-attr button`: the copy-source line in the accent colour.
                Text(hub.text(button))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinPaper.accent)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            }
            .buttonStyle(LanePressStyle())
        }
    }

    private func logoTap() {
        taps += 1
        angle = Double(taps) * 30
        hub.pulse(.light)
        if taps >= 5 {
            taps = 0
            hub.say(C("上海城瘾科技有限公司 · 城瘾", "Shanghai Chengyin Technology Co., Ltd. · Chein"))
        }
    }

    private var versionLine: CheinCopy {
        guard live != nil || L15SettingsSource.data != nil else { return C("版本 1.0.0 (1209)", "Version 1.0.0 (1209)") }
        let info = Bundle.main.infoDictionary
        let version = live?.version ?? info?["CFBundleShortVersionString"] as? String
        let build = live?.build ?? info?["CFBundleVersion"] as? String
        guard let version else { return C("版本 —", "Version —") }
        let text = build.map { "\(version) (\($0))" } ?? version
        return C("版本 \(text)", "Version \(text)")
    }

    private var filingLine: CheinCopy? {
        guard let live else {
            // Live data registered but not read yet: no sample filing number.
            if L15SettingsSource.data != nil { return nil }
            return C("网信算备 610113000000000000001 号", "Cyberspace Admin. Algorithm Filing No. 610113000000000000001")
        }
        guard let number = live.filingNumber else { return nil }
        return C(number, number)
    }

    /// Live data is registered: rows must do what they say (also before `live` has loaded).
    private var isLive: Bool { live != nil || L15SettingsSource.data != nil }

    private func privacy() {
        if isLive {
            hub.go(CheinLink.to("legal"), params: ["type": "privacy"])
            return
        }
        deck.dialog(
            C("隐私保护指引", "Privacy Protection Guidelines"),
            message: C("将以系统网页打开《城瘾隐私保护指引》", "Will open the “Chein Privacy Guidelines” in the system browser"),
            confirm: C("打开", "Open"),
            cancel: C("取消", "Cancel")
        ) { hub.say(C("已在浏览器中打开", "Opened in browser")) }
    }

    private func contact() {
        hub.pulse(.light)
        if isLive {
            // No support chat exists for the app yet (`im-chat` needs a conversation id), so the written way is 投诉建议.
            var items: [LaneItem] = [
                LaneItem(title: C("投诉建议", "Feedback")) { hub.go(CheinLink.to("complaint")) }
            ]
            let phone = live?.contactPhone
            if let phone {
                items.append(LaneItem(title: C("拨打 \(phone)", "Call \(phone)")) { callPhone(phone) })
                items.append(LaneItem(title: C("复制客服电话", "Copy support number")) { copyText(phone) })
            }
            if let email = live?.contactEmail {
                items.append(LaneItem(title: C("邮箱支持", "Email support")) { CheinSupportMail.open(email) })
            }
            deck.menu(phone == nil ? C("联系我们", "Contact us") : C("客服时间 9:00–21:00", "Support hours 9:00–21:00"), items)
            return
        }
        deck.menu(C("客服时间 9:00–21:00", "Support hours 9:00–21:00"), [
            LaneItem(title: C("在线客服", "Live support")) { hub.go(CheinLink.to("im-chat"), params: ["name": "城瘾客服"]) },
            LaneItem(title: C("拨打 152 2902 0419", "Call 152 2902 0419")) { hub.say(C("正在呼叫…", "Calling…"), haptic: .light) },
            LaneItem(title: C("复制客服邮箱", "Copy support email")) { hub.say(C("已复制", "Copied")) }
        ])
    }
}

extension AboutScreen {
    fileprivate func callPhone(_ phone: String) {
        guard let url = URL(string: "tel://\(phone)") else { return }
        #if canImport(UIKit)
        UIApplication.shared.open(url)
        #else
        hub.say(C("正在呼叫…", "Calling…"), haptic: .light)
        #endif
    }

    fileprivate func copyText(_ text: String, said: CheinCopy = C("已复制", "Copied")) {
        #if canImport(UIKit)
        UIPasteboard.general.string = text
        #elseif canImport(AppKit)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #endif
        hub.say(said)
    }

    /// The write-a-review page, once the App Store record exists (Info.plist `QuestifyAppStoreID`, digits only).
    nonisolated static func storeReviewURL(appStoreID raw: String?) -> URL? {
        let id = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty, id.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        return URL(string: "itms-apps://apps.apple.com/app/id\(id)?action=write-review")
    }

    nonisolated static var storeReviewURL: URL? {
        storeReviewURL(appStoreID: Bundle.main.object(forInfoDictionaryKey: "QuestifyAppStoreID") as? String)
    }

    fileprivate func rate() {
        guard isLive else {
            hub.say(C("打开 App Store", "Open App Store"), haptic: .light)
            return
        }
        guard let url = Self.storeReviewURL else { return }
        hub.pulse(.light)
        #if canImport(UIKit)
        UIApplication.shared.open(url)
        #endif
    }
}

/// proto .member-about img: assets/member/logo.webp, contained inside the white 22 pt tile.
private struct AboutLogo: View {
    var body: some View {
        CheinPicture("member/logo.webp", mode: .fit)
    }
}

/// QA-414 邮箱支持: a mailto link with the address only (no subject, no body).
enum CheinSupportMail {
    static func url(_ address: String) -> URL? {
        let clean = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        var parts = URLComponents()
        parts.scheme = "mailto"
        parts.path = clean
        return parts.url
    }

    @MainActor static func open(_ address: String) {
        guard let url = url(address) else { return }
        #if canImport(UIKit)
        UIApplication.shared.open(url)
        #elseif canImport(AppKit)
        NSWorkspace.shared.open(url)
        #endif
    }
}
