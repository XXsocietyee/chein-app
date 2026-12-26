import SwiftUI
import CheinDesign

// Parity 12-20 (UI-STANDARD §2): the R2 system list parts the approved HTML builds 我的订单 / 优惠券 / 发布的优惠券 /
// 订单详情 / 申请退款 from (`ticketing-a/00-r2-1219f.js` `.r2-list`, `.r2-row`, `.r2-dot`, `.seg`, `.tb2-mh`).
// Built in-lane; listed as a kit request for CheinDesign (a picture/icon lead and a status-dot value on the row).

/// Lines the parity pass needs beyond `L13Copy`.
enum L13ParityCopy {
    static let afterSalesTab = CheinCopy(zh: "售后", en: "Refunds")
    /// The 原因 list's short labels (zzz-r2-1219f.js refund): 行程有变 · … · 其他.
    static let reasonPlansShort = CheinCopy(zh: "行程有变", en: "Plans changed")
    static let reasonOtherShort = CheinCopy(zh: "其他", en: "Other")
    static let couponNumber = CheinCopy(zh: "券号", en: "Coupon no.")
    static let activeTab = CheinCopy(zh: "进行中", en: "Active")
    static let free = CheinCopy(zh: "免费", en: "Free")
    static let tickets = CheinCopy(zh: "张票", en: "tickets")
    static let paid = CheinCopy(zh: "实付", en: "Paid")
    static let toPay = CheinCopy(zh: "待付", en: "To pay")
    static let orderTotal = CheinCopy(zh: "订单金额", en: "Order total")
    static let refundedBack = CheinCopy(zh: "已退回", en: "Refunded")
    static let freeSignup = CheinCopy(zh: "免费报名", en: "Free")
    static let pointsUsed = CheinCopy(zh: "积分抵扣", en: "points used")
    static let pointsBack = CheinCopy(zh: "积分返还", en: "points back")
    static let progress = CheinCopy(zh: "进度", en: "Progress")
    static let order = CheinCopy(zh: "订单", en: "Order")
    static let payment = CheinCopy(zh: "支付", en: "Payment")
    static let signup = CheinCopy(zh: "报名", en: "Sign-up")
    static let time = CheinCopy(zh: "时间", en: "Time")
    static let host = CheinCopy(zh: "主办方", en: "Organizer")
    static let ticketRow = CheinCopy(zh: "票", en: "Ticket")
    static let entryCode = CheinCopy(zh: "入场码", en: "Entry code")
    static let requestRefund = CheinCopy(zh: "申请退款", en: "Request refund")
    static let requestRefundAsk = CheinCopy(zh: "申请退款？", en: "Request a refund?")
    static let cancelSignup = CheinCopy(zh: "取消报名", en: "Cancel sign-up")
    static let cancelSignupAsk = CheinCopy(zh: "取消报名？", en: "Cancel sign-up?")
    static let releaseNote = CheinCopy(zh: "名额会释放，提交后不可撤销", en: "Your place is released. This can’t be undone.")
    static let notNow = CheinCopy(zh: "再想想", en: "Not now")
    static let submitting = CheinCopy(zh: "提交中…", en: "Submitting…")
    static let youGetBack = CheinCopy(zh: "退回", en: "You get back")
    static let toWeChat = CheinCopy(zh: "原路退回微信", en: "to WeChat")
    static let refundBack = CheinCopy(zh: "原路退回", en: "Refunded")
    static let reason = CheinCopy(zh: "原因", en: "Reason")
    static let untilDayBefore = CheinCopy(zh: "开场 24 小时前可申请", en: "Until 24 h before the start")
    static let refundRules = CheinCopy(zh: "退款规则", en: "Refund rules")
    static let unpaidTitle = CheinCopy(zh: "这笔订单还没付款", en: "This order isn’t paid")
    static let unpaidDetail = CheinCopy(zh: "超时未付会自动关闭", en: "Unpaid orders close on their own")
    static let viewOrder = CheinCopy(zh: "查看订单", en: "View order")
    static let invoices = CheinCopy(zh: "发票", en: "Invoices")
    static let viewDetails = CheinCopy(zh: "查看详情", en: "View details")
    static let copyOrderNumber = CheinCopy(zh: "复制订单号", en: "Copy order number")
    static let couponCode = CheinCopy(zh: "核销码", en: "Coupon code")
    static let validUntil = CheinCopy(zh: "有效期", en: "Valid until")
    static let showStaff = CheinCopy(zh: "出示给店员扫码", en: "Show this to the staff")
    static let refresh = CheinCopy(zh: "刷新", en: "Refresh")
    static func refreshesIn(_ seconds: String) -> CheinCopy {
        CheinCopy(zh: "\(seconds) 秒后自动刷新", en: "Refreshes in \(seconds) s")
    }
    static let publishedTitle = CheinCopy(zh: "发布的优惠券", en: "Published coupons")
    static let allBatches = CheinCopy(zh: "全部批次", en: "All batches")
    static let batchLive = CheinCopy(zh: "发放中", en: "Live")
    static let claimed = CheinCopy(zh: "已领", en: "claimed")
    static let publishedUnavailable = CheinCopy(zh: "发布的优惠券暂不可查看", en: "Published coupons aren’t available yet")
    static let publishedUnavailableDetail = CheinCopy(zh: "请在小程序商家端查看", en: "View them in the mini-program merchant app")
    static let tierTitle = CheinCopy(zh: "退款规则", en: "Refund rules")
    static let deniedTitle = CheinCopy(zh: "无权查看这笔订单", en: "You can’t view this order")
    static let deniedDetail = CheinCopy(zh: "请用下单账号登录", en: "Sign in with the account that placed it")
    static let switchAccount = CheinCopy(zh: "切换账号", en: "Switch account")
    static let failedTitle = CheinCopy(zh: "订单暂时读不到", en: "Order not available yet")
    static let failedDetail = CheinCopy(zh: "稍后再试", en: "Try again in a moment")
    static let staleBanner = CheinCopy(zh: "没刷新成功，显示的是之前的订单", en: "Not refreshed — showing the last copy")
}

