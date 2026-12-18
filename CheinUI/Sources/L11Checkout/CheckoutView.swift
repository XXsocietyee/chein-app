import SwiftUI
import CheinDesign
import CheinAssets

struct CheckoutView: View {
    var store: L11Store
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cheinLang) private var lang
    @State private var joiningWaitlist = false
    @State private var refreshingWaitlist = false
    @State private var errorRetry = false
    @State private var participantRetry = false
    @State private var consentAlert = false
    @State private var consentShake = 0
    @State private var notice: CheckoutNotice?
    @State private var childAges = [8, 5]

    private var state: String { store.checkoutState }
    private var activity: L11Activity { store.activity }
    private var quote: L11Quote { store.quote }
    private var soldOut: Bool { ["sold-out", "waitlist", "offered"].contains(flow) }

    /// Server-truth states render the normal checkout underneath their banner or dialog.
    private var flow: String {
        switch state {
        case "price-changed", "pending-order", "family", "member-discount", "pay-unavailable":
            "normal"
        default:
            state
        }
    }

    private var showsBody: Bool {
        ["loading", "error", "missing-param", "gate", "quote", "quote-refused"].contains(state) == false
    }

    var body: some View {
        L11Scroll {
            switch state {
            case "loading":
                loadingSkeleton
            case "error":
                errorState
            case "missing-param":
                pageStatus(
                    systemImage: "exclamationmark.triangle",
                    title: t("链接缺少活动信息", "Link is missing event info"),
                    actionTitle: t("返回", "Back"),
                    action: { store.pop() }
                )
            case "gate":
                pageStatus(
                    systemImage: "lock",
                    title: t("仅俱乐部成员可报名", "Only club members can sign up"),
                    detail: t("入会后可报名", "Can sign up after joining"),
                    actionTitle: t("去加入俱乐部", "Join a club"),
                    action: { store.go(CheinLink.to("club-detail"), params: ["id": "c1"]) }
                )
            case "quote":
                quoteState
            case "quote-refused":
                pageStatus(
                    systemImage: "exclamationmark.triangle",
                    title: t("这个票种暂时买不了", "This ticket type isn't available right now"),
                    detail: t("活动方刚调整了票种或场次。刷新后会显示最新可买的票。", "The organizer just changed ticket types or sessions. Refresh to see what's available now."),
                    actionTitle: t("刷新票种", "Refresh ticket types"),
                    action: { store.checkoutState = "normal" }
                )
            case "unchecked", "no-participant", "participant-error", "free", "submit-failed", "paying", "failed", "pending", "nonrefundable", "sold-out", "waitlist", "offered", "closed", "already", "normal", "price-changed", "pending-order", "family", "member-discount", "pay-unavailable":
                loaded
            default:
                loaded
            }
        }
        .safeAreaInset(edge: .bottom) {
            if showsBody && !typeSize.isAccessibilitySize { payBar } else if state == "loading" { loadingBar }
        }
        .accessibilityHidden(notice == .price)
        .overlay {
            if notice == .price {
                Color.black.opacity(0.72)
                    .ignoresSafeArea()
                    .onTapGesture(perform: dismissNotice)
                    .accessibilityHidden(true)
                    .transition(.opacity.animation(.easeInOut(duration: 0.3)))
                noticeCard(.price)
                    .accessibilityElement(children: .contain)
                    .accessibilityAddTraits(.isModal)
                    .accessibilityAction(.escape, dismissNotice)
                    .transition(.modifier(active: PriceNoticeMotion(shown: false),
                                          identity: PriceNoticeMotion(shown: true)))
            } else if let notice {
                noticeCard(notice)
                    .transition(.scale(scale: 0.92).combined(with: .opacity))
            }
        }
        .animation(CheinMotion.pop, value: notice)
        .l11Nav(title: t("结算", "Checkout"), showsBack: notice != .price, back: { store.pop() }, trailing: { EmptyView() })
        .task(id: state) { await follow(state) }
        .onChange(of: store.promo) { _, next in
            if next.isEmpty == false { store.pulse(.heavy) }
        }
    }

    private var loaded: some View {
        VStack(alignment: .leading, spacing: 0) {
            if typeSize.isAccessibilitySize {
                paymentNotice.padding(.horizontal, CheinSpace.side)
            }
            if state == "pay-unavailable" { payDownBanner }
            if state == "member-discount" { memberBanner }
            if state != "pay-unavailable" { oneTicketNote }
            if state == "family" { familyAges }
            if flow == "already" { signedBanner }
            participants
            eventInfo
            if flow == "closed" {
                L11Status(
                    systemImage: "clock",
                    title: t("报名已截止", "Sign-up closed"),
                    detail: t("这一场的报名时间已经过了", "Registration for this session has closed")
                )
            }
            if flow != "closed" { fees }
            included
            refunds
            if soldOut { waitlist }
            if showsPromo { promo }
            if typeSize.isAccessibilitySize { payBar }
        }
    }

    private var oneTicketNote: some View {
        note(
            systemImage: "info.circle",
            icon: CheinColor.textPrimary,
            title: t("每单 1 张票。", "1 ticket per order."),
            detail: t(
                "和朋友一起去：买「双人票」或付款后在票夹里「邀请同行」，把空座位发给好友。",
                "Going with a friend? Buy a \"Couple ticket\", or after paying, tap \"Invite companion\" in Tickets and send the open seat to your friend."
            ),
            detailColor: CheinColor.textSecondary,
            fill: CheinColor.textPrimary.opacity(0.06)
        )
        .padding(.horizontal, CheinSpace.side)
    }

    private var memberBanner: some View {
        note(
            systemImage: "person.2",
            icon: CheinColor.success,
            title: t("外滩夜行俱乐部成员价 · 已减 ¥10", "Bund Night Walk Club member price · ¥10 off"),
            detail: t("。俱乐部活动按成员身份自动计价，无需优惠券。", ". Club event prices are based on your membership automatically. No coupon needed."),
            detailColor: CheinColor.success,
            fill: CheinColor.success.opacity(0.13)
        )
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.s)
    }

    private var payDownBanner: some View {
        note(
            systemImage: "exclamationmark.triangle",
            icon: CheinColor.warning,
            title: t("支付通道维护中", "Payment channel under maintenance"),
            detail: t("，预计 10 分钟恢复。你的报名信息已保存，恢复后会发通知提醒你回来付款。", " About 10 minutes to recover. Your sign-up info is saved, and we'll notify you to come back and pay once it's restored."),
            detailColor: CheinColor.warning,
            fill: CheinColor.warning.opacity(0.14)
        )
        .padding(.horizontal, CheinSpace.side)
    }

    private var familyAges: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            Text(t("家庭票 · 填写孩子年龄", "Family ticket · Enter children's ages"))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            L11Card {
                ageRow(t("孩子 1", "Child 1"), index: 0)
                ageRow(t("孩子 2", "Child 2"), index: 1)
            }
            Text(t(
                "3–14 岁可用家庭票；15 岁及以上请买标准票。核销时可能会核对年龄。",
                "Ages 3–14 can use a family ticket; ages 15 and up need a standard ticket. Age may be checked at entry."
            ))
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }

    private func ageRow(_ title: String, index: Int) -> some View {
        HStack(spacing: CheinRadius.s) {
            Text(title)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: CheinRadius.s)
            Text(t("年龄", "Age"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
            Menu {
                Picker(t("\(title)的年龄", "Age for \(title)"), selection: Binding(
                    get: { childAges[index] },
                    set: { next in
                        childAges[index] = next
                        store.pulse(.selection)
                    }
                )) {
                    ForEach(1...15, id: \.self) { age in
                        Text(ageLabel(age)).tag(age)
                    }
                }
            } label: {
                HStack(spacing: CheinRadius.xs) {
                    Text(ageLabel(childAges[index]))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .contentTransition(.numericText())
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                .padding(.horizontal, CheinRadius.s)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
            }
            .accessibilityLabel(t("\(title)的年龄", "Age for \(title)"))
            .animation(CheinMotion.pop, value: childAges[index])
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private func ageLabel(_ age: Int) -> String {
        if lang == .en {
            return age == 1 ? "1 year old" : "\(age) years old"
        }
        return "\(age) 岁"
    }

    private var quoteState: some View {
        VStack(spacing: CheinSpace.side) {
            ProgressView()
                .controlSize(.large)
                .tint(CheinColor.accent)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
            Text(t("正在确认价格", "Confirming price"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(t("价格以服务器为准，含会员价和活动优惠，几秒就好。", "Prices are set by the server, including member prices and event discounts. This takes a few seconds."))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop * 2)
        .accessibilityElement(children: .combine)
    }

    private var errorState: some View {
        VStack(spacing: CheinSpace.side) {
            Image(systemName: "exclamationmark.triangle")
                .font(.chein(.largeTitle))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
            Text(t("活动信息加载失败", "Couldn't load event info"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(t("网络异常，请检查网络后重试", "Network error. Check your network and try again"))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            CheinButton(t("重试", "Retry"), enabled: errorRetry == false) {
                guard errorRetry == false else { return }
                errorRetry = true
                Task {
                    try? await Task.sleep(for: .milliseconds(900))
                    errorRetry = false
                    store.checkoutState = "normal"
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }

    private var signedBanner: some View {
        Button {
            store.go(CheinLink.to("participation-list"))
        } label: {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                Text(t("你已报名这场活动", "You've signed up for this event"))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .layoutPriority(1)
                Spacer(minLength: CheinRadius.s)
                Text(t("查看我的报名", "View my sign-ups"))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            .background(CheinColor.accent.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
        }
        .buttonStyle(L11SheetsPressStyle())
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .accessibilityLabel(t("你已报名这场活动，点击查看我的报名", "You've signed up for this event. Tap to view my sign-ups"))
    }

    private var participants: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                store.sheet = .participants
                store.pulse(.selection)
            } label: {
                HStack(alignment: .center, spacing: 6) {
                    HStack(spacing: CheinRadius.xs) {
                        Text(t("参与人信息", "Attendee info"))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("*")
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.sealInk)
                            .accessibilityHidden(true)
                        Text(t("必填", "Required"))
                            .font(.chein(.caption, weight: .medium))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .layoutPriority(1)
                    Spacer(minLength: CheinRadius.s)
                    Text("\(store.picked.count)/\(store.need)")
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .monospacedDigit()
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                }
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(L11SheetsPressStyle())
            participantBody
        }
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder
    private var participantBody: some View {
        if flow == "participant-error" {
            banner(
                systemImage: "exclamationmark.triangle",
                title: t("参与人信息加载失败", "Couldn't load attendee info"),
                detail: t("网络异常，请稍后重试", "Network error. Please try again later"),
                tint: CheinColor.destructive,
                actionTitle: participantRetry ? t("重试", "Retry") : t("重试", "Retry"),
                busy: participantRetry
            ) {
                guard participantRetry == false else { return }
                participantRetry = true
                Task {
                    try? await Task.sleep(for: .milliseconds(900))
                    participantRetry = false
                    store.checkoutState = "normal"
                }
            }
            .padding(.bottom, 22)
        } else {
            let people = store.picked.compactMap { id in store.participants.first { $0.id == id } }
            if people.isEmpty == false {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    ForEach(Array(people.enumerated()), id: \.element.id) { index, person in
                        Button {
                            store.sheet = .participants
                            store.pulse(.selection)
                        } label: {
                            HStack(spacing: 14) {
                                Text(person.name)
                                    .font(.chein(.subhead))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(person.phone)
                                    .font(.chein(.subhead))
                                    .foregroundStyle(CheinColor.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                            .padding(.bottom, 22)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .topLeading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(L11SheetsPressStyle())
                        .l11Stagger(index, step: 0.04)
                    }
                }
            }
            if store.triedParticipants && people.count < store.need {
                banner(
                    systemImage: "info.circle",
                    title: store.need > 1
                        ? t("本单需要 \(store.need) 位参与人，还差 \(store.need - people.count) 位", "This order needs \(store.need) participants, still need \(store.need - people.count) people")
                        : t("请选择参与人信息", "Choose participant info"),
                    detail: nil,
                    tint: CheinColor.destructive,
                    actionTitle: t("去选择", "Choose"),
                    busy: false
                ) {
                    store.sheet = .participants
                    store.pulse(.selection)
                }
                .padding(.bottom, 22)
            }
        }
    }

    private var eventInfo: some View {
        L11Section(title: t("活动信息", "Event details")) {
            Button {
                store.dialog = .address(full: false)
                store.pulse(.selection)
            } label: {
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    CheinPicture(activity.img)
                        .frame(width: 64, height: 64)
                        .clipShape(CheinRadius.continuous(CheinRadius.s))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(activity.name.text(lang))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(activity.dateShort.text(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: CheinRadius.xs) {
                            Image(systemName: "mappin")
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textSecondary)
                            Text(t("集合点 · \(activity.meeting.text(lang))", "Meeting point · \(activity.meeting.text(lang))"))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .layoutPriority(1)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.rowHeight)
            }
            .buttonStyle(L11SheetsPressStyle())
            .accessibilityLabel(t("在地图中打开 \(activity.address.text(lang))", "Open in Maps \(activity.address.text(lang))"))
        }
        // The attendee row already includes the section gap below its text in its 44 pt hit area.
        .padding(.top, -CheinSpace.sectionTop)
    }

    private var fees: some View {
        L11Section(title: t("费用明细", "Price details")) {
            L11Card {
                if canSwitchTicket {
                    Button {
                        store.sheet = .tickets
                        store.pulse(.selection)
                    } label: {
                        feeLine(quote.ticket.name.text(lang), value: ticketPrice, chevron: true)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L11SheetsPressStyle())
                    .accessibilityLabel(t("切换票种，当前 \(quote.ticket.name.text(lang))", "Switch ticket type, current: \(quote.ticket.name.text(lang))"))
                } else {
                    feeLine(quote.ticket.name.text(lang), value: ticketPrice)
                }
                feeSeparator
                // The mini-program sells one ticket per order (zz-opt): no quantity stepper.
                feeLine(t("截止日期", "Deadline"), value: quote.ticket.deadline.text(lang))
                if quote.ticket.price > 0 {
                    feeSeparator
                    feeLine(t("订单金额", "Order amount"), value: L11Money.plain(quote.subtotal))
                    // No coupon row: the backend prices server-side (zz-opt).
                    if store.promo.isEmpty == false {
                        feeSeparator
                        feeLine(
                            t("优惠码 \(store.promo)", "Promo code \(store.promo)"),
                            value: "-\(L11Money.plain(quote.promo))",
                            valueColor: CheinColor.success
                        )
                    }
                    feeSeparator
                    Button {
                        store.usePoints.toggle()
                        store.pulse(.selection)
                    } label: {
                        pointsLine
                    }
                    .buttonStyle(L11SheetsPressStyle())
                    .accessibilityAddTraits(.isToggle)
                    .accessibilityValue(store.usePoints ? t("已开启", "On") : t("已关闭", "Off"))
                }
                feeSeparator
                feeLine(t("总计", "Total"), value: L11Money.plain(quote.total), emphasize: true)
            }
        }
        .padding(.top, 22 - CheinSpace.sectionTop)
    }

    private var feeSeparator: some View {
        Divider()
            .padding(.leading, CheinSpace.side)
            .accessibilityHidden(true)
    }

    private var canSwitchTicket: Bool {
        activity.tickets.count > 1 && store.waitlist != .offered
    }

    private var ticketPrice: String {
        quote.ticket.price > 0 ? quote.ticket.priceText(lang: lang) : t("免费", "Free")
    }

    private var couponSummary: (text: String, color: Color) {
        if store.couponID != nil {
            return ("-\(L11Money.plain(quote.coupon))", CheinColor.success)
        }
        let usable = L11Fixtures.coupons.filter { store.couponUsable($0, subtotal: quote.subtotal) }.count
        if usable > 0 {
            return (t("\(usable) 张可用", "\(usable) available"), CheinColor.textTertiary)
        }
        return (t("暂无可用", "None available"), CheinColor.textTertiary)
    }

    private var quantityRow: some View {
        HStack(alignment: .center, spacing: CheinRadius.s) {
            Text(t("数量", "Quantity"))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if quote.ticket.seats > 1 {
                Text(t("每份 \(quote.ticket.seats) 人", "Per portion \(quote.ticket.seats) people"))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: CheinRadius.s)
            HStack(spacing: 0) {
                qtyButton("minus", t("减少", "Reduce"), delta: -1)
                Text("\(store.qty)")
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .monospacedDigit()
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                qtyButton("plus", t("增加", "Increase"), delta: 1)
            }
            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(t("数量", "Quantity"))
    }

    private func qtyButton(_ system: String, _ label: String, delta: Int) -> some View {
        Button {
            adjustQty(delta)
        } label: {
            Image(systemName: system)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
        }
        .buttonStyle(L11SheetsPressStyle())
        .accessibilityLabel(label)
    }

    private func adjustQty(_ delta: Int) {
        if delta < 0 && store.qty <= 1 {
            store.toast(t("至少 1 张", "At least 1"), haptic: .warning)
            return
        }
        if delta > 0 && store.qty >= store.maxQty {
            let left = store.ticket.left
            if left > 0 && left < L11Fixtures.maxPerOrder {
                store.toast(t("仅剩 \(left) 张", "Only \(left) pcs"), haptic: .warning)
            } else {
                let cap = L11Fixtures.maxPerOrder
                store.toast(t("每单最多 \(cap) 张", "Max per order \(cap) pcs"), haptic: .warning)
            }
            return
        }
        let nextSub = store.ticket.price * Double(store.qty + delta)
        if let id = store.couponID,
           let coupon = L11Fixtures.coupons.first(where: { $0.id == id }),
           store.couponUsable(coupon, subtotal: nextSub) == false {
            store.couponID = nil
            store.toast(t("优惠券不再满足门槛，已取消使用", "The coupon no longer meets the threshold and its use was canceled"), haptic: .warning)
        }
        store.qty += delta
        store.trimPicked()
        store.pulse(.selection)
    }

    private func pageStatus(systemImage: String, title: String, detail: String? = nil, actionTitle: String, action: @escaping () -> Void) -> some View {
        VStack(spacing: CheinSpace.side) {
            Image(systemName: systemImage)
                .font(.chein(.largeTitle))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let detail {
                Text(detail)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            CheinButton(actionTitle, action: action)
        }
        .frame(maxWidth: .infinity)
        .padding(CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }

    private var pointsLine: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                pointsTitle
                Spacer(minLength: CheinRadius.s)
                pointsValue
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                pointsTitle
                pointsValue
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: 48)
        .contentShape(Rectangle())
    }

    private var pointsTitle: some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
            Text(store.usePoints
                 ? t("积分抵扣（抵扣积分\(quote.pointsUsed)）", "Points discount (Points redeemed \(quote.pointsUsed))")
                 : t("积分抵扣", "Points discount"))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if store.usePoints == false {
                Text(t("可用 \(L11Fixtures.points) 积分", "Available \(L11Fixtures.points) pts"))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .layoutPriority(1)
    }

    private var pointsValue: some View {
        HStack(spacing: 4) {
            Text("-\(L11Money.fixed(quote.pointsMoney))")
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.success)
                .monospacedDigit()
                .fixedSize(horizontal: false, vertical: true)
            CheckoutMark(isOn: store.usePoints)
                .frame(width: CheinRadius.card)
        }
    }

    private func feeLine(_ title: String, value: String, valueColor: Color = CheinColor.textPrimary, chevron: Bool = false, emphasize: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.s) {
            Text(title)
                .font(.chein(.subhead, weight: emphasize ? .semibold : .regular))
                .foregroundStyle(emphasize ? CheinColor.textPrimary : CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
            Spacer(minLength: CheinRadius.s)
            Text(value)
                .font(emphasize ? .chein(.title3, weight: .bold) : .chein(.subhead))
                .foregroundStyle(valueColor)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .fixedSize(horizontal: false, vertical: true)
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, 13)
        .frame(minHeight: emphasize ? 53 : 47)
        .contentTransition(.numericText())
        .animation(CheinMotion.pop, value: value)
    }

    private var included: some View {
        L11Section(title: t("包含内容", "What's included")) {
            L11Card {
                feeLine(t("线索卡", "Clue card"), value: t("每人 1 套", "1 set per person"))
                feeSeparator
                feeLine(t("终点热饮", "Hot drink at the finish"), value: t("每人 1 杯", "1 cup per person"))
                feeSeparator
                feeLine(t("入场方式", "Entry method"), value: t("出示票夹入场码", "Show wallet entry code"))
            }
        }
        .padding(.top, 22 - CheinSpace.sectionTop)
    }

    private var refunds: some View {
        L11Section(title: t("退款规则", "Refund rules")) {
            L11Card {
                feeLine(t("集合前 24 小时以上", "More than 24 hours before meetup"), value: t("全额退", "Full refund"))
                feeSeparator
                feeLine(t("集合前 24 小时内", "Within 24 hours before meetup"), value: t("退 50%", "50% off"))
                feeSeparator
                feeLine(t("开始后", "After start"), value: t("不退", "Non-refundable"))
            }
        }
        .padding(.top, 22 - CheinSpace.sectionTop)
    }

    private var showsPromo: Bool {
        flow != "closed" && (soldOut == false || store.waitlist == .offered) && quote.ticket.price > 0
    }

    private var promo: some View {
        L11Section(title: t("优惠码", "Promo code")) {
            L11Card {
                if store.promo.isEmpty == false {
                    HStack(alignment: .center, spacing: CheinRadius.s) {
                        ZStack {
                            Circle().fill(CheinColor.success)
                            Image(systemName: "checkmark")
                                .font(.chein(.caption, weight: .bold))
                                .foregroundStyle(CheinColor.primaryText)
                        }
                        .frame(width: CheinRadius.card + CheinRadius.xs, height: CheinRadius.card + CheinRadius.xs)
                        .scaleEffect(store.promo.isEmpty ? 0.92 : 1)
                        .animation(CheinMotion.pop, value: store.promo.isEmpty)
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            Text(t("\(store.promo) 已生效", "\(store.promo) In effect"))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(t("立减 ¥8", "¥8 off"))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textTertiary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .layoutPriority(1)
                        Spacer(minLength: CheinRadius.s)
                        Button {
                            store.clearPromo()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.chein(.footnote, weight: .bold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                        .buttonStyle(L11SheetsPressStyle())
                        .accessibilityLabel(t("清除优惠码", "Clear promo code"))
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                } else {
                    promoEntry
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
    private var promoEntry: some View {
        if lang == .en {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                Text(t("优惠码", "Promo code"))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                promoField
            }
            .padding(CheinSpace.side)
        } else {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                Text(t("优惠码", "Promo code"))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                promoField
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
        }
    }

    private var promoField: some View {
        HStack(spacing: CheinRadius.s) {
            TextField(
                t("输入优惠码", "Enter a promo code"),
                text: Binding(get: { store.promoDraft }, set: { store.promoDraft = $0 })
            )
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            .multilineTextAlignment(lang == .en ? .leading : .trailing)
            .textInputAutocapitalization(.characters)
            .disabled(store.promoBusy)
            .frame(minHeight: CheinHit.minimum)
            promoApply
        }
    }

    private var promoApply: some View {
        Button {
            applyPromo()
        } label: {
            Group {
                Text(store.promoBusy ? t("核验中…", "Verifying…") : t("使用", "Use"))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(store.promoBusy ? CheinColor.textPrimary : CheinColor.primaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            .background(store.promoBusy ? CheinColor.secondaryFill : CheinColor.primaryFill, in: Capsule())
        }
        .buttonStyle(L11SheetsPressStyle())
        .disabled(store.promoBusy)
    }

    private func applyPromo() {
        let code = store.promoDraft.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard code.isEmpty == false else {
            store.toast(t("请输入优惠码", "Enter a promo code"), haptic: .warning)
            return
        }
        store.promoBusy = true
        store.promoError = ""
        Task {
            try? await Task.sleep(for: .milliseconds(850))
            store.promoBusy = false
            if code.hasPrefix("CHEIN") {
                store.promo = code
                store.toast(t("优惠码已生效", "Promo code applied"), haptic: .success)
            } else {
                store.promoError = t("优惠码无效或已过期", "Promo code invalid or expired")
                store.pulse(.error)
            }
        }
    }

    private var waitlist: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            Text(t("候补状态", "Waitlist status"))
                .font(.chein(.subhead, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(waitTitle)
                .font(.chein(.subhead, weight: .semibold))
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
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.titleToContent)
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
            return t(
                "请在 \(clock) 内完成报名；下单后以支付结果为准。",
                "Please finish within \(clock) to sign up; after ordering, the payment result is final."
            )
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
                    .font(.chein(.footnote, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(L11SheetsPressStyle())
        case .waiting:
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: CheinSpace.side) {
                    refreshLink
                    leaveLink
                }
                VStack(alignment: .leading, spacing: 0) {
                    refreshLink
                    leaveLink
                }
            }
        case .left, .none:
            if joiningWaitlist {
                L11Pill(title: "", busy: true) {}
                    .accessibilityLabel(t("正在加载", "Loading"))
            } else {
                CheinButton(
                    store.waitlist == .left ? t("重新加入候补", "Rejoin waitlist") : t("加入候补", "Join waitlist"),
                    kind: .secondary
                ) {
                    joiningWaitlist = true
                    Task {
                    try? await Task.sleep(for: .milliseconds(900))
                    joiningWaitlist = false
                    store.waitlist = .waiting
                    store.checkoutState = "waitlist"
                    store.toast(t("已加入候补", "Added to waitlist"), haptic: .success)
                }
                }
            }
        }
    }

    private var refreshLink: some View {
        Button {
            guard refreshingWaitlist == false else { return }
            refreshingWaitlist = true
            Task {
                try? await Task.sleep(for: .milliseconds(900))
                refreshingWaitlist = false
                store.waitlist = .offered
                store.checkoutState = "offered"
                store.offerSeconds = 15 * 60
                store.toast(t("有名额了，已为你保留", "A spot opened up and it's reserved for you"), haptic: .success)
            }
        } label: {
            Text(refreshingWaitlist ? t("刷新中…", "Refreshing…") : t("刷新状态", "Refresh status"))
                .font(.chein(.footnote, weight: .medium))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: CheinHit.minimum, alignment: .leading)
        }
        .buttonStyle(L11SheetsPressStyle())
        .disabled(refreshingWaitlist)
    }

    private var leaveLink: some View {
        Button {
            store.dialog = .leaveWaitlist
            store.pulse(.warning)
        } label: {
            Text(t("退出候补", "Leave waitlist"))
                .font(.chein(.footnote, weight: .medium))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: CheinHit.minimum, alignment: .leading)
        }
        .buttonStyle(L11SheetsPressStyle())
    }

    @ViewBuilder private var paymentNotice: some View {
        if flow == "submit-failed" {
            banner(
                systemImage: "info.circle",
                title: t("这次报名还没完成", "This sign-up isn't complete yet"),
                detail: t("报名服务暂时不可用，请稍后重试", "Sign-up is temporarily unavailable. Please try again later"),
                tint: CheinColor.accent,
                actionTitle: t("重新提交", "Resubmit"),
                busy: false
            ) {
                store.beginPay(lang: lang)
            }
            .padding(.top, CheinRadius.s)
        }
        if flow == "already" {
            banner(
                systemImage: "info.circle",
                title: t("暂不可报名", "Can't sign up yet"),
                detail: t("你已有该票种报名，请从报名订单继续处理", "You already signed up for this ticket type; continue from the sign-up order"),
                tint: CheinColor.accent,
                actionTitle: t("查看订单", "View order"),
                busy: false
            ) {
                store.go(CheinLink.to("order-list"))
            }
            .padding(.top, CheinRadius.s)
        }
    }

    private var payBar: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !typeSize.isAccessibilitySize { paymentNotice }
            consent
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 14) {
                    sum
                    cta
                }
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    sum
                    cta
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .background(CheinColor.settingsGround.opacity(0.86))
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) { Divider() }
    }

    private var consent: some View {
        Button {
            store.consent.toggle()
            consentAlert = false
            store.pulse(.selection)
        } label: {
            HStack(alignment: .center, spacing: 10) {
                CheckoutMark(isOn: store.consent, alert: consentAlert && store.consent == false)
                    .frame(width: CheinRadius.card)
                Text(t("同意将姓名、手机号提供给主办方，用于报名核验", "I agree to share my name and phone number with the host for sign-up verification"))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L11SheetsPressStyle())
        .accessibilityAddTraits(.isToggle)
        .l11Shake(consentShake)
    }

    private var sum: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L11Money.plain(quote.total))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .monospacedDigit()
                .l11Roll(quote.total)
            Text(savedLine)
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(minWidth: 76, alignment: .leading)
    }

    private var savedLine: String {
        if quote.saved > 0 {
            return t("合计 · 已省 \(L11Money.plain(quote.saved))", "Total · Saved \(L11Money.plain(quote.saved))")
        }
        return t("合计", "Total")
    }

    @ViewBuilder
    private var cta: some View {
        if flow == "closed" {
            CheinButton(
                t("报名已截止", "Sign-up closed"),
                enabled: false,
                disabledReason: t("报名已截止，看看其它场次吧", "Sign-ups are closed. Try another session.")
            ) {}
        } else if flow == "already" {
            L11Pill(title: t("暂不可报名", "Can't sign up yet"), dimmed: true) {
                store.toast(t("你已报名这场活动", "You've signed up for this event"), haptic: .warning)
            }
        } else if soldOut && store.waitlist != .offered {
            L11Pill(title: soldCta, dimmed: true) {
                store.toast(t("本票种已满，可先加入候补", "This ticket type is full. Join the waitlist first"), haptic: .warning)
            }
        } else if flow == "paying" {
            L11Pill(title: "", busy: true) {}
                .accessibilityLabel(t("正在加载", "Loading"))
        } else if store.picked.count < store.need {
            L11Pill(title: t("请选择参与人信息", "Choose participant info"), dimmed: true) {
                store.sheet = .participants
                store.pulse(.warning)
            }
        } else if store.consent == false {
            L11Pill(title: t("请先勾选信息共享同意", "Check the box to allow info sharing first"), dimmed: true) {
                alertConsent()
            }
        } else if quote.total > 0, store.acceptsPayment == false {
            EmptyView()
        } else {
            if store.payBusy {
                L11Pill(title: "", busy: true) {}
                    .accessibilityLabel(t("正在加载", "Loading"))
            } else {
                CheinButton(quote.total > 0 ? t("付款", "Pay") : t("确认报名", "Confirm sign-up")) {
                    store.beginPay(lang: lang)
                }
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
        HStack(spacing: CheinRadius.s) {
            CheinRadius.continuous(CheinRadius.xs)
                .fill(CheinColor.surface)
                .frame(maxWidth: .infinity)
                .frame(height: CheinSpace.side)
            L11Pill(title: "", dimmed: true) {}
                .accessibilityLabel(t("正在加载", "Loading"))
                .disabled(true)
        }
        .padding(CheinSpace.side)
        .background(.ultraThinMaterial)
    }

    private func alertConsent() {
        consentAlert = true
        consentShake += 1
        store.toast(t("请先勾选信息共享同意", "Check the box to allow info sharing first"), haptic: .warning)
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            consentAlert = false
        }
    }

    private func dismissNotice() {
        notice = nil
        store.pulse(.selection)
    }

    private func follow(_ state: String) async {
        notice = nil
        if state == "offered" {
            while store.offerSeconds > 0 && store.checkoutState == "offered" {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                store.offerSeconds -= 1
            }
            return
        }
        if state == "quote" {
            try? await Task.sleep(for: .milliseconds(1600))
            if store.checkoutState == "quote" { store.checkoutState = "normal" }
            return
        }
        if state == "price-changed" || state == "pending-order" {
            try? await Task.sleep(for: .milliseconds(380))
            guard store.checkoutState == state else { return }
            notice = state == "price-changed" ? .price : .pending
            store.pulse(.warning)
        }
    }

    // The preview has no verified order ID. Its sample o2 belongs to another activity.
    func reviewPendingOrder() {
        store.go(CheinLink.to("order-list"))
    }

    private func noticeCard(_ notice: CheckoutNotice) -> some View {
        let pending = notice == .pending
        return ZStack {
            if pending {
                CheinColor.ground
                    .opacity(0.72)
                    .ignoresSafeArea()
                    .onTapGesture(perform: dismissNotice)
            }
            let panel = VStack(spacing: 10) {
                Text(notice == .price
                     ? t("价格已更新", "Price updated")
                     : t("你有一笔待支付订单", "You have an unpaid order"))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: pending ? nil : 25)
                Text(notice == .price
                     ? t("活动方刚调整了价格：¥39 → ¥45。是否按新价格继续？之前填写的信息都保留。", "The organizer just changed the price: ¥39 → ¥45. Continue at the new price? Everything you entered is kept.")
                     : t("「外滩夜行 · 标准票」还有 12 分钟自动取消。同一场次只能保留一笔待支付订单。", "\"Bund Night Walk · Standard ticket\" auto-cancels in 12 minutes. Only one unpaid order is allowed per session."))
                    .font(.chein(typeSize.isAccessibilitySize ? .body : .subhead))
                    .lineSpacing(4)
                    .foregroundStyle(pending ? CheinColor.textPrimary.opacity(0.8) : Color(white: 199 / 255))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, pending ? 0 : 4)
                    .padding(.vertical, pending ? 0 : 2)
                    .padding(.bottom, pending ? 0 : 12)
                if notice == .price {
                    PriceNoticeButton(title: t("按 ¥45 继续", "Continue at ¥45"), primary: true) {
                        self.notice = nil
                        store.checkoutState = "normal"
                    }
                    PriceNoticeButton(title: t("返回", "Back"), primary: false, action: dismissNotice)
                } else {
                    CheinButton(t("查看我的订单", "View my orders")) {
                        self.notice = nil
                        reviewPendingOrder()
                    }
                    CheinButton(t("取消旧订单", "Cancel old order"), kind: .secondary) {
                        self.notice = nil
                        store.pulse(.selection)
                    }
                }
            }
            .multilineTextAlignment(.center)
            // The v36 price dialog includes a one-point border in its padding box.
            .padding(.horizontal, pending ? 22 : 23)
            .padding(.top, pending ? 28 : 31)
            .padding(.bottom, pending ? 28 : 23)
            .frame(maxWidth: .infinity)
            .background(pending ? CheinColor.surface : Color(red: 28 / 255, green: 28 / 255, blue: 31 / 255),
                        in: CheinRadius.continuous(CheinRadius.sheet))
            .overlay {
                if !pending {
                    CheinRadius.continuous(CheinRadius.sheet)
                        .strokeBorder(Color.white.opacity(0.1), lineWidth: 1)
                        .allowsHitTesting(false)
                }
            }
            .contentShape(CheinRadius.continuous(CheinRadius.sheet))
            .padding(.horizontal, 18)
            .padding(.vertical, CheinSpace.side)
            ViewThatFits(in: .vertical) {
                // Only a fitted price panel may extend past the safe area to center on screen.
                panel.fixedSize(horizontal: false, vertical: true)
                    .frame(maxHeight: pending ? nil : .infinity)
                    .ignoresSafeArea(.container, edges: typeSize.isAccessibilitySize || pending ? [] : .vertical)
                ScrollView { panel }
            }
        }
        .ignoresSafeArea(.container, edges: pending && !typeSize.isAccessibilitySize ? .vertical : [])
    }

    private func note(systemImage: String, icon: Color, title: String, detail: String, detailColor: Color, fill: Color) -> some View {
        // Prototype `.opt-note`: 16 pt icon (1 pt below the first line), 10 pt gap, 12/14 pt padding, 13 pt text.
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: systemImage)
                .font(.chein(.subhead))
                .foregroundStyle(icon)
                .frame(width: CheinSpace.side, height: CheinSpace.side)
                .padding(.top, 1)
                .accessibilityHidden(true)
            (Text(title)
                .font(.chein(.footnote, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
             + Text(detail)
                .font(.chein(.footnote))
                .foregroundStyle(detailColor))
            .fixedSize(horizontal: false, vertical: true)
            .lineSpacing(3)
            .padding(.vertical, 1.5)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(fill, in: CheinRadius.continuous(CheinRadius.s))
    }

    private var loadingSkeleton: some View {
        GeometryReader { geo in
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                CheinRadius.continuous(CheinRadius.card)
                    .fill(CheinColor.surface)
                    .frame(maxWidth: .infinity)
                    .frame(height: CheinSpace.rowHeight * 2)
                CheinRadius.continuous(CheinRadius.xs)
                    .fill(CheinColor.surface)
                    .frame(width: geo.size.width * 0.6, height: CheinSpace.side)
                CheinRadius.continuous(CheinRadius.card)
                    .fill(CheinColor.surface)
                    .frame(maxWidth: .infinity)
                    .frame(height: CheinSpace.rowHeight * 2 + CheinSpace.side + CheinRadius.xs)
                CheinRadius.continuous(CheinRadius.xs)
                    .fill(CheinColor.surface)
                    .frame(width: geo.size.width * 0.4, height: CheinSpace.side)
            }
        }
        .frame(height: CheinSpace.rowHeight * 4 + CheinSpace.sectionTop + CheinSpace.side)
        .padding(CheinSpace.side)
        .accessibilityLabel(t("正在加载", "Loading"))
    }

    private func banner(
        systemImage: String,
        title: String,
        detail: String?,
        tint: Color,
        actionTitle: String?,
        busy: Bool,
        action: @escaping () -> Void
    ) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.s))
            : AnyLayout(HStackLayout(alignment: .center, spacing: CheinRadius.s))
        return layout {
            Image(systemName: systemImage)
                .font(.chein(.body))
                .foregroundStyle(tint)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text(title)
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let detail {
                    Text(detail)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .layoutPriority(1)
            if let actionTitle {
                Button(action: action) {
                    Group {
                        if busy {
                            ProgressView().tint(CheinColor.textPrimary)
                        } else {
                            Text(actionTitle)
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
                        }
                    }
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L11SheetsPressStyle())
                .layoutPriority(2)
                .disabled(busy)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.1), in: CheinRadius.continuous(CheinRadius.s))
        .overlay {
            CheinRadius.continuous(CheinRadius.s)
                .strokeBorder(tint.opacity(0.32), lineWidth: 0.5)
        }
        .transition(.opacity.combined(with: .offset(y: 14)))
    }

    private func t(_ zh: String, _ en: String) -> String {
        CheinCopy(zh: zh, en: en).text(lang)
    }
}

// proto.css .dialog scales and fades at different speeds.
private struct PriceNoticeMotion: ViewModifier {
    let shown: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .scaleEffect(shown || reduceMotion ? 1 : 1.08)
            .animation(reduceMotion ? nil : .timingCurve(0.32, 1.28, 0.52, 1, duration: 0.35), value: shown)
            .opacity(shown ? 1 : 0)
            .animation(.easeOut(duration: 0.2), value: shown)
    }
}

private struct PriceNoticeButton: View {
    let title: String
    let primary: Bool
    let action: () -> Void
    @State private var taps = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(primary ? Color.black : Color.white)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(primary ? Color.white : Color(red: 72 / 255, green: 72 / 255, blue: 76 / 255), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(L11PressStyle(scale: reduceMotion ? 1 : 0.97))
        .cheinHaptic(.medium, trigger: taps)
    }
}

private enum CheckoutNotice: Equatable {
    case price
    case pending
}

struct CheckoutMark: View {
    var isOn: Bool
    var alert: Bool = false

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(alert ? CheinColor.destructive : (isOn ? CheinColor.success : CheinColor.textTertiary), lineWidth: 1.5)
            if isOn {
                Circle().fill(CheinColor.success)
                Image(systemName: "checkmark")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
            }
        }
        .frame(width: CheinRadius.card, height: CheinRadius.card)
        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
        .accessibilityAddTraits(isOn ? .isSelected : .isButton)
    }
}
