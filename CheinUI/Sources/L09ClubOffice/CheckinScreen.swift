import CheinAssets
import CheinDesign
import SwiftUI

struct CheckinScreen: View {
    private struct Stage {
        let text: CheinCopy
        let time: String
        let step: Int
        let verify: CheinCopy
        let verifyOK: Bool
        let canRefund: Bool
        let tone: Color
    }

    private enum ActiveSheet: String, Identifiable {
        case more, phone, refund
        var id: String { rawValue }
    }

    @State private var state: String
    @State private var sheet: ActiveSheet?
    @State private var checkingRefund = false
    @State private var reloading = false
    @State private var reloaded = 0
    @State private var queried = 0
    @Environment(\.office) private var office
    @Environment(\.cheinLang) private var lang

    init(state: String) {
        _state = State(initialValue: state)
    }

    private var stage: Stage {
        let base: String
        switch state {
        case "refunding", "refund-failed", "refund-unknown": base = "pending"
        default: base = state
        }
        switch base {
        case "pending":
            return Stage(text: CheinCopy(zh: "待核销", en: "Awaiting redemption"), time: "", step: 0, verify: CheinCopy(zh: "未核销", en: "Not redeemed"), verifyOK: false, canRefund: true, tone: CheinColor.warning)
        case "contacted":
            return Stage(text: CheinCopy(zh: "已接洽", en: "Contacted"), time: "08-30 18:20", step: 1, verify: CheinCopy(zh: "未核销", en: "Not redeemed"), verifyOK: false, canRefund: true, tone: CheinColor.warning)
        case "refunded":
            return Stage(text: CheinCopy(zh: "已退款", en: "Refunded"), time: "08-30 21:02", step: -1, verify: CheinCopy(zh: "—", en: "—"), verifyOK: false, canRefund: false, tone: CheinColor.destructive)
        case "reviewed":
            return Stage(text: CheinCopy(zh: "已评价", en: "Rated"), time: "09-01 10:12", step: 3, verify: CheinCopy(zh: "08-31 14:08", en: "08-31 14:08"), verifyOK: true, canRefund: false, tone: CheinColor.success)
        default:
            return Stage(text: CheinCopy(zh: "已核销", en: "Redeemed"), time: "14:08", step: 2, verify: CheinCopy(zh: "08-31 14:08", en: "08-31 14:08"), verifyOK: true, canRefund: false, tone: CheinColor.success)
        }
    }

    private let rail: [(CheinCopy, Bool)] = [
        (CheinCopy(zh: "已报名", en: "Signed up"), true),
        (CheinCopy(zh: "已接洽", en: "Contacted"), false),
        (CheinCopy(zh: "已核销", en: "Redeemed"), true),
        (CheinCopy(zh: "已评价", en: "Rated"), true)
    ]

    private var showsActionCard: Bool { sheet == .more || sheet == .phone }

