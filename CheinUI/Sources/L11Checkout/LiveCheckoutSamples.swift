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

    private var checkout: some View {
        L11LiveScroll {
            event
            if unknown {
                unknownGroup
            } else {
                participants
                if soldOut { waitlist }
                fees
                if !free { included }
                if !free { L11LiveNote(title: t("退款与购票规则", "Refunds and ticket rules"), text: rules) }
            }
        }
        .navigationTitle(t("结算", "Checkout"))
        .navigationBarTitleDisplayMode(.large)
        .safeAreaInset(edge: .bottom, spacing: 0) {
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
        VStack(alignment: .leading, spacing: 0) {
            L11LiveSectionTitle(t("参与人", "Participants"), trailing: "1/1")
            CheinPaperList {
                L11LivePersonRow(name: t("林野", "Lin Ye"), phone: "138 **** 0000", action: {})
            }
        }
    }

    private var waitlist: some View {
        VStack(alignment: .leading, spacing: 0) {
            L11LiveSectionTitle(t("候补", "Waitlist"))
            CheinPaperList {
                L11LiveLineRow(t("本票种已满，按加入顺序保留名额", "Sold out. Spots are held in order"), symbol: "clock",
                               actionTitle: t("加入候补", "Join"), separator: false, action: {})
            }
        }
    }

    private var fees: some View {
        VStack(alignment: .leading, spacing: 0) {
            L11LiveSectionTitle(t("费用", "Price"))
            CheinPaperList {
                L11LiveValueRow(free ? t("体验票", "Trial ticket") : t("标准票", "Standard ticket"),
                                detail: t("截止 12月27日 18:00", "Closes Dec 27, 18:00"),
                                value: free ? t("免费", "Free") : "¥68", separator: false, action: {})
                if !free {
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
                    .padding(.vertical, 12)
                    .padding(.horizontal, 16)
                    .overlay(alignment: .top) { CheinPaperHairline() }
                    L11LiveValueRow(t("优惠码", "Promo code"), value: t("输入", "Enter"), action: {})
                }
                L11LiveValueRow(t("合计", "Total"), value: free ? t("免费", "Free") : "¥68", strong: true)
            }
        }
    }

    private var included: some View {
        VStack(alignment: .leading, spacing: 0) {
            L11LiveSectionTitle(t("包含", "Included"))
            CheinPaperList {
                L11LiveValueRow(t("线索卡", "Clue cards"), value: t("每人 1 套", "1 set each"), separator: false)
                L11LiveValueRow(t("终点热饮", "Hot drink"), value: t("每人 1 杯", "1 each"))
            }
        }
    }

    private var unknownGroup: some View {
        VStack(alignment: .leading, spacing: 0) {
            L11LiveSectionTitle(t("报名结果待确认", "Sign-up not confirmed yet"))
            CheinPaperList {
                L11LiveLineRow(t("请求已发出，结果还没有返回", "The request was sent; no answer yet"), symbol: "clock",
                               separator: false)
                L11LiveActionRow(t("查看我的订单", "View my orders")) {}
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
        L11LiveScroll {
            L11LiveSuccessHeader(kicker: t("外滩夜行 · 老城厢灯影", "Bund Night Walk · Old Town Lanterns"),
                                 title: t("支付成功", "Paid"), line: t("票已放入票夹", "Your ticket is in the wallet"))
            L11LiveTicketCard(kicker: t("标准票 × 1", "Standard ticket × 1"),
                              title: t("外滩夜行 · 老城厢灯影", "Bund Night Walk · Old Town Lanterns"),
                              line: t("12月27日 19:30 · 外滩源", "Dec 27, 19:30 · Rockbund"),
                              fields: [.init(t("参与人", "Guest"), t("林野", "Lin Ye")),
                                       .init(t("入场", "Entry"), t("出示入场码", "Show code"))])
            L11LiveSectionTitle(t("订单", "Order"))
            CheinPaperList {
                L11LiveValueRow(t("订单号", "Order number"), value: "CY2026122719301", separator: false)
                L11LiveValueRow(t("实付", "Paid"), value: "¥68.00")
                L11LiveActionRow(t("查看订单", "View order")) {}
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            L11LiveDock {
                L11LiveDockButton(t("查看票夹", "Open wallet"), systemImage: "ticket") {}
            }
        }
    }

    private func t(_ zh: String, _ en: String) -> String {
        CheinCopy(zh: zh, en: en).text(lang)
    }
}
#endif
