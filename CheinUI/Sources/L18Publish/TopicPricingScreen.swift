import SwiftUI
import CheinDesign

struct TopicPricingScreen: View {
    var state: String
    @Environment(\.cheinLang) private var lang
    @State private var live: String
    @State private var mode = 0
    @State private var leadCost = "200"
    @State private var teamSize = "10"
    @State private var price = 49.0
    @State private var toast: CheinCopy?
    @State private var opened: String?
    @State private var partner: PartnerPick?

    init(state: String) {
        self.state = state
        _live = State(initialValue: state)
    }

    private var math: PriceQuote {
        PriceQuote(mode: mode, leadCost: Double(leadCost) ?? 0, teamSize: Double(teamSize) ?? 0, price: price)
    }

    private var locked: Bool { live == "saved" || live == "submitting" }

    var body: some View {
        ZStack {
            CheinColor.ground.ignoresSafeArea()
            VStack(spacing: 0) {
                nav
                content
            }
            .scaleEffect(partner == nil ? 1 : 0.94)
            if let pick = partner {
                L18PushCover {
                    TopicPricingPartnerScreen(state: "normal", partnerIndex: pick.id, onClose: { partner = nil })
                }
            }
        }
        .animation(CheinMotion.push, value: partner?.id)
        .modifier(L18SwipeBack { report(CheinCopy(zh: "已返回", en: "Went back")) })
        .overlay(alignment: .bottom) { if let toast { L18Toast(copy: toast).padding(.bottom, CheinSpace.sectionTop) } }
        .onChange(of: state) { _, _ in live = state }
        .task(id: live) {
            guard live == "submitting" else { return }
            try? await Task.sleep(for: .milliseconds(1300))
            guard !Task.isCancelled, live == "submitting" else { return }
            live = "saved"
        }
        .accessibilityIdentifier(opened ?? "topic-pricing")
    }

