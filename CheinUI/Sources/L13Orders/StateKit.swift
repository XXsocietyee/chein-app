import SwiftUI
import CheinDesign

/// Copy of the R2 state kit (`00-r2-1219f.js` `R2.error` / `R2.signedOut` / `R2.noPerm`) and the per-page titles
/// `zzz-r2-1219f.js` passes to it for order-list, order-detail, ticket-wallet, coupon-wallet, coupon-detail and
/// published-coupons.
enum L13StateCopy {
    // Kit defaults.
    static let errorDetail = CheinCopy(zh: "检查网络后重试", en: "Check your connection and try again")
    static let tryAgain = CheinCopy(zh: "重试", en: "Try again")
    static let signedOutTitle = CheinCopy(zh: "登录后查看", en: "Sign in to continue")
    static let signIn = CheinCopy(zh: "登录", en: "Sign in")
    static let noPermDetail = CheinCopy(zh: "请联系管理员开通", en: "Ask an admin for access")
    static let explore = CheinCopy(zh: "去发现", en: "Explore")
    static let loading = CheinCopy(zh: "加载中", en: "Loading")
    static let busy = CheinCopy(zh: "加载中…", en: "Loading…")

    // order-list / order-detail.
    // Titles that name the page (review 12-24, the approved `ticketing-b/orders.js:91` wording).
    static let ordersError = CheinCopy(zh: "订单加载失败", en: "Couldn’t load orders")
    static let orderError = CheinCopy(zh: "订单加载失败", en: "Couldn’t load this order")
    static let ordersNoPerm = CheinCopy(zh: "当前身份不能查看订单", en: "This account can’t see orders")
    static let ordersEmpty = CheinCopy(zh: "还没有订单", en: "No orders yet")
    static let ordersEmptyDetail = CheinCopy(zh: "报名的路线和活动会出现在这里", en: "Routes and events you join show up here")

    // ticket-wallet (`zzz-r2-1219f.js:354`).
    static let walletError = CheinCopy(zh: "票夹没有打开", en: "Couldn’t open ticket wallet")
    static let ticketsEmpty = CheinCopy(zh: "还没有票", en: "No tickets yet")
    static let ticketsEmptyDetail = CheinCopy(zh: "报名后显示门票", en: "Tickets appear after sign-up")

    // coupon-wallet / coupon-detail.
    // coupon-wallet and published-coupons (`zz-published-coupons.js:90`).
    static let couponsError = CheinCopy(zh: "优惠券加载失败", en: "Couldn’t load coupons")
    static let couponsNoPerm = CheinCopy(zh: "当前身份不能查看这些优惠券", en: "This account can’t see these coupons")
    static let couponsEmpty = CheinCopy(zh: "还没有优惠券", en: "No coupons yet")
    static let couponsEmptyDetail = CheinCopy(zh: "通关和探店会得到商家券", en: "Finish routes to earn shop coupons")
    static let couponCodeError = CheinCopy(zh: "核销码加载失败", en: "Couldn't load the code")
    static let couponLoginPending = CheinCopy(zh: "登录状态待确认", en: "Confirm your sign-in")
    static let couponRevoked = CheinCopy(zh: "优惠券已撤销", en: "Coupon withdrawn")
    static let couponRevokedDetail = CheinCopy(zh: "商家已撤回这张券", en: "The shop withdrew this coupon")
    static let couponDisabled = CheinCopy(zh: "核销码暂不可用", en: "Code unavailable")
    static let couponDisabledDetail = CheinCopy(zh: "请联系客服", en: "Contact support")
    static let findingTicket = CheinCopy(zh: "正在找到这张票", en: "Finding your ticket")

    // published-coupons.
    static let publishedEmpty = CheinCopy(zh: "还没有发布优惠券", en: "No coupons published")
    static let publishedEmptyDetail = CheinCopy(zh: "在小程序商家后台发布", en: "Publish from the mini-program")
    static let publishedDenied = CheinCopy(zh: "当前身份不能查看发布的券", en: "This account can’t see published coupons")
    static let publishedDeniedMerchant = CheinCopy(zh: "当前身份不能查看", en: "No access with this account")
    static let publishedDeniedMerchantDetail = CheinCopy(zh: "用商家账号登录后查看", en: "Sign in with the shop account")
    static let myCoupons = CheinCopy(zh: "我的优惠券", en: "My coupons")
    static let badResponse = CheinCopy(zh: "服务返回异常", en: "Something went wrong")
    static let badResponseDetail = CheinCopy(zh: "稍后再试", en: "Try again later")
}

/// `.r2-cuv` (`R2.empty`, the ContentUnavailableView-style block every R2 state uses): a centred column 72 pt
/// below the content top with 32 pt sides; the 44 pt symbol in ink3 (no circle) or a 56 pt unstamped seal, 8 pt
/// extra under it; 8 pt gaps; the 22 pt bold title; the 15 pt secondary line up to 280 pt wide; and at most one
/// tinted 44 pt capsule 14 pt below. `compact` keeps the same column inside a card's code well: 16 pt all round in
/// place of the page's 72 / 32 / 40.
struct L13Unavailable: View {
    let title: CheinCopy
    var detail: CheinCopy?
    var symbol: String = "info.circle"
    /// `R2.empty({ seal })`: the off seal glyph in place of the symbol.
    var seal: String?
    var actionTitle: CheinCopy?
    /// While a retry runs the capsule is switched off (the kit's one 46 % fade) and ignores taps.
    var busy = false
    var compact = false
    var action: (() -> Void)?
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        VStack(spacing: 8) {
            mark
                .padding(.bottom, 8)
            Text(title.text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let detail {
                Text(detail.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 280)
            }
            if let actionTitle, let action {
                Button {
                    guard !busy else { return }
                    taps += 1
                    action()
                } label: {
                    Text((busy ? L13StateCopy.busy : actionTitle).text(lang))
                }
                .buttonStyle(CheinPaperTintedButtonStyle())
                // The kit style fades a switched-off capsule once, at `CheinButton.disabledOpacity`.
                .disabled(busy)
                .cheinHaptic(.light, trigger: taps)
                .padding(.top, 14)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, compact ? CheinSpace.side : 72)
        .padding(.horizontal, compact ? CheinSpace.side : 32)
        .padding(.bottom, compact ? CheinSpace.side : 40)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var mark: some View {
        if let seal {
            CheinPaperSeal(seal, size: 56, stamped: false)
        } else {
            Image(systemName: symbol)
                .font(.cheinFigure(44, weight: .regular, relativeTo: .largeTitle))
                .foregroundStyle(CheinColor.textTertiary)
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityHidden(true)
        }
    }
}

/// `.r2-sk`: ink at 8 % that pulses to 45 % opacity on a 1.4 s loop; Reduce Motion keeps the still block.
struct L13Pulse: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dim = false

    func body(content: Content) -> some View {
        content
            .opacity(dim && !reduceMotion ? 0.45 : 1)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(Animation.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) { dim = true }
            }
            .accessibilityHidden(true)
    }
}

extension View {
    func l13Pulse() -> some View {
        modifier(L13Pulse())
    }
}

/// One `.r2-sk` block.
struct L13Bone: View {
    var radius: CGFloat = 8

    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(CheinColor.textPrimary.opacity(0.08))
            .l13Pulse()
    }
}