/// `.r2-dot`: a 7 pt dot and the status word (500 13 px, ink2); `live` adds the 3 pt halo at 30 %.
struct L13StatusDot: View {
    let title: String
    let color: Color
    var live = false
    var style: CheinTextStyle = .footnote
    /// `.tb2-ost .r2-dot`: 600 15 px ink (the order-detail status line).
    var emphasized = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
                .background {
                    if live {
                        Circle()
                            .fill(color.opacity(0.3))
                            .frame(width: 13, height: 13)
                    }
                }
                .accessibilityHidden(true)
            Text(title)
                .font(.chein(style, weight: emphasized ? .semibold : .medium))
                .foregroundStyle(emphasized ? CheinColor.textPrimary : CheinColor.textSecondary)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
        }
        .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
    }
}

/// The prototype's status colours (`OS` / `CPS` / `PCS` in zzz-r2-1219f.js) on our tokens.
enum L13DotTone {
    static func order(_ status: L13OrderStatus) -> (color: Color, live: Bool) {
        switch status {
        case .pendingPayment, .refunding, .manualRefund: return (color: CheinColor.warning, live: false)
        case .notStarted, .nonRefundable: return (color: CheinPaper.gold, live: false)
        case .inProgress: return (color: CheinColor.success, live: true)
        case .completed: return (color: CheinColor.success, live: false)
        case .refunded, .cancelled, .unknown: return (color: CheinColor.textTertiary, live: false)
        }
    }

    static func coupon(_ coupon: L13Coupon) -> Color {
        if coupon.notStarted { return CheinPaper.gold }
        switch coupon.status {
        case .ready: return CheinColor.success
        // 已失效 is a state, not an error: grey as 已过期 (red is for errors only).
        case .used, .expired, .voided: return CheinColor.textTertiary
        }
    }
}

/// Leading mark of an `.r2-row`: `.r2-lead.img` (44 pt, 10 pt corners) or `.r2-lead.ic` (40 pt tile, tint at 16 %).
enum L13RowLead {
    case none
    case picture(path: String, url: String?)
    case icon(String, tint: Color)
}

