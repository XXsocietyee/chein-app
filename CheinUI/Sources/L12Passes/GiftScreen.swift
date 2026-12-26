import CheinDesign
import CheinRoute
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
    @State private var popped = false
    let token: String?
    /// Live: the server's sentence for this result; nil keeps the lane copy.
    @State private var liveHeadline: CheinCopy?
    /// Live, after a claim: the registration the gift became, or the one theme the code unlocked (digits only).
    @State private var claimedRegistration: String?
    @State private var claimedTopic: String?

    init(state: String, showsBack: Bool, mode: String?, token: String? = nil) {
        self.state = state
        self.showsBack = showsBack
        self.mode = mode
        self.token = token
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
            ScrollView {
                VStack(alignment: .leading, spacing: L12Metric.none) {
                    L12PaperTitle(text: pageTitle)
                    if live == "missing-param" {
                        L12Unavailable(
                            symbol: "link",
                            title: L12Copy.linkDead.text(lang),
                            actionTitle: L12Copy.viewPasses.text(lang)
                        ) { session.open(CheinLink.to("market")) }
                    } else if failed {
                        L12Unavailable(
                            symbol: codeMode ? "exclamationmark.triangle" : "clock",
                            title: headline,
                            detail: codeMode ? nil : L12Copy.askResend.text(lang),
                            actionTitle: (codeMode ? L12Copy.reenter : L12Copy.viewPasses).text(lang)
                        ) {
                            if codeMode {
                                code = ""
                                liveHeadline = nil
                                live = "code"
                            } else {
                                session.open(CheinLink.to("market"))
                            }
                        }
                    } else if codeMode {
                        codeBody
                    } else {
                        giftBody
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
                .animation(reduceMotion ? nil : CheinMotion.push, value: live)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: L12Metric.none) {
                // QA-150: inside a stack an absent dock takes no height.
                VStack(spacing: 0) { dock }
            }
        }
        .onAppear {
            guard claimed else { return }
            withAnimation(reduceMotion ? nil : CheinMotion.pop) { popped = true }
        }
        .onChange(of: live) { _, newValue in
            guard newValue == "claimed" else { return }
            // stamp-in: start from .3 / transparent on the next frame so the spring actually plays
            popped = false
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 16_000_000)
                withAnimation(reduceMotion ? nil : CheinMotion.pop) {
                    popped = true
                }
            }
        }
        .task { await loadLive() }
    }

    /// `.r2ta-moment` (code): the code glyph or the 兑 seal, then the serif line.
    private var codeBody: some View {
        VStack(spacing: 18) {
            if claimed {
                CheinPaperSeal("兑", size: 88, angle: -8)
                    .scaleEffect(popped ? 1 : 0.3)
                    .opacity(popped ? 1 : 0)
            } else {
                Image(systemName: "qrcode")
                    .font(.chein(.largeTitle))
                    .foregroundStyle(CheinPaper.ink)
                    .frame(width: 88, height: 88)
                    .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .accessibilityHidden(true)
            }
            Text(headline)
                .font(.cheinSerif(30, relativeTo: .title))
                .foregroundStyle(CheinPaper.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if claimed {
                Text(L12Copy.passInAccount.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
            } else {
                CheinCapsuleField(
                    L12Copy.redeemCode.text(lang),
                    text: $code,
                    keyboard: .capitals,
                    submitLabel: .go,
                    onSubmit: { if ready { claimCode() } }
                )
                .onChange(of: code) { _, newValue in
                    if newValue.count > 64 { code = String(newValue.prefix(64)) }
                }
                .padding(.top, 6)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, L12Paper.side)
        .padding(.top, 24)
    }

    /// `.r2ta-moment` (gift): the stamp with the 礼 / 领 seal, 来自 kicker, serif line, then the gift facts.
    private var giftBody: some View {
        VStack(alignment: .leading, spacing: L12Metric.none) {
            VStack(spacing: 14) {
                CheinPaperStamp(border: 7, hole: 3.2, pitch: 9) {
                    Color.clear
                        .aspectRatio(4 / 3, contentMode: .fit)
                        .overlay { L12Cover(path: L12Data.cover("m2")) }
                        .clipped()
                }
                .frame(width: 210)
                .overlay(alignment: .bottomTrailing) {
                    CheinPaperSeal(claimed ? "领" : "礼", size: 60, angle: -8)
                        .scaleEffect(claimed && !popped ? 0.3 : 1)
                        .opacity(claimed && !popped ? 0 : 1)
                        .offset(x: 16, y: 14)
                }
                .padding(.top, 12)
                .padding(.bottom, 20)
                if L12Live.data == nil {
                    Text(L12Copy.fromAyouShort.text(lang))
                        .font(.chein(.footnote, weight: .medium))
                        .foregroundStyle(CheinPaper.ink2)
                }
                Text(headline)
                    .font(.cheinSerif(30, relativeTo: .title))
                    .foregroundStyle(CheinPaper.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, L12Paper.side)
            if live == "unknown" {
                L12PaperList {
                    CheinPaperA1Row(lead: .icon("clock", tint: CheinPaper.leadWell), title: L12Copy.stillConfirming.text(lang),
                                    sub: L12Copy.tapAgain.text(lang), chevron: false)
                }
                .padding(.top, 20)
            }
            // Live: the claim link carries no product / sender, so the sample facts stay out.
            if L12Live.data == nil {
                L12PaperList {
                    L12KVRow(label: L12Copy.pass.text(lang), value: L12Copy.nightPass.text(lang))
                    L12KVRow(label: L12Copy.validity.text(lang), value: L12Copy.weekFromPlay.text(lang), divider: true)
                    L12KVRow(label: L12Copy.from.text(lang), value: L12Copy.ayou.text(lang), divider: true) {
                        session.open(CheinLink.to("friend-profile"), params: ["id": "u1"])
                    }
                }
                .padding(.top, 20)
            }
        }
    }

    /// `.r2-cta`: one white capsule (兑换 stays dim until a code is typed).
    @ViewBuilder
    private var dock: some View {
        if live != "missing-param" && !failed {
            L12PaperDock {
                if claimed {
                    Button(codeMode ? L12Copy.play.text(lang) : L12Copy.view.text(lang)) {
                        if codeMode {
                            // MP goOrder: a code for one theme opens that theme; a collection opens the library.
                            if let topic = claimedTopic {
                                session.open(CheinLink.to("topic-detail"), params: ["id": topic])
                            } else {
                                session.open(CheinLink.to("market-library"))
                            }
                        } else if L12Live.data != nil {
                            // MP goOrder: the claimed gift's registration opens that order; without its id the gift
                            // still shows in 我的参与.
                            if let registration = claimedRegistration {
                                session.open(CheinLink.to("order-detail"), params: ["id": registration])
                            } else {
                                session.open(CheinLink.to("participation-list"))
                            }
                        } else {
                            session.open(CheinLink.to("market-pass-order"), params: ["no": "gift"])
                        }
                    }
                    .buttonStyle(CheinDockButtonStyle(.primary))
                } else if codeMode {
                    Button {
                        if ready {
                            claimCode()
                        } else {
                            session.report(L12Copy.needCode, lang: lang, haptic: .warning)
                        }
                    } label: {
                        if busy { ProgressView().tint(CheinPaper.onPrimary) } else { Text(L12Copy.redeem.text(lang)) }
                    }
                    .buttonStyle(CheinDockButtonStyle(.primary))
                    // No code yet fades the finished button once at the app's one disabled opacity
                    // (CheinButton.disabledOpacity); the tap still says why.
                    .compositingGroup()
                    .opacity(ready ? 1 : CheinButton.disabledOpacity)
                    .disabled(busy)
                    .accessibilityHint(ready ? "" : L12Copy.needCode.text(lang))
                } else {
                    Button {
                        claimGift()
                    } label: {
                        if busy { ProgressView().tint(CheinPaper.onPrimary) } else { Text(L12Copy.claim.text(lang)) }
                    }
                    .buttonStyle(CheinDockButtonStyle(.primary))
                    .disabled(busy)
                }
            }
        }
    }

    private static let codeClosed = CheinCopy(zh: "兑换暂不可用", en: "Code redemption isn't available right now")
    private static let signInFirst = CheinCopy(zh: "登录后即可领取", en: "Sign in to claim")

    private func loadLive() async {
        guard let data = L12Live.data else { return }
        if codeMode {
            live = "code"
            if await data.redeemEnabled() == false {
                live = "failed"
                liveHeadline = Self.codeClosed
            }
            return
        }
        guard let token, !token.isEmpty else {
            live = "missing-param"
            return
        }
        live = "normal"
    }

    private func applyLive(_ result: L12LiveClaim) {
        busy = false
        liveHeadline = nil
        switch result {
        case .claimed:
            claimedRegistration = nil
            claimedTopic = nil
            live = "claimed"
            session.report(codeMode ? L12Copy.redeemedOk : L12Copy.claimedOk, lang: lang, haptic: .success)
        case .claimedOpening(let registrationID, let topicID):
            claimedRegistration = L12Live.digits(registrationID)
            claimedTopic = L12Live.digits(topicID)
            live = "claimed"
            session.report(codeMode ? L12Copy.redeemedOk : L12Copy.claimedOk, lang: lang, haptic: .success)
        case .missing:
            live = "missing-param"
        case .failed(let reason):
            live = "failed"
            // The server's Chinese sentence on the Chinese page, else a neutral line that names no cause (#1354).
            let refusal: CheinCopy = L12Live.reason(reason, fallback: codeMode ? L12Copy.codeRefused : L12Copy.giftRefused)
            liveHeadline = refusal
            session.report(refusal, lang: lang, haptic: .error)
        case .unknown:
            live = codeMode ? "code" : "unknown"
            liveHeadline = L12Copy.stillChecking
            session.report(L12Copy.stillChecking, lang: lang, haptic: .warning)
        case .signIn:
            session.report(Self.signInFirst, lang: lang, haptic: .warning)
        case .unavailable:
            live = "failed"
            liveHeadline = Self.codeClosed
        }
    }

    private func claimCode() {
        guard let data = L12Live.data else { sampleClaimCode(); return }
        guard !busy else { return }
        let value = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        busy = true
        Task { @MainActor in
            let result = await data.redeemCode(value)
            applyLive(result)
        }
    }

    private func claimGift() {
        guard let data = L12Live.data else { sampleClaimGift(); return }
        guard !busy, let token, !token.isEmpty else { return }
        busy = true
        Task { @MainActor in
            let result = await data.claimGift(token: token)
            applyLive(result)
        }
    }

    private var pageTitle: String {
        return (codeMode ? L12Copy.redeemCode : L12Copy.claimGift).text(lang)
    }

    private var headline: String {
        if let liveHeadline { return liveHeadline.text(lang) }
        if codeMode {
            if claimed { return L12Copy.redeemedOk.text(lang) }
            if failed { return L12Copy.codeBad.text(lang) }
            return L12Copy.enterCode.text(lang)
        }
        if claimed { return L12Copy.claimed.text(lang) }
        if failed { return L12Copy.giftExpired.text(lang) }
        return L12Copy.friendSent.text(lang)
    }

    #if DEBUG
    private func sampleClaimCode() {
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

    private func sampleClaimGift() {
        busy = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            busy = false
            live = "claimed"
            session.report(L12Copy.claimedOk, lang: lang, haptic: .success)
        }
    }
    #else
    private func sampleClaimCode() {
        session.report(CheinCopy(zh: "兑换暂不可用", en: "Code redemption isn't available"), lang: lang, haptic: .error)
    }

    private func sampleClaimGift() {
        session.report(CheinCopy(zh: "领取暂不可用", en: "Gift claiming isn't available"), lang: lang, haptic: .error)
    }
    #endif
}
