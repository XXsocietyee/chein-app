import CheinRoute
import CheinDesign
import SwiftUI

struct MarketingScreen: View {
    @EnvironmentObject private var hub: AccountHub
    @StateObject private var deck = LaneDeck()
    let state: String
    @State private var phase: String
    @State private var retrying = false
    /// Live merchant consents; nil keeps the prototype merchants.
    @State private var liveRows: [L15SettingsMerchant]?
    @State private var writing: String?

    init(state: String) {
        self.state = state
        // Live: loading from the first frame, not the empty list of 正常.
        _phase = State(initialValue: L15SettingsSource.data == nil ? state : "loading")
    }

    private var merchants: [(id: String, name: CheinCopy, mark: String)] {
        if let liveRows {
            return liveRows.map { row in
                let mark = row.name.trimmingCharacters(in: .whitespacesAndNewlines).first.map { String($0) } ?? "·"
                return (id: row.id, name: C(row.name, row.name), mark: mark)
            }
        }
        if L15SettingsSource.data != nil { return [] }
        return [
            ("m0", C("外滩老码头咖啡", "Bund Old Dock Coffee"), "咖"),
            ("m1", C("寻味弄堂小馆", "Taste Seeker Alley Diner"), "寻"),
            ("m2", C("苏州河胶片冲印", "Suzhou Creek film lab"), "胶")
        ]
    }

    var body: some View {
        AccountScreen(ground: .settings) {
            AccountNav()
                .padding(.vertical, -(CheinSpace.rowHeight - CheinHit.minimum) / 2)
            ScrollView {
                VStack(spacing: 0) {
                    // 营销消息, no subtitle; the large title of the pages around it (pictures 27).
                    AccountLargeTitle(title: C("营销消息", "Marketing messages"))
                    content
                }
            }
        }
        .task {
            await loadLive()
        }
        .task(id: retrying) {
            guard retrying else { return }
            if L15SettingsSource.data != nil {
                await loadLive()
                retrying = false
                return
            }
            try? await Task.sleep(for: .seconds(AccountMetrics.busy))
            guard retrying else { return }
            retrying = false
            withAnimation(CheinMotion.pop) { phase = "normal" }
            hub.pulse(.success)
        }
        .modifier(LaneChrome())
        .environmentObject(deck)
        .animation(CheinMotion.push, value: phase)
    }

