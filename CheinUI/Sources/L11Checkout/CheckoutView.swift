import SwiftUI
import CheinDesign
import CheinAssets

/// proto ticketing-a/zzz-r2-1219f.js `checkout` (S · system list): large title, the event row, 参与人 / 费用 /
/// 包含 `.r2-list` groups, the refund rules behind ⓘ, and the consent line + 付款 pinned in the bottom dock.
/// Payment itself happens in the pay sheet (PassKit Apple Pay button).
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
    @State private var promoOpen = false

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
                L11Skeleton(kind: .list)
            case "error":
                errorState
            case "missing-param":
                pageStatus(
                    systemImage: "link",
                    title: t("链接不完整", "Incomplete link"),
                    actionTitle: t("看看其他活动", "Browse events"),
                    action: { store.go(CheinLink.to("activity-list")) }
                )
            case "gate":
                pageStatus(
                    systemImage: "lock.fill",
                    title: t("仅俱乐部成员可报名", "Members only"),
                    detail: t("入会后可报名", "Join the club to sign up"),
                    actionTitle: t("查看俱乐部", "View club"),
                    action: { store.go(CheinLink.to("club-detail"), params: ["id": "c1"]) }
                )
            case "quote":
                quoteState
            case "quote-refused":
                pageStatus(
                    systemImage: "exclamationmark.triangle",
                    title: t("这个票种暂时买不了", "This ticket isn’t available"),
                    detail: t("票种或场次刚有调整", "Tickets or times just changed"),
                    actionTitle: t("刷新票种", "Refresh"),
                    action: { store.checkoutState = "normal" }
                )
            default:
                loaded
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                if showsBody && !typeSize.isAccessibilitySize { payBar }
            }
        }
        .overlay {
            if let notice { noticeAlert(notice) }
        }
        .alert(t("优惠码", "Promo code"), isPresented: $promoOpen) {
            TextField(t("输入优惠码", "Enter a code"), text: Binding(get: { store.promoDraft }, set: { store.promoDraft = $0 }))
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
            Button(t("使用", "Apply")) { applyPromo() }
            Button(t("取消", "Cancel"), role: .cancel) {}
        } message: {
            Text(t("优惠码以 CHEIN 开头", "Codes start with CHEIN"))
        }
        .l11Nav(title: t("结算", "Checkout"), back: { store.pop() }, trailing: { EmptyView() })
        .task(id: state) { await follow(state) }
        .onChange(of: store.promo) { _, next in
            if next.isEmpty == false { store.pulse(.heavy) }
        }
    }

    private var loaded: some View {
        VStack(alignment: .leading, spacing: 0) {
            banners
            eventRow
            if flow == "closed" {
                L11Status(
                    systemImage: "clock",
                    title: t("报名已截止", "Sign-up closed"),
                    detail: t("这一场的报名时间已经过了", "This session has closed"),
                    actionTitle: t("看看其他场次", "Other sessions"),
                    action: { store.pop() }
                )
            } else {
                participants
                if state == "family" { familyAges }
                if soldOut { waitlist }
                fees
                included
                L11PaperNote(title: t("退款与购票规则", "Refunds and ticket rules"), text: rulesText)
                    .padding(.top, 8)
            }
            if typeSize.isAccessibilitySize && showsBody { payBar }
        }
    }

    // MARK: banners (`status(...)` rows above the event)

    @ViewBuilder
    private var banners: some View {
        if flow == "submit-failed" {
            L11StatusRow(
                symbol: "exclamationmark.triangle",
                tint: CheinPaper.danger,
                title: t("这次报名还没完成", "Sign-up didn’t finish"),
                sub: t("报名服务暂时不可用", "The service is unavailable"),
                value: t("重新提交", "Submit again"),
                action: { store.beginPay(lang: lang) }
            )
            .padding(.bottom, 12)
        }
        if flow == "already" {
            L11StatusRow(
                symbol: "checkmark",
                tint: CheinPaper.jade,
                title: t("你已报名这场活动", "You’re already signed up"),
                sub: t("从报名订单继续处理", "Continue from your order"),
                action: { store.go(CheinLink.to("participation-list")) }
            )
            .padding(.bottom, 12)
        }
        if state == "pay-unavailable" {
            L11StatusRow(
                symbol: "clock",
                tint: CheinPaper.warn,
                title: t("支付通道维护中", "Payments under maintenance"),
                sub: t("约 10 分钟后恢复", "Back in about 10 min")
            )
            .padding(.bottom, 12)
        }
        if flow == "nonrefundable" {
            L11StatusRow(
                symbol: "info.circle",
                tint: CheinPaper.warn,
                title: t("本场已开始", "This session has started"),
                sub: t("支付后不可退款", "No refunds after payment")
            )
            .padding(.bottom, 12)
        }
        if state == "member-discount" {
            L11StatusRow(
                symbol: "person.2.fill",
                tint: CheinPaper.jade,
                title: t("俱乐部成员价", "Club member price"),
                sub: t("外滩夜行俱乐部 · 已减 ¥10", "Bund Night Club · ¥10 off")
            )
            .padding(.bottom, 12)
        }
    }

    private var eventRow: some View {
        CheinPaperList {
            CheinPaperRow(
                activity.name.text(lang),
                subtitle: "\(activity.dateShort.text(lang)) · \(activity.meeting.text(lang))",
                titleWeight: .semibold,
                action: {
                    store.dialog = .address(full: false)
                    store.pulse(.selection)
                }
            ) {
                CheinPicture(activity.img)
                    .frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .accessibilityHint(t("在地图中打开集合点", "Opens the meeting point"))
            .cheinMenuSource()
        }
        .padding(.top, 8)
    }

    // MARK: participants

    private var participants: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(t("参与人", "Participants")) {
                Text("\(store.picked.count)/\(store.need)")
                    .monospacedDigit()
                    .foregroundStyle(CheinPaper.ink3)
            }
            if flow == "participant-error" {
                L11StatusRow(
                    symbol: "exclamationmark.triangle",
                    tint: CheinPaper.danger,
                    title: t("参与人加载失败", "Couldn’t load participants"),
                    sub: t("检查网络后重试", "Check your connection"),
                    value: participantRetry ? t("重试中…", "Retrying…") : t("重试", "Retry"),
                    action: {
                        guard participantRetry == false else { return }
                        participantRetry = true
                        Task {
                            try? await Task.sleep(for: .milliseconds(900))
                            participantRetry = false
                            store.checkoutState = "normal"
                        }
                    }
                )
            } else {
                let people = store.picked.compactMap { id in store.participants.first { $0.id == id } }
                CheinPaperList {
                    ForEach(Array(people.enumerated()), id: \.element.id) { index, person in
                        CheinPaperRow(
                            person.name,
                            subtitle: person.maskedPhone,
                            separator: index == 0 ? nil : 70,
                            titleWeight: .semibold,
                            action: openParticipants
                        ) {
                            CheinPaperLeadIcon("person.fill")
                        }
                    }
                    if people.count < store.need {
                        addParticipantRow(missing: store.need - people.count, separator: !people.isEmpty)
                    }
                }
            }
        }
    }

    private func addParticipantRow(missing: Int, separator: Bool) -> some View {
        let tried = store.triedParticipants
        let tint = tried ? CheinPaper.danger : CheinPaper.coral
        return Button(action: openParticipants) {
            HStack(spacing: 14) {
                CheinPaperLeadIcon("plus", tint: tint)
                VStack(alignment: .leading, spacing: 3) {
                    Text(t("选择参与人", "Add participant"))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(tint)
                    if tried {
                        Text(t("还差 \(missing) 位", "\(missing) more needed"))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinPaper.ink2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(CheinPaperRowPress())
        .overlay(alignment: .top) {
            if separator { CheinPaperHairline(inset: 70) }
        }
    }

    private func openTickets() {
        store.sheet = .tickets
        store.pulse(.selection)
    }

    private func openParticipants() {
        store.sheet = .participants
        store.pulse(.selection)
    }

    private var familyAges: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(t("孩子年龄", "Children’s ages"))
            CheinPaperList {
                ageRow(t("孩子 1", "Child 1"), index: 0)
                ageRow(t("孩子 2", "Child 2"), index: 1)
                    .overlay(alignment: .top) { CheinPaperHairline(inset: 70) }
            }
            Text(t(
                "3–14 岁可用家庭票；15 岁及以上请买标准票。核销时可能会核对年龄。",
                "Ages 3–14 can use a family ticket; ages 15 and up need a standard ticket. Age may be checked at entry."
            ))
            .font(.chein(.footnote))
            .foregroundStyle(CheinPaper.ink3)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, CheinPaperMetric.side + 4)
            .padding(.top, 8)
        }
    }

    private func ageRow(_ title: String, index: Int) -> some View {
        HStack(spacing: 14) {
            CheinPaperLeadIcon("person.fill")
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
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
                        .font(.chein(.body))
                        .foregroundStyle(CheinPaper.ink2)
                        .contentTransition(.numericText())
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink3)
                }
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(t("\(title)的年龄", "Age for \(title)"))
            .animation(CheinMotion.pop, value: childAges[index])
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .frame(minHeight: 68)
    }

    private func ageLabel(_ age: Int) -> String {
        if lang == .en {
            return age == 1 ? "1 yr" : "\(age) yrs"
        }
        return "\(age) 岁"
    }

    // MARK: price

    private var canSwitchTicket: Bool {
        activity.tickets.count > 1 && store.waitlist != .offered
    }

    private var ticketSub: String {
        var line = t("截止 \(quote.ticket.deadline.zh)", "Closes \(quote.ticket.deadline.en)")
        if quote.ticket.seats > 1 {
            line += t(" · 每份 \(quote.ticket.seats) 人", " · \(quote.ticket.seats) people")
        }
        return line
    }

    private var fees: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(t("费用", "Price"))
            CheinPaperList {
                CheinPaperRow(
                    quote.ticket.name.text(lang),
                    subtitle: ticketSub,
                    chevron: canSwitchTicket,
                    titleWeight: .semibold,
                    action: canSwitchTicket ? openTickets : nil
                ) {
                    EmptyView()
                } trailing: {
                    Text(quote.ticket.price > 0 ? quote.ticket.priceText(lang: lang) : t("免费", "Free"))
                        .font(.chein(.body, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(CheinPaper.ink)
                }
                if quote.ticket.price > 0 {
                    pointsRow
                        .overlay(alignment: .top) { CheinPaperHairline() }
                    promoRow
                        .overlay(alignment: .top) { CheinPaperHairline() }
                }
                totalRow
                    .overlay(alignment: .top) { CheinPaperHairline() }
            }
        }
    }

    private var pointsRow: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(t("积分抵扣", "Use points"))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                Text(store.usePoints
                     ? t("抵扣 \(quote.pointsUsed) 积分", "\(quote.pointsUsed) points used")
                     : t("可用 \(L11Fixtures.points) 积分", "\(L11Fixtures.points) points available"))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                    .contentTransition(.numericText())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if store.usePoints {
                Text("−\(L11Money.fixed(quote.pointsMoney))")
                    .font(.chein(.body))
                    .monospacedDigit()
                    .foregroundStyle(CheinPaper.jade)
                    .transition(.opacity)
            }
            Toggle(t("积分抵扣", "Use points"), isOn: Binding(
                get: { store.usePoints },
                set: { next in
                    store.usePoints = next
                    store.pulse(.selection)
                }
            ))
            .labelsHidden()
            .toggleStyle(CheinToggleStyle())
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
        .animation(CheinMotion.pop, value: store.usePoints)
    }

    @ViewBuilder
    private var promoRow: some View {
        if store.promo.isEmpty {
            CheinPaperRow(
                t("优惠码", "Promo code"),
                titleWeight: .semibold,
                action: {
                    store.promoError = ""
                    promoOpen = true
                }
            ) {
                EmptyView()
            } trailing: {
                Text(store.promoBusy ? t("核验中…", "Checking…") : t("输入", "Enter"))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
            }
        } else {
            HStack(spacing: 12) {
                Text(t("优惠码 \(store.promo)", "Promo code \(store.promo)"))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("−\(L11Money.plain(quote.promo))")
                    .font(.chein(.body))
                    .monospacedDigit()
                    .foregroundStyle(CheinPaper.jade)
                Button {
                    store.clearPromo()
                } label: {
                    Image(systemName: "multiply.circle.fill")
                        .font(.chein(.body))
                        .foregroundStyle(CheinPaper.ink3)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L11PressStyle(scale: 0.9))
                .accessibilityLabel(t("清除优惠码", "Remove code"))
            }
            .padding(.leading, 16)
            .padding(.trailing, 6)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        }
    }

    private var totalRow: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(t("合计", "Total"))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                if quote.saved > 0 {
                    Text(t("已省 \(L11Money.plain(quote.saved))", "Saved \(L11Money.plain(quote.saved))"))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.jade)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(quote.total > 0 ? L11Money.plain(quote.total) : t("免费", "Free"))
                .font(.cheinNumber(28, relativeTo: .title))
                .monospacedDigit()
                .foregroundStyle(CheinPaper.ink)
                .l11Roll(quote.total)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var included: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(t("包含", "Included"))
            CheinPaperList {
                L11KVRow(title: t("线索卡", "Clue cards"), value: t("每人 1 套", "1 set each"))
                L11KVRow(title: t("终点热饮", "Hot drink"), value: t("每人 1 杯", "1 each"), separator: true)
                L11KVRow(title: t("入场", "Entry"), value: t("出示入场码", "Show your entry code"), separator: true)
            }
        }
    }

    private var rulesText: String {
        t(
            "集合前 24 小时以上：全额退\n集合前 24 小时内：退 50%\n开始后：不退\n\n每单 1 张票。和朋友一起去可买双人票，或付款后在票夹里邀请同行。",
            "More than 24 h before meeting: full refund\nWithin 24 h: 50% refund\nAfter the start: no refund\n\nOne ticket per order. Going with a friend? Buy a duo ticket, or invite them from your ticket wallet after paying."
        )
    }

    private func applyPromo() {
        let code = store.promoDraft.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard code.isEmpty == false else {
            store.toast(t("请输入优惠码", "Enter a code"), haptic: .warning)
            return
        }
        store.promoBusy = true
        store.promoError = ""
        Task {
            try? await Task.sleep(for: .milliseconds(850))
            store.promoBusy = false
            if code.hasPrefix("CHEIN") {
                store.promo = code
                store.toast(t("优惠码已生效", "Code applied"), haptic: .success)
            } else {
                store.promoError = t("优惠码无效或已过期", "Invalid or expired code")
                store.toast(store.promoError, haptic: .error)
            }
        }
    }

    // MARK: waitlist

    private var waitlist: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(t("候补", "Waitlist"))
            CheinPaperList {
                CheinPaperRow(
                    waitTitle,
                    subtitle: waitDetail,
                    chevron: false,
                    titleWeight: .semibold
                ) {
                    CheinPaperLeadIcon(
                        store.waitlist == .offered ? "checkmark" : "clock",
                        tint: store.waitlist == .offered ? CheinPaper.jade : (store.waitlist == .left ? CheinPaper.ink : CheinPaper.warn)
                    )
                } trailing: {
                    if store.waitlist == .none || store.waitlist == .left {
                        joinWaitlistButton
                    }
                }
                switch store.waitlist {
                case .offered:
                    waitAction(t("放弃名额", "Give up the spot"), tone: CheinPaper.danger) {
                        store.dialog = .giveUpSpot
                        store.pulse(.warning)
                    }
                case .waiting:
                    waitAction(refreshingWaitlist ? t("刷新中…", "Refreshing…") : t("刷新状态", "Refresh"), tone: CheinPaper.coral) {
                        refreshWaitlist()
                    }
                    waitAction(t("退出候补", "Leave waitlist"), tone: CheinPaper.danger) {
                        store.dialog = .leaveWaitlist
                        store.pulse(.warning)
                    }
                case .left, .none:
                    EmptyView()
                }
            }
        }
    }

    private var joinWaitlistButton: some View {
        Button {
            guard joiningWaitlist == false else { return }
            joiningWaitlist = true
            Task {
                try? await Task.sleep(for: .milliseconds(900))
                joiningWaitlist = false
                store.waitlist = .waiting
                store.checkoutState = "waitlist"
                store.toast(t("已加入候补", "Added to waitlist"), haptic: .success)
            }
        } label: {
            Group {
                if joiningWaitlist {
                    ProgressView().tint(CheinPaper.ink)
                } else {
                    Text(store.waitlist == .left ? t("重新加入", "Rejoin") : t("加入候补", "Join"))
                }
            }
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinPaper.ink)
            .padding(.horizontal, 14)
            .frame(minHeight: 36)
            .background(CheinPaper.fill, in: Capsule())
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L11PressStyle())
        .disabled(joiningWaitlist)
    }

    private func waitAction(_ title: String, tone: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(tone)
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(CheinPaperRowPress())
        .overlay(alignment: .top) { CheinPaperHairline() }
    }

    private func refreshWaitlist() {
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
    }

    private var waitTitle: String {
        switch store.waitlist {
        case .offered: t("名额已为你保留", "A spot is held for you")
        case .waiting: t("候补排队中", "On the waitlist")
        case .left: t("已退出候补", "You left the waitlist")
        case .none: t("本票种已满", "Sold out")
        }
    }

    private var waitDetail: String {
        switch store.waitlist {
        case .offered:
            let clock = String(format: "%02d:%02d", store.offerSeconds / 60, store.offerSeconds % 60)
            return t("请在 \(clock) 内完成", "Finish within \(clock)")
        case .waiting:
            return t("你排在第 2 位", "You’re 2nd in line")
        case .left:
            return t("本票种仍已满", "Still sold out")
        case .none:
            return t("按加入顺序保留名额", "Spots are held in order")
        }
    }

    // MARK: dock (consent pinned above the primary)

    private var payBar: some View {
        L11Dock(solid: true) {
            VStack(alignment: .leading, spacing: 6) {
                consent
                cta
            }
        }
    }

    private var consent: some View {
        Button {
            store.consent.toggle()
            consentAlert = false
            store.pulse(.selection)
        } label: {
            HStack(alignment: .center, spacing: 8) {
                L11PaperRadio(isOn: store.consent)
                    .scaleEffect(0.8)
                    .overlay {
                        Circle()
                            .strokeBorder(CheinPaper.danger, lineWidth: consentAlert && store.consent == false ? 1.5 : 0)
                            .frame(width: 20, height: 20)
                    }
                Text(t("把姓名和手机号提供给主办方核验", "Share name and phone with the organizer"))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinPaper.ink3)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L11PressStyle())
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(store.consent ? t("已同意", "On") : t("未同意", "Off"))
        .l11Shake(consentShake)
    }

    @ViewBuilder
    private var cta: some View {
        if flow == "closed" {
            L11DockButton(title: t("报名已截止", "Sign-up closed"), enabled: false) {}
        } else if flow == "already" {
            L11DockButton(title: t("查看订单", "View order")) {
                store.go(CheinLink.to("order-list"))
            }
        } else if soldOut && store.waitlist != .offered {
            L11DockButton(title: soldCta, enabled: false) {}
        } else if state == "pay-unavailable" {
            L11DockButton(title: t("支付暂不可用", "Payments unavailable"), enabled: false) {}
        } else if flow == "paying" || store.payBusy {
            L11DockButton(title: t("正在支付", "Paying"), busy: true) {}
        } else if quote.total > 0, store.acceptsPayment == false {
            EmptyView()
        } else {
            L11DockButton(title: quote.total > 0 ? t("付款 \(L11Money.plain(quote.total))", "Pay \(L11Money.plain(quote.total))") : t("免费报名", "Sign up free")) {
                if store.consent == false, store.picked.count >= store.need {
                    alertConsent()
                } else {
                    store.beginPay(lang: lang)
                }
            }
        }
    }

    private var soldCta: String {
        switch store.waitlist {
        case .waiting: t("候补排队中", "On the waitlist")
        case .left: t("已退出候补", "Left the waitlist")
        default: t("等待候补名额", "Waiting for a spot")
        }
    }

    private func alertConsent() {
        consentAlert = true
        consentShake += 1
        store.toast(t("请先同意提供参与人信息", "Agree to share participant details first"), haptic: .warning)
        Task {
            try? await Task.sleep(for: .milliseconds(1200))
            consentAlert = false
        }
    }

    // MARK: states

    private var quoteState: some View {
        VStack(spacing: CheinSpace.side) {
            ProgressView()
                .controlSize(.large)
                .tint(CheinPaper.ink2)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
            Text(t("正在确认价格", "Confirming the price"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop * 2)
        .accessibilityElement(children: .combine)
    }

    private var errorState: some View {
        L11Status(
            systemImage: "wifi.slash",
            title: t("活动信息加载失败", "Couldn’t load the event"),
            detail: t("检查网络后重试", "Check your connection and try again"),
            actionTitle: t("重试", "Try again"),
            busy: errorRetry,
            action: {
                guard errorRetry == false else { return }
                errorRetry = true
                Task {
                    try? await Task.sleep(for: .milliseconds(900))
                    errorRetry = false
                    store.checkoutState = "normal"
                }
            }
        )
    }

    private func pageStatus(systemImage: String, title: String, detail: String? = nil, actionTitle: String, action: @escaping () -> Void) -> some View {
        L11Status(systemImage: systemImage, title: title, detail: detail, actionTitle: actionTitle, action: action)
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

    @ViewBuilder
    private func noticeAlert(_ notice: CheckoutNotice) -> some View {
        if notice == .price {
            CheinAlertHost(
                t("价格已更新", "Price updated"),
                message: t("活动方刚调整了价格：¥39 → ¥45。是否按新价格继续？之前填写的信息都保留。", "The organizer just changed the price: ¥39 → ¥45. Continue at the new price? Everything you entered is kept."),
                actions: [
                    CheinPopupAction(t("按 ¥45 继续", "Continue at ¥45")) {
                        self.notice = nil
                        store.checkoutState = "normal"
                    }
                ],
                cancel: t("返回", "Back"),
                onClose: dismissNotice
            )
        } else {
            CheinAlertHost(
                t("你有一笔待支付订单", "You have an unpaid order"),
                message: t("「外滩夜行 · 标准票」还有 12 分钟自动取消。同一场次只能保留一笔待支付订单。", "\"Bund Night Walk · Standard ticket\" auto-cancels in 12 minutes. Only one unpaid order is allowed per session."),
                actions: [
                    CheinPopupAction(t("查看我的订单", "View my orders")) {
                        self.notice = nil
                        reviewPendingOrder()
                    },
                    CheinPopupAction(t("取消旧订单", "Cancel old order")) {
                        self.notice = nil
                        store.pulse(.selection)
                    }
                ],
                showsCancel: false,
                onClose: dismissNotice
            )
        }
    }

    private func t(_ zh: String, _ en: String) -> String {
        CheinCopy(zh: zh, en: en).text(lang)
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
        L11PaperRadio(isOn: isOn)
            .overlay {
                Circle()
                    .strokeBorder(CheinPaper.danger, lineWidth: alert && !isOn ? 1.5 : 0)
                    .frame(width: 24, height: 24)
            }
            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            .accessibilityAddTraits(isOn ? .isSelected : .isButton)
    }
}
