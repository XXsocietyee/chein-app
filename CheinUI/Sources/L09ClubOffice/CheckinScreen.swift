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
                OfficeLoading(label: CheinCopy(zh: "正在加载核销详情", en: "Loading redemption details"))
            case "no-permission":
                OfficeStatus(
                    symbol: "lock",
                    title: CheinCopy(zh: "核销记录不可见", en: "Redemption history not visible"),
                    detail: CheinCopy(zh: "当前身份不能查看核销记录", en: "Your current role can't view redemption records"),
                    actionTitle: CheinCopy(zh: "返回", en: "Back"),
                    primary: false,
                    action: { office.back() }
                )
            case "expired":
                OfficeStatus(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "链接已失效", en: "Link has expired"),
                    actionTitle: CheinCopy(zh: "返回", en: "Back"),
                    primary: false,
                    action: { office.back() }
                )
            case "error":
                OfficeStatus(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "核销凭证加载失败", en: "Couldn't load redemption proof"),
                    detail: CheinCopy(zh: "网络不稳定，请检查连接后重试", en: "Unstable network. Check your connection and try again"),
                    actionTitle: CheinCopy(zh: "重新加载", en: "Reload"),
                    action: { state = "normal" }
                )
            default:
                detail
            }
        }
        .sheet(item: $sheet) { item in
            sheetBody(item).officeFullSheet()
        }
        .task(id: state) {
            guard state == "refunding" else { return }
            try? await Task.sleep(nanoseconds: OfficeWait.refund)
            guard !Task.isCancelled, state == "refunding" else { return }
            state = "refunded"
            office.report(CheinCopy(
                zh: "清退请求已受理 · 请查看订单确认取消及退款进度",
                en: "Removal request received · check the order for cancellation and refund progress"
            ), .success)
        }
    }

    private var detail: some View {
        let current = stage
        let masked = current.text.zh == "已退款"
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(alignment: .top, spacing: CheinSpace.side) {
                OfficeMark(name: CheinCopy(zh: "林夏", en: "Lin Xia").text(lang), diameter: CheinSpace.cta)
                VStack(alignment: .leading, spacing: CheinSpace.xsSpace) {
                    OfficeText(copy: CheinCopy(zh: "林夏", en: "Lin Xia"), style: .subhead, weight: .semibold)
                    OfficeText(copy: CheinCopy(zh: "2026-08-31 14:00", en: "2026-08-31 14:00"), style: .footnote, color: CheinColor.textTertiary)
                    HStack(spacing: CheinSpace.xsSpace) {
                        OfficeText(
                            copy: masked
                                ? CheinCopy(zh: "已退款订单不展示号码", en: "Refunded orders don't show numbers")
                                : CheinCopy(zh: "138****5621", en: "138****5621"),
                            style: .footnote,
                            color: masked ? CheinColor.textTertiary : CheinColor.textSecondary
                        )
                        if !masked {
                            OfficeIconButton(
                                systemName: "phone.fill",
                                label: CheinCopy(zh: "拨打 林夏 的电话", en: "Call Lin Xia"),
                                tint: CheinColor.success,
                                action: { sheet = .phone }
                            )
                        }
                    }
                }
                Spacer(minLength: CheinSpace.side)
                VStack(alignment: .trailing, spacing: CheinSpace.xsSpace) {
                    Text(current.text.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(current.tone)
                        .fixedSize(horizontal: false, vertical: true)
                    if !current.time.isEmpty {
                        Text(current.time)
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)

            OfficeCard {
                Button {
                    office.open(CheinLink.to("club-topic-detail"))
                } label: {
                    HStack(alignment: .top, spacing: CheinSpace.side) {
                        CheinRadius.continuous(CheinRadius.s)
                            .fill(CheinColor.secondaryFill)
                            .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                            .overlay {
                                Image(systemName: "moon.stars")
                                    .font(.chein(.title3))
                                    .foregroundStyle(CheinColor.textSecondary)
                            }
                        VStack(alignment: .leading, spacing: CheinSpace.xsSpace) {
                            OfficeText(copy: CheinCopy(zh: "2026-08-31 14:00", en: "2026-08-31 14:00"), style: .caption, color: CheinColor.textTertiary)
                            OfficeText(copy: CheinCopy(zh: "外滩夜行 · 霓虹拾光", en: "Bund Night Walk · Neon Glow"), style: .subhead, weight: .semibold)
                            OfficeText(copy: CheinCopy(zh: "单号 CY083101", en: "Order CY083101"), style: .caption, color: CheinColor.textTertiary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(CheinSpace.side)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(CheinCopy(zh: "查看活动", en: "View event").text(lang)))

                VStack(alignment: .leading, spacing: 0) {
                    OfficeKV(key: CheinCopy(zh: "票种", en: "Ticket type").text(lang), value: CheinCopy(zh: "标准单人票 ×1", en: "Standard single ticket ×1").text(lang))
                    OfficeKV(key: CheinCopy(zh: "下单时间", en: "Order time").text(lang), value: "08-28 20:16")
                    OfficeKV(
                        key: CheinCopy(zh: "实付", en: "Paid").text(lang),
                        value: "¥128.00",
                        valueColor: masked ? CheinColor.textTertiary : CheinColor.textPrimary,
                        strike: masked,
                        strong: !masked
                    )
                    OfficeKV(
                        key: CheinCopy(zh: "核销时间", en: "Redemption time").text(lang),
                        value: current.verify.text(lang),
                        valueColor: current.verifyOK ? CheinColor.success : CheinColor.textPrimary
                    )
                    OfficeKV(key: CheinCopy(zh: "核销门店", en: "Redemption store").text(lang), value: CheinCopy(zh: "巷屿咖啡 · 老城店", en: "Xiangyu Coffee · Old Town store").text(lang))
                    OfficeKV(
                        key: CheinCopy(zh: "操作人", en: "Operator").text(lang),
                        value: current.step >= 2 ? CheinCopy(zh: "阿沐", en: "A-Mu").text(lang) : "—"
                    )
                }
                .padding(.horizontal, CheinSpace.side)

                HStack(alignment: .top, spacing: CheinSpace.side) {
                    ForEach(Array(rail.enumerated()), id: \.offset) { index, item in
                        let lit = current.step >= 0 && index <= current.step
                        let color = lit ? (item.1 ? CheinColor.success : CheinColor.warning) : CheinColor.textTertiary
                        VStack(spacing: CheinSpace.xsSpace) {
                            Image(systemName: lit && index == current.step ? "circle.fill" : "circle")
                                .font(.chein(.caption, weight: lit && index == current.step ? .bold : .regular))
                                .foregroundStyle(color)
                            Text(item.0.text(lang))
                                .font(.chein(.caption, weight: lit && index == current.step ? .semibold : .regular))
                                .foregroundStyle(color)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(CheinSpace.side)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(Text(CheinCopy(zh: "履约轨迹", en: "Fulfillment trail").text(lang)))
            }

            if current.canRefund {
                refundFoot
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
                    action: { state = "refunded" }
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
            OfficeDangerButton(
                title: busy
                    ? CheinCopy(zh: "正在退款…", en: "Refunding…").text(lang)
                    : CheinCopy(zh: "清退并退款", en: "Remove and refund").text(lang),
                enabled: !locked,
                action: { sheet = .refund }
            )
            .padding(.horizontal, CheinSpace.side)
            .accessibilityLabel(Text(CheinCopy(zh: "清退并退款给 林夏", en: "Remove and refund Lin Xia").text(lang)))
            if locked, state == "refund-unknown" {
                OfficeText(
                    copy: CheinCopy(zh: "退款结果仍未确认，请稍后刷新，请勿重复提交", en: "Refund result still unconfirmed. Refresh later and don't submit again"),
                    style: .footnote,
                    color: CheinColor.textSecondary
                )
                .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    @ViewBuilder
    private func sheetBody(_ item: ActiveSheet) -> some View {
        switch item {
        case .more:
            OfficeSheet(title: CheinCopy(zh: "更多", en: "More"), onClose: { sheet = nil }) {
                CheinButton(CheinCopy(zh: "查看客户", en: "View customer").text(lang), kind: .secondary) {
                    sheet = nil
                    office.open(CheinLink.to("club-customer-detail"))
                }
                CheinButton(CheinCopy(zh: "复制单号", en: "Copy order number").text(lang), kind: .secondary) {
                    OfficePasteboard.copy("CY083101")
                    sheet = nil
                    office.report(CheinCopy(zh: "单号已复制", en: "Order number copied"), .success)
                }
            }
        case .phone:
            OfficeSheet(title: CheinCopy(zh: "联系 林夏", en: "Contact Lin Xia"), onClose: { sheet = nil }) {
                CheinButton(CheinCopy(zh: "呼叫 138****5621", en: "Call 138****5621").text(lang)) {
                    sheet = nil
                    office.report(CheinCopy(zh: "正在拨号…", en: "Dialing…"), .success)
                }
                CheinButton(CheinCopy(zh: "复制号码", en: "Copy number").text(lang), kind: .secondary) {
                    OfficePasteboard.copy("138****5621")
                    sheet = nil
                    office.report(CheinCopy(zh: "号码已复制", en: "Number copied"), .success)
                }
            }
        case .refund:
            OfficeSheet(title: CheinCopy(zh: "取消「林夏」的报名？", en: "Cancel Lin Xia's sign-up?"), onClose: { sheet = nil }) {
                OfficeText(
                    copy: CheinCopy(zh: "原路退还 ¥128.00，对方从本团名册移出。此操作不可撤销。", en: "Refund ¥128.00 to the original method, and remove them from this group's roster. This can't be undone."),
                    style: .subhead,
                    color: CheinColor.textSecondary
                )
                OfficeDangerButton(title: CheinCopy(zh: "退款并清退", en: "Refund and remove").text(lang)) {
                    sheet = nil
                    state = "refunding"
                }
                CheinButton(CheinCopy(zh: "取消", en: "Cancel").text(lang), kind: .secondary) { sheet = nil }
            }
        }
    }
}

#Preview("club-checkin") {
    OfficeStateGallery(states: ["normal", "pending", "contacted", "refunded", "reviewed", "refunding", "refund-failed", "refund-unknown", "loading", "no-permission", "expired", "error"]) {
        CheckinScreen(state: $0)
    }
}
