import SwiftUI
import CheinDesign

/// Sweep 04:50 (mp-activity P1) / owner correction 11-28 04:45: a "Pay with" row under 费用明细.
/// CN: WeChat Pay (default) / Alipay. US: Apple Pay (default when the device can pay) / Card (Stripe).
/// Fix 11-28 P1-3: `market` is the order's pay market from the quote currency (`StripePayEligibility.payMarket`), not the
/// storefront; `paymentChannels` narrows the US options to what the backend offers for this order.
/// Official names as plain system rows (no logos). Free tickets show no row.
struct RegistrationPayMethodSection: View {
    @Environment(\.locale) private var locale
    @Binding var selection: RegistrationPayMethod?
    let price: Decimal?
    let market: RegionalMarket?
    var paymentChannels: [String]? = nil
    let applePayAvailable: Bool
    let enabled: Bool
    /// Sweep 13:15 P1 / P32 "fits on one screen": the registration sheet draws this row in its bottom bar, right above
    /// the consent switch, so the method stays in view next to the method-labelled button (no `Section` there).
    var inCheckoutBar: Bool = false
    /// WeChat is installed and new enough (`RegistrationAppPayBridge.canOpen`). When false the WeChat Pay option says
    /// 未安装微信 and the pay step does not start it (it ends as not started, never as an unknown payment).
    var weChatOpens: Bool = true
    /// fix-1128-alipay: the quote lists `APP_ALIPAY` and the app can open Alipay.
    var alipayOffered: Bool = RegistrationPayMethod.alipayReady

    private var options: [RegistrationPayMethod] {
        RegistrationPayMethod.options(market: market, applePayAvailable: applePayAvailable, alipayReady: alipayOffered,
                                      paymentChannels: paymentChannels)
    }

    private var current: RegistrationPayMethod {
        let picked: RegistrationPayMethod
        if let selection, options.contains(selection) { picked = selection } else { picked = options[0] }
        // ui-3: a WeChat that cannot open stays listed but off; another offered method is shown as chosen.
        guard picked == .wechatPay, !weChatOpens, let other = options.first(where: { $0 != .wechatPay }) else { return picked }
        return other
    }

    private var binding: Binding<RegistrationPayMethod> {
        Binding(get: { current }, set: { next in
            if next == .wechatPay && !weChatOpens { return }
            selection = next
        })
    }

    private func name(_ channel: RegistrationPayMethod) -> String {
        let copy = CoreLoopCopy(locale: locale)
        let base = copy.t(channel.names.zh, channel.names.en)
        guard channel == .wechatPay, !weChatOpens else { return base }
        return base + " · " + copy.t("未安装微信", "WeChat not installed")
    }

    var body: some View {
        if (price ?? .zero) > .zero {
            if inCheckoutBar { barRow } else { listSection }
        }
    }

    /// The dock line of the approved checkout: 支付方式 left in the secondary grey, the method menu right in ink.
    private var barRow: some View {
        HStack(spacing: 8) {
            Text("registration.payWith.label")
                .font(.chein(.caption))
                .foregroundStyle(CheinPaper.ink2)
            Spacer(minLength: 8)
            Picker(selection: binding) {
                ForEach(options, id: \.self) { channel in
                    Text(verbatim: name(channel)).tag(channel)
                        .disabled(channel == .wechatPay && !weChatOpens)
                }
            } label: {
                Text("registration.payWith.label")
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .tint(CheinPaper.ink)
            .disabled(!enabled)
        }
        .frame(minHeight: CheinHit.minimum)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("registration.form.payChannel")
    }

    @ViewBuilder private var listSection: some View {
        Section {
            // pq-social: label + menu as one row in a grouped Form and in the registration sheet's Liquid card alike.
            LabeledContent {
                Picker(selection: binding) {
                    ForEach(options, id: \.self) { channel in
                        Text(verbatim: name(channel)).tag(channel)
                        .disabled(channel == .wechatPay && !weChatOpens)
                    }
                } label: {
                    Text("registration.payWith.label")
                }
                .pickerStyle(.menu)
                .labelsHidden()
            } label: {
                Text("registration.payWith.label")
            }
            .disabled(!enabled)
            .accessibilityIdentifier("registration.form.payChannel")
            #if DEBUG
            if RegistrationPayMethod.showsAlipayComingSoon(market: market, alipayReady: alipayOffered) {
                LabeledContent {
                    Text("registration.payWith.comingSoon")
                } label: {
                    Text(verbatim: name(.alipay))
                }
                .foregroundStyle(CYColor.textSecondary)
                .accessibilityIdentifier("registration.form.payChannel.alipaySoon")
            }
            #endif
        }
    }
}