/// `.r2-row`: ≥ 68 pt, 12/16 padding, 14 pt gap; title 500 17, sub 400 15 ink2 (one line each, ellipsis), then the
/// trailing value and the chevron. Rows after the first draw a hairline from 16 pt (70 pt with a lead).
struct L13RowLabel<Trailing: View>: View {
    let title: String
    var subtitle: String?
    var lead: L13RowLead
    var divider: Bool
    var chevron: Bool
    /// At accessibility sizes the trailing value goes under the subtitle (as `CheinPaperA1Row`); a narrow mark such
    /// as a checkmark stays beside the title.
    var stacksTrailing: Bool
    let trailing: Trailing
    @Environment(\.dynamicTypeSize) private var typeSize

    init(
        title: String,
        subtitle: String? = nil,
        lead: L13RowLead = .none,
        divider: Bool = false,
        chevron: Bool = true,
        stacksTrailing: Bool = true,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.title = title
        self.subtitle = subtitle
        self.lead = lead
        self.divider = divider
        self.chevron = chevron
        self.stacksTrailing = stacksTrailing
        self.trailing = trailing()
    }

    /// Largest text: title and subtitle take every line they need, the trailing value sits under them.
    private var stacked: Bool { typeSize.isAccessibilitySize && stacksTrailing }

    private var hasLead: Bool {
        if case .none = lead { return false }
        return true
    }

    var body: some View {
        HStack(spacing: 14) {
            leadView
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .multilineTextAlignment(.leading)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        .multilineTextAlignment(.leading)
                }
                if stacked {
                    trailing
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !stacked {
                trailing
            }
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, CheinRadius.s)
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
        .overlay(alignment: .top) {
            if divider {
                Rectangle()
                    .fill(CheinColor.separator)
                    .frame(height: 0.5)
                    .padding(.leading, hasLead ? 70 : CheinSpace.side)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var leadView: some View {
        switch lead {
        case .none:
            EmptyView()
        case .picture(let path, let url):
            L13Thumb(path: path, width: 44, height: 44, radius: 10, url: url)
        case .icon(let symbol, let tint):
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(tint)
                .frame(width: 40, height: 40)
                .background(tint.opacity(0.16), in: RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous))
                .accessibilityHidden(true)
        }
    }
}

extension L13RowLabel where Trailing == EmptyView {
    init(title: String, subtitle: String? = nil, lead: L13RowLead = .none, divider: Bool = false, chevron: Bool = true) {
        self.init(title: title, subtitle: subtitle, lead: lead, divider: divider, chevron: chevron) { EmptyView() }
    }
}

/// `.tb2-vc`: the amount (600 17 tabular) over the status dot, right-aligned.
struct L13ValueColumn: View {
    var amount: String?
    var dot: L13StatusDot?
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Largest text the column sits under the row's subtitle (`L13RowLabel`): leading, and it wraps.
    private var ax: Bool { typeSize.isAccessibilitySize }

    var body: some View {
        VStack(alignment: ax ? .leading : .trailing, spacing: 4) {
            if let amount {
                Text(amount)
                    .font(.chein(.body, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(ax ? nil : 1)
            }
            if let dot { dot }
        }
        .fixedSize(horizontal: !ax, vertical: true)
    }
}

/// `.r2-list`: one card ground, continuous corners, rows draw their own hairlines; 16 pt side margins.
struct L13ListCard<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) { content }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
    }
}

/// `.tb2-mh`: 600 13 px ink2 group header, 24 pt in, 20 pt above the first group (28 after), 8 pt below.
struct L13GroupHeader: View {
    let title: String
    var first = false

    var body: some View {
        Text(title)
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textSecondary)
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs)
            .padding(.top, first ? 20 : 28)
            .padding(.bottom, CheinRadius.xs)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/// `.r2-sec`: 700 22 section title, 30 pt above, 12 pt below.
struct L13SectionHeading: View {
    let copy: CheinCopy
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Text(copy.text(lang))
            .font(.chein(.title2, weight: .bold))
            .foregroundStyle(CheinColor.textPrimary)
            .accessibilityAddTraits(.isHeader)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
            .padding(.bottom, CheinRadius.s)
    }
}

