import CheinDesign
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

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    var body: some View {
        AccountScreen(ground: .settings) {
            AccountNav()
            ScrollView {
                if phase == "normal" || phase == "update" {
                AccountLargeTitle(title: C("关于", "About"))
                VStack(spacing: AccountMetrics.tight) {
                    Button(action: logoTap) {
                        AboutLogo()
                            .padding(AccountMetrics.tight)
                            .frame(width: AccountMetrics.personPhoto, height: AccountMetrics.personPhoto)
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
                    Text(hub.text(C("版本 1.0.0 (1209)", "Version 1.0.0 (1209)")))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                    Text(hub.text(C("网信算备 610113000000000000001 号", "Cyberspace Admin. Algorithm Filing No. 610113000000000000001")))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, CheinSpace.side)
                }
                .frame(maxWidth: .infinity)
                .padding(.bottom, CheinSpace.sectionTop)
                .accountRise(0)
                if phase == "update" {
                    ZStack(alignment: .trailing) {
                        LaneBanner(
                            text: C("发现新版本 1.0.1", "New version 1.0.1 available"),
                            actionTitle: C("更新", "Update")
                        ) {
                            guard !updating else { return }
                            updating = true
                        }
                        if updating {
                            ProgressView()
                                .tint(CheinColor.textSecondary)
                                .padding(.trailing, CheinSpace.side * 2)
                                .allowsHitTesting(false)
                        }
                    }
                    .padding(.bottom, CheinSpace.side)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
                AccountGroup(rise: 1) {
                    AccountRow(title: C("用户服务协议", "Terms of Service"), systemImage: "doc.text", action: { hub.go(CheinLink.to("legal"), params: ["type": "service"]) })
                    AccountRow(title: C("隐私保护指引", "Privacy Protection Guidelines"), systemImage: "doc.text", action: privacy)
                    AccountRow(title: C("联系我们", "Contact us"), systemImage: "headphones", action: contact)
                    ZStack(alignment: .trailing) {
                        AccountRow(title: C("检查更新", "Check for updates"), value: C("已是最新", "Up to date"), systemImage: "arrow.clockwise", action: {
                            guard !checking else { return }
                            checking = true
                        })
                        if checking {
                            ProgressView()
                                .tint(CheinColor.textSecondary)
                                .padding(.trailing, CheinSpace.side + CheinHit.minimum)
                                .allowsHitTesting(false)
                        }
                    }
                    AccountRow(title: C("去 App Store 评分", "Rate on the App Store"), systemImage: "star", action: {
                        hub.say(C("打开 App Store", "Open App Store"), haptic: .light)
                    })
                }
                VStack(alignment: .leading, spacing: AccountMetrics.tight) {
                    Text(hub.text(C("素材署名", "Asset credits")))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                    credit(
                        C("game-icons.net 游戏图标 · Creative Commons BY 3.0（要求署名）", "game-icons.net game icons · Creative Commons BY 3.0 (attribution required)"),
                        C("作者：Delapouite、Lorc、Skoll、Sbed、Quoting、Lord Berandas", "Authors: Delapouite, Lorc, Skoll, Sbed, Quoting, Lord Berandas"),
                        C("复制来源地址 · game-icons.net", "Copy source URL · game-icons.net"),
                        C("已复制 https://game-icons.net/", "Copied https://game-icons.net/")
                    )
                    credit(
                        C("像素城市场景 · Luis Zuno（ansimuz）· CC0 1.0", "Pixel city scenes · Luis Zuno (ansimuz) · CC0 1.0"),
                        C("底图：Synth Cities、Warped City、Warped Miami Synth", "Base map: Synth Cities, Warped City, Warped Miami Synth"),
                        C("复制来源地址 · ansimuz.itch.io", "Copy source URL · ansimuz.itch.io"),
                        C("已复制 https://ansimuz.itch.io/", "Copied https://ansimuz.itch.io/")
                    )
                    Text(hub.text(C("Lucide 图标 · ISC License", "Lucide icons · ISC License")))
                        .font(.chein(.footnote, weight: .semibold))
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
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(hub.text(C("Copyright 2018 The LongCang Project Authors · 设计：ZhongQi。故事正文所用字体。", "Copyright 2018 The LongCang Project Authors · Design: ZhongQi. The font used for story text.")))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(CheinSpace.side)
                .padding(.bottom, CheinSpace.sectionTop)
                .accountRise(2)
                }
            }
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

    private func credit(_ title: CheinCopy, _ body: CheinCopy, _ button: CheinCopy, _ outcome: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: AccountMetrics.hair) {
            Text(hub.text(title))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(hub.text(body))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                hub.say(outcome)
            } label: {
                Text(hub.text(button))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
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
            hub.say(C("西安吾令文化传媒有限公司 · 城瘾", "Xi’an Wuling Culture Media Co., Ltd. · Chein"))
        }
    }

    private func privacy() {
        deck.dialog(
            C("隐私保护指引", "Privacy Protection Guidelines"),
            message: C("将以系统网页打开《城瘾隐私保护指引》", "Will open the “Chein Privacy Guidelines” in the system browser"),
            confirm: C("打开", "Open"),
            cancel: C("取消", "Cancel")
        ) { hub.say(C("已在浏览器中打开", "Opened in browser")) }
    }

    private func contact() {
        hub.pulse(.light)
        deck.menu(C("客服时间 9:00–21:00", "Support hours 9:00–21:00"), [
            LaneItem(title: C("在线客服", "Live support")) { hub.go(CheinLink.to("im-chat"), params: ["name": "城瘾客服"]) },
            LaneItem(title: C("拨打 152 2902 0419", "Call 152 2902 0419")) { hub.say(C("正在呼叫…", "Calling…"), haptic: .light) },
            LaneItem(title: C("复制客服邮箱", "Copy support email")) { hub.say(C("已复制", "Copied")) }
        ])
    }
}

private struct AboutLogo: View {
    var body: some View {
        #if canImport(UIKit)
        if let image = UIImage(data: Data(base64Encoded: AboutLogo.data) ?? Data()) {
            Image(uiImage: image).resizable().scaledToFit()
        } else {
            AboutLogo.mark
        }
        #elseif canImport(AppKit)
        if let image = NSImage(data: Data(base64Encoded: AboutLogo.data) ?? Data()) {
            Image(nsImage: image).resizable().scaledToFit()
        } else {
            AboutLogo.mark
        }
        #else
        AboutLogo.mark
        #endif
    }

    private static var mark: some View {
        CheinMark()
            .stroke(CheinColor.primaryText, style: StrokeStyle(lineWidth: AccountMetrics.tight, lineCap: .round))
    }

    static let data = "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"
}

private struct CheinMark: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addArc(
            center: CGPoint(x: rect.midX, y: rect.midY),
            radius: min(rect.width, rect.height) * 0.34,
            startAngle: .degrees(40),
            endAngle: .degrees(320),
            clockwise: false
        )
        return path
    }
}

private struct LaneBanner: View {
    @EnvironmentObject private var hub: AccountHub
    enum Tone { case info, success, failure }
    var tone: Tone = .info
    let text: CheinCopy
    var actionTitle: CheinCopy?
    var action: (() -> Void)?

    var body: some View {
        let ink = tone == .failure ? CheinColor.destructive : (tone == .success ? CheinColor.success : CheinColor.accent)
        let wash = (tone == .failure ? CheinColor.sealInk : ink).opacity(0.14)
        HStack(alignment: .center, spacing: AccountMetrics.tight) {
            Image(systemName: tone == .failure ? "exclamationmark.triangle" : (tone == .success ? "checkmark.circle" : "info.circle"))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(ink)
            Text(hub.text(text))
                .font(.chein(.footnote))
                .foregroundStyle(ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let actionTitle, let action {
                Button(action: action) {
                    Text(hub.text(actionTitle))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .buttonStyle(LanePressStyle())
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, AccountMetrics.tight)
        .background(wash, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }
}
