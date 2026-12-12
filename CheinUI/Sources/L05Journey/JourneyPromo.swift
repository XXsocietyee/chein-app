import SwiftUI
import CheinDesign

struct JourneyPromoPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @State private var covers: [L05Cover] = []
    @State private var toast: CheinCopy?

    var body: some View {
        L05Screen(title: CheinCopy(zh: "邀请与收益", en: "Invites & earnings")) {
            if state == "normal" {
                ScrollView { live }
            } else {
                blockedBody
            }
        }
        .overlay {
            L05SheetStack(covers: $covers) { _ in
                L05ShareSheet { toast = $0 }
            }
        }
        .l05Toast($toast)
    }

    @ViewBuilder
    private var blockedBody: some View {
        switch state {
        case "loading":
            L05Skeleton(rows: 5)
        case "signed-out":
            L05Status(symbol: "person", title: CheinCopy(zh: "登录后查看", en: "Log in to view"), actionTitle: CheinCopy(zh: "登录", en: "Log in"), boxed: true) {
                l05.open(CheinLink.to("login"))
            }
        case "error":
            L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "收益暂未加载", en: "Earnings not loaded yet"), actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), boxed: true, busy: true) {
                state = "normal"
            }
        case "missing-param":
            L05Status(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back"), boxed: true) {
                l05.back()
            }
        case "empty":
            L05Status(symbol: "tray", title: CheinCopy(zh: "暂无可核实记录", en: "No verifiable records"), boxed: true)
        default:
            EmptyView()
        }
    }

    private var live: some View {
        VStack(alignment: .leading, spacing: 0) {
            L05Group {
                L05Cell(
                    title: CheinCopy(zh: "已到账", en: "Received"),
                    subtitle: CheinCopy(zh: "3 笔", en: "3 payouts"),
                    value: CheinCopy(zh: "¥ 36.00", en: "¥ 36.00"),
                    strong: true,
                    chevron: true
                ) { l05.open(CheinLink.to("withdraw-history")) }
                L05Cell(
                    title: CheinCopy(zh: "待结算", en: "Awaiting settlement"),
                    subtitle: CheinCopy(zh: "1 笔", en: "1 payout"),
                    value: CheinCopy(zh: "¥ 12.00", en: "¥ 12.00"),
                    strong: true
                )
                L05Cell(title: CheinCopy(zh: "待核算", en: "Awaiting calculation"), value: CheinCopy(zh: "¥ 8.00", en: "¥ 8.00"))
            }
            L05GroupLabel(title: CheinCopy(zh: "成交", en: "Deal"))
            L05Group {
                L05Cell(title: CheinCopy(zh: "外滩夜行 · 圣诞颂歌", en: "Bund Night Walk · Christmas Carol"), subtitle: CheinCopy(zh: "来源 5 · 已付 3 · 退款 1", en: "Sources 5 · Paid 3 · Refunded 1"))
                L05Cell(title: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter"), subtitle: CheinCopy(zh: "来源 2 · 已付 1", en: "Sources 2 · Paid 1"))
            }
            L05GroupLabel(title: CheinCopy(zh: "我的邀请链接", en: "My invite link"))
            L05Group {
                L05Cell(
                    title: CheinCopy(zh: "外滩夜行 · 圣诞颂歌", en: "Bund Night Walk · Christmas Carol"),
                    subtitle: CheinCopy(zh: "12月20日 过期", en: "Expires Dec 20"),
                    value: CheinCopy(zh: "有效", en: "Valid"),
                    strong: true,
                    chevron: true
                ) { covers.append(L05Cover(kind: "share", full: false, title: CheinCopy(zh: "分享", en: "Share"))) }
                L05Cell(
                    title: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter"),
                    subtitle: CheinCopy(zh: "12月1日 过期", en: "Expires Dec 1"),
                    value: CheinCopy(zh: "已过期", en: "Expired")
                )
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }
}