/// `.r2-stats`: equal columns of NRC numbers (700 30 tabular) with a 13 pt label.
struct L13StatRow: View {
    let items: [(value: String, label: String)]
    var columns = 3
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // AX sizes: the numbers stack, one per line, instead of breaking mid-word in three columns.
        let layout: AnyLayout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.s))
            : AnyLayout(HStackLayout(alignment: .top, spacing: CheinRadius.s))
        return layout {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                CheinPlayStat(item.value, label: item.label)
            }
            if !typeSize.isAccessibilitySize, items.count < columns {
                ForEach(0..<(columns - items.count), id: \.self) { _ in
                    Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

/// `.seg` (P.ui.seg): full-width segmented control, equal segments, cream pill thumb inset 3 pt on the card ground.
/// The seam rule keeps it a row of buttons with selection traits; the thumb travels on the system spring.
struct L13SegmentBar: View {
    let tabs: [CheinCopy]
    let selected: Int
    let onSelect: (Int) -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @Namespace private var thumb

    /// Largest text: the segments stack, one whole label per line (`AnyLayout`); the kit's `CheinPaperSegmented`
    /// has another track and thumb at normal size, so the lane keeps its own.
    private var stacked: Bool { typeSize.isAccessibilitySize }

    private var track: AnyShape {
        stacked ? AnyShape(RoundedRectangle(cornerRadius: CheinRadius.l, style: .continuous)) : AnyShape(Capsule())
    }

    var body: some View {
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        layout {
            ForEach(tabs.indices, id: \.self) { index in
                Button {
                    onSelect(index)
                } label: {
                    Text(tabs[index].text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(selected == index ? CheinColor.primaryText : CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(stacked ? nil : 1)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .padding(.horizontal, CheinRadius.xs)
                        .background {
                            if selected == index {
                                Capsule()
                                    .fill(CheinColor.primaryFill)
                                    .matchedGeometryEffect(id: "l13-segment", in: thumb)
                            }
                        }
                        // The pill stays 36 pt; the tap area around it is 44 pt (HIG minimum).
                        .padding(.vertical, (CheinHit.minimum - 36) / 2)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L13PressStyle())
                .accessibilityAddTraits(selected == index ? .isSelected : AccessibilityTraits())
            }
        }
        .padding(.horizontal, 3)
        .background(CheinColor.surface, in: track)
        .animation(CheinMotion.push, value: selected)
        .padding(.horizontal, CheinSpace.side)
    }
}

/// `.r2-note`: ⓘ + a 15 pt ink2 line that opens a sheet (退款规则).
struct L13NoteButton: View {
    let copy: CheinCopy
    let action: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button(action: action) {
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: "info.circle")
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
                Text(copy.text(lang))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .font(.chein(.subhead))
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L13PressStyle())
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
    }
}

/// The order number carries the day it was placed (`CY2026121019…`, prototype `createdOf`); 我的订单 groups by it.
enum L13OrderMonth {
    static func key(_ number: String) -> (year: Int, month: Int)? {
        let digits = number.drop(while: { !$0.isNumber })
        guard digits.count >= 6,
              let year = Int(digits.prefix(4)),
              let month = Int(digits.dropFirst(4).prefix(2)),
              (2000...2100).contains(year), (1...12).contains(month) else { return nil }
        return (year, month)
    }

    private static let english = ["January", "February", "March", "April", "May", "June", "July", "August",
                                  "September", "October", "November", "December"]

    static func title(year: Int, month: Int) -> CheinCopy {
        let thisYear = Calendar.current.component(.year, from: Date())
        let name = english[month - 1]
        if year == thisYear {
            return CheinCopy(zh: "\(month)月", en: name)
        }
        return CheinCopy(zh: "\(year)年\(month)月", en: "\(name) \(year)")
    }
}