    @ViewBuilder private var content: some View {
        if phase == "signed-out" {
            AccountStatus(
                systemImage: "person",
                title: C("登录后查看", "Sign in to view"),
                detail: C("登录城瘾，同步你的票夹、俱乐部和城市印记", "Sign in to Chein to sync your ticket wallet, clubs, and city stamps"),
                actionTitle: C("登录", "Sign in")
            ) { hub.go(CheinLink.to("login")) }
        } else if phase == "loading" {
            // proto settings.js marketing@loading: a muted small line 30 pt above ui.skeleton('list').
            Text(hub.text(C("正在加载…", "Loading…")))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.top, AccountMetrics.hair)
                .padding(.bottom, CheinSpace.sectionTop)
            AccountSkeleton(kind: .list)
        } else if phase == "error" {
            AccountStatus(
                systemImage: "exclamationmark.triangle",
                title: C("营销同意状态加载失败", "Couldn’t load marketing consent status"),
                detail: C("网络异常，请稍后重试", "Network error. Please try again later."),
                actionTitle: retrying ? nil : C("重试", "Retry")
            ) {
                if !retrying { retrying = true }
            }
            if retrying {
                AccountSpinner()
                    .frame(maxWidth: .infinity)
            }
        } else if phase == "empty" {
            AccountStatus(
                systemImage: "storefront",
                title: C("还没有商家消息", "No merchant messages yet")
            )
        } else if phase == "normal" || phase == "failed" {
            if phase == "failed" {
                // Live: the reason is not known to be the network, so it is not named.
                AccountBanner(tone: .failure, text: L15SettingsSource.data == nil
                    ? C("营销同意状态未更新：网络超时，开关已还原", "Marketing consent status wasn’t updated: network timed out, toggle restored")
                    : C("营销同意状态未更新，开关已还原", "Marketing consent status wasn’t updated. The switch was restored"))
            }
            ForEach(Array(merchants.enumerated()), id: \.element.id) { index, merchant in
                HStack(spacing: AccountMetrics.hair) {
                    // proto: 24 pt mark tile, 8 pt corners, var(--raised) fill, 8 pt before the name.
                    Text(merchant.mark)
                        .font(.chein(.footnote, weight: .bold))
                        // A mark like a seal: it stays inside its 24 pt tile; the name beside it is what VoiceOver reads.
                        .dynamicTypeSize(...DynamicTypeSize.xLarge)
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                        .background(CheinPaper.raised, in: CheinRadius.continuous(CheinRadius.xs))
                        .accessibilityHidden(true)
                    Text(hub.text(merchant.name))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                // `.group-title`: 32 pt from the edge, 30 above (24 of them are the title's), 12 below.
                .padding(.horizontal, CheinSpace.side * 2)
                .padding(.top, index == 0 ? (phase == "failed" ? CheinSpace.sectionTop : 6) : CheinSpace.sectionTop)
                .padding(.bottom, 12)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                AccountGroup(rise: index) {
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
            AccountFoot(text: readOnly
                ? C("暂不支持修改", "Changes aren't available yet")
                : C("关闭后，商家不能再给你发券或推送活动；已领取的券不受影响", "When off, merchants can't send you coupons or push events; coupons already claimed are unaffected"))
                .padding(.bottom, CheinSpace.sectionTop + CheinRadius.s - 2)
        }
    }

    /// Live, while the server can't confirm a change: the page shows what it holds and offers no switch.
    private var readOnly: Bool { L15SettingsSource.data?.settingsMarketingWritable == false }

    @ViewBuilder private func toggle(_ title: CheinCopy, key: String, name: CheinCopy, coupon: Bool) -> some View {
        if readOnly {
            let on = liveValue(Self.merchantID(key, coupon: coupon), coupon: coupon)
            AccountRow(title: title, value: on ? C("已开启", "On") : C("已关闭", "Off"), showsChevron: false)
        } else {
            switchRow(title, key: key, name: name, coupon: coupon)
        }
    }

    private static func merchantID(_ key: String, coupon: Bool) -> String {
        String(key.dropLast(coupon ? "-coupon".count : "-event".count))
    }

    private func switchRow(_ title: CheinCopy, key: String, name: CheinCopy, coupon: Bool) -> some View {
        let binding: Binding<Bool>
        var save: (@MainActor (Bool) async -> Bool)?
        if liveRows != nil {
            let merchantID = Self.merchantID(key, coupon: coupon)
            // The switch follows the server's rows; the receipt waits for the write (`AccountToggleRow.save`).
            binding = Binding(
                get: { liveValue(merchantID, coupon: coupon) },
                set: { _ in }
            )
            save = { on in await write(merchantID, coupon: coupon, on: on) }
        } else {
            binding = Binding(
                get: { hub.marketing[key] ?? false },
                set: { hub.marketing[key] = $0 }
            )
        }
        let onText = merchantReceipt(name, coupon: coupon, on: true)
        let offText = merchantReceipt(name, coupon: coupon, on: false)
        return AccountToggleRow(title: title, isOn: binding, onText: onText, offText: offText, save: save)
    }
}

/// Toast after a merchant switch flips. zh is the prototype's 已接收 / 不再接收 line; en is written as English.
private func merchantReceipt(_ name: CheinCopy, coupon: Bool, on: Bool) -> CheinCopy {
    let zhKind = coupon ? "优惠券" : "活动消息"
    let enKind = coupon ? "coupons" : "event messages"
    return on
        ? C("已接收 \(name.zh) 的\(zhKind)", "You'll get \(enKind) from \(name.en)")
        : C("不再接收 \(name.zh) 的\(zhKind)", "You'll no longer get \(enKind) from \(name.en)")
}

extension MarketingScreen {
    fileprivate func loadLive() async {
        guard let data = L15SettingsSource.data else { return }
        guard data.isSignedIn else {
            withAnimation(CheinMotion.pop) { phase = "signed-out" }
            return
        }
        if liveRows == nil { phase = "loading" }
        let result: CheinLoad<[L15SettingsMerchant]> = await data.settingsMarketing()
        withAnimation(CheinMotion.pop) {
            switch result {
            case .loading:
                phase = "loading"
            case .loaded(let rows):
                liveRows = rows
                phase = rows.isEmpty ? "empty" : "normal"
            case .empty:
                liveRows = []
                phase = "empty"
            case .failed:
                phase = "error"
            }
        }
    }

    fileprivate func liveValue(_ merchantID: String, coupon: Bool) -> Bool {
        guard let row = liveRows?.first(where: { $0.id == merchantID }) else { return false }
        return coupon ? row.couponOn : row.eventOn
    }

    /// The switch moves only once the server confirms; a failure restores it and shows the 未更新 banner.
    /// True when the server saved the change (the row then shows its receipt).
    @MainActor fileprivate func write(_ merchantID: String, coupon: Bool, on: Bool) async -> Bool {
        guard let data = L15SettingsSource.data, data.settingsMarketingWritable, writing == nil else { return false }
        guard let row = liveRows?.first(where: { $0.id == merchantID }), row.editable else {
            hub.say(C("上一次修改还在确认中，请稍后再试", "Your last change is still being confirmed. Try again shortly"), haptic: .warning)
            return false
        }
        writing = merchantID
        hub.pulse(.selection)
        let result: L15SettingsMarketingWrite = await data.settingsSetMarketing(merchantID: merchantID, coupon: coupon, on: on)
        switch result {
        case .saved(let rows):
            writing = nil
            withAnimation(CheinMotion.pop) {
                liveRows = rows
                phase = rows.isEmpty ? "empty" : "normal"
            }
            return true
        case .failed:
            // The answer may only have been lost, and after a failure every switch needs a fresh list: read it once.
            if case .loaded(let rows) = await data.settingsMarketing() { liveRows = rows }
            writing = nil
            if liveValue(merchantID, coupon: coupon) == on {
                withAnimation(CheinMotion.pop) { phase = "normal" }
                return true
            }
            withAnimation(CheinMotion.pop) { phase = "failed" }
            hub.pulse(.warning)
            return false
        }
    }
}
