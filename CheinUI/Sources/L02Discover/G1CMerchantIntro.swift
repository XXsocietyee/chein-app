import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute
#if canImport(UIKit)
import UIKit
#endif

// `merchant-intro` 成为商家 (proto/integrated-1218 home-search/zzz-a1-1219f.js, merchant side → LIGHT).
// Owner decision 3: an intro that links to the mini-program; the four-step form is gone from the app. 审核中 / 未通过 /
// 已入驻 / 俱乐部移交 show status only. System bar (back, share), system scroll, system sheet and alerts.

/// One palette for the whole page: the light merchant roles.
private let m = CheinPalette.merchant

struct G1CMerchantIntro: View {
    let state: String
    /// The player app (hosted, Release): the intro only. Sign-up still happens in the 城瘾 mini-program, so the primary
    /// button copies the mini-program name and opens WeChat (as the old mini-program box did); the status states,
    /// 认领已有门店, the share link to the merchant page and the mini-program sheet are preview-only.
    var release = false
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.l02Pushed) private var pushed
    @Environment(\.cheinPushedPage) private var hostPushed
    @State private var mpSheet = false
    @State private var info: G1CMIInfo?
    @State private var handover: String?
    @State private var retrying = false
    @State private var mode: String?
    @Environment(\.openURL) private var openURL
    /// Release: the name 城瘾 was copied (and whether WeChat opened).
    @State private var copied = false
    @State private var weChatMissing = false

    private static let miniProgramName = "城瘾"

    /// The catalog still lists the removed wizard states; they land on the intro (or 审核中 after a submit).
    private var current: String {
        // QA-544: a US player has no way into the WeChat mini-program, so the intro offers nothing there.
        if release && CheinRoutePrice.market() == "US" { return "closed" }
        if release { return "normal" }
        let raw = mode ?? state
        switch raw {
        case "step1", "step2", "step3", "step4", "submitting", "failed": return "normal"
        case "success": return "applied"
        default: return raw
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                hero
                content
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .ignoresSafeArea(edges: .top)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // QA-150: inside a stack the empty dock (loading, error, applied) takes no height.
            VStack(spacing: 0) { dock }
        }
        .background(m.ground.ignoresSafeArea())
        .navigationTitle("")
        .l02TitleMode(large: false)
        .toolbar {
            if !pushed && !hostPushed {
                ToolbarItem(placement: .l02Lead) { CheinBackButton { if release { leave() } else { session.pop() } } }
            }
            // The share link points at the merchant apply page, which the player release gates: preview only.
            if !release, let link = CheinShareLink.link("pages/merchant/apply/index"), let url = URL(string: link) {
                ToolbarItem(placement: .l02Trail) {
                    ShareLink(item: url, subject: Text(G1CMICopy.title.text(lang))) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(m.textPrimary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .contentShape(Circle())
                    }
                    .accessibilityLabel(Text(CheinCopy(zh: "分享", en: "Share").text(lang)))
                }
            }
        }
        .cheinSheet(isPresented: $mpSheet) {
            G1CMIMiniProgramSheet()
                .environmentObject(session)
                .cheinMerchantSide()
        }
        .alert(
            Text(info?.title ?? ""),
            isPresented: Binding(get: { info != nil }, set: { if !$0 { info = nil } }),
            presenting: info
        ) { _ in
            Button(CheinCopy(zh: "好", en: "OK").text(lang)) { info = nil }
        } message: { item in
            Text(item.message)
        }
        .alert(
            Text(CheinCopy(zh: "移交「\(handover ?? "")」？", en: "Hand over “\(handover ?? "")”?").text(lang)),
            isPresented: Binding(get: { handover != nil }, set: { if !$0 { handover = nil } })
        ) {
            Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) { handover = nil }
            Button(CheinCopy(zh: "选择成员", en: "Choose member").text(lang)) {
                handover = nil
                session.say(CheinCopy(zh: "已发出移交请求", en: "Handover request sent"), lang)
            }
        } message: {
            Text(CheinCopy(zh: "选一位成员接任主理人。", en: "Pick a member to take over as host.").text(lang))
        }
    }

    // MARK: - hero (`.a1-mhero` 340 pt picture fading into the ground, `.a1-mtitle` over its foot)

    private var hero: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPicture(L02Pic.shop)
                .frame(maxWidth: .infinity)
                .frame(height: 340)
                .clipped()
                .overlay {
                    LinearGradient(
                        stops: [
                            .init(color: m.ground.opacity(0), location: 0.45),
                            .init(color: m.ground, location: 1)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(G1CMICopy.title.text(lang))
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(m.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text(CheinCopy(zh: "让你的店成为城市据点", en: "Make your shop a city spot").text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(m.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, G1CMIMetric.side)
            .padding(.top, -64)
        }
    }

    // MARK: - states

    @ViewBuilder
    private var content: some View {
        switch current {
        case "loading":
            // Reference merchant-intro@loading: one white card with three skeleton rows (block + two lines).
            VStack(spacing: 0) {
                ForEach(0..<3, id: \.self) { _ in
                    // Blocks in the raised cream: the kit block fills `surface`, which is the card itself here.
                    HStack(spacing: 12) {
                        RoundedRectangle(cornerRadius: 10, style: .continuous).fill(m.raised).frame(width: 40, height: 40)
                        VStack(alignment: .leading, spacing: 8) {
                            RoundedRectangle(cornerRadius: 4, style: .continuous).fill(m.raised).frame(width: 150, height: 12)
                            RoundedRectangle(cornerRadius: 4, style: .continuous).fill(m.raised).frame(width: 100, height: 10)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: CheinSealMetric.row)
                }
            }
            .background(m.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, G1CMIMetric.side)
            .padding(.top, CheinSealMetric.section)
            .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
        case "error":
            G1CUnavailable(
                symbol: "wifi.slash",
                title: CheinCopy(zh: "商户入驻加载失败", en: "Couldn't load merchant sign-up").text(lang),
                detail: CheinCopy(zh: "检查网络后重试", en: "Check your connection and try again").text(lang),
                actionTitle: L02Copy.retry.text(lang),
                busy: retrying,
                palette: m
            ) { retry() }
        case "closed":
            G1CUnavailable(
                symbol: "storefront",
                title: CheinCopy(zh: "商家入驻暂未在你的地区开放", en: "Merchant sign-up isn't open in your region").text(lang),
                actionTitle: L02Copy.back.text(lang),
                palette: m
            ) { leave() }
        case "applied", "has-clubs":
            statusBlock(word: G1CMICopy.inReview, tone: m.warning, done: 1, cur: 1)
            if current == "has-clubs" { handoverBlock }
            group {
                G1CMIList([
                    G1CMIRow(id: "notify", lead: .icon("bell.fill", G1CMIMetric.stone), title: CheinCopy(zh: "通知", en: "Notifications").text(lang),
                             subtitle: CheinCopy(zh: "审核结果会发到这里", en: "Review results arrive here").text(lang), dense: true) {
                        session.open(CheinLink.to("notifications"))
                    }
                ])
            }
        case "rejected":
            statusBlock(word: CheinCopy(zh: "未通过", en: "Not approved"), tone: m.accent, done: 2, cur: 2)
            group(title: CheinCopy(zh: "原因", en: "Reason")) {
                G1CMIList([
                    G1CMIRow(id: "reason", lead: .icon("exclamationmark.triangle.fill", m.accent),
                             title: G1CMISample.reason.text(lang),
                             subtitle: CheinCopy(zh: "重新上传清晰完整的照片", en: "Upload a clear, complete photo again").text(lang),
                             chevron: false, dense: true)
                ])
            }
        case "approved":
            statusBlock(word: CheinCopy(zh: "已入驻", en: "Live"), tone: m.success, done: 3, cur: -1)
            // The sample stop m1 is a dead end with live data: preview only.
            if !release && L02Live.data == nil {
                group {
                    G1CMIList([
                        G1CMIRow(id: "poi", lead: .icon("mappin.and.ellipse", m.success), title: CheinCopy(zh: "我的据点页", en: "My spot page").text(lang), dense: true) {
                            session.open(CheinLink.to("poi-detail"), item: "m1")
                        }
                    ])
                }
            }
        default:
            intro
        }
    }

    /// Normal / signed-out: four benefit tiles, 入驻流程, 常见问题.
    private var intro: some View {
        VStack(alignment: .leading, spacing: 0) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(G1CMICopy.benefits, id: \.title.zh) { item in
                    benefitTile(item)
                }
            }
            .padding(.horizontal, G1CMIMetric.side)
            .padding(.top, CheinSealMetric.section)
            G1CMIHeader(CheinCopy(zh: "入驻流程", en: "How it works").text(lang))
            G1CMITimeline(steps: G1CMICopy.flow.map { ($0.0.text(lang), $0.1.text(lang)) }, done: 0, cur: -1)
                .padding(.horizontal, G1CMIMetric.side)
            group(title: CheinCopy(zh: "常见问题", en: "FAQ")) {
                G1CMIList(G1CMICopy.faq.enumerated().map { index, pair in
                    G1CMIRow(id: "faq.\(index)", title: pair.0.text(lang), dense: true, plainTitle: true) {
                        info = G1CMIInfo(title: pair.0.text(lang), message: pair.1.text(lang))
                    }
                })
            }
        }
    }

    private func benefitTile(_ item: G1CMIBenefit) -> some View {
        Button {
            info = G1CMIInfo(title: item.title.text(lang), message: item.detail.text(lang))
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                Image(systemName: item.symbol)
                    .font(.chein(.body, weight: .semibold))
                    // The tile keeps its size, so its symbol stops growing before the tile's edge.
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
                    .foregroundStyle(m.primaryText)
                    .frame(width: 34, height: 34)
                    .background(item.tint, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .accessibilityHidden(true)
                Spacer(minLength: 16)
                Text(item.title.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(m.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
            .background(m.surface, in: RoundedRectangle(cornerRadius: CheinSealMetric.group, style: .continuous))
            .shadow(color: m.textPrimary.opacity(0.05), radius: 1, y: 1)
            .contentShape(RoundedRectangle(cornerRadius: CheinSealMetric.group, style: .continuous))
        }
        .buttonStyle(CheinSealPressStyle())
    }

    /// 入驻申请: the shop row with its status dot, then the three-step review timeline.
    @ViewBuilder
    private func statusBlock(word: CheinCopy, tone: Color, done: Int, cur: Int) -> some View {
        G1CMIHeader(CheinCopy(zh: "入驻申请", en: "Application").text(lang))
        G1CMIList([
            G1CMIRow(id: "shop", lead: .picture(L02Pic.merchantNode), title: G1CMISample.shop.text(lang),
                     subtitle: G1CMISample.address.text(lang),
                     dot: (word.text(lang), tone), chevron: false)
        ])
        G1CMITimeline(steps: G1CMISample.review(done: done, cur: cur).map { ($0.0.text(lang), $0.1.text(lang)) }, done: done, cur: cur)
            .padding(.horizontal, G1CMIMetric.side)
            .padding(.top, 16)
    }

    /// has-clubs: 俱乐部移交 — the live club can be handed over, the one in review cannot yet.
    private var handoverBlock: some View {
        group(title: nil, header: CheinCopy(zh: "俱乐部移交", en: "Club handover"),
              foot: CheinCopy(zh: "商家账号生效前，须完成俱乐部移交", en: "Hand over your clubs before the merchant account goes live")) {
            G1CMIList(G1CMISample.clubs.map { club in
                G1CMIRow(
                    id: "club." + club.name.zh,
                    lead: .picture(club.picture),
                    title: club.name.text(lang),
                    dot: (club.status.text(lang), club.live ? m.success : m.warning),
                    dotBelow: true,
                    value: club.live ? CheinCopy(zh: "移交", en: "Hand over").text(lang) : nil,
                    chevron: club.live
                ) {
                    if club.live {
                        handover = club.name.text(lang)
                    } else {
                        session.say(CheinCopy(zh: "审核通过后才能移交", en: "You can hand over after approval"), lang)
                    }
                }
            })
        }
    }

    private func group<Content: View>(title: CheinCopy? = nil, header: CheinCopy? = nil, foot: CheinCopy? = nil, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let header { G1CMIHeader(header.text(lang)) } else { Color.clear.frame(height: CheinSealMetric.section) }
            if let title {
                Text(title.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(m.textSecondary)
                    .padding(.horizontal, G1CMIMetric.side + 16)
                    .padding(.bottom, 8)
                    .accessibilityAddTraits(.isHeader)
            }
            content()
            if let foot {
                Text(foot.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(m.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, G1CMIMetric.side + 16)
                    .padding(.top, 8)
            }
        }
    }

    // MARK: - dock (`.a1-mdock`: primary 在小程序中申请 + secondary 认领已有门店)

    @ViewBuilder
    private var dock: some View {
        switch current {
        case "loading", "error", "applied", "has-clubs", "closed":
            EmptyView()
        default:
            VStack(spacing: 10) {
                switch current {
                case "signed-out":
                    G1CMIPrimary(title: CheinCopy(zh: "登录后申请", en: "Sign in to apply").text(lang)) { session.open(CheinLink.to("login")) }
                case "rejected":
                    G1CMIPrimary(title: CheinCopy(zh: "在小程序中修改", en: "Edit in the mini-program").text(lang)) { mpSheet = true }
                case "approved":
                    G1CMIPrimary(title: CheinCopy(zh: "打开商家小程序", en: "Open the merchant mini-program").text(lang), symbol: "storefront") { mpSheet = true }
                default:
                    if release {
                        G1CMIPrimary(title: G1CMICopy.apply.text(lang)) { openMiniProgram() }
                        if copied {
                            Text((weChatMissing
                                  ? CheinCopy(zh: "已复制「城瘾」。没有打开微信，请手动打开微信搜索。", en: "Copied 城瘾. WeChat didn't open; open WeChat and search for it.")
                                  : CheinCopy(zh: "已复制「城瘾」，在微信搜索框粘贴即可", en: "Copied 城瘾. Paste it into WeChat search.")).text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(m.textSecondary)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity)
                                .accessibilityIdentifier("merchant.intro.copied")
                        }
                    } else {
                        G1CMIPrimary(title: G1CMICopy.apply.text(lang)) { mpSheet = true }
                        G1CMIPrimary(title: CheinCopy(zh: "认领已有门店", en: "Claim an existing shop").text(lang), secondary: true) { mpSheet = true }
                    }
                }
            }
            .padding(.horizontal, G1CMIMetric.side)
            .padding(.top, 16)
            .padding(.bottom, 8)
            // The kit fade follows the merchant palette (`.cheinMerchantSide()` on the page in Merchant.swift).
            .cheinBottomFade(overlapping: 16)
        }
    }

    /// Release 在小程序中申请: copy the mini-program name and open WeChat; the line below the button says what happened.
    private func openMiniProgram() {
        G1CMIPasteboard.copy(Self.miniProgramName)
        copied = true
        weChatMissing = false
        guard let url = URL(string: "weixin://") else { weChatMissing = true; return }
        openURL(url) { accepted in weChatMissing = !accepted }
    }

    private func leave() {
        if session.stack.count > 1 {
            session.pop()
        } else {
            CheinRoute.exitRoute()
        }
    }

    private func retry() {
        guard !retrying else { return }
        retrying = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            retrying = false
            withAnimation(CheinMotion.push) { mode = "normal" }
        }
    }
}

// MARK: - 在小程序中申请 sheet (`mi-mp`: WeChat code card, 打开微信小程序 / 复制链接)

private struct G1CMIMiniProgramSheet: View {
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var confirm = false
    @State private var copied = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    VStack(spacing: 0) {
                        Image(systemName: "qrcode")
                            .font(.chein(.largeTitle))
                            .imageScale(.large)
                            .foregroundStyle(m.success)
                            .frame(width: 168, height: 168)
                            .background(m.ground, in: Circle())
                            .padding(.bottom, 14)
                            .accessibilityHidden(true)
                        Text(CheinCopy(zh: "城瘾 · 商家入驻", en: "Chein · Merchant sign-up").text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(m.textPrimary)
                        Text(CheinCopy(zh: "微信扫码，或直接打开", en: "Scan with WeChat, or open it directly").text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(m.textSecondary)
                            .padding(.top, 4)
                    }
                    .multilineTextAlignment(.center)
                    .padding(.vertical, 22)
                    .padding(.horizontal, 20)
                    .frame(maxWidth: .infinity)
                    .background(m.surface, in: RoundedRectangle(cornerRadius: CheinSealMetric.hero, style: .continuous))
                    .accessibilityElement(children: .combine)
                    VStack(spacing: 8) {
                        G1CMIPrimary(title: CheinCopy(zh: "打开微信小程序", en: "Open WeChat mini-program").text(lang)) { confirm = true }
                        if let link = CheinShareLink.link("pages/merchant/apply/index") {
                            G1CMIPrimary(title: CheinCopy(zh: "复制链接", en: "Copy link").text(lang), secondary: true) {
                                G1CMIPasteboard.copy(link)
                                copied += 1
                                session.say(CheinCopy(zh: "链接已复制", en: "Link copied"), lang)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 20)
            }
            .navigationTitle(G1CMICopy.apply.text(lang))
            .l02TitleMode(large: false)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(CheinCopy(zh: "关闭", en: "Close").text(lang)) { dismiss() }
                        .foregroundStyle(m.textPrimary)
                }
            }
        }
        .cheinHaptic(.success, trigger: copied)
        .alert(Text(CheinCopy(zh: "打开“微信”？", en: "Open “WeChat”?").text(lang)), isPresented: $confirm) {
            Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
            Button(CheinCopy(zh: "打开", en: "Open").text(lang)) {
                guard let url = URL(string: "weixin://") else { return }
                openURL(url) { accepted in
                    session.say(accepted
                        ? CheinCopy(zh: "正在打开微信小程序", en: "Opening the WeChat mini-program")
                        : CheinCopy(zh: "没有找到微信", en: "WeChat isn't installed"), lang)
                }
            }
        }
    }
}

private enum G1CMIPasteboard {
    static func copy(_ text: String) {
        #if os(iOS)
        UIPasteboard.general.string = text
        #endif
    }
}

// MARK: - light A1 pieces

private enum G1CMIMetric {
    /// The A1 page margin (CheinSealMetric.side).
    static let side = CheinSealMetric.side
    /// `.a1-row .li` stone tile (通知).
    static let stone = CheinSealTone.tileStone
}

private struct G1CMIInfo: Identifiable {
    let title: String
    let message: String
    var id: String { title }
}

private struct G1CMIBenefit {
    let symbol: String
    let tint: Color
    let title: CheinCopy
    let detail: CheinCopy
}

/// Fixed page copy (the intro's own words, not sample data).
private enum G1CMICopy {
    static let title = CheinCopy(zh: "成为商家", en: "Become a merchant")
    static let apply = CheinCopy(zh: "在小程序中申请", en: "Apply in the mini-program")
    static let inReview = CheinCopy(zh: "审核中", en: "In review")
    static let benefits: [G1CMIBenefit] = [
        .init(symbol: "map.fill", tint: CheinSealTone.tileJade, title: CheinCopy(zh: "出现在玩家地图上", en: "Show up on players' maps"),
              detail: CheinCopy(zh: "入驻后，你的店会作为据点出现在附近玩家的地图和主题里。", en: "Once you join, your shop appears as a spot on nearby players' maps and in themes.")),
        .init(symbol: "point.topleft.down.curvedto.point.bottomright.up", tint: m.accent, title: CheinCopy(zh: "成为主题的一站", en: "Become a stop on a theme"),
              detail: CheinCopy(zh: "主题作者可以把你的店编进路线，玩家沿着路线走到你店门口。", en: "Theme authors can put your shop on a route, and players walk it to your door.")),
        .init(symbol: "ticket.fill", tint: CheinSealTone.tileGold, title: CheinCopy(zh: "到店核销", en: "Redeem in store"),
              detail: CheinCopy(zh: "玩家到店出示核销码，你在商家端扫码核销。", en: "Players show a code in store; you scan it in the merchant app.")),
        .init(symbol: "sparkles", tint: CheinPaper.categoryTints[2], title: CheinCopy(zh: "到店数据", en: "Visit data"),
              detail: CheinCopy(zh: "到访、核销、评价都在商家端。", en: "Visits, redemptions and reviews are all in the merchant app."))
    ]
    static let flow: [(CheinCopy, CheinCopy)] = [
        (CheinCopy(zh: "在小程序中提交", en: "Submit in the mini-program"), CheinCopy(zh: "店铺、营业执照", en: "Shop, business license")),
        (CheinCopy(zh: "资料初审", en: "Initial review"), CheinCopy(zh: "1–3 个工作日", en: "1–3 business days")),
        (CheinCopy(zh: "入驻", en: "Go live"), CheinCopy(zh: "出现在玩家地图上", en: "Show up on players' maps"))
    ]
    static let faq: [(CheinCopy, CheinCopy)] = [
        (CheinCopy(zh: "入驻要收费吗？", en: "Does joining cost anything?"),
         CheinCopy(zh: "入驻免费。玩家在你店里核销的权益，按与主题作者约定的方式结算。", en: "Joining is free. Perks players redeem at your shop are settled as agreed with the theme author.")),
        (CheinCopy(zh: "主理人可以申请吗？", en: "Can hosts apply?"),
         CheinCopy(zh: "可以，但商家账号生效前须完成俱乐部移交。", en: "Yes, but hand over your clubs before the merchant account goes live.")),
        (CheinCopy(zh: "审核要多久？", en: "How long is the review?"),
         CheinCopy(zh: "资料初审一般 1–3 个工作日，结果会出现在通知里。", en: "The initial review usually takes 1–3 business days; the result appears in Notifications.")),
        (CheinCopy(zh: "在哪里管理店铺？", en: "Where do I manage my shop?"),
         CheinCopy(zh: "门店、核销和数据都在城瘾商家小程序里。", en: "Shops, redemptions and data are all in the Chein merchant mini-program."))
    ]
}

/// Prototype application record for the status states. Only reached on the standalone prototype path
/// (`L02MerchantAccess.preview`); the hosted app (`release`) is always the intro and never shows these.
private enum G1CMISample {
    static let shop = CheinCopy(zh: "河畔咖啡", en: "Riverside Coffee")
    static let address = CheinCopy(zh: "静安区南苏州路 1247 号", en: "1247 South Suzhou Road, Jing'an")
    static let reason = CheinCopy(zh: "营业执照照片不清晰", en: "The business license photo is unclear")
    struct Club {
        let name: CheinCopy
        let status: CheinCopy
        let live: Bool
        let picture: String
    }
    static let clubs: [Club] = [
        .init(name: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), status: CheinCopy(zh: "已生效", en: "Active"), live: true, picture: "club_apply_hero.jpg"),
        .init(name: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), status: CheinCopy(zh: "审核中", en: "In review"), live: false, picture: "shanghai-slice.jpg")
    ]

    static func review(done: Int, cur: Int) -> [(CheinCopy, CheinCopy)] {
        [
            (CheinCopy(zh: "提交申请", en: "Submitted"), CheinCopy(zh: "12月11日 21:04", en: "Dec 11 21:04")),
            (CheinCopy(zh: "资料初审", en: "Initial review"), cur == 1 ? CheinCopy(zh: "预计 1–3 个工作日", en: "About 1–3 business days") : CheinCopy(zh: "12月12日 10:20", en: "Dec 12 10:20")),
            (CheinCopy(zh: "审核结果", en: "Result"), done >= 3 ? CheinCopy(zh: "已入驻", en: "Live") : done == 2 ? CheinCopy(zh: "未通过", en: "Not approved") : CheinCopy(zh: "等待中", en: "Waiting"))
        ]
    }
}

/// `.a1-head` on the light side: 22 pt bold, 32 pt above, 12 below.
private struct G1CMIHeader: View {
    let title: String
    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title)
            .font(.chein(.title2, weight: .bold))
            .foregroundStyle(m.textPrimary)
            .accessibilityAddTraits(.isHeader)
            .padding(.horizontal, G1CMIMetric.side)
            .padding(.top, CheinSealMetric.section)
            .padding(.bottom, 12)
    }
}