    var body: some View {
        OfficePage(
            title: CheinCopy(zh: "核销详情", en: "Redemption details"),
            trailing: AnyView(OfficeIconButton(
                systemName: "ellipsis",
                label: CheinCopy(zh: "更多", en: "More"),
                action: { sheet = .more }
            ))
        ) {
            switch state {
            case "loading":
                L09CheckinSkeleton(label: CheinCopy(zh: "正在加载核销详情", en: "Loading redemption details"), kind: .cards)
            case "no-permission":
                OfficeStatus(
                    symbol: "lock",
                    title: CheinCopy(zh: "核销记录不可见", en: "Redemption history not visible"),
                    detail: CheinCopy(zh: "当前身份不能查看核销记录", en: "Your current role can't view redemption records"),
                    actionTitle: CheinCopy(zh: "返回", en: "Back"),
                    hugAction: true,
                    action: { office.back() }
                )
            case "expired":
                OfficeStatus(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "链接已失效", en: "Link has expired"),
                    actionTitle: CheinCopy(zh: "返回", en: "Back"),
                    primary: false,
                    hugAction: true,
                    action: { office.back() }
                )
            case "error":
                OfficeStatus(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "核销凭证加载失败", en: "Couldn't load redemption proof"),
                    detail: CheinCopy(zh: "网络不稳定，请检查连接后重试", en: "Unstable network. Check your connection and try again"),
                    actionTitle: CheinCopy(zh: "重新加载", en: "Reload"),
                    busy: reloading,
                    hugAction: true,
                    action: { reloading = true }
                )
            default:
                detail
            }
        }
        .overlay {
            if showsActionCard {
                actionCard
            } else if sheet == .refund {
                refundCard
            }
        }
        .task(id: state) {
            guard state == "refunding" else { return }
            try? await Task.sleep(nanoseconds: OfficeWait.refund)
            guard !Task.isCancelled, state == "refunding" else { return }
            withAnimation(CheinMotion.glass) { state = "refunded" }
            office.report(CheinCopy(
                zh: "清退请求已受理 · 请查看订单确认取消及退款进度",
                en: "Removal request received · check the order for cancellation and refund progress"
            ), .success)
        }
        .task(id: checkingRefund) {
            guard checkingRefund else { return }
            try? await Task.sleep(nanoseconds: OfficeWait.save)
            guard !Task.isCancelled, checkingRefund else { return }
            checkingRefund = false
            queried += 1
            withAnimation(CheinMotion.glass) { state = "refunded" }
        }
        .task(id: reloading) {
            guard reloading else { return }
            try? await Task.sleep(nanoseconds: OfficeWait.save)
            guard !Task.isCancelled, reloading else { return }
            reloading = false
            reloaded += 1
            withAnimation(CheinMotion.glass) { state = "normal" }
        }
        .cheinHaptic(.success, trigger: reloaded)
        .cheinHaptic(.success, trigger: queried)
    }

    private var detail: some View {
        let current = stage
        let masked = current.text.zh == "已退款"
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(alignment: .top, spacing: CheinRadius.s) {
                OfficeMark(name: "林夏", diameter: CheinSpace.cta, avatar: OfficeAvatar.linXia)
                VStack(alignment: .leading, spacing: CheinSpace.xsSpace) {
                    OfficeText(copy: CheinCopy(zh: "林夏", en: "Lin Xia"), style: .subhead, weight: .semibold)
                    OfficeText(copy: CheinCopy(zh: "2026-08-31 14:00", en: "2026-08-31 14:00"), style: .footnote, color: CheinColor.textTertiary)
                    HStack(alignment: .center, spacing: CheinSpace.xsSpace) {
                        OfficeText(
                            copy: masked
                                ? CheinCopy(zh: "已退款订单不展示号码", en: "Refunded orders don't show numbers")
                                : CheinCopy(zh: "138****5621", en: "138****5621"),
                            style: .footnote,
                            color: masked ? CheinColor.textTertiary : CheinColor.textSecondary
                        )
                        // `.row{gap:8px}`: the call button sits right after the number, not pinned to the edge.
                        if !masked {
                            OfficeCallButton(label: CheinCopy(zh: "拨打 林夏 的电话", en: "Call Lin Xia")) {
                                sheet = .phone
                            }
                        }
                        Spacer(minLength: 0)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: CheinSpace.xsSpace) {
                    Text(current.text.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(current.tone)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                    if !current.time.isEmpty {
                        Text(current.time)
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                            .multilineTextAlignment(.trailing)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: CheinSpace.rowHeight + CheinSpace.fieldHeight, alignment: .trailing)
            }
            .padding(.horizontal, CheinSpace.side)

            OfficeCard(raised: true) {
                Button {
                    office.open(CheinLink.to("club-topic-detail") + "?topicId=9")
                } label: {
                    HStack(alignment: .top, spacing: CheinSpace.side) {
                        // `<img src="assets/fe-night.jpg">` 125 × 86, radius 12, object-fit:cover.
                        CheinPicture("fe-night.jpg")
                            .frame(
                                width: CheinSpace.rowHeight + CheinSpace.rowHeight,
                                height: CheinSpace.rowHeight + CheinSpace.side + CheinRadius.xs
                            )
                            .background(CheinColor.secondaryFill)
                            .clipShape(CheinRadius.continuous(CheinRadius.s))
                        VStack(alignment: .leading, spacing: CheinSpace.xsSpace) {
                            OfficeText(copy: CheinCopy(zh: "2026-08-31 14:00", en: "2026-08-31 14:00"), style: .caption, color: CheinColor.textTertiary)
                            OfficeText(copy: CheinCopy(zh: "外滩夜行 · 霓虹拾光", en: "Bund Night Walk · Neon Glow"), style: .subhead, weight: .semibold)
                            OfficeText(copy: CheinCopy(zh: "单号 CY083101", en: "Order CY083101"), style: .caption, color: CheinColor.textTertiary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(CheinSpace.side)
                }
                .buttonStyle(L09CheckinPressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "查看活动", en: "View event").text(lang)))
                .accessibilityAddTraits(.isLink)

                Divider().padding(.horizontal, CheinSpace.side)

                VStack(alignment: .leading, spacing: 0) {
                    OfficeKV(key: CheinCopy(zh: "票种", en: "Ticket type").text(lang), value: CheinCopy(zh: "标准单人票 ×1", en: "Standard single ticket ×1").text(lang), tall: false, keyColor: CheinColor.textTertiary)
                    OfficeKV(key: CheinCopy(zh: "下单时间", en: "Order time").text(lang), value: "08-28 20:16", tall: false, keyColor: CheinColor.textTertiary)
                    OfficeKV(
                        key: CheinCopy(zh: "实付", en: "Paid").text(lang),
                        value: "¥128.00",
                        valueColor: masked ? CheinColor.textTertiary : CheinColor.textPrimary,
                        strike: masked,
                        strong: !masked,
                        tall: false, keyColor: CheinColor.textTertiary
                    )
                    OfficeKV(
                        key: CheinCopy(zh: "核销时间", en: "Redemption time").text(lang),
                        value: current.verify.text(lang),
                        valueColor: current.verifyOK ? CheinColor.success : CheinColor.textPrimary,
                        tall: false, keyColor: CheinColor.textTertiary
                    )
                    OfficeKV(key: CheinCopy(zh: "核销门店", en: "Redemption store").text(lang), value: CheinCopy(zh: "巷屿咖啡 · 老城店", en: "Xiangyu Coffee · Old Town store").text(lang), tall: false, keyColor: CheinColor.textTertiary)
                    OfficeKV(
                        key: CheinCopy(zh: "操作人", en: "Operator").text(lang),
                        value: current.step >= 2 ? CheinCopy(zh: "阿沐", en: "A-Mu").text(lang) : "—",
                        tall: false, keyColor: CheinColor.textTertiary
                    )
                }
                .padding(.horizontal, CheinSpace.side)

                Divider().padding(.horizontal, CheinSpace.side)

                railView(step: current.step)
                    .padding(CheinSpace.side)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(Text(CheinCopy(zh: "履约轨迹", en: "Fulfillment trail").text(lang)))
            }

            if current.canRefund {
                refundFoot
                    .padding(.top, CheinRadius.s)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
    }

    private func railView(step: Int) -> some View {
        // Dot slot = halo diameter, so the dashed track runs through every dot's centre.
        let slot = CheinSpace.titleToContent
        return ZStack(alignment: .top) {
            GeometryReader { geo in
                OfficeRailDash()
                    .stroke(CheinColor.textTertiary.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [CheinRadius.xs / 2, CheinRadius.xs / 2]))
                    .frame(height: 1)
                    .padding(.horizontal, geo.size.width * 0.12)
                    .padding(.top, slot / 2)
            }
            .frame(height: slot)
            HStack(alignment: .top, spacing: 0) {
                ForEach(Array(rail.enumerated()), id: \.offset) { index, item in
                    let lit = step >= 0 && index <= step
                    let current = lit && index == step
                    let color = lit ? (item.1 ? CheinColor.success : CheinColor.warning) : CheinColor.textTertiary
                    VStack(spacing: CheinSpace.xsSpace) {
                        ZStack {
                            if current {
                                // Prototype: 0 0 0 7px <tone>33 halo around the current step.
                                Circle()
                                    .fill(color.opacity(0.2))
                                    .frame(width: slot, height: slot)
                                    .transition(.scale.combined(with: .opacity))
                            }
                            // 0 0 0 4px var(--elev) ring that cuts the track around each dot.
                            Circle()
                                .fill(CheinColor.surface)
                                .frame(width: CheinRadius.s + CheinRadius.xs, height: CheinRadius.s + CheinRadius.xs)
                            Circle()
                                .fill(color)
                                .frame(width: CheinRadius.s, height: CheinRadius.s)
                        }
                        .frame(width: slot, height: slot)
                        .animation(CheinMotion.pop, value: step)
                        Text(item.0.text(lang))
                            .font(.chein(.caption, weight: lit && index == step ? .semibold : .regular))
                            .foregroundStyle(color)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private var refundFoot: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            if state == "refund-unknown" {
                OfficeInlineError(
                    title: CheinCopy(zh: "退款结果待确认", en: "Refund result pending"),
                    detail: CheinCopy(zh: "退款结果仍未确认，请稍后刷新，请勿重复提交", en: "Refund result still unconfirmed. Refresh later and don't submit again"),
                    actionTitle: CheinCopy(zh: "重新查询", en: "Check again"),
                    warning: true,
                    busy: checkingRefund,
                    action: { checkingRefund = true }
                )
            } else if state == "refund-failed" {
                OfficeInlineError(
                    title: CheinCopy(zh: "退款没有完成", en: "Refund didn't complete"),
                    detail: CheinCopy(zh: "退款没有完成，请重试", en: "Refund didn't complete. Try again"),
                    actionTitle: CheinCopy(zh: "重试", en: "Retry"),
                    action: { sheet = .refund }
                )
            }
            let busy = state == "refunding"
            let locked = state == "refund-unknown" || busy
            ZStack {
                OfficeDangerButton(
                    title: busy
                        ? CheinCopy(zh: "正在退款…", en: "Refunding…").text(lang)
                        : CheinCopy(zh: "清退并退款", en: "Remove and refund").text(lang),
                    enabled: !locked,
                    busy: busy,
                    action: { sheet = .refund }
                )
                .allowsHitTesting(!locked)
                .accessibilityLabel(Text(CheinCopy(zh: "清退并退款给 林夏", en: "Remove and refund Lin Xia").text(lang)))
                .accessibilityHint(locked ? Text(lockedReason.text(lang)) : Text(""))
                if locked {
                    // Disabled actions still explain themselves on tap.
                    Color.clear
                        .contentShape(Capsule())
                        .onTapGesture {
                            office.report(lockedReason, .warning)
                        }
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var lockedReason: CheinCopy {
        if state == "refunding" {
            return CheinCopy(zh: "正在退款，请稍候", en: "Refund in progress. Please wait")
        }
        return CheinCopy(zh: "退款结果确认前请勿重复提交", en: "Don't submit again until the refund result is confirmed")
    }

    @ViewBuilder
    private var actionCard: some View {
        if sheet == .phone {
            OfficeActionCard(
                title: CheinCopy(zh: "联系 林夏", en: "Contact Lin Xia"),
                actions: [
                    (CheinCopy(zh: "呼叫 138****5621", en: "Call 138****5621"), {
                        office.report(CheinCopy(zh: "正在拨号…", en: "Dialing…"), .success)
                    }),
                    (CheinCopy(zh: "复制号码", en: "Copy number"), {
                        OfficePasteboard.copy("138****5621")
                        office.report(CheinCopy(zh: "号码已复制", en: "Number copied"), .success)
                    })
                ],
                onCancel: { sheet = nil }
            )
        } else {
            OfficeActionCard(
                actions: [
                    (CheinCopy(zh: "查看客户", en: "View customer"), {
                        office.open(CheinLink.to("club-customer-detail") + "?memberId=41")
                    }),
                    (CheinCopy(zh: "复制单号", en: "Copy order number"), {
                        OfficePasteboard.copy("CY083101")
                        office.report(CheinCopy(zh: "单号已复制", en: "Order number copied"), .success)
                    })
                ],
                onCancel: { sheet = nil }
            )
        }
    }

    private var refundCard: some View {
        OfficePresenter(onDismiss: { sheet = nil }) {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                Capsule()
                    .fill(CheinColor.textTertiary)
                    .frame(width: CheinHit.minimum, height: CheinRadius.xs)
                    .frame(maxWidth: .infinity)
                OfficeText(copy: CheinCopy(zh: "取消「林夏」的报名？", en: "Cancel Lin Xia's sign-up?"), style: .body, weight: .semibold, alignment: .center)
                    .frame(maxWidth: .infinity)
                HStack(alignment: .top, spacing: CheinRadius.s) {
                    Image(systemName: "ticket")
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .frame(width: CheinSpace.side, height: CheinSpace.side)
                    OfficeText(
                        copy: CheinCopy(zh: "原路退还 ¥128.00，对方从本团名册移出。此操作不可撤销。", en: "Refund ¥128.00 to the original method, and remove them from this group's roster. This can't be undone."),
                        style: .subhead,
                        color: CheinColor.textSecondary
                    )
                }
                OfficeDangerButton(
                    title: CheinCopy(zh: "退款并清退", en: "Refund and remove").text(lang),
                    closesSheet: true
                ) {
                    withAnimation(CheinMotion.glass) { state = "refunding" }
                }
                OfficeSheetCancel()
            }
        }
    }
}

private struct OfficeRailDash: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

#Preview("club-checkin") {
    OfficeStateGallery(states: ["normal", "pending", "contacted", "refunded", "reviewed", "refunding", "refund-failed", "refund-unknown", "loading", "no-permission", "expired", "error"]) {
        CheckinScreen(state: $0)
    }
}
