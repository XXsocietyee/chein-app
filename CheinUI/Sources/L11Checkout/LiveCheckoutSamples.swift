#if DEBUG
import SwiftUI
import CheinDesign
import CheinRoute

/// CheinHost pictures of the live sign-up (`checkout@live`, `@live-free`, `@live-soldout`, `@live-unknown`,
/// `participant-pick@live`, `checkout-success@live`), drawn with the same public parts the app's live sheet uses
/// (`LiveCheckoutKit.swift`). Scripted sample data, DEBUG builds only and only where samples are allowed: nothing here
/// reaches Release. The app's `RegistrationSheetView` itself lives in the App target, which CheinHost cannot build.
struct L11LiveCheckoutSample: View {
    static let states: Set<String> = ["live", "live-free", "live-soldout", "live-unknown", "live-closed", "live-quote-failed",
                                      "live-pending", "live-refused"]

    let pageID: String
    let state: String
    @Environment(\.cheinLang) private var lang
    @State private var consent = false
    @State private var points = false

    var body: some View {
        CheinNavigationRoot {
            if CheinData.samplesAllowed {
                page
            } else {
                L11LiveScroll { L11LiveStatus(symbol: "doc.text", title: t("暂时无法预览", "Preview unavailable")) }
            }
        }
    }

    @ViewBuilder private var page: some View {
        switch pageID {
        case "participant-pick":
            L11LiveParticipantPick(phase: .ready, people: people, selectedID: 1, onConfirm: { _ in }, onAdd: {},
                                   onManage: {}, onRetry: {})
        case "checkout-success":
            success
        default:
            checkout
        }
    }

    // MARK: checkout

    private var free: Bool { state == "live-free" }
    private var soldOut: Bool { state == "live-soldout" }
    private var unknown: Bool { state == "live-unknown" }
    private var closed: Bool { state == "live-closed" }
    private var quoteFailed: Bool { state == "live-quote-failed" }
    /// The server refused the price: the dock says why in one line; the 费用 card adds no second message.
    private var refused: Bool { state == "live-refused" }

    /// Same composition as the app sheet: `L11LiveCheckoutPage` with one `L11LiveGroup` per section and
    /// `L11LiveCardRow` per row, in the sheet's order (event, 参与人, 候补, 费用, 包含, rules).
    private var checkout: some View {
        L11LiveCheckoutPage(title: t("结算", "Checkout"), showsDock: !unknown) {
            L11LiveGroup(hasHeader: false, bare: true) { EmptyView() } rows: { event }
            if unknown {
                unknownGroup
            } else {
                participants
                if closed {
                    // The app's signupClosedBlock: one page state with one action.
                    L11LiveGroup(hasHeader: false, bare: true) { EmptyView() } rows: {
                        L11LiveStatus(symbol: "clock", title: t("报名已截止", "Registration closed"),
                                      actionTitle: t("看看其他场次", "Other sessions"), action: {})
                    }
                }
                if soldOut { waitlist }
                fees
                if !free { included }
                if !free {
                    L11LiveGroup(hasHeader: false, bare: true) { EmptyView() } rows: {
                        L11LiveNote(title: t("退款与购票规则", "Refunds and ticket rules"), text: rules)
                    }
                }
            }
        } dock: {
            dock
        }
    }

    private var event: some View {
        L11LiveEventRow(name: t("外滩夜行 · 老城厢灯影", "Bund Night Walk · Old Town Lanterns"),
                        line: t("12月27日 19:30 · 外滩源", "Dec 27, 19:30 · Rockbund"), action: {}) {
            LinearGradient(colors: [CheinPaper.raised, CheinPaper.card], startPoint: .topLeading, endPoint: .bottomTrailing)
                .overlay { Image(systemName: "moon.stars.fill").foregroundStyle(CheinPaper.ink2) }
        }
    }

