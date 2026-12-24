import CheinRoute
import SwiftUI
import CheinDesign

/// Merchant side, always light (OWNER-DECISIONS #12): `CheinColor` is the light merchant palette in this file.
private typealias CheinColor = L18TpmInk

// Prototype: proto/pages/topic-template/topic.js · topic-pricing (prCalc / prUpdate / pr-* actions) and
// topic-pricing-partner (PARTNER, profile sheet), styled by native.js (.topic-template-pr-seg).

struct TopicPricingScreen: View {
    var state: String
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.l18PopAction) private var popAction
    @State private var live: String
    @State private var mode = 0
    @State private var segment = 0
    @State private var leadCost = "200"
    @State private var teamSize = "10"
    @State private var price = 49
    @State private var touched = false
    @State private var toast: L18TpmToastItem?
    @State private var opened: String?
    @State private var partner: PartnerPick?
    @State private var savedTick = 0
    @State private var pushed: L18Route?

    private static let heading = CheinCopy(zh: "确认终价", en: "Confirm final price")
    private static let confirmTitle = CheinCopy(zh: "确认终价并提交审核", en: "Confirm and submit")

    init(state: String) {
        self.state = state
        _live = State(initialValue: state)
    }

    private var math: PriceQuote {
        PriceQuote(mode: mode, leadCost: Double(leadCost) ?? 0, teamSize: Double(teamSize) ?? 0, price: Double(price))
    }

    private var locked: Bool { live == "saved" || live == "submitting" }

    var body: some View {
        content
            .background(CheinColor.ground.ignoresSafeArea())
            .l18TpmNav(Self.heading, large: true, onBack: goBack)
            .l18SwipeGuard(pushed == nil)
            .navigationDestination(item: $partner) { pick in
                TopicPricingPartnerScreen(state: "normal", partnerIndex: pick.id, price: price) {
                    partner = nil
                    opened = nil
                }
                .environment(\.l18HasSystemBack, true)
            }
        .l18TpmToast($toast)
        .onChange(of: state) { _, next in withAnimation(CheinMotion.glass) { live = next } }
        .onChange(of: segment) { _, next in
            // The thumb slides first; the cost card follows 280 ms later, as in the prototype’s rerender.
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 280_000_000)
                guard segment == next else { return }
                withAnimation(CheinMotion.pop) { mode = next }
            }
        }
        .task(id: live) {
            guard live == "submitting" else { return }
            try? await Task.sleep(nanoseconds: 1_300_000_000)
            guard !Task.isCancelled, live == "submitting" else { return }
            withAnimation(CheinMotion.pop) { live = "saved" }
            savedTick += 1
        }
        .cheinHaptic(.success, trigger: savedTick)
        .accessibilityIdentifier(opened ?? "topic-pricing")
        .l18Push($pushed)
        .l18TpmMerchant()
    }

    // MARK: states

    /// `L18PublishData` has no pricing read or write: a live app never shows the sample form or its 终价已确认 (nothing
    /// would be sent). The review host keeps the sample states.
    private var closedLive: Bool { state == "normal" && CheinData.resolve(L18PublishData.self) != nil }

    @ViewBuilder
    private var content: some View {
        if closedLive {
            scroll {
                L18TpmStateBox(icon: "clock", title: CheinUnavailable.notOpenTitle, detail: nil, action: L18TpmCopy.back) { goBack() }
            }
        } else {
            states
        }
    }

    @ViewBuilder
    private var states: some View {
        switch live {
        case "loading":
            // Prototype r2: R.skeleton('cards') under the 确认终价 large title.
            scroll { L18R2Skeleton(kind: .cards) }
                .scrollDisabled(true)
        case "error":
            scroll {
                L18Cuv.error(CheinCopy(zh: "定价没能加载", en: "Couldn’t load pricing")) {
                    withAnimation(CheinMotion.pop) { live = "normal" }
                }
            }
        case "missing-param":
            scroll {
                L18TpmStateBox(
                    icon: "info.circle",
                    title: CheinCopy(zh: "缺少主题信息", en: "Theme info is missing"),
                    detail: CheinCopy(zh: "这个定价链接缺少主题参数", en: "This pricing link is missing the theme parameter"),
                    action: L18TpmCopy.back
                ) { goBack() }
            }
        default:
            scroll { form }
                .safeAreaInset(edge: .bottom, spacing: 0) { actions }
        }
    }

    private func scroll<C: View>(@ViewBuilder _ inner: () -> C) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                inner()
            }
            .padding(.bottom, CheinSpace.sectionTop + CheinRadius.s)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    // MARK: form (r2 topic-pricing: segment → 你的终价 → kv → 带队成本 → 结算待处理 → 合作阵容, one docked CTA)

    private var form: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinSegmentedChoice(
                CheinCopy(zh: "带队方式", en: "Guiding").text(lang),
                selection: $segment,
                options: [
                    (0, CheinCopy(zh: "有人带", en: "Guided").text(lang)),
                    (1, CheinCopy(zh: "无人带", en: "Self-guided").text(lang))
                ]
            )
            .disabled(locked)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs / 2)

            if live == "saved" {
                HStack(spacing: CheinRadius.xs - 2) {
                    Circle().fill(CheinColor.success).frame(width: 7, height: 7).accessibilityHidden(true)
                    L18TpmLabel(copy: CheinCopy(zh: "终价已确认 · 等待开售审核", en: "Price confirmed · awaiting sale review"), style: .subhead, weight: .medium, color: CheinColor.textSecondary)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.titleToContent - 2)
                .accessibilityElement(children: .combine)
                .transition(.l18TpmInsert)
            }

            finalBlock
                .padding(.top, CheinSpace.titleToContent + 4)

            quoteCard
                .padding(.top, CheinSpace.titleToContent - 2)

            if mode == 0 && live != "saved" {
                costSection
                    .transition(.l18TpmInsert)
            }
            pendingSection
            lineupSection
        }
        .animation(CheinMotion.pop, value: live)
        .animation(CheinMotion.pop, value: mode)
    }

    private var finalBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            L18TpmLabel(copy: CheinCopy(zh: "你的终价", en: "Your final price"), style: .subhead, weight: .medium, color: CheinColor.textSecondary)
            Text("¥\(price).00")
                .font(.cheinNumber(56, relativeTo: .largeTitle))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
                .contentTransition(.numericText(value: Double(price)))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityLabel(Text(lang == .en ? "Final price ¥\(price)" : "终价 ¥\(price)"))
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs / 2) {
                L18TpmLabel(copy: CheinCopy(zh: "最低价", en: "Floor"), style: .subhead, weight: .medium, color: CheinColor.textSecondary)
                Text(money(math.floor) + (math.floor.rounded() == math.floor ? ".00" : ""))
                    .font(.chein(.subhead, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
                    .contentTransition(.numericText(value: math.floor))
                Spacer(minLength: CheinRadius.xs)
                if let priceError = math.priceError {
                    L18TpmLabel(copy: priceError, style: .footnote, color: CheinColor.destructive, align: .trailing)
                        .transition(.opacity)
                }
            }
            .padding(.top, CheinRadius.xs + 2)
            HStack(spacing: CheinRadius.s) {
                Slider(value: sliderValue, in: sliderRange, step: 1)
                    .tint(CheinColor.accent)
                    .disabled(locked)
                    .accessibilityLabel(CheinCopy(zh: "终价", en: "Final price").text(lang))
                    .accessibilityValue(Text("¥\(price)"))
                if !locked {
                    L18TpmStepper(value: $price, range: 0...999, label: CheinCopy(zh: "终价", en: "Final price"))
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
            }
            .padding(.top, CheinSpace.side + 2)
            HStack {
                Text(lang == .en ? "Floor \(money(math.floor))" : "地板 \(money(math.floor))")
                Spacer(minLength: CheinSpace.side)
                Text(lang == .en ? "Max \(money(math.maxPrice))" : "最高 \(money(math.maxPrice))")
            }
            .font(.chein(.footnote, weight: .medium))
            .monospacedDigit()
            .foregroundStyle(CheinColor.textSecondary)
            .padding(.top, CheinRadius.xs - 2)
        }
        .padding(.horizontal, CheinSpace.side)
        .animation(CheinMotion.glass, value: price)
        .animation(CheinMotion.glass, value: math.priceError)
        .animation(CheinMotion.glass, value: locked)
    }

    private var quoteCard: some View {
        L18TpmGroup {
            kvRow(CheinCopy(zh: "平台服务费", en: "Platform fee"), lang == .en ? "\(money(math.fee)) (10%)" : "\(money(math.fee))（10%）")
            L18TpmRule()
            kvRow(CheinCopy(zh: "预计到手", en: "You receive"), money(math.take), strong: true)
            L18TpmRule()
            kvRow(CheinCopy(zh: "同城参考 ¥45", en: "Local avg ¥45"), math.delta.text(lang))
        }
    }

    private var costSection: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L18TpmSection(title: CheinCopy(zh: "带队成本", en: "Guide cost"))
                .padding(.top, CheinRadius.s)
            L18TpmGroup {
                field(CheinCopy(zh: "本团带队总成本", en: "Total guide cost"), text: $leadCost, required: false, error: nil, decimal: true)
                L18TpmRule()
                field(CheinCopy(zh: "成团人数", en: "Group size"), text: $teamSize, required: true, error: math.teamError, decimal: false)
            }
            if let teamError = math.teamError {
                L18TpmLabel(copy: teamError, style: .footnote, color: CheinColor.destructive)
                    .padding(.horizontal, CheinSpace.side * 2)
                    .transition(.opacity)
            }
            CheinCapsuleButton(CheinCopy(zh: "重新计算最低价", en: "Recalculate floor").text(lang), kind: .secondary, haptic: .light) {
                report(CheinCopy(zh: "已按新成本重算最低价", en: "Floor recalculated with the new cost"))
            }
            .disabled(locked)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs)
        }
        .animation(CheinMotion.glass, value: math.teamError)
    }

    /// r2 `.r2a-fr`: label left, the number typed in place on the right.
    private func field(_ label: CheinCopy, text: Binding<String>, required: Bool, error: CheinCopy?, decimal: Bool) -> some View {
        HStack(spacing: CheinSpace.side) {
            if required {
                L18TpmReq(copy: label, style: .body, weight: nil, color: CheinColor.textPrimary)
            } else {
                L18TpmLabel(copy: label, style: .body)
            }
            Spacer(minLength: CheinRadius.xs)
            TextField("0", text: text)
                .font(.chein(.body))
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .foregroundStyle(error == nil ? CheinColor.textSecondary : CheinColor.destructive)
                .frame(maxWidth: 140)
                .disabled(locked)
                .accessibilityLabel(label.text(lang))
                #if os(iOS)
                .keyboardType(decimal ? .decimalPad : .numberPad)
                #endif
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.fieldHeight - 2)
        .background(error == nil ? Color.clear : CheinColor.fieldError)
    }

    private func kvRow(_ key: CheinCopy, _ value: String, strong: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
            L18TpmLabel(copy: key, style: .body)
            Spacer(minLength: CheinRadius.xs)
            Text(value)
                .font(.chein(.body, weight: strong ? .bold : nil))
                .monospacedDigit()
                .foregroundStyle(strong ? CheinColor.textPrimary : CheinColor.textSecondary)
                .multilineTextAlignment(.trailing)
                .contentTransition(.numericText())
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.fieldHeight - 6)
        .accessibilityElement(children: .combine)
    }

    private var sliderValue: Binding<Double> {
        Binding(
            get: { Double(price) },
            set: { price = Int($0.rounded()) }
        )
    }

    private var sliderRange: ClosedRange<Double> {
        let low = math.floor > 0 ? min(math.floor, Double(price)) : 0
        let high = max(math.maxPrice, low + 1)
        return low...high
    }

    private var pendingSection: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L18TpmSection(title: CheinCopy(zh: "结算待处理", en: "Settlement pending"))
                .padding(.top, CheinRadius.s)
            L18TpmGroup {
                HStack(spacing: CheinRadius.s) {
                    Image(systemName: "clock")
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.warning)
                        .frame(width: 40, height: 40)
                        .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.xs + 2))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        L18TpmLabel(copy: CheinCopy(zh: "外滩夜行 · 周五场", en: "Bund Night Walk · Friday"), style: .body, weight: .semibold)
                        L18TpmLabel(copy: CheinCopy(zh: "商家核销数据待确认", en: "Merchant check-ins to confirm"), style: .subhead, color: CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Text("¥136.00")
                        .font(.chein(.body, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textPrimary)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.s)
                .frame(minHeight: CheinSpace.rowHeight + 6)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var lineupSection: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L18TpmSection(title: CheinCopy(zh: "合作阵容", en: "Partners"))
                .padding(.top, CheinRadius.s)
            L18TpmGroup {
                ForEach(PriceQuote.lineup) { row in
                    if row.id > 0 { L18TpmRule(inset: CheinSpace.side + 40 + CheinRadius.s) }
                    Button {
                        opened = CheinLink.to("topic-pricing-partner")
                        partner = PartnerPick(id: row.id)
                    } label: {
                        L18TpmListRow(title: row.name, sub: row.terms) {
                            L18TpmRowIcon(system: row.club ? "person.2.fill" : "storefront.fill")
                        }
                    }
                    .buttonStyle(L18PressStyle(scale: 0.98))
                    .accessibilityLabel(Text(lang == .en
                        ? "View settlement terms for \(row.name.en)"
                        : "查看\(row.name.zh)的结算条款"))
                }
            }
        }
    }

    /// r2 `R.cta`: one docked primary (saved: 查看项目 + 重新调整).
    @ViewBuilder
    private var actions: some View {
        VStack(spacing: CheinRadius.s - 2) {
            if live == "saved" {
                HStack(spacing: CheinRadius.s - 2) {
                    CheinCapsuleButton(CheinCopy(zh: "查看项目", en: "View project").text(lang)) {
                        opened = CheinLink.to("project-detail")
                        pushed = L18Route("project-detail")
                    }
                    CheinCapsuleButton(CheinCopy(zh: "重新调整", en: "Adjust").text(lang), kind: .secondary, haptic: .selection) {
                        withAnimation(CheinMotion.pop) { live = "normal" }
                    }
                    .frame(maxWidth: 120)
                }
                .transition(.l18TpmInsert)
            } else if live == "submitting" {
                L18TpmBusyPill(label: Self.confirmTitle)
            } else {
                L18TpmGateButton(
                    title: Self.confirmTitle,
                    ready: math.ok,
                    missing: math.teamError ?? math.priceError ?? CheinCopy(zh: "不能低于最低价", en: "Can't be lower than the floor"),
                    action: { withAnimation(CheinMotion.glass) { live = "submitting" } },
                    onMissing: {
                        touched = true
                        report($0)
                    }
                )
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        .padding(.bottom, CheinRadius.xs)
        .cheinBottomFade(overlapping: CheinRadius.s)
    }

    // MARK: helpers

    private func goBack() {
        opened = "back"
        l18Leave(popAction, dismiss)
    }

    private func report(_ copy: CheinCopy) { toast = L18TpmToastItem(copy: copy) }

    /// Prototype `yuan()`: two decimals, with a trailing ".00" dropped.
    private func money(_ value: Double) -> String {
        PriceQuote.yuan(value)
    }
}

struct PriceQuote {
    var mode: Int
    var leadCost: Double
    var teamSize: Double
    var price: Double

    static let merchantFee = 15.0
    static let rate = 0.1
    static let reference = 45.0

    static func yuan(_ value: Double) -> String {
        let digits = String(format: "%.2f", (value * 100).rounded() / 100)
        let trimmed = digits.hasSuffix(".00") ? String(digits.dropLast(3)) : digits
        return "¥\(trimmed)"
    }

    var teamError: CheinCopy? {
        mode == 0 && !(teamSize > 0)
            ? CheinCopy(zh: "请填写大于 0 的成团人数", en: "Enter a group size above 0")
            : nil
    }

    var floor: Double {
        if mode == 0 && teamSize > 0 {
            return ceil(leadCost / teamSize + Self.merchantFee)
        }
        return Self.merchantFee
    }

    var maxPrice: Double {
        max(floor + 100, floor * 2, ceil(Self.reference * 1.5), ceil(price * 1.5))
    }

    var priceError: CheinCopy? {
        guard price < floor else { return nil }
        let amount = Self.yuan(floor)
        return CheinCopy(zh: "不能低于最低价 \(amount)", en: "Can't be lower than the minimum price \(amount)")
    }

    var fee: Double { (price * Self.rate * 100).rounded() / 100 }
    var take: Double { price - fee }

    var delta: CheinCopy {
        let pct = Int(((price - Self.reference) / Self.reference * 100).rounded())
        if pct > 0 {
            return CheinCopy(zh: "高于同城参考 \(pct)%", en: "Above city average \(pct)%")
        }
        return CheinCopy(zh: "未高于同城参考价", en: "Not above the local reference price")
    }

    var ok: Bool { teamError == nil && priceError == nil }

    struct Row {
        var key: CheinCopy
        var value: CheinCopy
        var link: Bool = false
    }

    struct Partner: Identifiable {
        var id: Int
        var name: CheinCopy
        var terms: CheinCopy
        var club: Bool
        var shareMode: Int
        var shareRate: Double
        var fixedFee: Double
        var blurb: CheinCopy?
        var rows: [Row]
        var foot: CheinCopy
        /// False when the live terms carry no rate or fee (the figure is left out).
        var termsKnown: Bool = true
    }

    static let lineup: [Partner] = [
        Partner(
            id: 0,
            name: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"),
            terms: CheinCopy(zh: "分成型 · 20%", en: "Revenue share · 20%"),
            club: true,
            shareMode: 1,
            shareRate: 20,
            fixedFee: 0,
            blurb: CheinCopy(zh: "专注城市夜行与老建筑导览的俱乐部，每周两场带队活动。", en: "A club focused on city night walks and old-building tours, with two guided sessions a week."),
            rows: [
                Row(key: CheinCopy(zh: "主理人", en: "Host"), value: CheinCopy(zh: "阿柚", en: "Ayou")),
                Row(key: CheinCopy(zh: "所在城市", en: "City"), value: CheinCopy(zh: "上海", en: "Shanghai")),
                Row(key: CheinCopy(zh: "俱乐部类型", en: "Club type"), value: CheinCopy(zh: "城市探索", en: "City exploration")),
                Row(key: CheinCopy(zh: "成员数", en: "Members"), value: CheinCopy(zh: "26 人", en: "26 people")),
                Row(key: CheinCopy(zh: "等级", en: "Level"), value: CheinCopy(zh: "Lv.3 活跃俱乐部", en: "Lv.3 active club"))
            ],
            foot: CheinCopy(zh: "开售后条款锁定，按实际票款分成结算", en: "Terms lock once on sale; settled by revenue share of actual ticket sales")
        ),
        Partner(
            id: 1,
            name: CheinCopy(zh: "老码头咖啡", en: "Old Dock Coffee"),
            terms: CheinCopy(zh: "固定 · ¥15/人", en: "Fixed · ¥15/person"),
            club: false,
            shareMode: 2,
            shareRate: 0,
            fixedFee: 15,
            blurb: CheinCopy(zh: "外滩边上的烘焙工坊，可承接 20 人以内的小团。", en: "Bakery workshop on the Bund, hosts small groups of up to 20."),
            rows: [
                Row(key: CheinCopy(zh: "品类", en: "Category"), value: CheinCopy(zh: "咖啡 · 烘焙", en: "Coffee · Bakery")),
                Row(key: CheinCopy(zh: "可容纳", en: "Capacity"), value: CheinCopy(zh: "20 人", en: "20 people")),
                Row(key: CheinCopy(zh: "适合路线", en: "Suitable routes"), value: CheinCopy(zh: "城市定向 · 自由探索", en: "City Orienteering · Free Explore")),
                Row(key: CheinCopy(zh: "可承接时段", en: "Available time slots"), value: CheinCopy(zh: "每天 10:00–18:00", en: "Daily 10:00-18:00")),
                Row(key: CheinCopy(zh: "收费方式", en: "Fee method"), value: CheinCopy(zh: "收费承接", en: "Paid hosting")),
                Row(key: CheinCopy(zh: "营业时间", en: "Business hours"), value: CheinCopy(zh: "09:00–21:00", en: "09:00–21:00")),
                Row(key: CheinCopy(zh: "门店地址", en: "Store address"), value: CheinCopy(zh: "中山东二路 1 号", en: "1 Zhongshan East 2nd Road"), link: true)
            ],
            foot: CheinCopy(zh: "开售后条款锁定，按实际核销人数结算", en: "Terms lock once on sale; settled by actual redeemed attendees")
        ),
        Partner(
            id: 2,
            name: CheinCopy(zh: "思南书局", en: "Sinan Bookstore"),
            terms: CheinCopy(zh: "章节供给 · 给权益", en: "Chapter supply · Provide perks"),
            club: false,
            shareMode: 0,
            shareRate: 0,
            fixedFee: 0,
            blurb: nil,
            rows: [
                Row(key: CheinCopy(zh: "品类", en: "Category"), value: CheinCopy(zh: "书店 · 文创", en: "Bookstores · Creative goods")),
                Row(key: CheinCopy(zh: "可容纳", en: "Capacity"), value: CheinCopy(zh: "12 人", en: "12 people")),
                Row(key: CheinCopy(zh: "收费方式", en: "Fee method"), value: CheinCopy(zh: "免费承接", en: "Take on for free")),
                Row(key: CheinCopy(zh: "合作诉求", en: "Collaboration request"), value: CheinCopy(zh: "希望带来更多年轻读者", en: "Hoping to bring in more young readers")),
                Row(key: CheinCopy(zh: "门店地址", en: "Store address"), value: CheinCopy(zh: "复兴中路 505 号", en: "505 Middle Fuxing Road"), link: true)
            ],
            foot: CheinCopy(zh: "开售后阵容锁定，引流型合作不产生现金分成", en: "Lineup locks once on sale; promotional partnerships have no cash revenue share")
        )
    ]
}

struct PartnerPick: Identifiable, Hashable {
    var id: Int
}

fileprivate enum L18TpmPartnerSheet: String, Identifiable {
    case profile
    var id: String { rawValue }
}

struct TopicPricingPartnerScreen: View {
    var state: String
    var partnerIndex: Int
    var price: Int
    var onClose: (() -> Void)?
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.l18PopAction) private var popAction
    @State private var live: String
    @State private var toast: L18TpmToastItem?
    @State private var opened: String?
    @State private var sheet: L18TpmPartnerSheet?
    @State private var barShown = false
    @State private var scrolled = false
    @State private var pushed: L18Route?
    /// The live partner (`L18PublishData.l18Partner`); nil keeps the prototype lineup.
    @State private var livePartner: PriceQuote.Partner?
    private let params: [String: String]

    private static let space = "tp-partner-scroll"

    init(state: String, partnerIndex: Int = 0, price: Int = 49, params: [String: String] = [:], onClose: (() -> Void)? = nil) {
        #if DEBUG
        // `@live` (host-states.txt): the signed-in app's own view with scripted answers.
        let start: (state: String, params: [String: String]) = L18LiveSample.install(pageID: "topic-pricing-partner", state: state, params: params) ?? (state, params)
        #else
        let start: (state: String, params: [String: String]) = (state, params)
        #endif
        self.state = start.state
        self.partnerIndex = partnerIndex
        self.price = price
        self.params = start.params
        self.onClose = onClose
        _live = State(initialValue: start.state)
    }

    private var partner: PriceQuote.Partner {
        if let livePartner { return livePartner }
        let list = PriceQuote.lineup
        return list[min(max(0, partnerIndex), list.count - 1)]
    }

    private var priceValue: Double { Double(price) }
    private var fee: Double { (priceValue * PriceQuote.rate * 100).rounded() / 100 }
    private var partnerCut: Double {
        if partner.shareMode == 1 { return ((priceValue - fee) * partner.shareRate).rounded() / 100 }
        if partner.shareMode == 2 { return partner.fixedFee }
        return 0
    }
    private var hostCut: Double { max(0, priceValue - fee - partnerCut) }

    private var navTitle: CheinCopy {
        partner.club
            ? CheinCopy(zh: "合作俱乐部", en: "Partner club")
            : CheinCopy(zh: "承接商家", en: "Partner merchant")
    }

    var body: some View {
        ZStack {
            CheinColor.ground.ignoresSafeArea()
            bodyContent
        }
        .l18TpmNav(navTitle, large: true, onBack: back)
        .l18SwipeGuard(sheet == nil && pushed == nil)
        .l18Stage(item: $sheet, kind: { _ in .fitted }) { _ in profileSheet }
        .l18TpmToast($toast)
        .onChange(of: state) { _, next in withAnimation(CheinMotion.glass) { live = next } }
        .accessibilityIdentifier(opened ?? "topic-pricing-partner")
        .task {
            // Live, opened as its own page: the page's own gate (L18MerchantGate) instead of the sample partner.
            // Shown inside 确认终价 (`onClose`), it follows that page's data.
            guard onClose == nil, state == "normal", CheinData.resolve(L18PublishData.self) != nil else { return }
            await loadLivePartner()
        }
        .l18Push($pushed)
        .l18TpmMerchant()
    }

    @ViewBuilder
    private var bodyContent: some View {
        switch live {
        case "missing-param":
            L18TpmStateBox(
                icon: "info.circle",
                title: CheinCopy(zh: "合作链接已失效", en: "Collaboration link has expired"),
                detail: nil,
                action: L18TpmCopy.backPrevious
            ) { back() }
        case "error":
            // Prototype r2: R.error(合作条款没能加载); a live failure keeps the server's message as the detail.
            ScrollView {
                L18Cuv.error(
                    CheinCopy(zh: "合作条款没能加载", en: "Couldn’t load the terms"),
                    // Our own words, never the server's sentence.
                    detail: CheinCopy(zh: "检查网络后重试", en: "Check your connection and try again")
                ) {
                    if onClose == nil, state == "normal", CheinData.resolve(L18PublishData.self) != nil {
                        Task { @MainActor in await loadLivePartner() }
                    } else {
                        withAnimation(CheinMotion.pop) { live = "normal" }
                    }
                }
            }
        case "loading":
            // Prototype r2: R.skeleton('list') — five icon rows, nothing under them.
            ScrollView { L18R2Skeleton(kind: .list) }
                .scrollDisabled(true)
        default:
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Group {
                        if live == "loading" {
                            loadingCard
                        } else {
                            headCard
                                .transition(.l18TpmInsert)
                        }
                    }
                    .padding(.top, CheinRadius.xs / 2)
                    .l18TpmTrackOffset(in: Self.space)

                    L18TpmSection(title: CheinCopy(zh: "合作条款", en: "Terms"))
                        .padding(.top, CheinRadius.s)
                    L18TpmGroup {
                        L18TpmKeyValue(key: CheinCopy(zh: "结算方式", en: "Settlement"), value: modeName, top: false)
                        if partner.shareMode == 1 && partner.termsKnown {
                            L18TpmKeyValue(key: CheinCopy(zh: "分成比例", en: "Share"), value: CheinCopy(zh: "\(Int(partner.shareRate))%", en: "\(Int(partner.shareRate))%"))
                        }
                        if partner.shareMode == 2 && partner.termsKnown {
                            let fixed = PriceQuote.yuan(partner.fixedFee)
                            L18TpmKeyValue(key: CheinCopy(zh: "固定合作费", en: "Fixed fee"), value: CheinCopy(zh: "\(fixed)/人", en: "\(fixed)/person"))
                        }
                        L18TpmKeyValue(key: CheinCopy(zh: "锁定", en: "Locked"), value: CheinCopy(zh: "开售即锁定", en: "When sales open"))
                    }
                    .padding(.top, CheinRadius.xs)
                    // 12-20 parity: the reference goes straight from the terms card to 每卖出 1 份 (no foot line).

                    // A live partner page has no price (the server sends none): no split from the sample 49.
                    if livePartner == nil {
                    L18TpmSection(
                        title: CheinCopy(zh: "每卖出 1 份", en: "Per ticket sold"),
                        trailing: CheinCopy(zh: "终价 \(PriceQuote.yuan(priceValue))", en: "Price \(PriceQuote.yuan(priceValue))"),
                        trailingInk: CheinColor.textSecondary
                    )
                    .padding(.top, CheinRadius.s)
                    splitBar
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinRadius.xs / 2)
                    L18TpmGroup {
                        ForEach(Array(parts.enumerated()), id: \.offset) { index, part in
                            L18TpmKeyValue(
                                key: part.name,
                                value: CheinCopy(
                                    zh: "\(PriceQuote.yuan(part.value)) · \(percent(part.value))%",
                                    en: "\(PriceQuote.yuan(part.value)) · \(percent(part.value))%"
                                ),
                                top: index > 0
                            )
                        }
                    }
                    .padding(.top, CheinRadius.s)
                    }

                    if !partner.rows.isEmpty {
                        L18TpmSection(title: CheinCopy(zh: "档案", en: "Profile"))
                            .padding(.top, CheinRadius.s)
                        L18TpmGroup {
                            ForEach(Array(partner.rows.enumerated()), id: \.offset) { index, row in
                                if row.link {
                                    Button {
                                        opened = CheinLink.to("poi-detail")
                                        pushed = L18Route("poi-detail", params: ["name": partner.name.zh])
                                    } label: {
                                        L18TpmKeyValue(key: row.key, value: row.value, top: index > 0, link: true)
                                    }
                                    .buttonStyle(L18PressStyle(scale: 0.98))
                                } else {
                                    L18TpmKeyValue(key: row.key, value: row.value, top: index > 0)
                                        .accessibilityElement(children: .combine)
                                }
                            }
                        }
                        .padding(.top, CheinRadius.xs)
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop + CheinRadius.s)
            }
            // Pull to refresh (live only): the partner is read again while the page stays.
            .refreshable { await loadLivePartner(quiet: true) }
            .coordinateSpace(name: Self.space)
            .onPreferenceChange(L18TpmOffsetKey.self) { value in
                let next = value < -CheinRadius.xs
                if next != scrolled { scrolled = next }
            }
            .task {
                guard !barShown else { return }
                try? await Task.sleep(nanoseconds: 120_000_000)
                withAnimation(CheinMotion.push) { barShown = true }
            }
        }
    }

    private var loadingCard: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            L18TpmSkeletonBlock(height: CheinSpace.titleToContent + 2, ratio: 0.6, radius: CheinRadius.xs)
            L18TpmSkeletonBlock(height: CheinRadius.s + 2, radius: CheinRadius.xs / 2)
            L18TpmSkeletonBlock(height: CheinRadius.s + 2, ratio: 0.8, radius: CheinRadius.xs / 2)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface.opacity(0.6), in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(CheinCopy(zh: "合作信息加载中", en: "Loading collaboration info").text(lang))
    }

    /// r2 head row: icon square, name, one-line description, chevron → club page or profile sheet.
    private var headCard: some View {
        L18TpmGroup {
            Button {
                if partner.club {
                    opened = CheinLink.to("club-detail")
                    pushed = L18Route("club-detail", params: ["id": livePartner.map { String($0.id) } ?? "c1"])
                } else {
                    sheet = .profile
                }
            } label: {
                L18TpmListRow(title: partner.name, sub: partner.blurb ?? partner.rows.first?.value) {
                    L18TpmRowIcon(system: partner.club ? "person.2.fill" : "storefront.fill")
                }
            }
            .buttonStyle(L18PressStyle(scale: 0.98))
            .accessibilityHint(Text(lang == .en ? "Opens the full profile" : "查看完整主页"))
        }
    }

    private func percent(_ value: Double) -> Int {
        Int((value / max(priceValue, 1) * 100).rounded())
    }

    /// Live: `topicId` / `toId` / `toType` (the MP partner page's params) → the partner in the topic's lineup.
    /// `quiet` (pull to refresh): the partner stays on screen while it is read again; a failed read keeps it.
    private func loadLivePartner(quiet: Bool = false) async {
        guard let data = CheinData.resolve(L18PublishData.self) else { return }
        let topicID: Int = Int(params["topicId"] ?? params["id"] ?? "") ?? 0
        let partnerID: Int = Int(params["toId"] ?? "") ?? 0
        let type: String = params["toType"] ?? ""
        guard topicID > 0, partnerID > 0, type == "club" || type == "merchant" else {
            live = "missing-param"
            return
        }
        let shown: Bool = quiet && livePartner != nil && live == "normal"
        if !shown { withAnimation(CheinMotion.glass) { live = "loading" } }
        let load: CheinLoad<L18PartnerInfo> = await data.l18Partner(topicID: topicID, type: type, partnerID: partnerID)
        if shown {
            // A connection or server failure keeps the partner and says so; 缺少合作方信息 (.empty) changes the page.
            if case .failed = load {
                report(L18Refresh.failed)
                return
            }
            if case .loading = load { return }
        }
        switch load {
        case .loaded(let info):
            livePartner = Self.liveModel(info)
            withAnimation(CheinMotion.pop) { live = "normal" }
        case .empty:
            // MP 缺少合作方信息 · 返回上一页.
            live = "missing-param"
        case .failed:
            withAnimation(CheinMotion.glass) { live = "error" }
        case .loading:
            break
        }
    }

    private static func liveModel(_ info: L18PartnerInfo) -> PriceQuote.Partner {
        var rows: [PriceQuote.Row] = []
        for row in info.rows {
            rows.append(PriceQuote.Row(key: CheinCopy(zh: row.label, en: row.label), value: CheinCopy(zh: row.value, en: row.value), link: row.mapLink))
        }
        let terms: CheinCopy = L18PartnerTerms.line(mode: info.mode, shareRate: info.shareRate, fixedFee: info.fixedFee, known: info.termsKnown)
        // A partner without a name: our own word for it, never a blank row.
        let name: CheinCopy = info.name.isEmpty
            ? (info.club ? CheinCopy(zh: "合作俱乐部", en: "Partner club") : CheinCopy(zh: "承接商家", en: "Partner merchant"))
            : CheinCopy(zh: info.name, en: info.name)
        return PriceQuote.Partner(
            id: info.partnerID,
            name: name,
            terms: terms,
            club: info.club,
            shareMode: info.mode,
            shareRate: info.shareRate,
            fixedFee: info.fixedFee,
            blurb: info.about.isEmpty ? nil : CheinCopy(zh: info.about, en: info.about),
            rows: rows,
            foot: CheinCopy(zh: info.foot, en: info.foot),
            termsKnown: info.termsKnown
        )
    }

    private var modeName: CheinCopy {
        switch partner.shareMode {
        case 1: CheinCopy(zh: "分成型", en: "Revenue share")
        case 2: CheinCopy(zh: "固定型", en: "Fixed")
        default: CheinCopy(zh: "引流型", en: "Promotional")
        }
    }

    private struct Part {
        var name: CheinCopy
        var value: Double
        var color: Color
    }

    private var parts: [Part] {
        [
            Part(name: CheinCopy(zh: "平台服务费", en: "Platform fee"), value: fee, color: CheinColor.textTertiary),
            Part(name: partner.name, value: partnerCut, color: CheinColor.gold),
            Part(name: CheinCopy(zh: "主办方", en: "Organizer"), value: hostCut, color: CheinColor.success)
        ].filter { $0.value > 0 }
    }

    /// r2 `.r2a-split`: a thin bar in three parts with 2 pt gaps.
    private var splitBar: some View {
        let items = parts
        let total = max(priceValue, 1)
        return GeometryReader { geo in
            let gaps = CGFloat(max(items.count - 1, 0)) * 2
            HStack(spacing: 2) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, part in
                    let share = barShown ? part.value / total : 1 / Double(max(items.count, 1))
                    Capsule()
                        .fill(part.color)
                        .frame(width: max(0, (geo.size.width - gaps) * share))
                }
            }
        }
        .frame(height: CheinRadius.xs + 2)
        .clipShape(Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(items.map { "\($0.name.text(lang)) \(Int(($0.value / total * 100).rounded()))%" }.joined(separator: ", ")))
    }

    private func groupTitle(_ copy: CheinCopy) -> some View {
        L18TpmLabel(copy: copy, style: .footnote, color: CheinColor.textTertiary)
            .padding(.horizontal, CheinSpace.side * 2)
            .padding(.top, CheinSpace.titleToContent)
            .padding(.bottom, CheinRadius.xs - 1)
            .accessibilityAddTraits(.isHeader)
    }

    private var profileSheet: some View {
        VStack(alignment: .leading, spacing: 0) {
            L18TpmSheetHeader(title: partner.name, onClose: { sheet = nil })
                .padding(.bottom, CheinRadius.s)
            VStack(alignment: .leading, spacing: 0) {
                if let blurb = partner.blurb {
                    L18TpmLabel(copy: blurb, style: .footnote, color: CheinColor.textSecondary)
                        .lineSpacing(CheinRadius.xs / 2)
                        .padding(.bottom, CheinRadius.xs)
                }
                ForEach(Array(partner.rows.enumerated()), id: \.offset) { index, row in
                    L18TpmKeyValue(key: row.key, value: row.value, top: index > 0 || partner.blurb != nil)
                        .accessibilityElement(children: .combine)
                }
                CheinCapsuleButton(L18Copy.close.text(lang), kind: .secondary, haptic: .light) { sheet = nil }
                    .padding(.top, CheinRadius.s)
            }
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
            .padding(.bottom, CheinSpace.titleToContent)
        }
        .l18Sheet(full: false)
        .l18TpmSheetGround()
    }

    private func back() {
        opened = CheinLink.to("topic-pricing")
        if let onClose {
            onClose()
        } else {
            l18Leave(popAction, dismiss)
        }
    }

    private func report(_ copy: CheinCopy) { toast = L18TpmToastItem(copy: copy) }
}

