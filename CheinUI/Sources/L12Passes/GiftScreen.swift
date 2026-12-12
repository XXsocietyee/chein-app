import CheinDesign
import SwiftUI

struct MarketGiftScreen: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L12Session
    let state: String
    let showsBack: Bool
    let mode: String?
    @State private var live: String
    @State private var code = ""
    @State private var busy = false

    init(state: String, showsBack: Bool, mode: String?) {
        self.state = state
        self.showsBack = showsBack
        self.mode = mode
        _live = State(initialValue: state)
    }

    private var codeMode: Bool {
        state == "code" || mode == "code" || live == "code"
    }

    private var ready: Bool {
        !code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        L12Nav(title: codeMode ? L12Copy.redeemCode.text(lang) : L12Copy.claimGift.text(lang), showsBack: showsBack) {
            if live == "missing-param" {
                L12Status(symbol: "exclamationmark.triangle", title: L12Copy.linkDead.text(lang), actionTitle: L12Copy.back.text(lang)) {
                    session.back()
                }
            } else {
                VStack(spacing: CheinSpace.sectionTop) {
                    VStack(spacing: CheinSpace.side) {
                        Image(systemName: live == "claimed" ? "checkmark" : "gift")
                            .font(.chein(.largeTitle))
                            .foregroundStyle(live == "failed" ? CheinColor.textTertiary : CheinColor.textPrimary)
                            .frame(width: L12Metric.thumb, height: L12Metric.thumb)
                            .background(CheinColor.surface, in: Circle())
                        Text(headline)
                            .font(.chein(.title2, weight: .bold))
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
                    .padding(.horizontal, CheinSpace.side)
                    actions
                    Spacer(minLength: L12Metric.none)
                }
                .padding(.top, CheinSpace.sectionTop)
            }
        }
    }

    private var headline: String {
        if codeMode {
            if live == "claimed" { return L12Copy.redeemedOk.text(lang) }
            if live == "failed" { return L12Copy.codeBad.text(lang) }
            return L12Copy.enterCode.text(lang)
        }
        if live == "claimed" { return L12Copy.claimed.text(lang) }
        if live == "failed" { return L12Copy.giftExpired.text(lang) }
        return L12Copy.friendSent.text(lang)
    }

    @ViewBuilder
    private var actions: some View {
        VStack(spacing: CheinSpace.side) {
            if live == "failed" {
                CheinButton(codeMode ? L12Copy.reenter.text(lang) : L12Copy.back.text(lang), kind: .secondary) {
                    if codeMode {
                        code = ""
                        live = "code"
                    } else {
                        session.back()
                    }
                }
            } else if live == "claimed" {
                CheinButton(codeMode ? L12Copy.play.text(lang) : L12Copy.view.text(lang)) {
                    if codeMode {
                        session.open("market-library")
                    } else {
                        session.open("market-pass-order", params: ["no": "gift"])
                    }
                }
            } else if codeMode && live != "claimed" {
                TextField(L12Copy.enterCode.text(lang), text: $code)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .frame(minHeight: CheinSpace.fieldHeight)
                    .padding(.horizontal, CheinSpace.side)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    .onChange(of: code) { _, newValue in
                        if newValue.count > 64 {
                            code = String(newValue.prefix(64))
                        }
                    }
                if busy {
                    L12BusyButton()
                } else {
                    L12GateButton(title: L12Copy.redeem.text(lang), isComplete: ready, missing: L12Copy.needCode.text(lang)) {
                        claimCode()
                    }
                }
            } else {
                if live == "unknown" {
                    Text(L12Copy.stillChecking.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(L12Copy.fromAyou.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if busy {
                    L12BusyButton()
                } else {
                    CheinButton(L12Copy.claim.text(lang)) { claimGift() }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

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
}
