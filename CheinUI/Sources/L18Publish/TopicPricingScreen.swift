import CheinRoute
import SwiftUI
import CheinDesign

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
    @State private var titleFrame: CGRect = .zero
    @State private var rootWidth: CGFloat = 0
    @State private var savedTick = 0
    @State private var pushed: L18Route?

    private static let space = "tp-pricing-root"
    /// proto.js `bindLargeTitle`: the large title morphs into the nav title over 56 pt of scroll.
    private static let morphDistance: CGFloat = CheinSpace.rowHeight - CheinRadius.xs + 2
    private static let heading = CheinCopy(zh: "确认终价", en: "Confirm final price")
    private static let confirmTitle = CheinCopy(zh: "确认终价并提交开售审核", en: "Confirm final price and submit for sales review")

    init(state: String) {
        self.state = state
        _live = State(initialValue: state)
    }

    private var math: PriceQuote {
        PriceQuote(mode: mode, leadCost: Double(leadCost) ?? 0, teamSize: Double(teamSize) ?? 0, price: Double(price))
    }

    private var locked: Bool { live == "saved" || live == "submitting" }

    /// Where the large title's top edge rests (nav height + `.lt` margin-top 8).
    private var titleRest: CGFloat { CheinHit.minimum + CheinRadius.xs }
    private var scrollY: CGFloat { titleFrame == .zero ? 0 : titleRest - titleFrame.minY }
    private var morph: CGFloat { min(1, max(0, scrollY / Self.morphDistance)) }

    var body: some View {
        ZStack {
            CheinColor.ground.ignoresSafeArea()
            ZStack(alignment: .top) {
                content
                L18TpmNav(
                    title: Self.heading,
                    showTitle: morph >= 0.92,
                    solid: scrollY > 4,
                    onBack: goBack
                )
                morphTitle
            }
            .coordinateSpace(name: Self.space)
            .background {
                GeometryReader { geo in
                    Color.clear
                        .onAppear { rootWidth = geo.size.width }
                        .onChange(of: geo.size.width) { _, width in rootWidth = width }
                }
            }
            .onPreferenceChange(L18TprTitleKey.self) { titleFrame = $0 }
            .offset(x: partner == nil ? 0 : -CheinSpace.rowHeight * 1.5)
            .overlay {
                CheinColor.ground
                    .opacity(partner == nil ? 0 : 0.4)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
            .l18SwipeBack(enabled: partner == nil && pushed == nil) { goBack() }

            if let pick = partner {
                TopicPricingPartnerScreen(state: "normal", partnerIndex: pick.id, price: price) {
                    partner = nil
                    opened = nil
                }
                .transition(.move(edge: .trailing))
                .zIndex(1)
            }
        }
        .animation(CheinMotion.push, value: partner?.id)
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
    }

    // MARK: states

    @ViewBuilder
    private var content: some View {
        switch live {
        case "loading":
            scroll {
                // `.sk` 130 pt and 180 pt, radius 22, 12 pt apart.
                VStack(spacing: CheinRadius.s) {
                    L18TpmSkeletonBlock(height: CheinSpace.rowHeight * 2 + 6)
                    L18TpmSkeletonBlock(height: CheinSpace.rowHeight * 3 - 6)
                }
                .padding(.horizontal, CheinSpace.side)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(CheinCopy(zh: "定价信息加载中", en: "Loading pricing").text(lang))
            }
        case "error":
            scroll {
                L18TpmStateBox(
                    icon: "exclamationmark.triangle",
                    title: CheinCopy(zh: "定价信息加载失败", en: "Couldn't load pricing"),
                    detail: CheinCopy(zh: "网络异常，请稍后重试", en: "Network error. Please try again later"),
                    action: L18Copy.retry,
                    busyRetry: true
                ) { withAnimation(CheinMotion.pop) { live = "normal" } }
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
        }
    }

    private func scroll<C: View>(@ViewBuilder _ inner: () -> C) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                // Placeholder that holds the `.lt` slot; the visible title is `morphTitle`, drawn above the nav.
                L18Label(copy: Self.heading, style: .largeTitle, weight: .bold)
                    .opacity(0)
                    .background {
                        GeometryReader { geo in
                            Color.clear.preference(key: L18TprTitleKey.self, value: geo.frame(in: .named(Self.space)))
                        }
                    }
                    .accessibilityHidden(true)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.xs)
                    .padding(.bottom, CheinSpace.titleToContent - CheinRadius.s)
                inner()
            }
            .padding(.top, CheinHit.minimum)
            .padding(.bottom, CheinSpace.sectionTop + CheinRadius.s)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    /// The large title: as the page scrolls it slides to the nav's centre and shrinks to half size; at 92 %
    /// it fades out and the nav title takes over (proto.js `bindLargeTitle`).
    @ViewBuilder
    private var morphTitle: some View {
        if titleFrame != .zero {
            let p: CGFloat = morph
            let dx: CGFloat = (rootWidth / 2 - titleFrame.midX) * p
            let endCentre: CGFloat = titleRest - Self.morphDistance + titleFrame.height / 2
            let dy: CGFloat = (CheinHit.minimum / 2 - endCentre) * p
            let fade: Double = p < 0.92 ? 1 : Double(max(0, (1 - p) / 0.08))
            L18Label(copy: Self.heading, style: .largeTitle, weight: .bold)
                .fixedSize()
                .scaleEffect(1 - 0.5 * p)
                .opacity(fade)
                .position(x: titleFrame.midX + dx, y: titleFrame.midY + dy)
                .allowsHitTesting(false)
                .accessibilityAddTraits(.isHeader)
        }
    }

    // MARK: form

    private var form: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            L18TpmSegment(
                items: [CheinCopy(zh: "有人带", en: "Someone leading"), CheinCopy(zh: "无人带", en: "No one leading")],
                selection: $segment,
                enabled: !locked
            )
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinRadius.xs / 4)

            if mode == 0 && live != "saved" {
                costCard
                    .transition(.l18TpmInsert)
            }
            floorCard
            priceCard
            pendingCard
            lineupCard
            actions
                .padding(.top, CheinRadius.xs)
        }
        .animation(CheinMotion.pop, value: live)
    }

    private var costCard: some View {
        card {
            cardTitle(CheinCopy(zh: "带队成本", en: "Cost of leading a team"))
            HStack(alignment: .top, spacing: CheinRadius.s) {
                field(
                    CheinCopy(zh: "本团带队总成本", en: "Total team leader cost for this group"),
                    text: $leadCost,
                    required: false,
                    error: nil,
                    decimal: true
                )
                field(
                    CheinCopy(zh: "成团人数", en: "Minimum to run"),
                    text: $teamSize,
                    required: true,
                    error: math.teamError,
                    decimal: false
                )
            }
            CheinButton(CheinCopy(zh: "重新计算地板", en: "Recalculate the floor").text(lang), kind: .secondary, enabled: !locked, haptic: .light) {
                report(CheinCopy(zh: "已按新成本重算最低价", en: "Minimum price recalculated with the new cost"))
            }
        }
    }

    private func field(_ label: CheinCopy, text: Binding<String>, required: Bool, error: CheinCopy?, decimal: Bool) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs - 2) {
            if required {
                L18Req(copy: label, style: .caption)
            } else {
                L18Label(copy: label, style: .caption, color: CheinColor.textSecondary)
            }
            TextField("0", text: text)
                .font(.chein(.body))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinRadius.s)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                .overlay {
                    if error != nil {
                        CheinRadius.continuous(CheinRadius.s).strokeBorder(CheinColor.destructive, lineWidth: 1.5)
                    }
                }
                .disabled(locked)
                .accessibilityLabel(label.text(lang))
                #if os(iOS)
                .keyboardType(decimal ? .decimalPad : .numberPad)
                #endif
            if let error {
                L18Label(copy: error, style: .caption, color: CheinColor.destructive)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(CheinMotion.glass, value: error)
    }

    private var floorCard: some View {
        card {
            HStack(alignment: .firstTextBaseline) {
                L18Label(copy: CheinCopy(zh: "最低价", en: "Lowest price"), style: .footnote, color: CheinColor.textTertiary)
                    .tracking(1)
                Spacer(minLength: CheinSpace.side)
                Text(money(math.floor) + (math.floor.rounded() == math.floor ? ".00" : ""))
                    .font(.chein(.title1, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
                    .contentTransition(.numericText(value: math.floor))
            }
        }
        .animation(CheinMotion.glass, value: math.floor)
    }

    private var priceCard: some View {
        card {
            HStack(alignment: .center) {
                L18Label(copy: CheinCopy(zh: "你的终价", en: "Your final price"), style: .subhead, weight: .semibold)
                Spacer(minLength: CheinSpace.side)
                Text("¥\(price).00")
                    .font(.chein(.title1, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
                    .contentTransition(.numericText(value: Double(price)))
            }
            HStack(spacing: CheinRadius.s) {
                Slider(value: sliderValue, in: sliderRange, step: 1)
                    .tint(CheinColor.primaryFill)
                    .disabled(locked)
                    .accessibilityLabel(CheinCopy(zh: "终价", en: "Final price").text(lang))
                    .accessibilityValue(Text("¥\(price)"))
                if !locked {
                    L18Stepper(value: $price, range: 0...999, label: CheinCopy(zh: "终价", en: "Final price"), compact: true)
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
            }
            HStack {
                Text(lang == .en ? "Floor \(money(math.floor))" : "地板 \(money(math.floor))")
                Spacer(minLength: CheinSpace.side)
                Text(lang == .en ? "Highest \(money(math.maxPrice))" : "最高 \(money(math.maxPrice))")
            }
            .font(.chein(.caption))
            .monospacedDigit()
            .foregroundStyle(CheinColor.textTertiary)
            if let priceError = math.priceError {
                L18Label(copy: priceError, style: .caption, color: CheinColor.destructive)
                    .transition(.opacity)
            }
            VStack(spacing: 0) {
                feeRow(CheinCopy(zh: "平台服务费", en: "Platform service fee"), lang == .en ? "\(money(math.fee)) (10%)" : "\(money(math.fee))（10%）", net: false)
                feeRow(CheinCopy(zh: "预计到手", en: "Estimated to receive"), money(math.take), net: true)
            }
            .padding(.top, CheinRadius.xs)
            .overlay(alignment: .top) { divider }
            HStack(alignment: .top, spacing: CheinRadius.xs) {
                L18Label(
                    copy: CheinCopy(zh: "上海同类已开售均价 ¥45（12 个样本）", en: "Avg. sale price of similar Shanghai items ¥45 (12 samples)"),
                    style: .caption,
                    color: CheinColor.accent
                )
                Spacer(minLength: CheinRadius.xs)
                L18Label(copy: math.delta, style: .caption, color: CheinColor.accent, align: .trailing)
                    .fixedSize()
            }
            .padding(.vertical, CheinRadius.s - 2)
            .padding(.horizontal, CheinRadius.s)
            .background(CheinColor.accent.opacity(0.12), in: CheinRadius.continuous(CheinRadius.s))
        }
        .animation(CheinMotion.glass, value: price)
        .animation(CheinMotion.glass, value: math.priceError)
        .animation(CheinMotion.glass, value: locked)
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

    private func feeRow(_ title: CheinCopy, _ value: String, net: Bool) -> some View {
        HStack {
            L18Label(copy: title, style: .footnote, weight: net ? .semibold : nil, color: net ? CheinColor.textPrimary : CheinColor.textSecondary)
            Spacer(minLength: CheinSpace.side)
            Text(value)
                .font(.chein(.footnote, weight: net ? .semibold : nil))
                .monospacedDigit()
                .foregroundStyle(net ? CheinColor.textPrimary : CheinColor.textSecondary)
                .contentTransition(.numericText())
        }
        .padding(.vertical, CheinRadius.xs / 2)
    }

    private var pendingCard: some View {
        card {
            cardTitle(CheinCopy(zh: "结算待处理", en: "Settlement pending"))
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                HStack(alignment: .firstTextBaseline) {
                    L18Label(copy: CheinCopy(zh: "外滩夜行 · 周五场", en: "Bund Night Walk · Friday session"), style: .footnote)
                    Spacer(minLength: CheinSpace.side)
                    Text("¥136.00")
                        .font(.chein(.footnote, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textPrimary)
                }
                L18Label(copy: CheinCopy(zh: "商家核销数据待确认", en: "Merchant redemption data pending confirmation"), style: .caption, color: CheinColor.warning)
            }
            .padding(.vertical, CheinRadius.xs)
            .accessibilityElement(children: .combine)
        }
    }

    private var lineupCard: some View {
        card {
            cardTitle(CheinCopy(zh: "合作阵容", en: "Collaboration lineup"))
            VStack(spacing: 0) {
                ForEach(PriceQuote.lineup) { row in
                    Button {
                        opened = CheinLink.to("topic-pricing-partner")
                        partner = PartnerPick(id: row.id)
                    } label: {
                        HStack(spacing: CheinRadius.s) {
                            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                                L18Label(copy: row.name, style: .body, weight: .medium)
                                L18Label(copy: row.terms, style: .caption, color: CheinColor.textTertiary)
                            }
                            Spacer(minLength: CheinSpace.side)
                            Image(systemName: "chevron.right")
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.textTertiary)
                                .accessibilityHidden(true)
                        }
                        .padding(.vertical, CheinRadius.s)
                        .frame(minHeight: CheinHit.minimum)
                        .overlay(alignment: .top) { if row.id > 0 { divider } }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L18PressStyle(scale: 0.98))
                    .accessibilityLabel(Text(lang == .en
                        ? "View settlement terms for \(row.name.en)"
                        : "查看\(row.name.zh)的结算条款"))
                }
            }
        }
    }

    @ViewBuilder
    private var actions: some View {
        VStack(spacing: CheinRadius.s - 2) {
            if live == "saved" {
                HStack(spacing: CheinRadius.xs / 2) {
                    Image(systemName: "checkmark")
                        .font(.chein(.footnote, weight: .bold))
                        .accessibilityHidden(true)
                    L18Label(copy: CheinCopy(zh: "终价已确认，请等待开售审核", en: "Final price confirmed; awaiting sales review"), style: .footnote, color: CheinColor.success, align: .center)
                }
                .foregroundStyle(CheinColor.success)
                .frame(maxWidth: .infinity)
                .transition(.l18TpmInsert)
                // Already confirmed: a quiet tick, not a warning (prototype gives no warning buzz here).
                CheinButton(Self.confirmTitle.text(lang), haptic: .selection) {
                    report(CheinCopy(zh: "终价已确认", en: "Final price confirmed"))
                }
                .opacity(0.4)
                .accessibilityHint(Text(CheinCopy(zh: "终价已确认", en: "Final price confirmed").text(lang)))
                CheinButton(CheinCopy(zh: "查看项目", en: "View project").text(lang), kind: .secondary) {
                    opened = CheinLink.to("project-detail")
                    pushed = L18Route("project-detail")
                }
                CheinButton(CheinCopy(zh: "重新调整终价", en: "Readjust the final price").text(lang), kind: .secondary, haptic: .selection) {
                    withAnimation(CheinMotion.pop) { live = "normal" }
                }
            } else if live == "submitting" {
                L18TpmBusyPill(label: Self.confirmTitle)
            } else {
                L18GateButton(
                    title: Self.confirmTitle,
                    ready: math.ok,
                    missing: math.teamError ?? math.priceError ?? CheinCopy(zh: "不能低于最低价", en: "Can't be lower than the minimum price"),
                    action: { withAnimation(CheinMotion.glass) { live = "submitting" } },
                    onMissing: {
                        touched = true
                        report($0)
                    }
                )
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    // MARK: helpers

    private func card<C: View>(@ViewBuilder _ inner: () -> C) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            inner()
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    private func cardTitle(_ copy: CheinCopy) -> some View {
        L18Label(copy: copy, style: .subhead, weight: .semibold)
            .accessibilityAddTraits(.isHeader)
    }

    private var divider: some View {
        Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5)
    }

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
                Row(key: CheinCopy(zh: "等级", en: "Level"), value: CheinCopy(zh: "Lv.3 活跃俱乐部", en: "Lv.3 Active Club"))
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

fileprivate struct L18TprTitleKey: PreferenceKey {
    static let defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let next = nextValue()
        if next != .zero { value = next }
    }
}

struct PartnerPick: Identifiable {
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
    @State private var liveMessage: String?
    private let params: [String: String]

    private static let space = "tp-partner-scroll"

    init(state: String, partnerIndex: Int = 0, price: Int = 49, params: [String: String] = [:], onClose: (() -> Void)? = nil) {
        self.state = state
        self.partnerIndex = partnerIndex
        self.price = price
        self.params = params
        self.onClose = onClose
        _live = State(initialValue: state)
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
            ? CheinCopy(zh: "合作俱乐部", en: "Partner clubs")
            : CheinCopy(zh: "承接商家", en: "Taking merchant")
    }

    var body: some View {
        ZStack {
            CheinColor.ground.ignoresSafeArea()
            VStack(spacing: 0) {
                L18TpmNav(title: navTitle, solid: scrolled, onBack: back)
                bodyContent
            }
        }
        .l18SwipeBack(enabled: sheet == nil && pushed == nil) { back() }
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
            L18TpmStateBox(
                icon: "exclamationmark.triangle",
                title: CheinCopy(zh: "合作信息加载失败", en: "Couldn't load collaboration info"),
                detail: liveMessage.map { CheinCopy(zh: $0, en: $0) } ?? CheinCopy(zh: "合作条款加载失败，请重试。", en: "Couldn't load collaboration terms. Please try again."),
                action: L18Copy.retry,
                busyRetry: true
            ) {
                if onClose == nil, state == "normal", CheinData.resolve(L18PublishData.self) != nil {
                    Task { @MainActor in await loadLivePartner() }
                } else {
                    withAnimation(CheinMotion.pop) { live = "normal" }
                }
            }
        default:
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Group {
                        if live == "loading" {
                            loadingCard
                        } else {
                            profileCard
                                .transition(.l18TpmInsert)
                        }
                    }
                    .l18TpmTrackOffset(in: Self.space)

                    groupTitle(CheinCopy(zh: "合作条款", en: "Collaboration terms"))
                    VStack(spacing: 0) {
                        L18TpmKeyValue(key: CheinCopy(zh: "结算方式", en: "Settlement method"), value: modeName, top: false)
                        if partner.shareMode == 1 {
                            L18TpmKeyValue(key: CheinCopy(zh: "分成比例", en: "Split ratio"), value: CheinCopy(zh: "\(Int(partner.shareRate))%", en: "\(Int(partner.shareRate))%"))
                        }
                        if partner.shareMode == 2 {
                            let fixed = PriceQuote.yuan(partner.fixedFee)
                            L18TpmKeyValue(key: CheinCopy(zh: "固定合作费", en: "Fixed collaboration fee"), value: CheinCopy(zh: "\(fixed)/人", en: "\(fixed)/person"))
                        }
                        L18TpmKeyValue(key: CheinCopy(zh: "锁定时间", en: "Lock time"), value: CheinCopy(zh: "开售即锁定", en: "Locked once on sale"))
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, CheinRadius.xs / 2)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                    .padding(.horizontal, CheinSpace.side)
                    L18Label(copy: partner.foot, style: .caption, color: CheinColor.textTertiary)
                        .padding(.horizontal, CheinSpace.side * 2)
                        .padding(.top, CheinRadius.xs)

                    groupTitle(CheinCopy(zh: "分账预览 · 按终价 \(PriceQuote.yuan(priceValue))", en: "Split preview · Based on final price \(PriceQuote.yuan(priceValue))"))
                    splitCard
                }
                .padding(.bottom, CheinSpace.sectionTop + CheinRadius.s)
            }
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

    private var profileCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                L18Label(copy: partner.name, style: .title3, weight: .bold)
                Spacer(minLength: CheinSpace.side)
                Button {
                    if partner.club {
                        opened = CheinLink.to("club-detail")
                        pushed = L18Route("club-detail", params: ["id": livePartner.map { String($0.id) } ?? "c1"])
                    } else {
                        sheet = .profile
                    }
                } label: {
                    HStack(spacing: CheinRadius.xs / 4) {
                        L18Label(copy: CheinCopy(zh: "查看", en: "View"), style: .footnote, color: CheinColor.textSecondary)
                        Image(systemName: "chevron.right")
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: .trailing)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L18PressStyle(scale: 0.94))
                .accessibilityLabel(Text(lang == .en
                    ? "View \(partner.name.en)'s full profile"
                    : "查看\(partner.name.zh)完整主页"))
            }
            .padding(.bottom, CheinRadius.xs / 2)
            if let blurb = partner.blurb {
                L18Label(copy: blurb, style: .footnote, color: CheinColor.textSecondary)
                    .lineSpacing(CheinRadius.xs / 2)
                    .padding(.bottom, CheinRadius.xs)
            }
            if partner.rows.isEmpty && partner.blurb == nil {
                L18Label(copy: CheinCopy(zh: "暂无档案", en: "No profile yet"), style: .footnote, color: CheinColor.textSecondary)
            }
            ForEach(Array(partner.rows.enumerated()), id: \.offset) { _, row in
                if row.link {
                    Button {
                        opened = CheinLink.to("poi-detail")
                        pushed = L18Route("poi-detail", params: ["name": partner.name.zh])
                    } label: {
                        L18TpmKeyValue(key: row.key, value: row.value, link: true)
                    }
                    .buttonStyle(L18PressStyle(scale: 0.98))
                } else {
                    L18TpmKeyValue(key: row.key, value: row.value)
                        .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    /// Live: `topicId` / `toId` / `toType` (the MP partner page's params) → the partner in the topic's lineup.
    private func loadLivePartner() async {
        guard let data = CheinData.resolve(L18PublishData.self) else { return }
        let topicID: Int = Int(params["topicId"] ?? params["id"] ?? "") ?? 0
        let partnerID: Int = Int(params["toId"] ?? "") ?? 0
        let type: String = params["toType"] ?? ""
        guard topicID > 0, partnerID > 0, type == "club" || type == "merchant" else {
            live = "missing-param"
            return
        }
        withAnimation(CheinMotion.glass) { live = "loading" }
        let load: CheinLoad<L18PartnerInfo> = await data.l18Partner(topicID: topicID, type: type, partnerID: partnerID)
        switch load {
        case .loaded(let info):
            livePartner = Self.liveModel(info)
            liveMessage = nil
            withAnimation(CheinMotion.pop) { live = "normal" }
        case .empty:
            // MP 缺少合作方信息 · 返回上一页.
            live = "missing-param"
        case .failed(let message):
            liveMessage = message.isEmpty ? nil : message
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
        let terms: String
        switch info.mode {
        case 1: terms = "分成型 · \(Int(info.shareRate))%"
        case 2: terms = "固定型 · \(PriceQuote.yuan(info.fixedFee))/人"
        default: terms = "引流型"
        }
        return PriceQuote.Partner(
            id: info.partnerID,
            name: CheinCopy(zh: info.name, en: info.name),
            terms: CheinCopy(zh: terms, en: terms),
            club: info.club,
            shareMode: info.mode,
            shareRate: info.shareRate,
            fixedFee: info.fixedFee,
            blurb: info.about.isEmpty ? nil : CheinCopy(zh: info.about, en: info.about),
            rows: rows,
            foot: CheinCopy(zh: info.foot, en: info.foot)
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
            Part(name: CheinCopy(zh: "平台服务费", en: "Platform service fee"), value: fee, color: CheinColor.textSecondary),
            Part(name: partner.name, value: partnerCut, color: CheinColor.warning),
            Part(name: CheinCopy(zh: "主办方", en: "Host"), value: hostCut, color: CheinColor.success)
        ].filter { $0.value > 0 }
    }

    private var splitCard: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s - 2) {
            HStack {
                L18Label(copy: CheinCopy(zh: "每卖出 1 份", en: "Per 1 sold"), style: .caption, color: CheinColor.textTertiary)
                Spacer(minLength: CheinSpace.side)
                L18Label(copy: CheinCopy(zh: "怎么分", en: "How to split"), style: .caption, color: CheinColor.textTertiary)
            }
            splitBar
            VStack(alignment: .leading, spacing: CheinRadius.xs - 2) {
                ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                    HStack(spacing: CheinRadius.xs) {
                        CheinRadius.continuous(CheinRadius.xs / 2 - 1)
                            .fill(part.color)
                            .frame(width: CheinRadius.s - 2, height: CheinRadius.s - 2)
                            .accessibilityHidden(true)
                        L18Label(copy: part.name, style: .footnote)
                        Spacer(minLength: CheinSpace.side)
                        Text(PriceQuote.yuan(part.value))
                            .font(.chein(.footnote))
                            .monospacedDigit()
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            L18TpmSmallButton(title: CheinCopy(zh: "回到定价调整终价", en: "Back to pricing to adjust the final price"), fill: true, haptic: .selection) {
                back()
            }
            .padding(.top, CheinRadius.xs)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    private var splitBar: some View {
        let items = parts
        let total = max(priceValue, 1)
        return GeometryReader { geo in
            HStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, part in
                    let share = barShown ? part.value / total : 1 / Double(max(items.count, 1))
                    part.color
                        .frame(width: max(0, geo.size.width * share))
                        .overlay {
                            Text("\(Int((part.value / total * 100).rounded()))%")
                                .font(.chein(.caption, weight: .semibold))
                                .foregroundStyle(CheinColor.primaryText)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                        }
                }
            }
        }
        .frame(height: CheinSpace.sectionTop)
        .clipShape(CheinRadius.continuous(CheinRadius.xs))
        .padding(.vertical, CheinRadius.xs / 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(items.map { "\($0.name.text(lang)) \(Int(($0.value / total * 100).rounded()))%" }.joined(separator: ", ")))
    }

    private func groupTitle(_ copy: CheinCopy) -> some View {
        L18Label(copy: copy, style: .footnote, color: CheinColor.textTertiary)
            .padding(.horizontal, CheinSpace.side * 2)
            .padding(.top, CheinSpace.titleToContent)
            .padding(.bottom, CheinRadius.xs - 1)
            .accessibilityAddTraits(.isHeader)
    }

    private var profileSheet: some View {
        VStack(alignment: .leading, spacing: 0) {
            L18SheetHeader(title: partner.name, onClose: { sheet = nil })
                .padding(.bottom, CheinRadius.s)
            VStack(alignment: .leading, spacing: 0) {
                if let blurb = partner.blurb {
                    L18Label(copy: blurb, style: .footnote, color: CheinColor.textSecondary)
                        .lineSpacing(CheinRadius.xs / 2)
                        .padding(.bottom, CheinRadius.xs)
                }
                ForEach(Array(partner.rows.enumerated()), id: \.offset) { index, row in
                    L18TpmKeyValue(key: row.key, value: row.value, top: index > 0 || partner.blurb != nil)
                        .accessibilityElement(children: .combine)
                }
                CheinButton(L18Copy.close.text(lang), kind: .secondary, haptic: .light) { sheet = nil }
                    .padding(.top, CheinRadius.s)
            }
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
            .padding(.bottom, CheinSpace.titleToContent)
        }
        .l18Sheet(full: false)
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
