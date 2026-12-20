import SwiftUI
import CheinDesign
import CheinRoute
#if canImport(UIKit)
import UIKit
#endif

/// Merchant side is always light (OWNER-DECISIONS #12, proto `a1-skin-1219f.js` A1.light = ['merchant-intro']):
/// inside this file `CheinColor` resolves to the light merchant roles of the one palette.
private enum CheinColor {
    private static let m = CheinPalette.merchant
    static let accent = m.accent
    static let destructive = m.destructive
    static let ground = m.ground
    static let primaryFill = m.primaryFill
    static let primaryText = m.primaryText
    static let sealInk = m.seal
    static let secondaryFill = m.systemFillStrong
    static let success = m.success
    static let surface = m.surface
    static let raised = m.raised
    static let textPrimary = m.textPrimary
    static let textSecondary = m.textSecondary
    static let textTertiary = m.textTertiary
    static let warning = m.warning
}

/// PlayerLaunch hides onboarding in the player app. Only the standalone prototype owns a draft.
enum L02MerchantAccess {
    case hidden, preview

    init(hosted: Bool) { self = hosted ? .hidden : .preview }

    func previewState(_ state: String) -> String? { self == .preview ? state : nil }
    func showsNotice(page: String) -> Bool { self == .preview || page != "merchant-intro" }
    var publishIndex: Int { self == .preview ? 4 : 3 }
}

extension EnvironmentValues {
    var l02MerchantAccess: L02MerchantAccess { L02MerchantAccess(hosted: cheinSessionPage != nil) }
}

struct L02MerchantIntro: View {
    let state: String
    @Environment(\.l02MerchantAccess) private var access

    var body: some View {
        if let previewState = access.previewState(state) {
            L02MerchantPreview(state: previewState)
                .cheinMerchantSide()
        } else {
            // QA-160 (OWNER-DECISIONS-1219 #3): merchant onboarding and the back-office stay in the mini-program for v1;
            // the live app shows an intro that links there instead of the home feed.
            L02MerchantMiniProgramIntro()
                .cheinMerchantSide()
        }
    }
}

