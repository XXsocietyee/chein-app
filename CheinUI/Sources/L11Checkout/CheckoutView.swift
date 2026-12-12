import SwiftUI
import CheinDesign

struct CheckoutView: View {
    var store: L11Store
    @Environment(\.cheinLang) private var lang
    @State private var joiningWaitlist = false
    @State private var refreshingWaitlist = false

    private var state: String { store.checkoutState }
    private var activity: L11Activity { store.activity }
    private var quote: L11Quote { store.quote }
    private var soldOut: Bool { ["sold-out", "waitlist", "offered"].contains(state) }

    var body: some View {
        L11Scroll {
            if state == "loading" {
                L11Skeleton()
            } else if state == "error" {
                L11Status(
                    systemImage: "wifi.exclamationmark",
                    title: t("活动信息加载失败", "Couldn't load event info"),
                    detail: t("网络异常，请检查网络后重试", "Network error. Check your network and try again"),
                    actionTitle: t("重新读取", "Reload"),
                    action: { store.checkoutState = "normal" }
                )
            } else if state == "missing-param" {
                L11Status(
                    systemImage: "exclamationmark.triangle",
                    title: t("链接缺少活动信息", "Link is missing event info"),
                    actionTitle: t("返回", "Back"),
                    action: { store.pop() }
                )
            } else if state == "gate" {
                L11Status(
                    systemImage: "lock",
                    title: t("仅俱乐部成员可报名", "Only club members can sign up"),
                    detail: t("入会后可报名", "Can sign up after joining"),
                    actionTitle: t("去加入俱乐部", "Join a club"),
                    action: { store.go("club-detail") }
                )
            } else {
                loaded
            }
        }
        .safeAreaInset(edge: .bottom) {
            if showsPay { payBar } else if state == "loading" { loadingBar }
        }
        .l11Nav(title: t("结算", "Checkout"), back: { store.pop() }, trailing: { EmptyView() })
        .task(id: state) {
            guard state == "offered" else { return }
            while store.offerSeconds > 0 {
                try? await Task.sleep(for: .seconds(1))
                store.offerSeconds -= 1
            }
        }
    }

    private var showsPay: Bool {
        ["loading", "error", "missing-param", "gate"].contains(state) == false
    }

    private var loaded: some View {
        VStack(alignment: .leading, spacing: 0) {
            if state == "already" { signedBanner }
            participants
            eventInfo
            if state == "closed" {
                L11Status(
                    systemImage: "clock",
                    title: t("报名已截止", "Sign-up closed"),
                    detail: t("这一场的报名时间已经过了", "Registration for this session has closed")
                )
            }
            if state != "closed" { fees }
            included
            refunds
            if soldOut { waitlist }
            if showsPromo { promo }
        }
    }

