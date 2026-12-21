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
        page
            // QA-193: 成为商家 is merchant side (light): the status bar and bar items must be dark.
            .cheinPageColorScheme(.light)
    }

    @ViewBuilder private var page: some View {
        if let previewState = access.previewState(state) {
            // Owner decision 3: the intro links to the mini-program (G1CMerchantIntro); the in-app form is gone.
            G1CMerchantIntro(state: previewState)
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

    /// True only without a registered L02 provider (CheinHost / previews). The live app starts every field empty.
    let seedsSamples: Bool

    init(state: String = "normal", seedsSamples: Bool = false) {
        self.seedsSamples = seedsSamples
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

    /// The prototype's seeded example (CheinHost / previews only). QA-137: the live app (L02 data registered) never
    /// seeds a draft, and no example ever carries a real name, an ID number or a phone number.
    func fill() {
        guard seedsSamples else { return }
        sampleFields = [\.name, \.desc]
        name = "河畔咖啡"
        industry = ["咖啡", "烘焙甜品"]
        address = "静安区南苏州路 1247 号（四行仓库对面，河边第二个门）"
        days = [true, true, true, true, true, true, true]
        start = "08:00"; end = "22:00"; hoursSet = true
        desc = "苏州河边的小咖啡馆，二楼能看到整条河湾。玩家到店出示核销码可兑换一杯手冲。"
        license = true
        brand = [1, 2]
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
