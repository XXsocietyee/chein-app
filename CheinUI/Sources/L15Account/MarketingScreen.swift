import CheinDesign
import SwiftUI

struct MarketingScreen: View {
    @EnvironmentObject private var hub: AccountHub
    let state: String
    @State private var phase: String
    @State private var retrying = false

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    private var merchants: [(id: String, name: CheinCopy, mark: String)] {
        [
            ("m0", C("外滩老码头咖啡", "Bund Old Dock Coffee"), "咖"),
            ("m1", C("寻味弄堂小馆", "Taste Seeker Alley Diner"), "寻"),
            ("m2", C("苏州河胶片冲印", "Suzhou Creek film lab"), "胶")
        ]
    }

    var body: some View {
        AccountScreen(ground: .settings) {
            AccountNav()
            ScrollView {
                AccountLargeTitle(
                    title: C("营销消息与优惠券", "Marketing messages and coupons"),
                    subtitle: C("按商家选择是否接收活动消息与优惠券", "Choose per merchant whether to receive event messages and coupons")
                )
                content
            }
        }
        .task(id: retrying) {
            guard retrying else { return }
            try? await Task.sleep(for: .seconds(AccountMetrics.settle))
            guard retrying else { return }
            retrying = false
            phase = "normal"
        }
    }

    @ViewBuilder private var content: some View {
        if phase == "signed-out" {
            AccountStatus(
                systemImage: "person",
                title: C("登录后查看", "Sign in to view"),
                detail: C("登录城瘾，同步你的票夹、俱乐部和城市印记", "Sign in to Chein to sync your Tickets, clubs, and city stamps"),
                actionTitle: C("登录", "Sign in")
            ) { hub.go(CheinLink.to("login")) }
        } else if phase == "loading" {
            Text(hub.text(C("正在加载…", "Loading…")))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(maxWidth: .infinity)
            AccountSkeleton()
        } else if phase == "error" {
            AccountStatus(
                systemImage: "exclamationmark.triangle",
                title: C("营销同意状态加载失败", "Couldn’t load marketing consent status"),
                detail: C("网络开小差了，请稍后重试", "Connection hiccup. Try again in a moment."),
                actionTitle: retrying ? nil : C("重试", "Retry")
            ) {
                if !retrying { retrying = true }
            }
            if retrying {
                ProgressView()
                    .tint(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity)
            }
        } else if phase == "empty" {
            AccountStatus(
                systemImage: "storefront",
                title: C("还没有商家消息", "No merchant messages yet"),
                detail: C("去过的商家可以在这里管理消息偏好", "Merchants you've visited can manage message preferences here")
            )
        } else if phase == "normal" || phase == "failed" {
            if phase == "failed" {
                AccountBanner(tone: .failure, text: C("营销同意状态未更新：网络超时，开关已还原", "Marketing consent status wasn’t updated: network timed out, toggle restored"))
            }
            ForEach(merchants, id: \.id) { merchant in
                HStack(spacing: AccountMetrics.tight) {
                    Text(merchant.mark)
                        .font(.chein(.footnote, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.xs))
                    Text(hub.text(merchant.name))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.sectionTop)
                AccountGroup {
                    toggle(
                        C("站内活动消息", "In-app event messages"),
                        key: "\(merchant.id)-event",
                        name: merchant.name,
                        coupon: false
                    )
                    toggle(
                        C("商家优惠券", "Merchant coupons"),
                        key: "\(merchant.id)-coupon",
                        name: merchant.name,
                        coupon: true
                    )
                }
            }
            AccountFoot(text: C("关闭后，商家不能再给你发券或推送活动；已领取的券不受影响", "When off, merchants can't send you coupons or push events; coupons already claimed are unaffected"))
                .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    private func toggle(_ title: CheinCopy, key: String, name: CheinCopy, coupon: Bool) -> some View {
        let binding = Binding(
            get: { hub.marketing[key] ?? false },
            set: { hub.marketing[key] = $0 }
        )
        let onText = coupon
            ? C("已接收 \(name.zh) 的优惠券", "Received \(name.en) ’s coupons")
            : C("已接收 \(name.zh) 的活动消息", "Received \(name.en) ’s event messages")
        let offText = coupon
            ? C("不再接收 \(name.zh) 的优惠券", "Stop receiving \(name.en) ’s coupons")
            : C("不再接收 \(name.zh) 的活动消息", "Stop receiving \(name.en) ’s event messages")
        return AccountToggleRow(title: title, isOn: binding, onText: onText, offText: offText)
    }
}
