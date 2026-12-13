import SwiftUI
import CheinDesign
import CheinAssets

private enum L11SheetLayers {
    static var stack: [L11Sheet] = []
}

struct L11SheetHost: View {
    var store: L11Store
    var sheet: L11Sheet
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    @State private var glass = false
    @State private var drag: CGFloat = 0
    @State private var cardHeight: CGFloat = 1
    @State private var closing = false

    var body: some View {
        GeometryReader { geo in
            let behind = L11SheetLayers.stack.dropLast().last
            ZStack(alignment: .bottom) {
                CheinColor.ground
                    .opacity(0.45 * scrim)
                    .ignoresSafeArea()
                    .onTapGesture { closeSheet() }
                if let behind, behind != sheet {
                    sheetSurface(behind, interactive: false, limit: geo.size.height)
                        .scaleEffect(0.92)
                        .offset(y: -CheinRadius.xs)
                        .allowsHitTesting(false)
                }
                sheetSurface(sheet, interactive: true, limit: geo.size.height)
                    .offset(y: shown ? drag : geo.size.height)
            }
            .onAppear { cardHeight = geo.size.height }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
        .presentationBackground(.clear)
        .presentationCornerRadius(0)
        .interactiveDismissDisabled(true)
        .onAppear(perform: presentSheet)
        .onDisappear {
            if store.sheet == nil {
                L11SheetLayers.stack.removeAll()
            }
        }
    }

    private var scrim: Double {
        guard shown else { return 0 }
        return max(0, 1 - max(drag, 0) / max(cardHeight, 1))
    }

    private func sheetSurface(_ item: L11Sheet, interactive: Bool, limit: CGFloat) -> some View {
        L11Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                VStack(spacing: CheinRadius.s) {
                    Capsule()
                        .fill(CheinColor.textTertiary)
                        .frame(width: CheinSpace.side + CheinSpace.cardGap + CheinRadius.xs, height: CheinRadius.xs / 2)
                        .accessibilityLabel(t("调整高度", "Adjust height"))
                    ZStack {
                        Text(title(for: item))
                            .font(.chein(.title3, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, CheinHit.minimum)
                        HStack {
                            Spacer(minLength: 0)
                            CheinGlassClose { closeSheet() }
                                .opacity(glass ? 1 : 0)
                        }
                    }
                }
                .contentShape(Rectangle())
                .gesture(headerDrag)
                surfaceContent(item)
            }
            .padding(CheinSpace.side)
        }
        .frame(maxWidth: .infinity, maxHeight: limit * 0.92)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.sheet))
        .opacity(glass || interactive == false ? 1 : 0)
    }

    private var headerDrag: some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                let raw = value.translation.height
                drag = raw < 0 ? -pow(-raw, 0.7) : raw
            }
            .onEnded { value in
                if value.translation.height > cardHeight * 0.5 {
                    store.pulse(.light)
                    closeSheet()
                } else {
                    withAnimation(CheinMotion.sheet) { drag = 0 }
                }
            }
    }

    private func presentSheet() {
        if L11SheetLayers.stack.last != sheet {
            L11SheetLayers.stack.append(sheet)
        }
        if reduceMotion {
            shown = true
            glass = true
        } else {
            withAnimation(CheinMotion.sheet) { shown = true }
            withAnimation(CheinMotion.glass) { glass = true }
        }
    }

    private func closeSheet() {
        guard closing == false else { return }
        closing = true
        let finish = {
            if L11SheetLayers.stack.last == sheet {
                L11SheetLayers.stack.removeLast()
            }
            store.sheet = L11SheetLayers.stack.last
            closing = false
        }
        if reduceMotion {
            finish()
            return
        }
        withAnimation(CheinMotion.sheet, completionCriteria: .logicallyComplete) {
            shown = false
            drag = max(cardHeight, 1)
            glass = false
        } completion: {
            finish()
        }
    }

    private func title(for item: L11Sheet) -> String {
        switch item {
        case .share: t("分享", "Share")
        case .review: t("评价场次", "Rate this session")
        case .participants: t("选择参与人信息", "Choose participant info")
        case .tickets: t("选择票种", "Choose a ticket type")
        case .coupons: t("选择优惠券", "Choose a coupon")
        case .pay: t("确认付款", "Confirm payment")
        case .result: ""
        case .participantForm: store.editingID == nil ? t("新增参与人", "Add participant") : t("编辑参与人", "Edit participants")
        }
    }

    @ViewBuilder
    private func surfaceContent(_ item: L11Sheet) -> some View {
        switch item {
        case .share: share
        case .review: review
        case .participants: participants
        case .tickets: tickets
        case .coupons: coupons
        case .pay: pay
        case .result: result
        case .participantForm: form
        }
    }

    private var share: some View {
        let items: [(String, String, String, String)] = [
            ("bubble.left", "微信好友", "WeChat friends", "已发送给微信好友"),
            ("sparkles", "朋友圈", "Moments", "已分享到朋友圈"),
            ("link", "复制链接", "Copy link", "已复制链接"),
            ("photo", "生成海报", "Create poster", "海报已生成，长按可保存"),
            ("square.and.arrow.down", "保存图片", "Save image", "已保存到相册")
        ]
        let outcomes = [
            "Sent to WeChat friend",
            "Shared to Moments",
            "Link copied",
            "Poster created. Long-press to save",
            "Saved to Photos"
        ]
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinSpace.side) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    Button {
                        store.toast(t(item.3, outcomes[index]))
                        closeSheet()
                    } label: {
                        VStack(spacing: CheinRadius.s) {
                            Image(systemName: item.0)
                                .font(.chein(.title3))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                                .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
                            Text(t(item.1, item.2))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textSecondary)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(minWidth: CheinSpace.rowHeight + CheinSpace.side, minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L11SheetsPressStyle())
                }
            }
        }
    }

    private var review: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Text(t("未参与本次活动的评价不计首评积分", "Reviews for events you didn't attend don't earn first-review points"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: CheinRadius.s) {
                ForEach(1...5, id: \.self) { star in
                    Button {
                        store.reviewRating = star
                        store.pulse(.selection)
                    } label: {
                        Image(systemName: star <= store.reviewRating ? "star.fill" : "star")
                            .font(.chein(.title2))
                            .foregroundStyle(star <= store.reviewRating ? CheinColor.warning : CheinColor.textTertiary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .buttonStyle(L11SheetsPressStyle())
                    .accessibilityLabel(t("\(star) 星", "\(star) stars"))
                }
            }
            TextField(
                t("写下你的真实体验", "Write about your real experience"),
                text: Binding(get: { store.reviewText }, set: { store.reviewText = $0 }),
                axis: .vertical
            )
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            .lineLimit(nil)
            .frame(minHeight: CheinSpace.fieldHeight)
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            images
            L11Pill(
                title: t("发布评价", "Post review"),
                dimmed: store.reviewRating == 0 || store.reviewText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                busy: store.reviewBusy
            ) {
                store.submitReview(lang: lang)
            }
        }
    }

    private var images: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinRadius.s) {
            ForEach(0..<store.reviewImages, id: \.self) { index in
                ZStack(alignment: .topTrailing) {
                    Button {
                        store.toast(t("查看大图", "View full-size image"))
                    } label: {
                        CheinPicture(L11Fixtures.reviewImage(index))
                            .frame(width: 64, height: 64)
                            .clipShape(CheinRadius.continuous(CheinRadius.s))
                    }
                    .buttonStyle(L11SheetsPressStyle())
                    .accessibilityLabel(t("查看评论大图", "View comment image"))
                    Button {
                        store.reviewImages = max(0, store.reviewImages - 1)
                        store.pulse(.selection)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: 20, height: 20)
                            .background(CheinColor.primaryText.opacity(0.6), in: Circle())
                            .padding(3)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum, alignment: .topTrailing)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L11SheetsPressStyle())
                    .accessibilityLabel(t("删除这张评论图", "Delete this comment image"))
                }
            }
            if store.reviewImages < 9 {
                Button {
                    store.reviewImages += 1
                    store.pulse(.selection)
                } label: {
                    VStack(spacing: CheinRadius.xs) {
                        Image(systemName: "camera")
                            .font(.chein(.body))
                        Text(t("添加图片", "Add image"))
                            .font(.chein(.caption))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                }
                .buttonStyle(L11SheetsPressStyle())
            }
            }
        }
    }

    private var participants: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Text(t("本单需要 \(store.need) 位参与人 · 已选 \(store.picked.count)", store.need == 1 ? "This order needs 1 participant · Selected \(store.picked.count)" : "This order needs \(store.need) participants · Selected \(store.picked.count)"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
            if store.participants.isEmpty {
                VStack(spacing: CheinSpace.side) {
                    Image(systemName: "person")
                        .font(.chein(.largeTitle))
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                    Text(t("还没有参与人信息", "No participant info yet"))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    CheinButton(t("新增参与人信息", "Add participant info")) {
                        store.openFormOnAppear = true
                        closeSheet()
                        store.go(CheinLink.to("participant-pick"))
                    }
                }
                .frame(maxWidth: .infinity)
            } else {
                VStack(spacing: CheinRadius.xs) {
                    ForEach(store.participants, id: \.id) { person in
                        let selected = store.picked.contains(person.id)
                        Button {
                            togglePerson(person.id)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                    Text(person.name)
                                        .font(.chein(.subhead, weight: .semibold))
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Text(person.phone)
                                        .font(.chein(.caption))
                                        .foregroundStyle(CheinColor.textTertiary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: CheinRadius.s)
                                CheckoutMark(isOn: selected)
                            }
                            .padding(CheinSpace.side)
                            .frame(minHeight: CheinSpace.rowHeight)
                            .background(selected ? CheinColor.secondaryFill : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                        }
                        .buttonStyle(L11SheetsPressStyle())
                    }
                }
            }
            CheinButton(t("完成", "Done")) {
                finishParticipants()
            }
            CheinButton(t("管理参与人信息", "Manage participant info"), kind: .secondary) {
                closeSheet()
                store.go(CheinLink.to("participant-pick"))
            }
        }
    }

    private var tickets: some View {
        VStack(spacing: CheinRadius.xs) {
            ForEach(store.activity.tickets, id: \.id) { ticket in
                let off = ticket.left <= 0 || ticket.passed
                let selected = store.tid == ticket.id
                Button {
                    chooseTicket(ticket.id)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            Text(ticket.name.text(lang))
                                .font(.chein(.subhead, weight: .semibold))
                                .foregroundStyle(off ? CheinColor.textTertiary : CheinColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(ticketLine(ticket))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textTertiary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: CheinRadius.s)
                        Text(ticket.priceText(lang: lang))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(off ? CheinColor.textTertiary : CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .background(selected ? CheinColor.secondaryFill : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(L11SheetsPressStyle())
                .accessibilityAddTraits(selected ? .isSelected : .isButton)
            }
        }
    }

    private func ticketLine(_ ticket: L11Ticket) -> String {
        if ticket.passed { return t("该场次已过", "This session has passed") }
        if ticket.left <= 0 { return t("已售罄", "Sold out") }
        return t("\(ticket.date.text(lang)) · 剩余 \(ticket.left) 张", "\(ticket.date.text(lang)) · \(ticket.left) left")
    }

    private var coupons: some View {
        let usable = L11Fixtures.coupons.filter { store.couponUsable($0, subtotal: store.quote.subtotal) }
        let unusable = L11Fixtures.coupons.filter { store.couponUsable($0, subtotal: store.quote.subtotal) == false }
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            Button {
                chooseCoupon("")
            } label: {
                HStack {
                    Text(t("不使用优惠券", "Don't use a coupon"))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Spacer()
                    CheckoutMark(isOn: store.couponID == nil)
                }
                .padding(CheinSpace.side)
                .frame(minHeight: CheinSpace.rowHeight)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
            .buttonStyle(L11SheetsPressStyle())
            Text(t("可用（\(usable.count)）", "Available (\(usable.count))"))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
            ForEach(usable, id: \.id) { coupon in couponCard(coupon, usable: true) }
            Text(t("不可用（\(unusable.count)）", "Unavailable (\(unusable.count))"))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
            ForEach(unusable, id: \.id) { coupon in couponCard(coupon, usable: false) }
            CheinButton(t("查看我的优惠券", "View my coupons"), kind: .secondary) {
                closeSheet()
                store.go(CheinLink.to("coupon-wallet"))
            }
        }
    }

    private func couponCard(_ coupon: L11Coupon, usable: Bool) -> some View {
        Button {
            chooseCoupon(coupon.id)
        } label: {
            HStack(spacing: 0) {
                VStack(spacing: CheinRadius.xs) {
                    Text(couponFace(coupon))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(usable ? CheinColor.warning : CheinColor.textTertiary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(couponRule(coupon))
                        .font(.chein(.caption))
                        .foregroundStyle(usable ? CheinColor.warning : CheinColor.textTertiary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(CheinRadius.s)
                .frame(width: CheinSpace.rowHeight + CheinSpace.sectionTop)
                .frame(maxHeight: .infinity)
                .background(usable ? CheinColor.secondaryFill : CheinColor.surface)
                .overlay(alignment: .trailing) {
                    StubDash()
                        .stroke(CheinColor.textTertiary, style: StrokeStyle(lineWidth: 2, dash: [CheinRadius.xs / 2, CheinRadius.xs / 2]))
                        .frame(width: 2)
                }
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(coupon.name.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(usable ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(coupon.scope.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(couponWhy(coupon) ?? coupon.until.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(couponWhy(coupon) == nil ? CheinColor.textTertiary : CheinColor.warning)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .leading)
                if usable {
                    CheckoutMark(isOn: store.couponID == coupon.id)
                        .padding(.trailing, CheinRadius.s)
                }
            }
            .frame(minHeight: CheinSpace.rowHeight + CheinSpace.side)
            .background(CheinColor.surface)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L11SheetsPressStyle())
        .accessibilityAddTraits(store.couponID == coupon.id ? .isSelected : .isButton)
    }

    private func couponFace(_ coupon: L11Coupon) -> String {
        if let rate = coupon.rate {
            let fold = Int((rate * 10).rounded())
            let percent = Int(((1 - rate) * 100).rounded())
            return t("\(fold)折", "\(percent)% off")
        }
        return L11Money.plain(coupon.off)
    }

    private func couponRule(_ coupon: L11Coupon) -> String {
        let minSpend = Int(coupon.minSpend)
        return minSpend > 0
            ? t("满 \(minSpend) 可用", "Spend \(minSpend)")
            : t("无门槛", "No requirements")
    }

    private func couponWhy(_ coupon: L11Coupon) -> String? {
        guard store.couponUsable(coupon, subtotal: store.quote.subtotal) == false else { return nil }
        if coupon.expired { return t("已过期", "Expired") }
        if coupon.nightOnly && store.aid != "a1" { return t("不适用于本活动", "Not applicable to this event") }
        if store.quote.subtotal < coupon.minSpend {
            let minSpend = Int(coupon.minSpend)
            return t("未满足使用门槛（满 \(minSpend) 可用）", "Usage threshold not met (spend \(minSpend) available)")
        }
        return t("暂不满足使用条件", "Doesn't meet usage requirements yet")
    }

    private var pay: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Text(L11Money.fixed(store.quote.total))
                .font(.chein(.largeTitle, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .monospacedDigit()
                .frame(maxWidth: .infinity)
            Text("\(store.activity.name.text(lang)) · \(store.quote.ticket.name.text(lang)) × \(store.qty)")
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            L11Card {
                payMethod("wx", "message", t("微信支付", "WeChat Pay"))
                payMethod("apple", "applelogo", "Apple Pay")
            }
            CheinButton(t("确认支付 \(L11Money.fixed(store.quote.total))", "Confirm payment \(L11Money.fixed(store.quote.total))")) {
                store.confirmPayment()
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: CheinSpace.side) {
                    sim(t("模拟：支付失败", "Simulated: Payment failed")) { store.failPayment() }
                    sim(t("模拟：结果待确认", "Simulated: Result pending confirmation")) { store.unknownPayment() }
                    sim(t("取消支付", "Cancel payment")) { cancelPay() }
                }
                VStack(spacing: CheinRadius.xs) {
                    sim(t("模拟：支付失败", "Simulated: Payment failed")) { store.failPayment() }
                    sim(t("模拟：结果待确认", "Simulated: Result pending confirmation")) { store.unknownPayment() }
                    sim(t("取消支付", "Cancel payment")) { cancelPay() }
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func payMethod(_ id: String, _ icon: String, _ name: String) -> some View {
        Button {
            store.payMethod = id
            store.pulse(.selection)
        } label: {
            HStack(spacing: CheinRadius.s) {
                Image(systemName: icon)
                    .font(.chein(.title3))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                Text(name)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer()
                CheckoutMark(isOn: store.payMethod == id)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
        }
        .buttonStyle(L11SheetsPressStyle())
    }

    private func sim(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .underline()
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: CheinHit.minimum)
        }
        .buttonStyle(L11SheetsPressStyle())
    }

    @ViewBuilder
    private var result: some View {
        VStack(spacing: CheinRadius.s) {
            switch store.payPhase {
            case .loading:
                ProgressView()
                    .controlSize(.large)
                    .tint(CheinColor.textPrimary)
                    .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                Text(t("确认支付结果", "Confirm payment result"))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text(t("正在确认支付", "Confirming payment"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            case .ok:
                ZStack {
                    Circle().fill(CheinColor.success)
                    Image(systemName: "checkmark")
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                }
                .frame(width: CheinSpace.rowHeight + CheinRadius.m, height: CheinSpace.rowHeight + CheinRadius.m)
                .l11PopIn()
                Text(store.quote.total > 0 ? t("支付成功", "Payment successful") : t("报名成功", "You're in"))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text(store.quote.total > 0
                     ? t("票已放入票夹，可随时出示入场码", "Your ticket is in Tickets. Show the entry code anytime")
                     : t("票已放入票夹，出发前 30 分钟到集合点核验", "Your ticket is in Tickets. Check in at the meeting point 30 min before start"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text(t("订单号 CY20261211\(1000 + store.qty)", "Order number CY20261211\(1000 + store.qty)"))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
            case .fail:
                ZStack {
                    Circle().fill(CheinColor.destructive.opacity(0.2))
                    Image(systemName: "xmark")
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(CheinColor.destructive)
                }
                .frame(width: CheinSpace.rowHeight + CheinRadius.m, height: CheinSpace.rowHeight + CheinRadius.m)
                .l11PopIn()
                Text(t("这笔没有付成功", "This payment didn't go through"))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text(t("未扣款，可重试", "Not charged. You can retry"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                CheinButton(t("知道了", "Got it"), kind: .secondary) {
                    closeSheet()
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text(t("姓名", "Name"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                CheinField(
                    t("与证件一致的姓名", "Name matching your ID"),
                    text: Binding(get: { store.formName }, set: { store.formName = String($0.prefix(20)) })
                )
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text(t("手机号", "Phone number"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                CheinField(
                    t("11 位手机号", "11-digit phone number"),
                    text: Binding(get: { store.formPhone }, set: { store.formPhone = String($0.filter(\.isNumber).prefix(11)) })
                )
            }
            HStack {
                Spacer()
                CheinFormConfirm(isComplete: formComplete, missing: formMissing) {
                    saveForm()
                }
                Spacer()
            }
            if store.editingID != nil {
                L11Pill(title: t("删除参与人", "Remove attendee"), kind: .destructive) {
                    store.dialog = .deleteParticipant
                    store.pulse(.warning)
                }
            }
        }
    }

    private func togglePerson(_ id: String) {
        if store.picked.contains(id) {
            store.picked.removeAll { $0 == id }
        } else if store.need == 1 {
            store.picked = [id]
        } else if store.picked.count >= store.need {
            store.toast(t("本单最多选择 \(store.need) 位参与人", "Up to this many per order: \(store.need) participants"), haptic: .warning)
            return
        } else {
            store.picked.append(id)
        }
        store.pulse(.selection)
    }

    private func finishParticipants() {
        closeSheet()
        guard store.picked.count < store.need else { return }
        store.triedParticipants = true
        let missing = store.need - store.picked.count
        store.toast(t("还差 \(missing) 位参与人", "Need \(missing) participants"), haptic: .warning)
    }

    private func chooseTicket(_ id: String) {
        guard let next = store.activity.tickets.first(where: { $0.id == id }) else { return }
        if next.passed {
            store.toast(t("该场次已过", "This session has passed"), haptic: .warning)
            return
        }
        if next.left <= 0 {
            store.toast(t("该票种已售罄", "This ticket type is sold out"), haptic: .warning)
            return
        }
        store.tid = id
        if store.qty > store.maxQty { store.qty = store.maxQty }
        store.trimPicked()
        closeSheet()
        let name = next.name.text(lang)
        store.toast(t("已切换为\(name)", "Switched to \(name)"))
    }

    private func chooseCoupon(_ id: String) {
        if id.isEmpty {
            store.couponID = nil
            closeSheet()
            store.pulse(.selection)
            return
        }
        guard let coupon = L11Fixtures.coupons.first(where: { $0.id == id }) else { return }
        if store.couponUsable(coupon, subtotal: store.quote.subtotal) == false {
            store.toast(coupon.expired ? t("优惠券已过期", "Coupon expired") : t("暂不满足使用条件", "Doesn't meet usage requirements yet"), haptic: .warning)
            return
        }
        store.couponID = id
        closeSheet()
        let name = coupon.name.text(lang)
        store.toast(t("已使用「\(name)」", "Used “\(name)”"))
    }

    private func cancelPay() {
        closeSheet()
        store.toast(t("您已取消支付", "You canceled the payment"), haptic: .warning)
    }

    private var formComplete: Bool {
        let name = store.formName.trimmingCharacters(in: .whitespacesAndNewlines)
        let phone = store.formPhone.filter(\.isNumber)
        return name.isEmpty == false && phone.count == 11 && phone.first == "1"
    }

    private var formMissing: String {
        if store.formName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return t("请填写姓名", "Enter your name")
        }
        return t("请输入 11 位手机号", "Enter an 11-digit phone number")
    }

    private func saveForm() {
        let name = String(store.formName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(20))
        let phone = store.formPhone.filter(\.isNumber)
        guard name.isEmpty == false, phone.count == 11, phone.first == "1" else { return }
        if let editingID = store.editingID, let index = store.participants.firstIndex(where: { $0.id == editingID }) {
            store.participants[index].name = name
            store.participants[index].phone = phone
            closeSheet()
            store.toast(t("已保存", "Saved"), haptic: .success)
        } else {
            let id = "p\(Int(Date().timeIntervalSince1970 * 1000))"
            store.participants.append(L11Participant(id: id, name: name, phone: phone))
            if store.picked.count < store.need { store.picked.append(id) }
            if store.participantState == "empty" { store.participantState = "normal" }
            closeSheet()
            store.toast(t("已新增参与人", "Participant added"), haptic: .success)
        }
    }

    private func t(_ zh: String, _ en: String) -> String {
        L11TextPair.text(lang, zh: zh, en: en)
    }
}

struct L11DialogOverlay: View {
    var store: L11Store
    var dialog: L11Dialog
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    @State private var drag: CGFloat = 0

    private var menu: Bool {
        switch dialog {
        case .address, .more: true
        default: false
        }
    }

    var body: some View {
        ZStack(alignment: menu ? .bottom : .center) {
            CheinColor.ground
                .opacity(shown ? 0.72 * max(0, 1 - max(drag, 0) / CheinSpace.rowHeight / 4) : 0)
                .ignoresSafeArea()
                .onTapGesture {
                    store.pulse(.selection)
                    dismissDialog()
                }
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                Capsule()
                    .fill(CheinColor.textTertiary)
                    .frame(width: CheinSpace.side + CheinSpace.cardGap + CheinRadius.xs, height: CheinRadius.xs / 2)
                    .frame(maxWidth: .infinity)
                Text(copy.title)
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if copy.message.isEmpty == false {
                    Text(copy.message)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                actions
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.sheet))
            .contentShape(CheinRadius.continuous(CheinRadius.sheet))
            .padding(CheinSpace.side)
            .scaleEffect(menu ? 1 : (shown ? 1 : 0.92))
            .offset(y: menu ? (shown ? drag : CheinSpace.rowHeight * 8) : 0)
            .opacity(shown ? 1 : 0)
            .gesture(menuDrag)
        }
        .onAppear {
            if reduceMotion {
                shown = true
            } else if menu {
                withAnimation(CheinMotion.sheet) { shown = true }
                withAnimation(CheinMotion.glass) { shown = true }
            } else {
                withAnimation(CheinMotion.pop) { shown = true }
            }
        }
    }

    private var menuDrag: some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                guard menu else { return }
                let raw = value.translation.height
                drag = raw < 0 ? -pow(-raw, 0.7) : raw
            }
            .onEnded { value in
                guard menu else { return }
                if value.translation.height > CheinSpace.rowHeight * 2 {
                    store.pulse(.light)
                    dismissDialog()
                } else {
                    withAnimation(CheinMotion.sheet) { drag = 0 }
                }
            }
    }

    private func dismissDialog() {
        let finish = {
            store.dialog = nil
        }
        if reduceMotion {
            finish()
            return
        }
        withAnimation(menu ? CheinMotion.sheet : CheinMotion.pop, completionCriteria: .logicallyComplete) {
            shown = false
            if menu { drag = CheinSpace.rowHeight * 8 }
        } completion: {
            finish()
        }
    }

    @ViewBuilder
    private var actions: some View {
        switch dialog {
        case .address(let full):
            addressActions(full: full)
        case .more:
            moreActions
        default:
            if copy.confirm.isEmpty == false {
                if copy.danger {
                    L11Pill(title: copy.confirm, kind: .destructive, haptic: .warning) {
                        confirm()
                    }
                } else {
                    CheinButton(copy.confirm) {
                        confirm()
                    }
                }
            }
            if copy.cancel.isEmpty == false {
                CheinButton(copy.cancel, kind: .secondary) {
                    store.pulse(.selection)
                    dismissDialog()
                }
            }
        }
    }

    private func addressActions(full: Bool) -> some View {
        VStack(spacing: CheinRadius.s) {
            CheinButton(t("在地图中打开", "Open in Maps"), kind: .secondary) {
                store.go(CheinLink.to("roam-map"))
                dismissDialog()
            }
            if full {
                CheinButton(t("用 Apple 地图导航", "Navigate with Apple Maps"), kind: .secondary) {
                    store.toast(t("正在打开 Apple 地图", "Opening Apple Maps"))
                    dismissDialog()
                }
                CheinButton(t("用高德地图导航", "Navigate with Amap"), kind: .secondary) {
                    store.toast(t("正在打开高德地图", "Opening Amap"))
                    dismissDialog()
                }
            }
            CheinButton(t("复制地址", "Copy address"), kind: .secondary) {
                store.toast(t("地址已复制", "Address copied"))
                dismissDialog()
            }
            CheinButton(t("取消", "Cancel"), kind: .secondary) {
                store.pulse(.selection)
                dismissDialog()
            }
        }
    }

    private var moreActions: some View {
        VStack(spacing: CheinRadius.s) {
            CheinButton(t("分享活动", "Share event"), kind: .secondary) { store.openShare() }
            CheinButton(t("复制活动链接", "Copy event link"), kind: .secondary) {
                store.toast(t("链接已复制", "Link copied"))
                dismissDialog()
            }
            CheinButton(t("查看主题路线", "View theme route"), kind: .secondary) {
                store.go(CheinLink.to("topic-detail"), params: ["id": store.activity.topic])
                dismissDialog()
            }
            L11Pill(title: t("举报活动", "Report event"), kind: .destructive, haptic: .warning) {
                store.go(CheinLink.to("report"), params: ["type": "activity"])
                dismissDialog()
            }
            CheinButton(t("取消", "Cancel"), kind: .secondary) {
                store.pulse(.selection)
                dismissDialog()
            }
        }
    }

    private var copy: (title: String, message: String, confirm: String, cancel: String, danger: Bool) {
        switch dialog {
        case .ticketFull:
            return (t("本票种已满", "This ticket type is full"), t("加入后按先到先得顺序候补；名额保留有时限。", "Waitlist is first come, first served after joining. Spots are held for a limited time."), t("去候补", "Join waitlist"), t("再想想", "Not now"), false)
        case .ownerConfirm:
            return (t("确认取消这场活动？", "Cancel this event?"), t("未核销报名将全额退款并下架，不可撤销。", "Unredeemed sign-ups will be fully refunded and taken down. This can't be undone."), t("确认取消", "Confirm cancellation"), t("再想想", "Not now"), true)
        case .ownerDone:
            return (t("活动已取消", "Event canceled"), t("已全额退款给所有已报名用户", "Fully refunded to all registered users"), t("知道了", "Got it"), "", false)
        case .nonrefundable:
            return (t("本单不可退", "This order is non-refundable"), t("该场次已开始，支付后不可退款。确认继续下单？", "This session has started. Payment is non-refundable. Continue with the order?"), t("继续下单", "Continue to checkout"), t("再想想", "Not now"), false)
        case .pendingPay:
            return (t("支付结果待确认", "Payment result pending confirmation"), t("请勿重复支付，稍后到订单中查看结果", "Don't pay twice. Check the order for the result shortly"), t("查看订单", "View order"), t("知道了", "Got it"), false)
        case .leaveWaitlist:
            return (t("退出候补？", "Leave waitlist?"), t("退出后需要重新排队。", "After leaving, you'll need to queue again."), t("退出候补", "Leave waitlist"), t("再想想", "Not now"), true)
        case .giveUpSpot:
            return (t("放弃保留的名额？", "Give up the reserved spot?"), t("名额会让给下一位候补玩家。", "The spot will go to the next player on the waitlist."), t("放弃名额", "Give up spot"), t("再想想", "Not now"), true)
        case .deleteParticipant:
            return (t("删除这位参与人？", "Remove this attendee?"), t("删除后不影响已完成的报名。", "Deleting won't affect completed sign-ups."), t("删除", "Delete"), t("再想想", "Not now"), true)
        case .reward(let index):
            if index == 0 {
                return (t("参与纪念徽章", "Participation badge"), t("完成任意 1 项任务后自动发放到你的账户", "Complete any 1 task and it's credited to your account automatically"), t("知道了", "Got it"), "", false)
            }
            return (t("80 成长值", "80 XP"), t("完成全部任务后自动发放到你的账户", "Complete all tasks and it's credited to your account automatically"), t("知道了", "Got it"), "", false)
        case .address:
            return (store.activity.address.text(lang), "", "", "", false)
        case .more:
            return (t("更多", "More"), "", "", "", false)
        }
    }

    private func confirm() {
        switch dialog {
        case .ticketFull:
            store.joinWaitlistFromActivity()
        case .ownerConfirm:
            store.confirmOwnerCancel()
        case .ownerDone:
            store.finishOwnerCancel()
        case .nonrefundable:
            store.confirmNonrefundable()
        case .pendingPay:
            store.go(CheinLink.to("order-detail"), params: ["id": "o1"])
            dismissDialog()
        case .leaveWaitlist, .giveUpSpot:
            store.waitlist = .left
            store.checkoutState = "sold-out"
            store.toast(t("已退出候补", "Left the waitlist"), haptic: .warning)
            dismissDialog()
        case .deleteParticipant:
            guard let editingID = store.editingID else { return }
            store.participants.removeAll { $0.id == editingID }
            store.picked.removeAll { $0 == editingID }
            store.sheet = nil
            store.toast(t("已删除", "Deleted"), haptic: .warning)
            dismissDialog()
        case .reward:
            store.pulse(.selection)
            dismissDialog()
        case .address, .more:
            break
        }
    }

    private func t(_ zh: String, _ en: String) -> String {
        L11TextPair.text(lang, zh: zh, en: en)
    }
}

struct L11SheetsPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}
