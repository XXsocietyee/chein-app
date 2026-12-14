import CheinDesign
import SwiftUI

struct MarketGiftScreen: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var session: L12Session
    let state: String
    let showsBack: Bool
    let mode: String?
    @State private var live: String
    @State private var code = ""
    @State private var busy = false
    @State private var glow = false
    @State private var popped = false

    init(state: String, showsBack: Bool, mode: String?) {
        self.state = state
        self.showsBack = showsBack
        self.mode = mode
        #if DEBUG
        _live = State(initialValue: state)
        #else
        _live = State(initialValue: state == "claimed" ? "normal" : state)
        #endif
        _popped = State(initialValue: false)
    }

    private var codeMode: Bool {
        state == "code" || mode == "code" || live == "code"
    }

    private var ready: Bool {
        !code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var failed: Bool { live == "failed" }
    private var claimed: Bool { live == "claimed" }

    var body: some View {
        L12Nav(title: "", showsBack: showsBack) {
            Group {
                if live == "missing-param" {
                    VStack(alignment: .leading, spacing: CheinSpace.titleToContent) {
                        L12LargeTitle(text: pageTitle)
                            .padding(.horizontal, CheinSpace.side)
                        L12Status(symbol: "exclamationmark.triangle", title: L12Copy.linkDead.text(lang), actionTitle: L12Copy.back.text(lang)) {
                            session.back()
                        }
                        Spacer(minLength: L12Metric.none)
                    }
                    .padding(.top, L12Metric.tight)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: CheinSpace.sectionTop + CheinSpace.side) {
                            // proto: every non-hero page starts with the big top-left title (.lt)
                            L12LargeTitle(text: pageTitle)
                            VStack(spacing: CheinSpace.side) {
                                mark
                                Text(headline)
                                    .font(.chein(.title3, weight: .bold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                                if !codeMode && live == "normal" {
                                    Text(L12Copy.validityStarts.text(lang))
                                        .font(.chein(.footnote))
                                        .foregroundStyle(CheinColor.textSecondary)
                                        .multilineTextAlignment(.center)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            actions
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, L12Metric.tight)
                        .padding(.bottom, CheinSpace.sectionTop)
                        .animation(reduceMotion ? nil : CheinMotion.push, value: live)
                    }
                }
            }
        }
        .onAppear {
            guard claimed else { return }
            withAnimation(reduceMotion ? nil : CheinMotion.pop) { popped = true }
        }
        .onChange(of: live) { _, newValue in
            guard newValue == "claimed" else { return }
            // taPop: start from .3 / transparent on the next frame so the spring actually plays
            popped = false
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 16_000_000)
                withAnimation(reduceMotion ? nil : CheinMotion.pop) {
                    popped = true
                }
            }
        }
        .l12EdgeBack(enabled: showsBack) { session.back() }
    }

    private var pageTitle: String {
        return (codeMode ? L12Copy.redeemCode : L12Copy.claimGift).text(lang)
    }

    private var headline: String {
        if codeMode {
            if claimed { return L12Copy.redeemedOk.text(lang) }
            if failed { return L12Copy.codeBad.text(lang) }
            return L12Copy.enterCode.text(lang)
        }
        if claimed { return L12Copy.claimed.text(lang) }
        if failed { return L12Copy.giftExpired.text(lang) }
        return L12Copy.friendSent.text(lang)
    }

    private var mark: some View {
        ZStack {
            if !failed && !claimed {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [CheinColor.warning.opacity(0.25), CheinColor.warning.opacity(0)],
                            center: .center,
                            startRadius: L12Metric.none,
                            endRadius: (L12PassMetric.gift + L12PassMetric.gap * 2) * 0.5
                        )
                    )
                    .frame(width: L12PassMetric.gift + L12PassMetric.gap * 2, height: L12PassMetric.gift + L12PassMetric.gap * 2)
                    .scaleEffect(glow ? 1.18 : 1)
                    .opacity(glow ? 0.4 : 1)
                    .onAppear {
                        guard !reduceMotion else { return }
                        // taGlow 2.2s ease-in-out infinite: 1.1 s out to scale 1.18 / opacity .4, 1.1 s back
                        withAnimation(CheinMotion.glass.speed(0.22).repeatForever(autoreverses: true)) {
                            glow = true
                        }
                    }
            }
            // .bd: 128 pt badge, 56 pt glyph; resting = gold radial wash, .off = dim fill, .done = green taPop
            Image(systemName: claimed ? "checkmark" : "gift")
                .font(.chein(.largeTitle, weight: claimed ? .bold : .regular))
                .imageScale(.large)
                .foregroundStyle(markInk)
                .frame(width: L12PassMetric.gift, height: L12PassMetric.gift)
                .background {
                    if claimed || failed {
                        Circle().fill(markFill)
                    } else {
                        Circle().fill(
                            RadialGradient(
                                colors: [CheinColor.warning.opacity(0.35), CheinColor.warning.opacity(0)],
                                center: .center,
                                startRadius: L12Metric.none,
                                endRadius: L12PassMetric.gift * 0.5
                            )
                        )
                    }
                }
                .scaleEffect(claimed && !popped ? 0.3 : 1)
                .opacity(claimed && !popped ? 0 : 1)
        }
        .frame(height: L12PassMetric.gift + L12PassMetric.gap * 2)
        .accessibilityHidden(true)
    }

    private var markInk: Color {
        if claimed { return CheinColor.primaryText }
        if failed { return CheinColor.textTertiary }
        return CheinColor.warning
    }

    private var markFill: Color {
        if claimed { return CheinColor.success }
        if failed { return CheinColor.secondaryFill }
        return CheinColor.warning.opacity(0.35)
    }

    @ViewBuilder
    private var actions: some View {
        VStack(spacing: CheinSpace.side) {
            if failed {
                CheinButton(codeMode ? L12Copy.reenter.text(lang) : L12Copy.back.text(lang), kind: .secondary) {
                    if codeMode {
                        code = ""
                        live = "code"
                    } else {
                        session.back()
                    }
                }
            } else if claimed {
                CheinButton(codeMode ? L12Copy.play.text(lang) : L12Copy.view.text(lang)) {
                    if codeMode {
                        session.open(CheinLink.to("market-library"))
                    } else {
                        session.open(CheinLink.to("market-pass-order"), params: ["no": "gift"])
                    }
                }
            } else if codeMode {
                TextField(L12Copy.enterCode.text(lang), text: $code)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .tracking(2)
                    .frame(minHeight: CheinSpace.fieldHeight)
                    .padding(.horizontal, CheinSpace.side)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                    .autocorrectionDisabled()
                    .accessibilityLabel(L12Copy.redeemCode.text(lang))
                    .onChange(of: code) { _, newValue in
                        if newValue.count > 64 {
                            code = String(newValue.prefix(64))
                        }
                    }
                    .onSubmit { if ready { claimCode() } }
                if busy {
                    L12BusyButton()
                } else {
                    L12GiftRedeemButton(title: L12Copy.redeem.text(lang), ready: ready) {
                        if ready {
                            claimCode()
                        } else {
                            session.report(L12Copy.needCode, lang: lang, haptic: .warning)
                        }
                    }
                }
            } else {
                Text((live == "unknown" ? L12Copy.stillChecking : L12Copy.fromAyou).text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if busy {
                    L12BusyButton()
                } else {
                    CheinButton(L12Copy.claim.text(lang)) { claimGift() }
                }
            }
        }
    }

    #if DEBUG
    private func claimCode() {
        let value = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        busy = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            busy = false
            if value.hasPrefix("CY") {
                live = "claimed"
                session.report(L12Copy.redeemedOk, lang: lang, haptic: .success)
            } else {
                live = "failed"
                session.report(L12Copy.codeInvalid, lang: lang, haptic: .error)
            }
        }
    }

    private func claimGift() {
        busy = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            busy = false
            live = "claimed"
            session.report(L12Copy.claimedOk, lang: lang, haptic: .success)
        }
    }
    #else
    private func claimCode() {
        session.report(CheinCopy(zh: "兑换服务尚未接入", en: "Code redemption is not available yet."), lang: lang, haptic: .error)
    }

    private func claimGift() {
        session.report(CheinCopy(zh: "礼品领取服务尚未接入", en: "Gift claiming is not available yet."), lang: lang, haptic: .error)
    }
    #endif
}

/// 兑换: stays dim (opacity .45) until a code is typed; a tap while dim toasts 请输入兑换码 instead of doing nothing.
fileprivate struct L12GiftRedeemButton: View {
    @Environment(\.cheinLang) private var lang
    let title: String
    let ready: Bool
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            if ready { taps += 1 }
            action()
        } label: {
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.primaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.primaryFill, in: Capsule())
                .opacity(ready ? 1 : 0.45)
        }
        .buttonStyle(L12PressStyle())
        .animation(CheinMotion.glass, value: ready)
        .cheinHaptic(.medium, trigger: taps)
        .accessibilityHint(ready ? "" : L12Copy.needCode.text(lang))
    }
}