    private var participants: some View {
        L11LiveGroup {
            HStack(alignment: .firstTextBaseline) {
                Text(t("参与人", "Participant"))
                Spacer(minLength: 12)
                Text("1/1")
                    .font(.chein(.subhead, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(CheinPaper.ink3)
            }
        } rows: {
            L11LiveCardRow(first: true, padded: false) {
                L11LivePersonRow(name: t("林野", "Lin Ye"), phone: "138 **** 0000", action: {})
            }
        }
    }

    /// The app's waitlist rows: state row (icon, title, line), then 刷新状态 and 加入候补, the footnote under the card.
    private var waitlist: some View {
        L11LiveGroup {
            Text(t("候补", "Waitlist"))
        } rows: {
            L11LiveCardRow(first: true, padded: false) {
                L11LiveStateRow(symbol: "clock", title: Text(t("当前未加入此候补队列。", "You are not on this waitlist.")), line: nil)
            }
            L11LiveCardRow(first: false) {
                Text(t("刷新状态", "Refresh status")).font(.chein(.body, weight: .semibold))
            }
            L11LiveCardRow(first: false) {
                Text(t("加入候补", "Join waitlist")).font(.chein(.body, weight: .semibold))
            }
        } footer: {
            Text(t("加入候补不会创建订单或扣费。获得名额后需重新报价并由你确认报名。", "Joining the waitlist does not create an order or charge you. An offer requires a fresh quote and your confirmation."))
        }
    }

    private var fees: some View {
        L11LiveGroup(t("费用", "Price")) {
            L11LiveCardRow(first: true, padded: false) {
                L11LiveValueRow(free ? t("体验票", "Trial ticket") : t("标准票", "Standard ticket"),
                                detail: t("截止 12月27日 18:00", "Closes Dec 27, 18:00"),
                                value: free ? t("免费", "Free") : "¥68", separator: false, action: {})
            }
            if quoteFailed {
                // The app's quoteRetryRow: one line and 重试, no points, promo or total without a quote.
                L11LiveCardRow(first: false, padded: false) {
                    L11LiveLineRow(t("报价加载失败", "Couldn’t load the price"), symbol: "exclamationmark.triangle",
                                   actionTitle: t("重试", "Retry"), separator: false, action: {})
                }
            } else if refused {
                // No quote row and no second message in the card: the dock line says why.
                EmptyView()
            } else if !free {
                L11LiveCardRow(first: false) {
                    Toggle(isOn: $points) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(t("积分抵扣", "Use points"))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinPaper.ink)
                            Text(t("可用 320 积分", "320 points available"))
                                .font(.chein(.subhead))
                                .foregroundStyle(CheinPaper.ink2)
                        }
                    }
                    .toggleStyle(CheinToggleStyle())
                }
                L11LiveCardRow(first: false, padded: false) {
                    L11LiveValueRow(t("优惠码", "Promo code"), value: t("输入", "Enter"), separator: false, action: {})
                }
            }
            if !quoteFailed && !refused {
                L11LiveCardRow(first: false) {
                    HStack {
                        Text(t("合计", "Total")).font(.chein(.body, weight: .semibold))
                        Spacer()
                        Text(free ? t("免费", "Free") : "¥68")
                            .font(.cheinNumber(28, relativeTo: .title))
                            .monospacedDigit()
                    }
                }
            }
        }
    }

    private var included: some View {
        L11LiveGroup(t("包含", "Included")) {
            L11LiveCardRow(first: true) { kv(t("线索卡", "Clue cards"), t("每人 1 套", "1 set each")) }
            L11LiveCardRow(first: false) { kv(t("终点热饮", "Hot drink"), t("每人 1 杯", "1 each")) }
        }
    }

    private func kv(_ label: String, _ value: String) -> some View {
        HStack(spacing: 12) {
            Text(label)
            Spacer(minLength: 12)
            Text(value).foregroundStyle(CheinPaper.ink2)
        }
    }

    /// Create outcome unknown: one title, one line, one way on (查看我的订单); never a second submit.
    private var unknownGroup: some View {
        L11LiveGroup(t("报名结果待确认", "Sign-up not confirmed yet")) {
            L11LiveCardRow(first: true) {
                Text(t("请到我的订单查看", "Check your orders")).font(.chein(.subhead)).foregroundStyle(CheinPaper.ink2)
            }
            L11LiveCardRow(first: false) {
                Text(t("查看我的订单", "View my orders")).font(.chein(.body, weight: .semibold))
            }
        }
    }

    /// The dock's content; the page draws it in the kit bar.
    @ViewBuilder private var dock: some View {
        if soldOut {
            L11LiveDockLine(t("本票种已售罄", "This ticket is sold out"))
        } else if closed {
            L11LiveDockLine(t("报名已截止", "Registration is closed"))
        } else if refused {
            // The app's submit-failure line for a refused price: short title, the server's sentence, 重新获取价格.
            L11LiveDockLine(t("暂不可报名", "Registration isn't available right now"),
                            detail: t("本场次名额已满，请选择其他场次", "This session is full. Choose another session."),
                            symbol: "exclamationmark.triangle",
                            actionTitle: t("重新获取价格", "Get the price again"), action: {})
        } else if quoteFailed {
            L11LiveDockLine(t("请重新获取价格后继续", "Get the price again to continue"),
                            actionTitle: t("重新获取价格", "Get the price again"), action: {})
        } else if !free {
            HStack {
                Text(t("支付方式", "Pay with"))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinPaper.ink2)
                Spacer()
                Text(t("微信支付", "WeChat Pay"))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
            }
            .frame(minHeight: CheinHit.minimum)
        }
        L11LiveConsentLine(t("同意将姓名、手机号提供给主办方，用于报名核验", "I agree to share my name and mobile number with the organizer to verify my registration"),
                           isOn: consent) { consent.toggle() }
        L11LiveDockButton(dockTitle, enabled: !soldOut && !closed && !quoteFailed && !refused) {}
    }

    private var dockTitle: String {
        if soldOut { return t("等待候补名额", "Waiting for a spot") }
        if quoteFailed || refused { return t("确认价格并付款", "Confirm price and pay") }
        if free { return t("免费报名", "Sign up free") }
        return t("微信支付 ¥68", "Pay ¥68 with WeChat Pay")
    }

    private var rules: String {
        t("集合前 24 小时以上：全额退\n集合前 24 小时内：退 50%\n开始后：不退",
          "More than 24 h before meeting: full refund\nWithin 24 h before meeting: 50% refund\nAfter the start: no refund")
    }

    private var people: [L11LivePerson] {
        [
            L11LivePerson(id: 1, name: t("林野", "Lin Ye"), phone: "138 **** 0000"),
            L11LivePerson(id: 2, name: t("阿柚", "A-You"), phone: "139 **** 5678"),
            L11LivePerson(id: 3, name: t("小满", "Xiao Man"), phone: "137 **** 2222")
        ]
    }

    // MARK: success

    /// The app's result: done (paid `live`, free `live-free`) is `checkout-success` — no title, no back, 完成, header
    /// and ticket card, then 订单; `live-pending` is 报名已提交 with the event row, the amount and the pay step.
    @ViewBuilder private var success: some View {
        if state == "live-pending" {
            L11LiveCheckoutPage(title: t("报名已提交", "Registration submitted"), showsDock: false) {
                L11LiveGroup(hasHeader: false, bare: true) { EmptyView() } rows: { event }
                L11LiveGroup(t("订单", "Order")) {
                    L11LiveCardRow(first: true) { kv(t("订单号", "Order number"), "CY2026122719301") }
                    L11LiveCardRow(first: false) { kv(t("总计", "Total"), "¥68.00") }
                    L11LiveCardRow(first: false) { Text(t("查看订单", "View order")).font(.chein(.body, weight: .semibold)) }
                }
                L11LiveGroup(t("订单支付", "Payment")) {
                    L11LiveCardRow(first: true) { kv(t("待支付金额", "Amount due"), "¥68.00") }
                    L11LiveCardRow(first: false) {
                        Text(t("微信支付 ¥68", "Pay ¥68 with WeChat Pay")).font(.chein(.body, weight: .semibold))
                    }
                }
            } dock: {
                EmptyView()
            }
        } else {
            let free = state == "live-free"
            L11LiveCheckoutPage(title: "", showsDock: false) {
                L11LiveGroup(hasHeader: false, bare: true) { EmptyView() } rows: {
                    L11LiveSuccessHeader(kicker: t("外滩夜行 · 老城厢灯影", "Bund Night Walk · Old Town Lanterns"),
                                         title: free ? t("报名成功", "Registered") : t("支付成功", "Paid"),
                                         line: t("票已放入票夹", "Your ticket is in the wallet"))
                    L11LiveTicketCard(kicker: free ? t("体验票 × 1", "Trial ticket × 1") : t("标准票 × 1", "Standard ticket × 1"),
                                      title: t("外滩夜行 · 老城厢灯影", "Bund Night Walk · Old Town Lanterns"),
                                      line: t("12月27日 19:30 · 外滩源", "Dec 27, 19:30 · Rockbund"),
                                      fields: [.init(t("参与人", "Participant"), t("林野", "Lin Ye")),
                                               .init(t("入场", "Entry"), t("出示入场码", "Show code"))])
                }
                L11LiveGroup(t("订单", "Order")) {
                    L11LiveCardRow(first: true) { kv(t("订单号", "Order number"), free ? "CY2026122719302" : "CY2026122719301") }
                    if free {
                        L11LiveCardRow(first: false) { Text(t("查看门票", "View ticket")).font(.chein(.body, weight: .semibold)) }
                    } else {
                        L11LiveCardRow(first: false) { kv(t("实付", "Paid"), "¥68.00") }
                    }
                    L11LiveCardRow(first: false) { Text(t("查看订单", "View order")).font(.chein(.body, weight: .semibold)) }
                }
                if !free {
                    // The app's pay step after the read-back says paid: the paid line and 查看门票.
                    L11LiveGroup(t("订单支付", "Payment")) {
                        L11LiveCardRow(first: true) { Text(t("支付成功，票已放入票夹", "Paid. Your ticket is in the wallet.")) }
                        L11LiveCardRow(first: false) { Text(t("查看门票", "View ticket")).font(.chein(.body, weight: .semibold)) }
                    }
                }
            } dock: {
                EmptyView()
            }
            // As CheckoutSuccessView: no back, 完成 on the right (l11Nav keeps rule R1 of the system back).
            .l11Nav(title: "", showsBack: false, showsTitle: false, back: {}) {
                Button(t("完成", "Done")) {}
            }
        }
    }

    private func t(_ zh: String, _ en: String) -> String {
        CheinCopy(zh: zh, en: en).text(lang)
    }
}
#endif