#Preview("topic-pricing") {
    TopicPricingScreen(state: "normal")
}

#Preview("topic-pricing · saved") {
    TopicPricingScreen(state: "saved")
}

#Preview("topic-pricing-partner") {
    TopicPricingPartnerScreen(state: "normal", partnerIndex: 1)
}

/// topic-pricing-partner terms: the mode in our words with its figure (`分成型 · 20%` / `Revenue share · 20%`); a
/// figure the server did not send is left out, never 0.
public enum L18PartnerTerms {
    public static func known(mode: Int, share: String?, fee: String?) -> Bool {
        func number(_ raw: String?) -> Bool { Double((raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)) != nil }
        switch mode {
        case 1: return number(share)
        case 2: return number(fee)
        default: return true
        }
    }

    static func line(mode: Int, shareRate: Double, fixedFee: Double, known: Bool) -> CheinCopy {
        switch mode {
        case 1:
            guard known else { return CheinCopy(zh: "分成型", en: "Revenue share") }
            return CheinCopy(zh: "分成型 · \(Int(shareRate))%", en: "Revenue share · \(Int(shareRate))%")
        case 2:
            guard known else { return CheinCopy(zh: "固定型", en: "Fixed") }
            let fee: String = PriceQuote.yuan(fixedFee)
            return CheinCopy(zh: "固定型 · \(fee)/人", en: "Fixed · \(fee)/person")
        default:
            return CheinCopy(zh: "引流型", en: "Promotional")
        }
    }
}