    private var signedBanner: some View {
        Button {
            store.go("participation-list")
        } label: {
            HStack {
                Text(t("你已报名这场活动", "You've signed up for this event"))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinRadius.s)
                Text(t("查看我的报名", "View my sign-ups"))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .accessibilityLabel(t("你已报名这场活动，点击查看我的报名", "You've signed up for this event. View my sign-ups"))
    }

    private var participants: some View {
        L11Section(title: "") {
            Button {
                store.sheet = .participants
                store.pulse(.selection)
            } label: {
                HStack {
                    HStack(spacing: CheinRadius.xs) {
                        Text(t("参与人信息", "Attendee info"))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                        Text(t("必填", "Required"))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.destructive)
                    }
                    Spacer()
                    Text("\(store.picked.count)/\(store.need)")
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                        .monospacedDigit()
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(.plain)
            participantBody
        }
    }

    @ViewBuilder
    private var participantBody: some View {
        if state == "participant-error" {
            L11Note(
                title: t("参与人信息加载失败", "Couldn't load attendee info"),
                detail: t("网络异常，请稍后重试", "Network error. Please try again later"),
                actionTitle: t("重试", "Retry"),
                action: { store.checkoutState = "normal" }
            )
        } else {
            let people = store.picked.compactMap { id in store.participants.first { $0.id == id } }
            if people.isEmpty == false {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    ForEach(people, id: \.id) { person in
                        Button {
                            store.sheet = .participants
                        } label: {
                            HStack {
                                Text(person.name)
                                    .font(.chein(.body, weight: .semibold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                Text(person.phone)
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.textSecondary)
                                Spacer()
                            }
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.surface, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            if store.triedParticipants && people.count < store.need {
                L11Note(
                    title: store.need > 1
                        ? t("本单需要 \(store.need) 位参与人，还差 \(store.need - people.count) 位", "This order needs \(store.need) participants, still need \(store.need - people.count)")
                        : t("请选择参与人信息", "Choose participant info"),
                    actionTitle: t("去选择", "Choose"),
                    action: { store.sheet = .participants }
                )
            }
        }
    }

    private var eventInfo: some View {
        L11Section(title: t("活动信息", "Event details")) {
            Button {
                store.dialog = .address(full: false)
                store.pulse(.selection)
            } label: {
                HStack(spacing: CheinRadius.s) {
                    CheinRadius.continuous(CheinRadius.s)
                        .fill(CheinColor.secondaryFill)
                        .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        Text(activity.name.text(lang))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(activity.dateShort.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(t("集合点 · \(activity.meeting.text(lang))", "Meeting point · \(activity.meeting.text(lang))"))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: CheinRadius.xs)
                }
                .frame(minHeight: CheinSpace.rowHeight)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(t("在地图中打开 \(activity.address.text(lang))", "Open in Maps \(activity.address.text(lang))"))
        }
    }

    private var fees: some View {
        L11Section(title: t("费用明细", "Price details")) {
            L11Card {
                Button {
                    guard activity.tickets.count > 1, store.waitlist != .offered else { return }
                    store.sheet = .tickets
                    store.pulse(.selection)
                } label: {
                    feeLine(
                        quote.ticket.name.text(lang),
                        value: quote.ticket.priceText(lang: lang),
                        chevron: activity.tickets.count > 1 && store.waitlist != .offered
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(t("切换票种，当前 \(quote.ticket.name.text(lang))", "Switch ticket type, current \(quote.ticket.name.text(lang))"))
                stepper
                feeLine(t("截止日期", "Deadline"), value: quote.ticket.deadline.text(lang))
                if quote.ticket.price > 0 {
                    feeLine(t("订单金额", "Order amount"), value: L11Money.plain(quote.subtotal))
                    Button {
                        store.sheet = .coupons
                        store.pulse(.selection)
                    } label: {
                        feeLine(t("优惠券", "Coupon"), value: couponValue, valueColor: store.couponID == nil ? CheinColor.textTertiary : CheinColor.success, chevron: true)
                    }
                    .buttonStyle(.plain)
                    if store.promo.isEmpty == false {
                        feeLine(t("优惠码 \(store.promo)", "Promo code \(store.promo)"), value: "-\(L11Money.plain(quote.promo))", valueColor: CheinColor.success)
                    }
                    Button {
                        store.usePoints.toggle()
                        store.pulse(.selection)
                    } label: {
                        pointsLine
                    }
                    .buttonStyle(.plain)
                }
                feeLine(t("总计", "Total"), value: L11Money.plain(quote.total), emphasize: true)
            }
        }
    }

    private var couponValue: String {
        if store.couponID != nil { return "-\(L11Money.plain(quote.coupon))" }
        let usable = L11Fixtures.coupons.filter { store.couponUsable($0, subtotal: quote.subtotal) }.count
        if usable == 0 { return t("暂无可用", "None available") }
        return t("\(usable) 张可用", "\(usable) available")
    }

    private var stepper: some View {
        HStack {
            Text(t("数量", "Quantity"))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
            if quote.ticket.seats > 1 {
                Text(t("每份 \(quote.ticket.seats) 人", "Per portion \(quote.ticket.seats) people"))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            HStack(spacing: CheinRadius.xs) {
                stepButton("minus", label: t("减少", "Reduce"), dimmed: store.qty <= 1) {
                    store.changeQty(by: -1, lang: lang)
                }
                Text("\(store.qty)")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .monospacedDigit()
                    .frame(minWidth: CheinSpace.titleToContent)
                stepButton("plus", label: t("增加", "Increase"), dimmed: store.qty >= store.maxQty) {
                    store.changeQty(by: 1, lang: lang)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(t("数量", "Quantity"))
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private func stepButton(_ image: String, label: String, dimmed: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: image)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(dimmed ? CheinColor.textTertiary : CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var pointsLine: some View {
        HStack(spacing: CheinRadius.s) {
            Text(t("积分抵扣", "Points discount"))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if store.usePoints {
                Text(t("（抵扣积分\(quote.pointsUsed)）", "(Points redeemed \(quote.pointsUsed))"))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(t("可用 \(L11Fixtures.points) 积分", "Available \(L11Fixtures.points) pts"))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: CheinRadius.xs)
            Text("-\(L11Money.fixed(quote.pointsMoney))")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.success)
                .monospacedDigit()
            L11Radio(isOn: store.usePoints)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private func feeLine(_ title: String, value: String, valueColor: Color = CheinColor.textPrimary, chevron: Bool = false, emphasize: Bool = false) -> some View {
        HStack {
            Text(title)
                .font(.chein(emphasize ? .body : .body, weight: emphasize ? .bold : .regular))
                .foregroundStyle(emphasize ? CheinColor.textPrimary : CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: CheinRadius.s)
            Text(value)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(valueColor)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private var included: some View {
        L11Section(title: t("包含内容", "What's included")) {
            L11Card {
                feeLine(t("线索卡", "Clue card"), value: t("每人 1 套", "1 set per person"))
                feeLine(t("终点热饮", "Hot drink at the finish"), value: t("每人 1 杯", "1 cup per person"))
                feeLine(t("入场方式", "Entry method"), value: t("出示票夹入场码", "Show wallet entry code"))
            }
        }
    }

    private var refunds: some View {
        L11Section(title: t("退款规则", "Refund rules")) {
            L11Card {
                feeLine(t("集合前 24 小时以上", "More than 24 hours before meetup"), value: t("全额退", "Full refund"))
                feeLine(t("集合前 24 小时内", "Within 24 hours before meetup"), value: t("退 50%", "50% off"))
                feeLine(t("开始后", "After start"), value: t("不退", "Non-refundable"))
            }
        }
    }

    private var showsPromo: Bool {
        state != "closed" && (soldOut == false || store.waitlist == .offered) && quote.ticket.price > 0
    }

    private var promo: some View {
        L11Section(title: t("优惠码", "Promo code")) {
            L11Card {
                if store.promo.isEmpty == false {
                    HStack(spacing: CheinRadius.s) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(CheinColor.success)
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            Text(t("\(store.promo) 已生效", "\(store.promo) In effect"))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                            Text(t("立减 ¥8", "¥8 off"))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
                        }
                        Spacer()
                        Button {
                            store.clearPromo()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.chein(.footnote, weight: .bold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(t("清除优惠码", "Clear promo code"))
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                } else {
                    HStack(spacing: CheinRadius.s) {
                        Text(t("优惠码", "Promo code"))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textSecondary)
                        TextField(
                            t("输入优惠码", "Enter a promo code"),
                            text: Binding(get: { store.promoDraft }, set: { store.promoDraft = $0 })
                        )
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .textInputAutocapitalization(.characters)
                        .disabled(store.promoBusy)
                        L11Pill(
                            title: store.promoBusy ? t("核验中…", "Verifying…") : t("使用", "Use"),
                            kind: store.promoBusy ? .secondary : .primary,
                            busy: store.promoBusy,
                            fills: false
                        ) {
                            store.applyPromo(lang: lang)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                    if store.promoError.isEmpty == false {
                        Text(store.promoError)
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.destructive)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, CheinSpace.side)
                            .padding(.bottom, CheinRadius.s)
                    }
                }
            }
            Text(t("可试用优惠码 CHEIN8", "Try promo code CHEIN8"))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var waitlist: some View {
        L11Section(title: t("候补状态", "Waitlist")) {
            L11Card {
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    Text(waitTitle)
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(store.waitlist == .offered ? CheinColor.success : CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(waitDetail)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    waitActions
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var waitTitle: String {
        switch store.waitlist {
        case .offered: t("名额已为你保留", "A spot is reserved for you")
        case .waiting: t("候补排队中", "On the waitlist")
        case .left: t("已退出候补", "Left the waitlist")
        case .none: t("本票种已满", "This ticket type is full")
        }
    }

    private var waitDetail: String {
        switch store.waitlist {
        case .offered:
            let clock = String(format: "%02d:%02d", store.offerSeconds / 60, store.offerSeconds % 60)
            return t("请在 \(clock) 内完成报名；下单后以支付结果为准。", "Please \(clock) to sign up; after ordering, the payment result is final.")
        case .waiting:
            return t("有名额时系统会按加入顺序保留，请稍后回来刷新。你目前排在第 2 位。", "When a spot opens, it's reserved in join order. Check back and refresh later. You're currently #2.")
        case .left:
            return t("本票种仍已满，如仍需参加可重新加入候补。", "This ticket type is still full. Rejoin the waitlist if you still want to attend.")
        case .none:
            return t("加入后按先到先得顺序候补；名额保留有时限。", "Waitlist is first come, first served after joining. Spots are held for a limited time.")
        }
    }

    @ViewBuilder
    private var waitActions: some View {
        switch store.waitlist {
        case .offered:
            Button {
                store.dialog = .giveUpSpot
                store.pulse(.warning)
            } label: {
                Text(t("放弃名额", "Give up spot"))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(.plain)
        case .waiting:
            HStack(spacing: CheinSpace.side) {
                Button {
                    refreshingWaitlist = true
                    Task {
                        try? await Task.sleep(for: .milliseconds(900))
                        refreshingWaitlist = false
                        store.refreshWaitlist(lang: lang)
                    }
                } label: {
                    Text(refreshingWaitlist ? t("刷新中…", "Refreshing…") : t("刷新状态", "Refresh status"))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
                .disabled(refreshingWaitlist)
                Button {
                    store.dialog = .leaveWaitlist
                    store.pulse(.warning)
                } label: {
                    Text(t("退出候补", "Leave waitlist"))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
            }
        case .left, .none:
            L11Pill(
                title: store.waitlist == .left ? t("重新加入候补", "Rejoin waitlist") : t("加入候补", "Join waitlist"),
                kind: .secondary,
                busy: joiningWaitlist
            ) {
                joiningWaitlist = true
                Task {
                    try? await Task.sleep(for: .milliseconds(900))
                    joiningWaitlist = false
                    store.joinWaitlist(lang: lang)
                }
            }
        }
    }

    private var payBar: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            if state == "submit-failed" {
                L11Note(
                    title: t("这次报名还没完成", "This sign-up isn't complete yet"),
                    detail: t("报名服务暂时不可用，请稍后重试", "Sign-up is temporarily unavailable. Please try again later"),
                    tone: CheinColor.textSecondary,
                    actionTitle: t("重新提交", "Resubmit"),
                    action: { store.beginPay(lang: lang) }
                )
            }
            if state == "already" {
                L11Note(
                    title: t("暂不可报名", "Can't sign up yet"),
                    detail: t("你已有该票种报名，请从报名订单继续处理", "You already signed up for this ticket type; continue from the sign-up order"),
                    tone: CheinColor.textSecondary,
                    actionTitle: t("查看订单", "View order"),
                    action: { store.go("order-detail") }
                )
            }
            Button {
                store.consent.toggle()
                store.pulse(.selection)
            } label: {
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    L11Radio(isOn: store.consent)
                    Text(t("同意将姓名、手机号提供给主办方，用于报名核验", "I agree to share my name and phone number with the host for sign-up verification"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .buttonStyle(.plain)
            HStack(alignment: .center, spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(L11Money.plain(quote.total))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .monospacedDigit()
                    Text(savedLine)
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                cta
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        .padding(.bottom, CheinSpace.side)
        .background(.ultraThinMaterial)
    }

    private var savedLine: String {
        if quote.saved > 0 {
            return t("合计 · 已省 \(L11Money.plain(quote.saved))", "Total · Saved \(L11Money.plain(quote.saved))")
        }
        return t("合计", "Total")
    }

    @ViewBuilder
    private var cta: some View {
        if state == "closed" {
            CheinButton(
                t("报名已截止", "Sign-up closed"),
                enabled: false,
                disabledReason: t("报名已截止，看看其它场次吧", "Sign-ups are closed. Try another session.")
            ) {}
        } else if state == "already" {
            L11Pill(title: t("暂不可报名", "Can't sign up yet"), dimmed: true) {
                store.toast(t("你已报名这场活动", "You've signed up for this event"), haptic: .warning)
            }
        } else if soldOut && store.waitlist != .offered {
            L11Pill(title: soldCta, dimmed: true) {
                store.toast(t("本票种已满，可先加入候补", "This ticket type is full. Join the waitlist first"), haptic: .warning)
            }
        } else if state == "paying" {
            L11Pill(title: "", busy: true) {}
                .accessibilityLabel(t("正在加载", "Loading"))
        } else if store.picked.count < store.need {
            L11Pill(title: t("请选择参与人信息", "Choose participant info"), dimmed: true) {
                store.triedParticipants = true
                store.sheet = .participants
                store.pulse(.warning)
            }
        } else if store.consent == false {
            L11Pill(title: t("请先勾选信息共享同意", "Check the box to allow info sharing first"), dimmed: true) {
                store.toast(t("请先勾选信息共享同意", "Check the box to allow info sharing first"), haptic: .warning)
            }
        } else {
            L11Pill(
                title: quote.total > 0 ? t("付款", "Pay") : t("确认报名", "Confirm sign-up"),
                busy: store.payBusy
            ) {
                store.beginPay(lang: lang)
            }
        }
    }

    private var soldCta: String {
        switch store.waitlist {
        case .waiting: t("候补排队中", "On the waitlist")
        case .left: t("已退出候补", "Left the waitlist")
        default: t("等待候补名额", "Waiting for a waitlist spot")
        }
    }

    private var loadingBar: some View {
        HStack {
            CheinRadius.continuous(CheinRadius.xs)
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.side)
            L11Pill(title: "", dimmed: true) {}
                .accessibilityLabel(t("正在加载", "Loading"))
                .disabled(true)
        }
        .padding(CheinSpace.side)
        .background(.ultraThinMaterial)
    }

    private func t(_ zh: String, _ en: String) -> String {
        L11TextPair.text(lang, zh: zh, en: en)
    }
}