/// 成为商家 / 切换到商家端 in the player app: says where merchant work happens (城瘾小程序), copies the mini-program
/// name and opens WeChat. No application data is collected here.
private struct L02MerchantMiniProgramIntro: View {
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.openURL) private var openURL
    @State private var copied = false
    @State private var weChatMissing = false

    private static let miniProgramName = "城瘾"

    var body: some View {
        ScrollView {
            VStack(spacing: CheinSpace.side) {
                L02MIStateBox(
                    symbol: "storefront",
                    title: CheinCopy(zh: "商家入驻与经营在城瘾小程序完成", en: "Merchant sign-up and management happen in the Chein mini program").text(lang),
                    detail: CheinCopy(zh: "在微信里搜索「城瘾」小程序，进入 我的 › 设置 › 成为商家 提交入驻申请。审核通过后，店铺经营也在小程序商家端完成。", en: "In WeChat, search for the 城瘾 mini program and go to Me › Settings › Become a merchant to apply. Once approved, you run your shop from the mini program's merchant side.").text(lang),
                    actionTitle: CheinCopy(zh: "复制小程序名称并打开微信", en: "Copy the name and open WeChat").text(lang)
                ) {
                    openMiniProgram()
                }
                if copied {
                    Text((weChatMissing
                          ? CheinCopy(zh: "已复制「城瘾」。没有打开微信，请手动打开微信搜索。", en: "Copied 城瘾. WeChat didn't open; open WeChat and search for it.")
                          : CheinCopy(zh: "已复制「城瘾」，在微信搜索框粘贴即可", en: "Copied 城瘾. Paste it into WeChat search.")).text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .l02Wrap()
                        .padding(.horizontal, CheinSpace.side)
                        .accessibilityIdentifier("merchant.intro.copied")
                }
            }
            .padding(.top, CheinSpace.sectionTop)
        }
        .l02SNBar(CheinCopy(zh: "成为商家", en: "Become a merchant").text(lang), large: false, onBack: leave)
        .l02Screen()
    }

    private func openMiniProgram() {
        #if canImport(UIKit) && !os(watchOS)
        UIPasteboard.general.string = Self.miniProgramName
        #endif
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
}

/// `merchant-intro` — 成为商家 (proto home-search/merchant.js, which overrides the feed.js explainer, plus the
/// zz-fix.js illustration and the "why is 继续 disabled" note). Full-bleed intro → 4-step wizard → 提交成功
/// with a review timeline → status mode (审核中 / 未通过 / 已通过) and the 主理人身份处理 block (has-clubs).
private struct L02MerchantPreview: View {
    @Environment(\.l02Pushed) private var pushed
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinRootTab) private var rootTab
    @Environment(\.dynamicTypeSize) private var typeSize
    @StateObject private var draft: L02MerchantDraft
    @State private var mode: String
    @State private var sheet: Sheet?
    @State private var menu: PhotoMenu?
    @State private var dialog: Dialog?
    @State private var rechecking = false
    /// proto `<label class="mi-row">`: tapping anywhere on the row focuses its input.
    @FocusState private var focus: String?
    @State private var nextTaps = 0
    @State private var failTaps = 0
    @State private var doneTaps = 0
    @State private var pickTaps = 0
    @State private var dropTaps = 0

    init(state: String) {
        self.state = state
        _mode = State(initialValue: state)
        _draft = StateObject(wrappedValue: L02MerchantDraft(state: state))
    }

    private enum Sheet: String, Identifiable {
        case industry, hours, place, claim
        var id: String { rawValue }
    }

    private enum PhotoMenu: Equatable {
        case license
        case brand(Int?)
    }

    private struct Dialog: Equatable {
        let title: CheinCopy
        let message: CheinCopy
        let confirm: CheinCopy
        let claim: Bool
    }

    private static let hintInk = CheinColor.textPrimary.opacity(0.72)
    private static let wizardStates: Set<String> = ["step2", "step3", "step4", "failed", "submitting"]
    private static let statusStates: Set<String> = ["applied", "rejected", "approved", "has-clubs"]

    private var step: Int {
        switch mode {
        case "step1": return 1
        case "step2": return 2
        case "step3": return 3
        case "step4", "submitting", "failed": return 4
        default: return 0
        }
    }

    // MARK: body

    var body: some View {
        ZStack {
            if mode != "normal" { CheinAmbientGround() }
            page
                .id(mode)
                .transition(.opacity)
            menuLayer
            dialogLayer
        }
        .animation(CheinMotion.pop, value: dialog)
        .l02Screen()
        .sheet(item: $sheet) { kind in
            sheetBody(kind)
                .environment(\.cheinLang, lang)
                .environmentObject(session)
        }
        .task(id: mode) {
            guard mode == "submitting" else { return }
            try? await Task.sleep(nanoseconds: L02Timing.beat * 2)
            guard !Task.isCancelled, mode == "submitting" else { return }
            doneTaps += 1
            go("success")
        }
        .cheinHaptic(.medium, trigger: nextTaps)
        .cheinHaptic(.error, trigger: failTaps)
        .cheinHaptic(.success, trigger: doneTaps)
        .cheinHaptic(.selection, trigger: pickTaps)
        .cheinHaptic(.warning, trigger: dropTaps)
    }

    // merchant.js places the CTA just below shorter steps. Keep it pinned for typing and large text.
    private var inlineStatus: Bool {
        ["applied", "approved", "rejected"].contains(mode) && typeSize <= .large
    }

    private var inlineCTA: Bool {
        inlineStatus || ((step == 2 || step == 3) && focus == nil && typeSize <= .large)
    }

    @ViewBuilder
    private var page: some View {
        if mode == "normal" {
            intro
        } else {
            ScrollView {
                // Keep the wizard and status branches out of the surrounding scroll view’s generic type.
                AnyView(content)
                    .padding(.bottom, inlineCTA ? 0 : CheinSpace.side)
                if inlineCTA {
                    // merchant.js appends 28 pt below the description or 60 pt below the photo grid.
                    cta.padding(.top, inlineStatus || step == 2 ? 28 : 60)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .l02SNBar(navTitle?.text(lang) ?? "", large: false, onBack: leave)
            .safeAreaInset(edge: .bottom, spacing: 0) { if !inlineCTA { cta } }
        }
    }

    // MARK: navigation

    /// proto `P.nav.setState` — a cross-fade to the new state; render() resets / fills the model like the proto.
    private func go(_ next: String) {
        if next == "normal" || (next == "step1" && !Self.wizardStates.contains(mode)) {
            draft.blank()
        }
        if (Self.wizardStates.contains(next) || Self.statusStates.contains(next) || next == "success"), draft.name.isEmpty {
            draft.fill()
        }
        withAnimation(CheinMotion.push) { mode = next }
    }

    private func leave() {
        if session.stack.count > 1 {
            session.pop()
        } else {
            goHome()
        }
    }

    /// proto `data-tab="home"`.
    private func goHome() {
        withAnimation(CheinMotion.push) {
            session.stack = [L02Frame(id: CheinLink.to("home-feed"), state: "normal")]
        }
    }

    private var navTitle: CheinCopy? {
        if mode == "success" { return CheinCopy(zh: "提交成功", en: "Submitted") }
        if ["applied", "rejected", "approved"].contains(mode) { return CheinCopy(zh: "审核状态", en: "Review status") }
        return nil
    }

    @ViewBuilder
    private var content: some View {
        switch mode {
        case "loading": loading
        case "error": errorBox
        case "signed-out": signedOut
        case "success": success
        case "applied", "rejected", "approved", "has-clubs": status
        default: wizard
        }
    }

    // MARK: loading / error / signed-out

    private var loading: some View {
        VStack(spacing: CheinRadius.s) {
            L02MISkeleton()
            L02MISkeleton()
            L02MISkeleton()
            Text(CheinCopy(zh: "正在确认申请资格", en: "Confirming request eligibility").text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .l02Wrap()
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
        .accessibilityElement(children: .combine)
    }

    private var errorBox: some View {
        L02MIStateBox(
            symbol: "exclamationmark.triangle",
            title: CheinCopy(zh: "暂时无法确认申请状态", en: "Can't confirm request status right now").text(lang),
            detail: CheinCopy(zh: "网络没连上，检查后重新检查", en: "No connection. Check and try again").text(lang),
            actionTitle: CheinCopy(zh: "重新检查", en: "Recheck").text(lang),
            busy: rechecking
        ) {
            rechecking = true
            Task {
                try? await Task.sleep(nanoseconds: L02Timing.beat * 2)
                rechecking = false
                doneTaps += 1
                go("normal")
            }
        }
    }

    private var signedOut: some View {
        L02MIStateBox(
            symbol: "person",
            title: CheinCopy(zh: "登录后申请商家入驻", en: "Log in to apply as a merchant").text(lang),
            detail: CheinCopy(zh: "入驻后你的店会出现在附近玩家的地图和主题里", en: "Once you join, your shop appears on nearby players' maps and in themes").text(lang),
            actionTitle: CheinCopy(zh: "登录", en: "Log in").text(lang)
        ) {
            session.open(CheinLink.to("login"))
        }
    }

    // MARK: intro (normal)

    private var intro: some View {
        // The illustration and its scrim are a background of the content column (never a sizing sibling), so the
        // column alone decides the page frame — the native review shot of this page came back blank (12-13 wave 6).
        VStack(alignment: .leading, spacing: 0) {
            // proto `nav.clear`: the back button is a round glass button over the hero.
            HStack {
                if !pushed { L02MIGlassBack(label: L02Copy.back.text(lang)) { leave() } }
                Spacer(minLength: 0)
            }
            // `.intro .t`: 800 34/1.25, 150 pt from the top of the screen (under the 106-pt clear nav), 20-pt sides.
            Text(CheinCopy(zh: "把你的店\n放进玩家的路线里", en: "Put your shop\non players' routes").text(lang))
                .font(.chein(.largeTitle, weight: .heavy))
                .foregroundStyle(CheinColor.textPrimary)
                .lineSpacing(CheinRadius.xs)
                .l02Wrap()
                .padding(.horizontal, CheinRadius.xs / 2)
                .padding(.top, CheinSpace.hit)
                .accessibilityAddTraits(.isHeader)
                .l02miRise()
            Spacer(minLength: CheinSpace.side)
            introFoot
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.xs * 0.75)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            ZStack {
                L02MIStreet()
                LinearGradient(
                    stops: [
                        .init(color: CheinColor.ground.opacity(0.55), location: 0),
                        .init(color: CheinColor.ground.opacity(0.05), location: 0.3),
                        .init(color: CheinColor.ground.opacity(0.2), location: 0.55),
                        .init(color: CheinColor.ground, location: 0.92)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
        }
    }

    private var introFoot: some View {
        VStack(spacing: CheinRadius.s + CheinRadius.xs / 4) {
            CheinButton(CheinCopy(zh: "开始入驻", en: "Get started").text(lang)) {
                go("step1")
            }
            .l02miRise(0.1)
            Button {
                pickTaps += 1
                sheet = .claim
            } label: {
                Text(CheinCopy(zh: "门店已在城瘾上线？认领已有门店", en: "Store already on Chein? Claim an existing store").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .l02Wrap()
                    .padding(.horizontal, CheinRadius.xs)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L02MIPress())
        }
    }

    // MARK: wizard

    private var wizard: some View {
        VStack(alignment: .leading, spacing: 0) {
            wizardHead
            stepBody
                .l02miRise()
        }
    }

    private var wizardHead: some View {
        let label = L02MerchantCopy.steps[max(step, 1) - 1]
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(CheinCopy(zh: "商家入驻", en: "Merchant sign-up").text(lang))
                Spacer(minLength: CheinSpace.side)
                Text("\(step) / 4").monospacedDigit()
            }
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary.opacity(0.85))
            .padding(.bottom, CheinRadius.xs + CheinRadius.xs / 4)
            L02MIProgress(step: step)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(CheinCopy(zh: "商家入驻，第 \(step) 步，共 4 步，\(label.zh)", en: "Merchant sign-up, step \(step) of 4, \(label.en)").text(lang)))
                .accessibilityValue(Text("\(step) / 4"))
            Text(L02MerchantCopy.heads[max(step, 1) - 1].text(lang))
                .font(.chein(.title1, weight: .bold))
                .lineSpacing(2)
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
                .padding(.top, CheinSpace.titleToContent - CheinRadius.xs / 4)
                .padding(.bottom, CheinRadius.xs * 0.75)
                .accessibilityAddTraits(.isHeader)
            if step < 4 { legend }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs * 0.75)
        .padding(.bottom, CheinSpace.side + CheinRadius.xs / 2)
    }

    private var legend: some View {
        let text: Text = lang == .en
            ? Text("*").foregroundColor(CheinColor.destructive) + Text(" Required")
            : Text("标 ") + Text("*").foregroundColor(CheinColor.destructive) + Text(" 的是必填")
        return text
            .font(.chein(.footnote))
            .foregroundColor(Self.hintInk)
            .accessibilityLabel(Text(CheinCopy(zh: "标星号的是必填", en: "Fields marked * are required").text(lang)))
    }

    @ViewBuilder
    private var stepBody: some View {
        switch step {
        case 1: step1
        case 2: step2
        case 3: step3
        default: step4
        }
    }

    private var step1: some View {
        group {
            inputRow("name", CheinCopy(zh: "店铺名称", en: "Shop name"), CheinCopy(zh: "品牌名称", en: "Brand name"), \.name, max: 30)
            L02MIRule()
            tapRow("industry", CheinCopy(zh: "行业类型", en: "Industry"), draft.industryText(lang), CheinCopy(zh: "选择行业", en: "Choose industry"), .industry)
            L02MIRule()
            inputRow("phone", CheinCopy(zh: "联系电话", en: "Phone"), CheinCopy(zh: "11位手机号", en: "11-digit mobile number"), \.phone, max: 13, phone: true)
        }
    }

    private var step2: some View {
        VStack(alignment: .leading, spacing: 0) {
            group {
                tapRow("address", CheinCopy(zh: "店铺地址", en: "Shop address"), L02MIText.value(draft.address, lang), CheinCopy(zh: "点击选择位置", en: "Tap to pick a location"), .place)
                L02MIRule()
                tapRow("hours", CheinCopy(zh: "经营时间", en: "Opening hours"), draft.hoursText(lang), CheinCopy(zh: "点击设置营业日与时段", en: "Tap to set open days and hours"), .hours)
            }
            groupTitle(CheinCopy(zh: "店铺介绍", en: "Shop description"))
            group { descBox }
        }
    }

    private var descBox: some View {
        VStack(alignment: .trailing, spacing: CheinRadius.xs / 2) {
            TextField(
                "",
                text: field(\.desc, key: "desc", max: 200),
                prompt: Text(CheinCopy(zh: "介绍你的品牌、特色产品或服务，让用户快速了解你。", en: "Introduce your brand, signature products or services so users get to know you quickly.").text(lang)).foregroundColor(Self.hintInk),
                axis: .vertical
            )
            .font(.chein(.subhead))
            .lineSpacing(4)
            .foregroundStyle(CheinColor.textPrimary)
            .lineLimit(4...)
            .focused($focus, equals: "desc")
            .frame(maxWidth: .infinity, minHeight: 102, alignment: .topLeading)
            .contentShape(Rectangle())
            .simultaneousGesture(TapGesture().onEnded { focus = "desc" })
            .accessibilityLabel(Text(CheinCopy(zh: "店铺介绍", en: "Shop description").text(lang)))
            Text("\(draft.display(\.desc, lang).count) / 200")
                .font(.chein(.caption))
                .monospacedDigit()
                .foregroundStyle(Self.hintInk)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s + CheinRadius.xs / 4)
        .padding(.bottom, CheinRadius.s)
    }

    private var step3: some View {
        VStack(alignment: .leading, spacing: 0) {
            group { licenseRow }
            foot(CheinCopy(zh: "请拍摄完整、清晰的营业执照正本或副本，信息需与店铺名称一致。", en: "Photograph the full license (original or copy). Details must match the shop name."))
            groupTitle(CheinCopy(zh: "品牌形象图（选填）", en: "Brand photos (optional)"))
            group { brandGrid }
            foot(CheinCopy(zh: "最多 6 张，会展示在你的据点页顶部。", en: "Up to 6 photos, shown at the top of your spot page."))
        }
    }

    private var licenseRow: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: CheinRadius.s) {
                labeled(CheinCopy(zh: "营业执照", en: "Business license"), bad: draft.errors["license"] != nil)
                Spacer(minLength: CheinRadius.s)
                // proto: while uploading the tile shows only the spinner, even over an existing license
                tile(busy: draft.uploading == "license", filled: draft.license && draft.uploading != "license" ? 0 : nil, license: true) {
                    openMenu(.license)
                }
                .frame(width: L02MIMetric.box, height: L02MIMetric.box)
                .accessibilityLabel(Text((draft.license
                    ? CheinCopy(zh: "营业执照，长按更换或删除", en: "Business license, long-press to replace or delete")
                    : CheinCopy(zh: "上传营业执照，必填", en: "Upload business license (required)")).text(lang)))
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s + CheinRadius.xs / 4)
            errorLine("license")
        }
    }

    private var brandGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.s * 5 / 6), count: 3), spacing: CheinRadius.s * 5 / 6) {
            ForEach(Array(draft.brand.enumerated()), id: \.offset) { index, seed in
                tile(busy: false, filled: seed, license: false) { openMenu(.brand(index)) }
                    .aspectRatio(1, contentMode: .fit)
                    .accessibilityLabel(Text(CheinCopy(zh: "品牌形象图 \(index + 1)", en: "Brand photo \(index + 1)").text(lang)))
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
            if draft.uploading == "brand" {
                tile(busy: true, filled: nil, license: false) {}
                    .aspectRatio(1, contentMode: .fit)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
            if draft.brand.count < 6 {
                tile(busy: false, filled: nil, license: false) { openMenu(.brand(nil)) }
                    .aspectRatio(1, contentMode: .fit)
                    .accessibilityLabel(Text(CheinCopy(zh: "添加品牌形象图", en: "Add a brand photo").text(lang)))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s + CheinRadius.xs / 4)
        .animation(CheinMotion.pop, value: draft.brand)
        .animation(CheinMotion.pop, value: draft.uploading)
    }

    /// proto `.mi-box`: 96 pt dashed upload tile; spinner while uploading; the picked photo once uploaded.
    private func tile(busy: Bool, filled: Int?, license: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                if let filled {
                    L02MIPhoto(index: filled, license: license)
                        .transition(.opacity)
                } else {
                    CheinColor.secondaryFill.opacity(0.15)
                    if !busy {
                        Image(systemName: "plus")
                            .font(.chein(.title2, weight: .regular))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                }
                if busy {
                    // proto `.mi-box .spin`: a white spinner on the dashed tile (no dimming layer)
                    ProgressView().tint(CheinColor.textPrimary)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipShape(CheinRadius.continuous(CheinRadius.s))
            .overlay {
                // `.mi-box{border:1.5px dashed rgba(255,255,255,.28)}` — kept around a picked photo too
                CheinRadius.continuous(CheinRadius.s)
                    .strokeBorder(CheinColor.textTertiary, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            }
            .contentShape(CheinRadius.continuous(CheinRadius.s))
        }
        .buttonStyle(L02MIPress(scale: 0.95))
        .disabled(busy)
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.45).onEnded { _ in
            if filled != nil, !busy { action() }
        })
    }

    private var step4: some View {
        VStack(alignment: .leading, spacing: 0) {
            group {
                kv(CheinCopy(zh: "店铺名称", en: "Shop name"), draft.display(\.name, lang))
                L02MIRule()
                kv(CheinCopy(zh: "行业类型", en: "Industry"), draft.industryText(lang))
                L02MIRule()
                kv(CheinCopy(zh: "联系电话", en: "Phone"), draft.phone)
                L02MIRule()
                kv(CheinCopy(zh: "店铺地址", en: "Shop address"), L02MIText.value(draft.address, lang))
                L02MIRule()
                kv(CheinCopy(zh: "营业时间", en: "Business hours"), draft.hoursText(lang))
                L02MIRule()
                kv(CheinCopy(zh: "店铺介绍", en: "Shop description"), draft.display(\.desc, lang))
            }
            previewMedia
            groupTitle(CheinCopy(zh: "经营者实名", en: "Owner verification"))
            VStack(spacing: 0) {
                inputRow("realName", CheinCopy(zh: "真实姓名", en: "Real name"), CheinCopy(zh: "与身份证一致", en: "Matches your ID card"), \.realName, max: 20, inset: CheinRadius.xs / 2)
                L02MIRule()
                inputRow("idCard", CheinCopy(zh: "身份证号", en: "ID number"), CheinCopy(zh: "18 位", en: "18 digits"), \.idCard, max: 18, inset: CheinRadius.xs / 2)
            }
            .padding(.horizontal, CheinSpace.side)
            consent
            errorLine("consent")
            if mode == "failed" { failedBanner }
        }
    }

    @ViewBuilder
    private var previewMedia: some View {
        if draft.license {
            groupTitle(CheinCopy(zh: "营业执照", en: "Business license"))
            group {
                L02MIPhoto(index: 0, license: true)
                    .aspectRatio(L02MIMetric.licenseRatio, contentMode: .fit)
                    .clipShape(CheinRadius.continuous(CheinRadius.xs))
                    .padding(CheinRadius.s)
                    .accessibilityLabel(Text(CheinCopy(zh: "营业执照", en: "Business license").text(lang)))
            }
        }
        if !draft.brand.isEmpty {
            groupTitle(CheinCopy(zh: "品牌形象图", en: "Brand photos"))
            group {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.s * 5 / 6), count: 3), spacing: CheinRadius.s * 5 / 6) {
                    ForEach(Array(draft.brand.enumerated()), id: \.offset) { _, seed in
                        L02MIPhoto(index: seed)
                            .aspectRatio(1, contentMode: .fit)
                            .clipShape(CheinRadius.continuous(CheinRadius.s))
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.s + CheinRadius.xs / 4)
            }
        }
    }

    private var consent: some View {
        Button {
            pickTaps += 1
            withAnimation(CheinMotion.glass) {
                draft.consent.toggle()
                draft.errors["consent"] = nil
            }
        } label: {
            HStack(alignment: .top, spacing: CheinRadius.s * 5 / 6) {
                ZStack {
                    Circle()
                        .strokeBorder(draft.consent ? CheinColor.accent : CheinColor.textTertiary, lineWidth: 1.5)
                        .background(Circle().fill(draft.consent ? CheinColor.accent : Color.clear))
                    Image(systemName: "checkmark")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .opacity(draft.consent ? 1 : 0)
                }
                .frame(width: CheinSpace.titleToContent - CheinRadius.xs / 2, height: CheinSpace.titleToContent - CheinRadius.xs / 2)
                .padding(.top, 1)
                Text(CheinCopy(zh: "同意向城瘾提供真实姓名与身份证号，仅用于发布人身份核验，不对外展示", en: "I agree to give Chein my real name and ID number, used only to verify the publisher's identity and never shown publicly").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.leading)
                    .lineSpacing(CheinRadius.xs / 4)
                    .l02Wrap()
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: CheinHit.minimum, alignment: .top)
            .contentShape(Rectangle())
        }
        .buttonStyle(L02MIPress(scale: 0.99))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s + CheinRadius.xs / 4)
        .accessibilityAddTraits(draft.consent ? .isSelected : [])
    }

    private var failedBanner: some View {
        HStack(alignment: .center, spacing: CheinRadius.xs) {
            Image(systemName: "exclamationmark.triangle")
                .font(.chein(.subhead))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                Text(CheinCopy(zh: "申请暂未提交", en: "Application not submitted").text(lang))
                    .font(.chein(.footnote, weight: .bold))
                    .l02Wrap()
                Text(CheinCopy(zh: "网络中断，资料已保留，点「重新提交」再试一次。", en: "Network lost. Your details are saved — tap \u{201C}Resubmit\u{201D} to try again.").text(lang))
                    .font(.chein(.footnote))
                    .l02Wrap()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(CheinColor.destructive)
        .padding(.horizontal, CheinRadius.s + CheinRadius.xs / 4)
        .padding(.vertical, CheinRadius.s)
        .background(CheinColor.destructive.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .accessibilityElement(children: .combine)
        .l02miRise()
    }

    // MARK: rows

    private func group<C: View>(@ViewBuilder _ rows: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 0) { rows() }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface.opacity(0.72), in: CheinRadius.continuous(CheinRadius.m))
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinRadius.xs)
    }

    /// proto `.mi-gt{margin:24px 32px 8px}`; the default top assumes the 8 pt bottom of the group above.
    private func groupTitle(_ title: CheinCopy, top: CGFloat = CheinSpace.titleToContent - CheinRadius.xs) -> some View {
        Text(title.text(lang))
            .font(.chein(.footnote))
            .foregroundStyle(Self.hintInk)
            .l02Wrap()
            .padding(.horizontal, CheinSpace.side * 2)
            .padding(.top, top)
            .padding(.bottom, CheinRadius.xs)
            .accessibilityAddTraits(.isHeader)
    }

    private func foot(_ copy: CheinCopy) -> some View {
        Text(copy.text(lang))
            .font(.chein(.footnote))
            .foregroundStyle(Self.hintInk)
            .l02Wrap()
            .padding(.horizontal, CheinSpace.side * 2)
            .padding(.top, CheinRadius.xs * 0.75 - CheinRadius.xs)
    }

    private func labeled(_ label: CheinCopy, bad: Bool, required: Bool = true) -> some View {
        HStack(spacing: CheinRadius.xs / 4) {
            Text(label.text(lang))
                .font(.chein(.subhead, weight: .medium))
                .foregroundStyle(bad ? CheinColor.destructive : CheinColor.textPrimary)
            if required {
                Text("*")
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.destructive)
                    .accessibilityLabel(Text(CheinCopy(zh: "必填", en: "Required").text(lang)))
            }
        }
        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
        .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
        .frame(minWidth: L02MIMetric.label, alignment: .leading)
    }

    /// proto `inRow`: label + right-aligned input; editing clears that field's error (proto `delete M.errors[k]`).
    private func field(_ path: ReferenceWritableKeyPath<L02MerchantDraft, String>, key: String, max: Int) -> Binding<String> {
        Binding(
            get: { draft.display(path, lang) },
            set: { value in
                draft.sampleFields.remove(path)
                draft[keyPath: path] = String(value.prefix(max))
                if draft.errors[key] != nil { draft.errors[key] = nil }
            }
        )
    }

    private var rowLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs))
            : AnyLayout(HStackLayout(spacing: CheinRadius.s))
    }

    private func inputRow(_ key: String, _ label: CheinCopy, _ placeholder: CheinCopy, _ path: ReferenceWritableKeyPath<L02MerchantDraft, String>, max: Int, phone: Bool = false, inset: CGFloat = CheinSpace.side) -> some View {
        let bad = draft.errors[key] != nil
        return VStack(alignment: .leading, spacing: 0) {
            rowLayout {
                labeled(label, bad: bad)
                TextField("", text: field(path, key: key, max: max), prompt: Text(placeholder.text(lang)).foregroundColor(CheinColor.textPrimary.opacity(0.68)))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.trailing)
                    .l02miPhoneKeyboard(phone)
                    .autocorrectionDisabled()
                    .focused($focus, equals: key)
                    .submitLabel(.next)
                    .accessibilityLabel(Text(label.text(lang) + CheinCopy(zh: "，必填", en: ", required").text(lang)))
            }
            .padding(.horizontal, inset)
            .padding(.vertical, CheinRadius.s)
            .frame(minHeight: CheinSpace.cta)
            .contentShape(Rectangle())
            .onTapGesture { focus = key }
            errorLine(key, inset: inset)
        }
    }

    /// proto `tapRow`: label, wrapping value (or placeholder), chevron; opens the field's sheet.
    private func tapRow(_ key: String, _ label: CheinCopy, _ value: String, _ placeholder: CheinCopy, _ target: Sheet) -> some View {
        let bad = draft.errors[key] != nil
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                pickTaps += 1
                sheet = target
            } label: {
                rowLayout {
                    labeled(label, bad: bad)
                    HStack(spacing: CheinRadius.s) {
                        Text(value.isEmpty ? placeholder.text(lang) : value)
                            .font(.chein(.subhead))
                            .foregroundStyle(value.isEmpty ? CheinColor.textPrimary.opacity(0.68) : CheinColor.textPrimary)
                            .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
                            .lineSpacing(2)
                            .l02Wrap()
                            .frame(maxWidth: .infinity, alignment: typeSize.isAccessibilitySize ? .leading : .trailing)
                        Image(systemName: "chevron.right")
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary.opacity(0.68))
                            .accessibilityHidden(true)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.s)
                .frame(minHeight: CheinSpace.cta)
                .contentShape(Rectangle())
            }
            .buttonStyle(L02MIPress(scale: 1, wash: true))
            errorLine(key)
        }
    }

    @ViewBuilder
    private func errorLine(_ key: String, inset: CGFloat = CheinSpace.side) -> some View {
        if let error = draft.errors[key] {
            HStack(spacing: CheinRadius.xs * 0.75) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.chein(.caption))
                Text(error.text(lang)).l02Wrap()
            }
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.destructive)
            .padding(.horizontal, inset)
            .padding(.bottom, CheinRadius.s)
            .transition(.opacity.combined(with: .move(edge: .top)))
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isStaticText)
        }
    }

    /// proto `kv`: key column, value right-aligned and wrapping.
    private func kv(_ key: CheinCopy, _ value: String) -> some View {
        // Keep "description" intact in the English review without taking space from Chinese addresses.
        let keyWidth = step == 4 && lang == .en ? L02MIMetric.label : L02MIMetric.key
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: CheinSpace.side))
        return layout {
            Text(key.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary.opacity(0.85))
                .lineSpacing(3)
                .l02Wrap()
                .frame(width: typeSize.isAccessibilitySize ? nil : keyWidth, alignment: .leading)
            Text(value.isEmpty ? "—" : value)
                .font(.chein(.subhead, weight: .medium))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
                .lineSpacing(4)
                .l02Wrap()
                .frame(maxWidth: .infinity, alignment: typeSize.isAccessibilitySize ? .leading : .trailing)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, inlineStatus || step == 4 ? 15 : CheinRadius.s + 1)
        .accessibilityElement(children: .combine)
    }

    // MARK: bottom CTA (proto `.cta`: sticky, fades the content under it)

    @ViewBuilder
    private var cta: some View {
        if step > 0 {
            wizardCTA
        } else if mode == "success" {
            ctaBox {
                CheinButton(CheinCopy(zh: "返回首页", en: "Back to home").text(lang)) {
                    if let rootTab { rootTab("home", nil, nil) } else { goHome() }
                }
            }
        } else if Self.statusStates.contains(mode) {
            ctaBox { statusAction }
        }
    }

    private func ctaBox<C: View>(@ViewBuilder _ inner: () -> C) -> some View {
        VStack(spacing: CheinRadius.xs) { inner() }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side + CheinRadius.xs / 4)
            .background(
                LinearGradient(
                    stops: [.init(color: CheinColor.ground.opacity(0), location: 0), .init(color: CheinColor.ground, location: 0.4)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea(edges: .bottom)
            )
    }

    private var ctaTitle: String {
        if step < 4 { return CheinCopy(zh: "继续", en: "Continue").text(lang) }
        if mode == "failed" { return CheinCopy(zh: "重新提交", en: "Resubmit").text(lang) }
        return CheinCopy(zh: "提交申请", en: "Submit request").text(lang)
    }

    private var wizardCTA: some View {
        let can = draft.canNext(step)
        let busy = mode == "submitting"
        return ctaBox {
            if !can && step < 4 { whyNote }
            Button { advance() } label: {
                L02MIPillLabel(title: ctaTitle, busy: busy, dim: !can)
            }
            .buttonStyle(L02MIPress(scale: 0.98))
            .disabled(busy)
            .accessibilityHint(Text(can ? "" : CheinCopy(zh: "填完带 * 的项目就能继续", en: "Fill in the fields marked * to continue").text(lang)))
            .animation(CheinMotion.glass, value: can)
        }
    }

    /// zz-fix.js `.mi-why`: explains why 继续 is not ready yet.
    private var whyNote: some View {
        let star = Text("*").bold().foregroundColor(CheinColor.destructive)
        let line: Text = lang == .en
            ? Text("Fill in the fields marked ") + star + Text(" to continue")
            : Text("填完带 ") + star + Text(" 的项目就能继续")
        return HStack(spacing: CheinRadius.xs * 0.75) {
            Image(systemName: "info.circle")
                .font(.chein(.footnote))
                .accessibilityHidden(true)
            line.font(.chein(.footnote))
        }
        .foregroundColor(CheinColor.textSecondary)
        .frame(maxWidth: .infinity)
        .transition(.opacity)
    }

    /// proto `data-mi-act="next"`: invalid → every missing field shows its error at once; valid → next step / submit.
    private func advance() {
        let current = step
        guard draft.canNext(current) else {
            withAnimation(CheinMotion.glass) { draft.errors = draft.missing(current) }
            failTaps += 1
            return
        }
        draft.errors = [:]
        nextTaps += 1
        go(current == 4 ? "submitting" : "step\(current + 1)")
    }

    // MARK: success

    private var success: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(spacing: CheinRadius.s + CheinRadius.xs / 4) {
                Image(systemName: "checkmark")
                    .font(.chein(.largeTitle, weight: .semibold))
                    .foregroundStyle(CheinColor.success)
                    .frame(width: L02MIMetric.ring, height: L02MIMetric.ring)
                    .background(CheinColor.success.opacity(0.16), in: Circle())
                    .l02miPopIn()
                    .accessibilityHidden(true)
                Text(CheinCopy(zh: "你的申请已提交", en: "Application submitted").text(lang))
                    .font(.chein(.title2, weight: .heavy))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .l02Wrap()
                Text(CheinCopy(zh: "资料初审一般 1–3 个工作日，结果会出现在通知中心", en: "First review takes 1–3 business days; results appear in Notifications").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .l02Wrap()
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
            .padding(.bottom, CheinSpace.titleToContent + CheinRadius.xs / 4)
            .accessibilityElement(children: .combine)
            group {
                kv(CheinCopy(zh: "店铺名称", en: "Shop name"), draft.display(\.name, lang))
                L02MIRule()
                kv(CheinCopy(zh: "联系电话", en: "Phone"), draft.phone)
            }
            .padding(.bottom, CheinRadius.xs / 2)
            L02MITimeline(rows: [
                .init(title: CheinCopy(zh: "提交申请", en: "Submit request"), detail: CheinCopy(zh: "已提交", en: "Submitted"), kind: "done"),
                .init(title: CheinCopy(zh: "资料初审", en: "Initial review of info"), detail: CheinCopy(zh: "审核团队审核中", en: "Under review"), kind: "cur"),
                .init(title: CheinCopy(zh: "资质核验", en: "Verification"), detail: CheinCopy(zh: "等待上一步完成", en: "Waiting for the previous step"), kind: ""),
                .init(title: CheinCopy(zh: "审核结果", en: "Review result"), detail: CheinCopy(zh: "等待上一步完成", en: "Waiting for the previous step"), kind: "")
            ])
            .l02miRise(0.1)
        }
    }

    // MARK: status (applied / rejected / approved / has-clubs)

    private var statusKind: String { mode == "has-clubs" ? "applied" : mode }

    private var status: some View {
        VStack(alignment: .leading, spacing: 0) {
            if mode == "has-clubs" { handover }
            // proto `margin-top:8px`; after the hand-over card its 12 pt bottom margin wins (margins collapse).
            groupTitle(CheinCopy(zh: "商家入驻申请", en: "Merchant application"), top: mode == "has-clubs" ? 0 : CheinRadius.xs)
            statusCard
            group {
                kv(CheinCopy(zh: "店铺名称", en: "Shop name"), draft.display(\.name, lang))
                L02MIRule()
                kv(CheinCopy(zh: "联系电话", en: "Phone"), draft.phone)
                L02MIRule()
                kv(CheinCopy(zh: "店铺地址", en: "Shop address"), L02MIText.value(draft.address, lang))
            }
            .padding(.bottom, CheinRadius.s)
            L02MITimeline(rows: statusRows)
        }
        .l02miRise()
    }

    private var statusCard: some View {
        let kind = statusKind
        let chip: L02MIStatusChip
        let text: CheinCopy
        switch kind {
        case "rejected":
            chip = L02MIStatusChip(text: CheinCopy(zh: "未通过", en: "Didn't pass").text(lang), tint: CheinColor.destructive)
            text = CheinCopy(zh: "营业执照照片不清晰，无法核对统一社会信用代码。请重新拍摄完整、清晰的执照后再提交。", en: "The license photo is unclear and the unified credit code can't be verified. Retake a complete, clear photo and resubmit.")
        case "approved":
            chip = L02MIStatusChip(text: CheinCopy(zh: "已通过", en: "Approved").text(lang), tint: CheinColor.success)
            text = CheinCopy(zh: "你的店已出现在附近玩家的地图上，日常经营请到城瘾商家端完成。", en: "Your shop is now on nearby players' maps. Run day-to-day business in the Chein merchant app.")
        default:
            chip = L02MIStatusChip(text: CheinCopy(zh: "审核中", en: "Under review").text(lang), tint: CheinColor.warning)
            text = CheinCopy(zh: "审核团队正在核对你的资料，结果会通过通知告诉你。", en: "Our team is checking your details. We'll notify you of the result.")
        }
        return VStack(alignment: .leading, spacing: CheinRadius.xs) {
            chip
                .frame(minHeight: 26)
            Text(text.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .lineSpacing(4)
                .l02Wrap()
                .padding(.vertical, 3)
                .padding(.bottom, CheinRadius.s)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.s)
        .accessibilityElement(children: .combine)
    }

    private var statusRows: [L02MITimeline.Row] {
        let kind = statusKind
        let pending = kind == "applied"
        let last: L02MITimeline.Row
        switch kind {
        case "rejected":
            last = .init(title: CheinCopy(zh: "审核结果", en: "Review result"), detail: CheinCopy(zh: "未通过 · 12月12日 10:20", en: "Didn't pass · Dec 12 10:20"), kind: "bad")
        case "approved":
            last = .init(title: CheinCopy(zh: "审核结果", en: "Review result"), detail: CheinCopy(zh: "已通过 · 12月12日 10:20", en: "Approved · Dec 12 10:20"), kind: "done")
        default:
            last = .init(title: CheinCopy(zh: "审核结果", en: "Review result"), detail: CheinCopy(zh: "等待审核完成", en: "Waiting for review"), kind: "")
        }
        return [
            .init(title: CheinCopy(zh: "提交申请", en: "Submit request"), detail: CheinCopy(zh: "12月11日 21:04", en: "Dec 11 21:04"), kind: "done"),
            .init(title: CheinCopy(zh: "资料初审", en: "Initial review of info"), detail: pending ? CheinCopy(zh: "审核团队审核中", en: "Under review") : CheinCopy(zh: "已完成", en: "Completed"), kind: pending ? "cur" : "done"),
            last
        ]
    }

    @ViewBuilder
    private var statusAction: some View {
        switch statusKind {
        case "rejected":
            CheinButton(CheinCopy(zh: "重新申请", en: "Reapply").text(lang)) { go("step1") }
        case "approved":
            CheinButton(CheinCopy(zh: "进入经营台", en: "Open dashboard").text(lang)) {
                dialog = Dialog(
                    title: CheinCopy(zh: "打开城瘾商家端？", en: "Open Chein for Merchants?"),
                    message: CheinCopy(zh: "经营台在商家端里使用，玩家端只展示你的据点。", en: "The dashboard lives in the merchant app; players only see your spot."),
                    confirm: CheinCopy(zh: "打开", en: "Open"),
                    claim: false
                )
            }
        default:
            CheinButton(L02Copy.back.text(lang)) { leave() }
        }
    }

    /// proto `.mi-xfer` — 主理人身份处理: clubs must be handed over before the merchant account goes live.
    private var handover: some View {
        VStack(alignment: .leading, spacing: 0) {
            groupTitle(CheinCopy(zh: "主理人身份处理", en: "Club manager handover"), top: CheinRadius.xs)
            VStack(alignment: .leading, spacing: 0) {
                Text(CheinCopy(zh: "商家账号生效前，须完成俱乐部移交", en: "Hand over your clubs before the merchant account goes live").text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Text(CheinCopy(zh: "仅已生效的俱乐部可移交", en: "Only active clubs can be handed over").text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                clubRow(CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), CheinCopy(zh: "已生效", en: "In effect"), CheinColor.success, canMove: true)
                clubRow(CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), CheinCopy(zh: "审核中", en: "Under review"), CheinColor.warning, canMove: false)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.warning.opacity(0.10), in: CheinRadius.continuous(CheinRadius.m))
            .overlay(CheinRadius.continuous(CheinRadius.m).strokeBorder(CheinColor.warning.opacity(0.3), lineWidth: l02MIHairline))
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinRadius.s)
        }
    }

    private func clubRow(_ name: CheinCopy, _ chip: CheinCopy, _ tint: Color, canMove: Bool) -> some View {
        HStack(alignment: .center, spacing: CheinRadius.s * 5 / 6) {
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                Text(name.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                L02MIStatusChip(text: chip.text(lang), tint: tint)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if canMove {
                L02Pill(title: CheinCopy(zh: "前往移交", en: "Hand over").text(lang), filled: false) {
                    session.open("club-detail", item: "c1")
                }
                .fixedSize()
            }
        }
        .padding(.top, CheinRadius.s)
    }

    // MARK: action sheet (proto P.openActionSheet: 拍照 / 从相册选择 / 删除)

    private func openMenu(_ kind: PhotoMenu) {
        pickTaps += 1
        menu = kind
    }

    @ViewBuilder
    private var menuLayer: some View {
        if let menu {
            L02Menu(
                title: (menu == .license ? CheinCopy(zh: "营业执照", en: "Business license") : CheinCopy(zh: "品牌形象图", en: "Brand photos")).text(lang),
                rows: menuRows(menu),
                onClose: { self.menu = nil }
            )
            .zIndex(2)
        }
    }

    private func menuRows(_ kind: PhotoMenu) -> [(String, Bool, () -> Void)] {
        var rows: [(String, Bool, () -> Void)] = [
            (CheinCopy(zh: "拍照", en: "Take photo").text(lang), false, { upload(kind) }),
            (CheinCopy(zh: "从相册选择", en: "Choose from Photos").text(lang), false, { upload(kind) })
        ]
        switch kind {
        case .license:
            if draft.license { rows.append((L02Copy.delete.text(lang), true, { drop(kind) })) }
        case .brand(let index):
            if index != nil { rows.append((L02Copy.delete.text(lang), true, { drop(kind) })) }
        }
        return rows
    }

    /// proto: the picked photo shows after a short upload (spinner in the tile), never instantly; toast 已上传.
    private func upload(_ kind: PhotoMenu) {
        menu = nil
        let isLicense = kind == .license
        withAnimation(CheinMotion.pop) { draft.uploading = isLicense ? "license" : "brand" }
        Task {
            try? await Task.sleep(nanoseconds: L02Timing.beat * 2)
            withAnimation(CheinMotion.pop) {
                switch kind {
                case .license:
                    draft.license = true
                    draft.errors["license"] = nil
                case .brand(let index):
                    let seed = (draft.brand.count + 1) % 6
                    if let index, index < draft.brand.count {
                        draft.brand[index] = seed
                    } else if draft.brand.count < 6 {
                        draft.brand.append(seed)
                    }
                }
                draft.uploading = ""
            }
            doneTaps += 1
            session.say(CheinCopy(zh: "已上传", en: "Uploaded"), lang)
        }
    }

    /// proto deletes at once with a 已删除 toast; here it also offers the 4 s undo.
    private func drop(_ kind: PhotoMenu) {
        menu = nil
        dropTaps += 1
        switch kind {
        case .license:
            let model = draft
            withAnimation(CheinMotion.pop) { model.license = false }
            session.beginUndo(L02Copy.deleted) {
                withAnimation(CheinMotion.pop) { model.license = true }
            }
        case .brand(let index):
            guard let index, index < draft.brand.count else { return }
            let model = draft
            let seed = model.brand[index]
            withAnimation(CheinMotion.pop) { _ = model.brand.remove(at: index) }
            session.beginUndo(L02Copy.deleted) {
                withAnimation(CheinMotion.pop) { model.brand.insert(seed, at: min(index, model.brand.count)) }
            }
        }
    }

    // MARK: dialog (claim / open merchant app)

    @ViewBuilder
    private var dialogLayer: some View {
        if let dialog {
            L02ConfirmCard(
                title: dialog.title.text(lang),
                message: dialog.message.text(lang),
                confirm: dialog.confirm.text(lang),
                cancel: L02Copy.cancel.text(lang),
                onConfirm: {
                    let claim = dialog.claim
                    self.dialog = nil
                    if claim {
                        draft.fill()
                        go("applied")
                    } else {
                        session.say(CheinCopy(zh: "正在打开商家端", en: "Opening merchant app"), lang)
                    }
                },
                onCancel: { self.dialog = nil }
            )
            .transition(.opacity)
            .zIndex(3)
        }
    }

    // MARK: sheets

    @ViewBuilder
    private func sheetBody(_ kind: Sheet) -> some View {
        switch kind {
        case .industry:
            L02MIIndustrySheet(
                draft: draft,
                onDone: {
                    draft.errors["industry"] = nil
                    sheet = nil
                },
                onClose: { sheet = nil }
            )
        case .hours:
            L02MIHoursSheet(draft: draft, onDone: { sheet = nil }, onClose: { sheet = nil })
        case .place:
            L02MIPlaceSheet(
                onPick: { address in
                    draft.address = address
                    draft.errors["address"] = nil
                    sheet = nil
                },
                onClose: { sheet = nil }
            )
        case .claim:
            L02MIClaimSheet(
                onPick: { store in
                    sheet = nil
                    let ask = Dialog(
                        title: store.ask,
                        message: CheinCopy(zh: "提交后需上传营业执照，审核通过即可管理这家门店。", en: "After submitting, upload your business license. Once approved, you can manage this store."),
                        confirm: CheinCopy(zh: "去认领", en: "Claim"),
                        claim: true
                    )
                    Task {
                        try? await Task.sleep(nanoseconds: L02Timing.beat * 2 / 3)
                        dialog = ask
                    }
                },
                onClose: { sheet = nil }
            )
        }
    }
}

/// Fixed geometry from merchant.js CSS, expressed through tokens.
enum L02MIMetric {
    /// `.mi-row .l{flex:0 0 84px}`
    static let label: CGFloat = CheinSpace.titleToContent * 3.5
    /// `.mi-kv span{flex:0 0 72px}`
    static let key: CGFloat = CheinSpace.titleToContent * 3
    /// `.mi-box{width:96px;height:96px}`
    static let box: CGFloat = CheinSpace.titleToContent * 4
    /// `.mi-ok .ring{width:76px}`
    static let ring: CGFloat = CheinSpace.rowHeight + CheinRadius.s + CheinRadius.xs / 4
    /// The license sample `fe-night.jpg` is 520 × 325 (`<img style="width:100%">` keeps its own ratio).
    static let licenseRatio: CGFloat = 520 / 325
}

/// The proto's model `M` (merchant.js): blank() / filled(), validation `canNext` / `missing`.
final class L02MerchantDraft: ObservableObject {
    @Published var name = ""
    @Published var industry: [String] = []
    @Published var phone = ""
    @Published var address = ""
    @Published var days = [true, true, true, true, true, false, false]
    @Published var start = "09:00"
    @Published var end = "21:00"
    @Published var hoursSet = false
    @Published var desc = ""
    @Published var license = false
    /// Brand photo seeds (which sample photo each tile shows).
    @Published var brand: [Int] = []
    @Published var realName = ""
    @Published var idCard = ""
    @Published var consent = false
    @Published var uploading = ""
    @Published var errors: [String: CheinCopy] = [:]

    // Translate seeded examples only. A real edit can match the fixture verbatim.
    var sampleFields: Set<ReferenceWritableKeyPath<L02MerchantDraft, String>> = []

    func display(_ path: ReferenceWritableKeyPath<L02MerchantDraft, String>, _ lang: CheinLang) -> String {
        let value = self[keyPath: path]
        return sampleFields.contains(path) ? L02MIText.value(value, lang) : value
    }

    private static let filledStates: Set<String> = ["step2", "step3", "step4", "submitting", "failed", "success", "applied", "rejected", "approved", "has-clubs"]

    init(state: String = "normal") {
        if Self.filledStates.contains(state) { fill() }
    }

    func blank() {
        sampleFields.removeAll()
        name = ""; industry = []; phone = ""; address = ""
        days = [true, true, true, true, true, false, false]
        start = "09:00"; end = "21:00"; hoursSet = false; desc = ""
        license = false; brand = []; realName = ""; idCard = ""; consent = false
        errors = [:]; uploading = ""
    }

    func fill() {
        sampleFields = [\.name, \.desc, \.realName]
        name = "河畔咖啡"
        industry = ["咖啡", "烘焙甜品"]
        phone = "138 0000 0000"
        address = "静安区南苏州路 1247 号（四行仓库对面，河边第二个门）"
        days = [true, true, true, true, true, true, true]
        start = "08:00"; end = "22:00"; hoursSet = true
        desc = "苏州河边的小咖啡馆，二楼能看到整条河湾。玩家到店出示核销码可兑换一杯手冲。"
        license = true
        brand = [1, 2]
        realName = "林野"
        idCard = "310101199001011234"
        consent = true
        errors = [:]
    }

    func industryText(_ lang: CheinLang) -> String {
        industry.map { key in
            L02MerchantCopy.industries.first { $0.zh == key }?.text(lang) ?? key
        }.joined(separator: lang == .en ? ", " : "、")
    }

    func hoursText(_ lang: CheinLang) -> String {
        guard hoursSet else { return "" }
        let on = days.enumerated().compactMap { $0.element ? $0.offset : nil }
        let label: String
        if on.count == 7 {
            label = CheinCopy(zh: "每天", en: "Every day").text(lang)
        } else if on == [0, 1, 2, 3, 4] {
            label = CheinCopy(zh: "周一至周五", en: "Mon–Fri").text(lang)
        } else if lang == .en {
            label = on.map { L02MerchantCopy.days[$0].en }.joined(separator: ", ")
        } else {
            label = "周" + on.map { L02MerchantCopy.days[$0].zh }.joined(separator: "、")
        }
        return "\(label) \(start)–\(end)"
    }

    private var phoneOK: Bool {
        let digits = phone.filter { !$0.isWhitespace }
        return digits.count == 11 && digits.hasPrefix("1") && digits.allSatisfy { $0.isASCII && $0.isNumber }
    }

    private var idOK: Bool {
        guard idCard.count == 18, let last = idCard.last else { return false }
        let head = idCard.dropLast()
        return head.allSatisfy { $0.isASCII && $0.isNumber } && (last.isASCII && last.isNumber || last == "X" || last == "x")
    }

    func canNext(_ step: Int) -> Bool {
        switch step {
        case 1: return !name.trimmingCharacters(in: .whitespaces).isEmpty && !industry.isEmpty && phoneOK
        case 2: return !address.isEmpty && hoursSet
        case 3: return license
        case 4: return !realName.trimmingCharacters(in: .whitespaces).isEmpty && idOK && consent
        default: return true
        }
    }

    /// Every missing field of the step at once (proto `missing(step)`).
    func missing(_ step: Int) -> [String: CheinCopy] {
        var found: [String: CheinCopy] = [:]
        switch step {
        case 1:
            if name.trimmingCharacters(in: .whitespaces).isEmpty { found["name"] = CheinCopy(zh: "请填写店铺名称", en: "Enter the shop name") }
            if industry.isEmpty { found["industry"] = CheinCopy(zh: "请选择行业类型", en: "Pick an industry") }
            if !phoneOK {
                found["phone"] = phone.isEmpty
                    ? CheinCopy(zh: "请填写联系电话", en: "Enter a phone number")
                    : CheinCopy(zh: "手机号格式不对，应为 11 位", en: "Invalid phone number: use 11 digits")
            }
        case 2:
            if address.isEmpty { found["address"] = CheinCopy(zh: "请选择店铺地址", en: "Pick the shop address") }
            if !hoursSet { found["hours"] = CheinCopy(zh: "请设置经营时间", en: "Set opening hours") }
        case 3:
            if !license { found["license"] = CheinCopy(zh: "请上传营业执照", en: "Upload your business license") }
        case 4:
            if realName.trimmingCharacters(in: .whitespaces).isEmpty { found["realName"] = CheinCopy(zh: "请填写真实姓名", en: "Enter your real name") }
            if !idOK {
                found["idCard"] = idCard.isEmpty
                    ? CheinCopy(zh: "请填写身份证号", en: "Enter your ID number")
                    : CheinCopy(zh: "身份证号应为 18 位", en: "ID number must be 18 digits")
            }
            if !consent { found["consent"] = CheinCopy(zh: "请先勾选同意", en: "Check the box to agree first") }
        default:
            break
        }
        return found
    }
}

extension CheinCopy: Identifiable {
    public var id: String { zh + en }
}