/// `.a1-cta` (54 pt ink capsule) and `.btn.secondary` (50 pt raised capsule) on the light side.
private struct G1CMIPrimary: View {
    let title: String
    var symbol: String? = nil
    var secondary = false
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: 8) {
                if let symbol {
                    Image(systemName: symbol).accessibilityHidden(true)
                }
                Text(title)
            }
            .font(.chein(.body, weight: .semibold))
            .foregroundStyle(secondary ? m.textPrimary : m.primaryText)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, minHeight: secondary ? 50 : CheinSealMetric.cta)
            .background(secondary ? m.secondaryButton : m.primaryFill, in: Capsule())
            .overlay { if secondary { Capsule().strokeBorder(m.separator, lineWidth: 0.5) } }
            .contentShape(Capsule())
        }
        .buttonStyle(CheinSealPressStyle())
        .cheinHaptic(secondary ? .light : .medium, trigger: taps)
    }
}

/// `.a1-tl`: numbered discs joined by a hairline; done = jade check, current = accent.
private struct G1CMITimeline: View {
    let steps: [(String, String)]
    let done: Int
    let cur: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .top, spacing: 14) {
                    disc(index)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(step.0)
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(m.textPrimary)
                        Text(step.1)
                            .font(.chein(.subhead))
                            .foregroundStyle(m.textSecondary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 12)
                .background(alignment: .topLeading) {
                    if index < steps.count - 1 {
                        Rectangle()
                            .fill(m.separator)
                            .frame(width: 1.5)
                            .padding(.top, 40)
                            .padding(.bottom, -12)
                            .padding(.leading, 12.25)
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background(m.surface, in: RoundedRectangle(cornerRadius: CheinSealMetric.group, style: .continuous))
    }

    private func disc(_ index: Int) -> some View {
        let isDone = index < done
        let isCur = index == cur
        return ZStack {
            Circle().fill(isDone ? m.success : isCur ? m.accent : m.raised)
            if isDone {
                Image(systemName: "checkmark")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(m.primaryText)
            } else {
                Text("\(index + 1)")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(isCur ? m.primaryText : m.textSecondary)
            }
        }
        .frame(width: 26, height: 26)
        // u3-allin-1226: a fixed disc caps its digit at .xxxLarge so AX5 does not spill it out of the circle.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityHidden(true)
    }
}

private struct G1CMIRow: Identifiable {
    enum Lead {
        case picture(String)
        case icon(String, Color)
        case none
    }

    let id: String
    var lead: Lead = .none
    let title: String
    var subtitle: String? = nil
    var dot: (String, Color)? = nil
    /// Status dot as the subtitle line (club rows) instead of the trailing value.
    var dotBelow = false
    var value: String? = nil
    var chevron = true
    var dense = false
    /// `.a1-row.dn .tx b`: regular weight.
    var plainTitle = false
    var action: (() -> Void)? = nil
}

/// `.a1-list` on the light side: card rows with hairlines inset past the leading media.
private struct G1CMIList: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let rows: [G1CMIRow]
    init(_ rows: [G1CMIRow]) { self.rows = rows }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                Group {
                    if let action = row.action {
                        Button(action: action) { label(row) }
                            .buttonStyle(G1CMIRowPress())
                    } else {
                        label(row).accessibilityElement(children: .combine)
                    }
                }
                .overlay(alignment: .top) {
                    if index > 0 {
                        m.separator.frame(height: 0.5).padding(.leading, inset(row))
                    }
                }
            }
        }
        .background(m.surface, in: RoundedRectangle(cornerRadius: CheinSealMetric.group, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: CheinSealMetric.group, style: .continuous))
        .padding(.horizontal, G1CMIMetric.side)
    }

    private func inset(_ row: G1CMIRow) -> CGFloat {
        switch row.lead {
        case .picture: return 86
        case .icon: return 60
        case .none: return 16
        }
    }

    private func label(_ row: G1CMIRow) -> some View {
        HStack(spacing: 14) {
            switch row.lead {
            case .picture(let path):
                CheinPicture(path)
                    .frame(width: 56, height: 56)
                    .background(m.raised)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityHidden(true)
            case .icon(let symbol, let tint):
                Image(systemName: symbol)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(m.primaryText)
                    .frame(width: 30, height: 30)
                    .background(tint, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .accessibilityHidden(true)
            case .none:
                EmptyView()
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(row.title)
                    .font(.chein(.body, weight: row.plainTitle ? .regular : .semibold))
                    .foregroundStyle(m.textPrimary)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                if let subtitle = row.subtitle {
                    Text(subtitle)
                        .font(.chein(.subhead))
                        .foregroundStyle(m.textSecondary)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                }
                if row.dotBelow, let dot = row.dot { G1CMIDot(word: dot.0, tone: dot.1) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !row.dotBelow, let dot = row.dot { G1CMIDot(word: dot.0, tone: dot.1) }
            if let value = row.value {
                Text(value)
                    .font(.chein(.subhead))
                    .foregroundStyle(m.textSecondary)
                    .lineLimit(1)
            }
            if row.chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(m.textTertiary.opacity(0.8))
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: row.dense ? CheinSealMetric.denseRow : CheinSealMetric.row, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// `.a1-dot` on the light side.
private struct G1CMIDot: View {
    let word: String
    let tone: Color

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(tone).frame(width: 7, height: 7).accessibilityHidden(true)
            Text(word)
                .font(.chein(.footnote))
                .foregroundStyle(m.textSecondary)
                .lineLimit(1)
        }
        .fixedSize()
    }
}

private struct G1CMIRowPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? m.textPrimary.opacity(0.06) : Color.clear)
    }
}

#Preview("成为商家") {
    L02DiscoverScreen(pageID: "merchant-intro")
}

#Preview("成为商家 · 审核中") {
    L02DiscoverScreen(pageID: "merchant-intro", state: "has-clubs")
}