    private var nav: some View {
        HStack {
            CheinBackButton { report(CheinCopy(zh: "已返回", en: "Went back")) }
            Spacer(minLength: CheinSpace.side)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder
    private var content: some View {
        if live == "loading" {
            ScrollView { L18Skeleton(rows: 3) }
        } else if live == "error" {
            status(
                title: CheinCopy(zh: "定价信息加载失败", en: "Couldn't load pricing"),
                message: CheinCopy(zh: "网络异常，请稍后重试", en: "Network error. Please try again later"),
                button: L18Copy.retry,
                route: nil
            ) { live = "normal" }
        } else if live == "missing-param" {
            status(
                title: CheinCopy(zh: "缺少主题信息", en: "Theme info is missing"),
                message: CheinCopy(zh: "这个定价链接缺少主题参数", en: "This pricing link is missing the theme parameter"),
                button: L18Copy.back,
                route: nil
            ) {}
        } else {
            form
        }
    }

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L18Label(copy: CheinCopy(zh: "确认终价", en: "Confirm final price"), style: .largeTitle, weight: .bold)
                    .padding(.horizontal, CheinSpace.side)
                modeSegment

                if mode == 0 && live != "saved" {
                    L18Card {
                        L18Label(copy: CheinCopy(zh: "带队成本", en: "Cost of leading a team"), style: .body, weight: .semibold)
                            .padding(.horizontal, CheinSpace.side)
                        L18Label(copy: CheinCopy(zh: "本团带队总成本", en: "Total team leader cost for this group"), style: .footnote, color: CheinColor.textSecondary)
                            .padding(.horizontal, CheinSpace.side)
                        CheinField("0", text: $leadCost)
                            .disabled(locked)
                            .padding(.horizontal, CheinSpace.side)
                        L18Req(copy: CheinCopy(zh: "成团人数", en: "Minimum to run"))
                            .padding(.horizontal, CheinSpace.side)
                        CheinField("0", text: $teamSize)
                            .disabled(locked)
                            .padding(.horizontal, CheinSpace.side)
                        if let teamError = math.teamError {
                            L18Label(copy: teamError, style: .footnote, color: CheinColor.destructive)
                                .padding(.horizontal, CheinSpace.side)
                        }
                        CheinButton(CheinCopy(zh: "重新计算地板", en: "Recalculate the floor").text(lang), kind: .secondary, enabled: !locked) {
                            report(CheinCopy(zh: "已按新成本重算最低价", en: "Minimum price recalculated with the new cost"))
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                    .padding(.horizontal, CheinSpace.side)
                }

                L18Card {
                    HStack {
                        L18Label(copy: CheinCopy(zh: "最低价", en: "Lowest price"), style: .body)
                        Spacer(minLength: CheinSpace.side)
                        L18Label(copy: CheinCopy(zh: money(math.floor, whole: true), en: money(math.floor, whole: true)), style: .title2, weight: .bold)
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                .padding(.horizontal, CheinSpace.side)

                L18Card {
                    HStack {
                        L18Label(copy: CheinCopy(zh: "你的终价", en: "Your final price"), style: .body, weight: .semibold)
                        Spacer(minLength: CheinSpace.side)
                        L18Label(copy: CheinCopy(zh: money(price, whole: true), en: money(price, whole: true)), style: .title2, weight: .bold)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    HStack(spacing: CheinSpace.cardGap) {
                        Slider(value: $price, in: min(math.floor, price)...max(math.maxPrice, price), step: 1)
                            .tint(CheinColor.primaryFill)
                            .disabled(locked)
                        if !locked {
                            HStack(spacing: 0) {
                                priceStep("minus", -1)
                                Text("\(Int(price))")
                                    .font(.chein(.body))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                                priceStep("plus", 1)
                            }
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    HStack {
                        Text(lang == .en ? "Floor \(plain(math.floor))" : "地板 \(plain(math.floor))")
                        Spacer(minLength: CheinSpace.side)
                        Text(lang == .en ? "Highest \(plain(math.maxPrice))" : "最高 \(plain(math.maxPrice))")
                    }
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                    if let priceError = math.priceError {
                        L18Label(copy: priceError, style: .footnote, color: CheinColor.destructive)
                            .padding(.horizontal, CheinSpace.side)
                    }
                    feeRow(CheinCopy(zh: "平台服务费", en: "Platform service fee"), CheinCopy(zh: "\(money(math.fee))（10%）", en: "\(money(math.fee)) (10%)"))
                    feeRow(CheinCopy(zh: "预计到手", en: "Estimated to receive"), CheinCopy(zh: money(math.take), en: money(math.take)))
                    L18Label(
                        copy: CheinCopy(
                            zh: "上海同类已开售均价 ¥45（12 个样本）",
                            en: "Average on sale in Shanghai ¥45 (12 samples)"
                        ),
                        style: .footnote,
                        color: CheinColor.textSecondary
                    )
                    .padding(.horizontal, CheinSpace.side)
                    L18Label(copy: math.delta, style: .footnote, color: CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                }
                .padding(.horizontal, CheinSpace.side)

                L18Card {
                    L18Label(copy: CheinCopy(zh: "结算待处理", en: "Settlement pending"), style: .body, weight: .semibold)
                        .padding(.horizontal, CheinSpace.side)
                    VStack(alignment: .leading) {
                        L18Label(copy: CheinCopy(zh: "外滩夜行 · 周五场", en: "Bund Night Walk · Friday session"), style: .body)
                        L18Label(copy: CheinCopy(zh: "¥136.00", en: "¥136.00"), style: .body, weight: .semibold)
                        L18Label(copy: CheinCopy(zh: "商家核销数据待确认", en: "Merchant redemption data pending confirmation"), style: .footnote, color: CheinColor.textSecondary)
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                .padding(.horizontal, CheinSpace.side)

                L18Card {
                    L18Label(copy: CheinCopy(zh: "合作阵容", en: "Collaboration lineup"), style: .body, weight: .semibold)
                        .padding(.horizontal, CheinSpace.side)
                    ForEach(Array(PriceQuote.lineup.enumerated()), id: \.offset) { index, row in
                        Button {
                            opened = CheinLink.to("topic-pricing-partner")
                            partner = PartnerPick(id: index)
                            report(CheinCopy(zh: "已打开\(row.name.zh)的结算条款", en: "Opened \(row.name.en)’s settlement terms"))
                        } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    L18Label(copy: row.name, style: .body, weight: .semibold)
                                    L18Label(copy: row.terms, style: .footnote, color: CheinColor.textSecondary)
                                }
                                Spacer(minLength: CheinSpace.side)
                                Image(systemName: "chevron.right")
                                    .font(.chein(.footnote, weight: .semibold))
                                    .foregroundStyle(CheinColor.textTertiary)
                            }
                            .frame(minHeight: CheinSpace.rowHeight)
                            .padding(.horizontal, CheinSpace.side)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(L18TopicEditorPressStyle())
                        .accessibilityLabel(Text(lang == .en
                            ? "View settlement terms for \(row.name.en)"
                            : "查看\(row.name.zh)的结算条款"))
                    }
                }
                .padding(.horizontal, CheinSpace.side)

                if live == "saved" {
                    L18Banner(
                        title: CheinCopy(zh: "终价已确认，请等待开售审核", en: "Final price confirmed; awaiting sales review"),
                        tone: .ok
                    )
                    CheinButton(CheinCopy(zh: "确认终价并提交开售审核", en: "Confirm final price and submit for sales review").text(lang)) {
                        report(CheinCopy(zh: "终价已确认", en: "Final price already confirmed"))
                    }
                    .opacity(0.4)
                    .padding(.horizontal, CheinSpace.side)
                    CheinButton(CheinCopy(zh: "查看项目", en: "View project").text(lang), kind: .secondary) {
                        opened = CheinLink.to("project-detail")
                        report(CheinCopy(zh: "已打开项目", en: "Opened the project"))
                    }
                    .padding(.horizontal, CheinSpace.side)
                    CheinButton(CheinCopy(zh: "重新调整终价", en: "Readjust the final price").text(lang), kind: .secondary) {
                        live = "normal"
                        report(CheinCopy(zh: "可以重新调整终价", en: "You can adjust the final price again"))
                    }
                    .padding(.horizontal, CheinSpace.side)
                } else if live == "submitting" {
                    ProgressView()
                        .tint(CheinColor.primaryText)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.primaryFill, in: Capsule())
                        .padding(.horizontal, CheinSpace.side)
                        .accessibilityLabel(CheinCopy(zh: "确认终价并提交开售审核", en: "Confirm final price and submit for sales review").text(lang))
                } else {
                    L18GateButton(
                        title: CheinCopy(zh: "确认终价并提交开售审核", en: "Confirm final price and submit for sales review"),
                        ready: math.ok,
                        missing: math.teamError ?? math.priceError ?? CheinCopy(zh: "请先把终价调到最低价以上", en: "Raise the final price to at least the minimum"),
                        action: { live = "submitting" },
                        onMissing: { report($0) }
                    )
                    .padding(.horizontal, CheinSpace.side)
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    private var modeSegment: some View {
        HStack(spacing: 0) {
            modeChoice(CheinCopy(zh: "有人带", en: "Someone leading"), on: mode == 0) { mode = 0 }
            modeChoice(CheinCopy(zh: "无人带", en: "No one leading"), on: mode == 1) { mode = 1 }
        }
        .padding(4)
        .background(CheinColor.secondaryFill, in: Capsule())
        .padding(.horizontal, CheinSpace.side)
        .opacity(locked ? 0.4 : 1)
        .cheinHaptic(.selection, trigger: mode)
    }

    private func modeChoice(_ title: CheinCopy, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title.text(lang))
                .font(.chein(.body, weight: on ? .semibold : .regular))
                .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .padding(.horizontal, CheinSpace.cardGap)
                .background(on ? CheinColor.primaryFill : Color.clear, in: Capsule())
        }
        .buttonStyle(L18TopicEditorPressStyle())
        .disabled(locked)
    }

    private func priceStep(_ symbol: String, _ delta: Double) -> some View {
        Button {
            price = min(999, max(0, price + delta))
        } label: {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
        }
        .buttonStyle(L18TopicEditorPressStyle())
        .accessibilityLabel(Text(delta < 0 ? (lang == .en ? "Decrease" : "减少") : (lang == .en ? "Increase" : "增加")))
    }

    private func feeRow(_ title: CheinCopy, _ value: CheinCopy) -> some View {
        HStack {
            L18Label(copy: title, style: .body, color: CheinColor.textSecondary)
            Spacer(minLength: CheinSpace.side)
            L18Label(copy: value, style: .body, weight: .semibold)
        }
        .frame(minHeight: CheinHit.minimum)
        .padding(.horizontal, CheinSpace.side)
    }

    private func status(title: CheinCopy, message: CheinCopy, button: CheinCopy, route: String?, go: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L18Label(copy: CheinCopy(zh: "确认终价", en: "Confirm final price"), style: .largeTitle, weight: .bold)
            L18Label(copy: title, style: .title3, weight: .semibold)
            L18Label(copy: message, style: .body, color: CheinColor.textSecondary)
            CheinButton(button.text(lang)) {
                if let route { opened = route }
                report(button == L18Copy.back ? CheinCopy(zh: "已返回", en: "Went back") : CheinCopy(zh: "正在重新加载定价", en: "Pricing is loading again"))
                go()
            }
        }
        .padding(CheinSpace.side)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func report(_ copy: CheinCopy) { toast = copy }

    private func money(_ value: Double, whole: Bool = false) -> String {
        let rounded = (value * 100).rounded() / 100
        let digits = String(format: "%.2f", rounded)
        if whole { return "¥\(digits)" }
        let trimmed = digits.hasSuffix("00") ? String(digits.dropLast(3)) : digits
        return "¥\(trimmed)"
    }

    private func plain(_ value: Double) -> String {
        "¥\(Int(value.rounded()))"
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

    var teamError: CheinCopy? {
        mode == 0 && teamSize <= 0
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
        let amount = Int(floor)
        return CheinCopy(zh: "不能低于最低价 ¥\(amount)", en: "Can't go below the minimum ¥\(amount)")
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

    struct Partner: Identifiable {
        var id: Int
        var name: CheinCopy
        var terms: CheinCopy
        var club: Bool
        var shareMode: Int
        var shareRate: Double
        var fixedFee: Double
        var blurb: CheinCopy?
        var rows: [(CheinCopy, CheinCopy, Bool)]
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
            blurb: CheinCopy(zh: "专注城市夜行与老建筑导览的俱乐部，每周两场带队活动。", en: "A club for night walks and old-building tours, with two guided sessions a week."),
            rows: [
                (CheinCopy(zh: "主理人", en: "Host"), CheinCopy(zh: "阿柚", en: "Ayou"), false),
                (CheinCopy(zh: "所在城市", en: "City"), CheinCopy(zh: "上海", en: "Shanghai"), false),
                (CheinCopy(zh: "俱乐部类型", en: "Club type"), CheinCopy(zh: "城市探索", en: "City exploring"), false),
                (CheinCopy(zh: "成员数", en: "Members"), CheinCopy(zh: "26 人", en: "26 people"), false),
                (CheinCopy(zh: "等级", en: "Level"), CheinCopy(zh: "Lv.3 活跃俱乐部", en: "Lv.3 Active club"), false)
            ],
            foot: CheinCopy(zh: "开售后条款锁定，按实际票款分成结算", en: "Terms lock once on sale; settled by revenue share of actual ticket sales")
        ),
        Partner(
            id: 1,
            name: CheinCopy(zh: "老码头咖啡", en: "Old Pier Coffee"),
            terms: CheinCopy(zh: "固定 · ¥15/人", en: "Fixed · ¥15/person"),
            club: false,
            shareMode: 2,
            shareRate: 0,
            fixedFee: 15,
            blurb: CheinCopy(zh: "外滩边上的烘焙工坊，可承接 20 人以内的小团。", en: "A bakery by the Bund that can host groups of up to 20."),
            rows: [
                (CheinCopy(zh: "品类", en: "Category"), CheinCopy(zh: "咖啡 · 烘焙", en: "Coffee · Bakery"), false),
                (CheinCopy(zh: "可容纳", en: "Capacity"), CheinCopy(zh: "20 人", en: "20 people"), false),
                (CheinCopy(zh: "适合路线", en: "Fits"), CheinCopy(zh: "城市定向 · 自由探索", en: "City Orienteering · Free Explore"), false),
                (CheinCopy(zh: "可承接时段", en: "Hours they can host"), CheinCopy(zh: "每天 10:00–18:00", en: "Daily 10:00–18:00"), false),
                (CheinCopy(zh: "收费方式", en: "Fee"), CheinCopy(zh: "收费承接", en: "Paid hosting"), false),
                (CheinCopy(zh: "营业时间", en: "Opening hours"), CheinCopy(zh: "09:00–21:00", en: "09:00–21:00"), false),
                (CheinCopy(zh: "门店地址", en: "Address"), CheinCopy(zh: "中山东二路 1 号", en: "1 Zhongshan East 2nd Road"), true)
            ],
            foot: CheinCopy(zh: "开售后条款锁定，按实际核销人数结算", en: "Terms lock once on sale; settled by actual redeemed attendees")
        ),
        Partner(
            id: 2,
            name: CheinCopy(zh: "思南书局", en: "Sinan Books"),
            terms: CheinCopy(zh: "章节供给 · 给权益", en: "Chapter supply · Provide perks"),
            club: false,
            shareMode: 0,
            shareRate: 0,
            fixedFee: 0,
            blurb: nil,
            rows: [
                (CheinCopy(zh: "品类", en: "Category"), CheinCopy(zh: "书店 · 文创", en: "Books · Design goods"), false),
                (CheinCopy(zh: "可容纳", en: "Capacity"), CheinCopy(zh: "12 人", en: "12 people"), false),
                (CheinCopy(zh: "收费方式", en: "Fee"), CheinCopy(zh: "免费承接", en: "Free hosting"), false),
                (CheinCopy(zh: "合作诉求", en: "What they want"), CheinCopy(zh: "希望带来更多年轻读者", en: "Wants more young readers"), false),
                (CheinCopy(zh: "门店地址", en: "Address"), CheinCopy(zh: "复兴中路 505 号", en: "505 Fuxing Middle Road"), true)
            ],
            foot: CheinCopy(zh: "开售后阵容锁定，引流型合作不产生现金分成", en: "Lineup locks once on sale; promotional partnerships have no cash revenue share")
        )
    ]
}

struct PartnerPick: Identifiable {
    var id: Int
}

struct TopicPricingPartnerScreen: View {
    var state: String
    var partnerIndex: Int
    var onClose: () -> Void = {}
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @State private var live: String
    @State private var toast: CheinCopy?
    @State private var opened: String?
    @State private var profile = false

    init(state: String, partnerIndex: Int = 0, onClose: @escaping () -> Void = {}) {
        self.state = state
        self.partnerIndex = partnerIndex
        self.onClose = onClose
        _live = State(initialValue: state)
    }

    private var partner: PriceQuote.Partner {
        let list = PriceQuote.lineup
        return list[min(max(0, partnerIndex), list.count - 1)]
    }

    private var price: Double { 49 }
    private var fee: Double { (price * PriceQuote.rate * 100).rounded() / 100 }
    private var partnerCut: Double {
        if partner.shareMode == 1 { return ((price - fee) * partner.shareRate).rounded() / 100 }
        if partner.shareMode == 2 { return partner.fixedFee }
        return 0
    }
    private var hostCut: Double { max(0, price - fee - partnerCut) }

    var body: some View {
        ZStack {
            CheinColor.ground.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    CheinBackButton {
                        report(CheinCopy(zh: "已返回定价", en: "Back to pricing"))
                        onClose()
                        dismiss()
                    }
                    Spacer(minLength: CheinSpace.side)
                    L18Label(
                        copy: partner.club
                            ? CheinCopy(zh: "合作俱乐部", en: "Partner clubs")
                            : CheinCopy(zh: "承接商家", en: "Taking merchant"),
                        style: .body,
                        weight: .semibold
                    )
                    Spacer(minLength: CheinHit.minimum)
                }
                .padding(.horizontal, CheinSpace.side)
                bodyContent
            }
            if profile {
                L18MotionSheet(pop: false, showsBehind: false, onDismiss: { profile = false }) {
                    EmptyView()
                } front: {
                    profileBody
                }
            }
        }
        .modifier(L18SwipeBack {
            report(CheinCopy(zh: "已返回定价", en: "Back to pricing"))
            onClose()
            dismiss()
        })
        .overlay(alignment: .bottom) { if let toast { L18Toast(copy: toast).padding(.bottom, CheinSpace.sectionTop) } }
        .onChange(of: state) { _, _ in live = state }
        .accessibilityIdentifier(opened ?? "topic-pricing-partner")
    }

    @ViewBuilder
    private var bodyContent: some View {
        if live == "missing-param" {
            missing(CheinCopy(zh: "合作链接已失效", en: "Collaboration link has expired"), CheinCopy(zh: "返回上一页", en: "Back to previous page"))
        } else if live == "error" {
            missing(CheinCopy(zh: "合作信息加载失败", en: "Couldn't load collaboration info"), L18Copy.retry, detail: CheinCopy(zh: "合作条款加载失败，请重试。", en: "Couldn't load collaboration terms. Please try again."))
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    if live == "loading" {
                        L18Skeleton(rows: 2)
                            .accessibilityLabel(CheinCopy(zh: "合作信息加载中", en: "Loading the collaboration").text(lang))
                    } else {
                        profileCard
                    }
                    L18SectionTitle(copy: CheinCopy(zh: "合作条款", en: "Collaboration terms"))
                    L18Card {
                        term(CheinCopy(zh: "结算方式", en: "Settlement method"), modeName)
                        if partner.shareMode == 1 {
                            term(CheinCopy(zh: "分成比例", en: "Split ratio"), CheinCopy(zh: "\(Int(partner.shareRate))%", en: "\(Int(partner.shareRate))%"))
                        }
                        if partner.shareMode == 2 {
                            term(CheinCopy(zh: "固定合作费", en: "Fixed collaboration fee"), CheinCopy(zh: "¥\(Int(partner.fixedFee))/人", en: "¥\(Int(partner.fixedFee))/person"))
                        }
                        term(CheinCopy(zh: "锁定时间", en: "Lock time"), CheinCopy(zh: "开售即锁定", en: "Locked once on sale"))
                    }
                    .padding(.horizontal, CheinSpace.side)
                    L18Label(copy: partner.foot, style: .footnote, color: CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)

                    L18SectionTitle(copy: CheinCopy(zh: "分账预览 · 按终价 \(plain(price))", en: "Split preview · at \(plain(price))"))
                    L18Card {
                        HStack {
                            L18Label(copy: CheinCopy(zh: "每卖出 1 份", en: "Per 1 sold"), style: .footnote, color: CheinColor.textSecondary)
                            Spacer(minLength: CheinSpace.side)
                            L18Label(copy: CheinCopy(zh: "怎么分", en: "How to split"), style: .footnote, color: CheinColor.textSecondary)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        splitBar
                        legend
                        CheinButton(CheinCopy(zh: "回到定价调整终价", en: "Back to pricing to adjust the final price").text(lang), kind: .secondary) {
                            opened = CheinLink.to("topic-pricing")
                            report(CheinCopy(zh: "已回到定价", en: "Back to pricing"))
                            dismiss()
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
    }

    private var profileCard: some View {
        L18Card {
            HStack {
                L18Label(copy: partner.name, style: .title3, weight: .bold)
                Spacer(minLength: CheinSpace.side)
                Button {
                    if partner.club {
                        opened = CheinLink.to("club-detail")
                        report(CheinCopy(zh: "已打开俱乐部", en: "Opened the club"))
                    } else {
                        profile = true
                    }
                } label: {
                    L18Label(copy: CheinCopy(zh: "查看", en: "View"), style: .footnote, weight: .semibold)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L18TopicEditorPressStyle())
                .accessibilityLabel(Text(lang == .en
                    ? "View \(partner.name.en)'s full page"
                    : "查看\(partner.name.zh)完整主页"))
            }
            .padding(.horizontal, CheinSpace.side)
            if let blurb = partner.blurb {
                L18Label(copy: blurb, style: .body, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
            } else if partner.rows.isEmpty {
                L18Label(copy: CheinCopy(zh: "暂无档案", en: "No profile yet"), style: .body, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
            }
            ForEach(Array(partner.rows.enumerated()), id: \.offset) { _, row in
                Button {
                    if row.2 {
                        opened = CheinLink.to("poi-detail")
                        report(CheinCopy(zh: "已打开地点", en: "Opened the place"))
                    }
                } label: {
                    HStack {
                        L18Label(copy: row.0, style: .body, color: CheinColor.textSecondary)
                        Spacer(minLength: CheinSpace.side)
                        L18Label(
                            copy: row.2
                                ? CheinCopy(zh: "\(row.1.zh) ›", en: "\(row.1.en) ›")
                                : row.1,
                            style: .body
                        )
                    }
                    .frame(minHeight: CheinHit.minimum)
                    .padding(.horizontal, CheinSpace.side)
                }
                .buttonStyle(L18TopicEditorPressStyle())
                .disabled(!row.2)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var modeName: CheinCopy {
        switch partner.shareMode {
        case 1: CheinCopy(zh: "分成型", en: "Revenue share")
        case 2: CheinCopy(zh: "固定型", en: "Fixed")
        default: CheinCopy(zh: "引流型", en: "Promotional")
        }
    }

    private func term(_ key: CheinCopy, _ value: CheinCopy) -> some View {
        HStack {
            L18Label(copy: key, style: .body, color: CheinColor.textSecondary)
            Spacer(minLength: CheinSpace.side)
            L18Label(copy: value, style: .body)
        }
        .frame(minHeight: CheinSpace.rowHeight)
        .padding(.horizontal, CheinSpace.side)
    }

    private var parts: [(CheinCopy, Double, Color)] {
        [
            (CheinCopy(zh: "平台服务费", en: "Platform service fee"), fee, CheinColor.textSecondary),
            (partner.name, partnerCut, CheinColor.warning),
            (CheinCopy(zh: "主办方", en: "Host"), hostCut, CheinColor.success)
        ].filter { $0.1 > 0 }
    }

    private var splitBar: some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                    part.2
                        .frame(width: max(geo.size.width * (part.1 / price), CheinHit.minimum))
                        .overlay {
                            Text("\(Int((part.1 / price * 100).rounded()))%")
                                .font(.chein(.caption, weight: .semibold))
                                .foregroundStyle(CheinColor.primaryText)
                        }
                }
            }
        }
        .frame(height: CheinSpace.side)
        .clipShape(Capsule())
        .padding(.horizontal, CheinSpace.side)
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                HStack {
                    Circle().fill(part.2).frame(width: CheinSpace.side, height: CheinSpace.side)
                    L18Label(copy: part.0, style: .footnote)
                    Spacer(minLength: CheinSpace.side)
                    L18Label(copy: CheinCopy(zh: plain(part.1), en: plain(part.1)), style: .footnote, weight: .semibold)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var profileBody: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L18SheetHeader(title: partner.name, onClose: { profile = false })
                if let blurb = partner.blurb {
                    L18Label(copy: blurb, style: .body, color: CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                }
                ForEach(Array(partner.rows.enumerated()), id: \.offset) { _, row in
                    HStack {
                        L18Label(copy: row.0, style: .body, color: CheinColor.textSecondary)
                        Spacer(minLength: CheinSpace.side)
                        L18Label(copy: row.1, style: .body)
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                CheinButton(L18Copy.close.text(lang), kind: .secondary) { profile = false }
                    .padding(CheinSpace.side)
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
    }

    private func missing(_ title: CheinCopy, _ button: CheinCopy, detail: CheinCopy? = nil) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L18Label(copy: title, style: .title3, weight: .semibold)
            if let detail {
                L18Label(copy: detail, style: .body, color: CheinColor.textSecondary)
            }
            CheinButton(button.text(lang)) {
                if live == "error" {
                    live = "normal"
                    report(CheinCopy(zh: "正在重新加载合作条款", en: "Terms are loading again"))
                } else {
                    opened = CheinLink.to("topic-pricing")
                    report(CheinCopy(zh: "已返回上一页", en: "Went back"))
                    dismiss()
                }
            }
        }
        .padding(CheinSpace.side)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func plain(_ value: Double) -> String {
        let digits = String(format: "%.2f", (value * 100).rounded() / 100)
        let trimmed = digits.hasSuffix("00") ? String(digits.dropLast(3)) : digits
        return "¥\(trimmed)"
    }

    private func report(_ copy: CheinCopy) { toast = copy }
}

#Preview("topic-pricing") {
    TopicPricingScreen(state: "normal")
}
