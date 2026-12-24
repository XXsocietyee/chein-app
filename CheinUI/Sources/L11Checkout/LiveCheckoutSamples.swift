#if DEBUG
import SwiftUI
import CheinDesign
import CheinRoute

/// CheinHost pictures of the live sign-up (`checkout@live`, `@live-free`, `@live-soldout`, `@live-unknown`,
/// `participant-pick@live`, `checkout-success@live`), drawn with the same public parts the app's live sheet uses
/// (`LiveCheckoutKit.swift`). Scripted sample data, DEBUG builds only and only where samples are allowed: nothing here
/// reaches Release. The app's `RegistrationSheetView` itself lives in the App target, which CheinHost cannot build.
struct L11LiveCheckoutSample: View {
    static let states: Set<String> = ["live", "live-free", "live-soldout", "live-unknown"]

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

    /// Same composition as the app sheet: `L11LiveCheckoutPage` with one `L11LiveGroup` per section and
    /// `L11LiveCardRow` per row, in the sheet's order (event, 参与人, 候补, 费用, 包含, rules).
    private var checkout: some View {
        L11LiveCheckoutPage(title: t("结算", "Checkout")) {
            L11LiveGroup(hasHeader: false, bare: true) { EmptyView() } rows: { event }
            if unknown {
                unknownGroup
            } else {
                participants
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
            if !unknown { dock }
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
            if !free {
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

    private var dock: some View {
        L11LiveDock {
            if soldOut {
                L11LiveDockLine(t("本票种已售罄", "This ticket is sold out"))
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
            L11LiveDockButton(dockTitle, enabled: !soldOut) {}
        }
    }

    private var dockTitle: String {
        if soldOut { return t("等待候补名额", "Waiting for a spot") }
        if free { return t("确认报名", "Confirm sign-up") }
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

    private var success: some View {
        L11LiveCheckoutPage(title: "") {
            L11LiveGroup(hasHeader: false, bare: true) { EmptyView() } rows: {
                L11LiveSuccessHeader(kicker: t("外滩夜行 · 老城厢灯影", "Bund Night Walk · Old Town Lanterns"),
                                     title: t("支付成功", "Paid"), line: t("票已放入票夹", "Your ticket is in the wallet"))
                L11LiveTicketCard(kicker: t("标准票 × 1", "Standard ticket × 1"),
                                  title: t("外滩夜行 · 老城厢灯影", "Bund Night Walk · Old Town Lanterns"),
                                  line: t("12月27日 19:30 · 外滩源", "Dec 27, 19:30 · Rockbund"),
                                  fields: [.init(t("参与人", "Participant"), t("林野", "Lin Ye")),
                                           .init(t("入场", "Entry"), t("出示入场码", "Show code"))])
            }
            L11LiveGroup(t("订单", "Order")) {
                L11LiveCardRow(first: true) { kv(t("订单号", "Order number"), "CY2026122719301") }
                L11LiveCardRow(first: false) { kv(t("实付", "Paid"), "¥68.00") }
                L11LiveCardRow(first: false) { Text(t("查看门票", "View ticket")).font(.chein(.body, weight: .semibold)) }
                L11LiveCardRow(first: false) { Text(t("查看订单", "View order")).font(.chein(.body, weight: .semibold)) }
            }
        } dock: {
            EmptyView()
        }
    }

    private func t(_ zh: String, _ en: String) -> String {
        CheinCopy(zh: zh, en: en).text(lang)
    }
}
#endif
