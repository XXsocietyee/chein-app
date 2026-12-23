import SwiftUI

// QA-412: the separate photo agreement before a checked stop photo is sent for checking.
// The rule is `PhotoCheckPolicy` (Core); the gate is `PhotoModelConsentGate` (Core) on the existing
// `AccountComplianceService`. This file only holds the app wiring, the question and the "go on without a photo" row.

private struct PlayPhotoModelConsentKey: EnvironmentKey { static let defaultValue: PhotoModelConsentGate? = nil }
extension EnvironmentValues {
    /// Nil (fixtures, previews, no session): treated like a market without the AI photo check.
    var playPhotoModelConsent: PhotoModelConsentGate? {
        get { self[PlayPhotoModelConsentKey.self] }
        set { self[PlayPhotoModelConsentKey.self] = newValue }
    }
}

/// QA-412: the market the photo check decides by is the PLAYER's, never the deployment's. One App Store build runs on
/// the China backend for both countries, so `regionalConfiguration.market`, `operationalMarket` and
/// `ComplianceSession.market` are China for US players too. Account region, then last sign-in country, then device
/// (`RegionalLaunchConfiguration.storefrontMarket`). Nil stays nil (treated like the US): no fallback to the
/// deployment. Read at each call, because it changes with the account.
enum PlayPhotoCheckMarket {
    @MainActor static var player: RegionalMarket? { RegionalLaunchConfiguration.storefrontMarket }
}

extension AppSession {
    /// One gate per app session. The decision uses the player's market (`PlayPhotoCheckMarket.player`); saving the
    /// agreement uses the normal compliance session (`api/compliance/consents`, `/latest`).
    func makePhotoModelConsentGate() -> PhotoModelConsentGate {
        let recorder = AccountCompliancePhotoModelConsent(context: { [weak self] in self?.complianceSignupContext() })
        return PhotoModelConsentGate(market: { PlayPhotoCheckMarket.player }, recorder: { recorder })
    }
}

/// Runs `go` once the photo agreement allows the upload (or at once where no question is needed). Never runs it after 拒绝.
typealias PlayPhotoUploadGate = (@escaping @MainActor () -> Void) -> Void

/// Injected at the session root, so pushed play pages, sheets and covers all get the same gate.
@MainActor struct PlayPhotoModelConsentEnvironment: ViewModifier {
    @State private var gate: PhotoModelConsentGate
    init(session: AppSession) { _gate = State(initialValue: session.makePhotoModelConsentGate()) }
    func body(content: Content) -> some View {
        content.environment(\.playPhotoModelConsent, gate)
    }
}

/// The question's state for one kit page. Asked only from a send tap (`PlayKitScreen.prepare`).
@MainActor @Observable final class PlayPhotoConsentPrompt {
    enum Notice: Equatable { case declined, changed, notCompleted, signIn }
    private(set) var ticket: PhotoModelConsentGate.Ticket?
    private(set) var notice: Notice?
    private(set) var working = false
    @ObservationIgnored private var gate: PhotoModelConsentGate?
    @ObservationIgnored private var proceed: (@MainActor () -> Void)?
    @ObservationIgnored private var onDecline: (@MainActor () -> Void)?
    @ObservationIgnored private var stillCurrent: @MainActor () -> Bool = { false }

    var asking: Bool { ticket != nil }

    /// Proceeds at once when the agreement is known; otherwise opens the question. Never proceeds without a gate.
    func request(gate: PhotoModelConsentGate?, agreementRequired: Bool? = nil, askAgain: Bool = false,
                 stillCurrent: @escaping @MainActor () -> Bool, proceed: @escaping @MainActor () -> Void,
                 declined: (@MainActor () -> Void)? = nil) {
        guard !working, ticket == nil, let gate else { return }
        working = true; notice = nil
        Task { [weak self] in
            let start = await gate.begin(agreementRequired: agreementRequired, askAgain: askAgain)
            guard let self else { if case .ask(let open) = start { gate.abandon(open) }; return }
            self.working = false
            guard stillCurrent() else { if case .ask(let open) = start { gate.abandon(open) }; return }
            switch start {
            case .proceed: proceed()
            case .ask(let open):
                self.gate = gate; self.stillCurrent = stillCurrent; self.proceed = proceed; self.onDecline = declined
                self.ticket = open
            case .signedOut: self.notice = .signIn
            case .noModelCheck: break
            }
        }
    }

    /// 单独同意 saves AGREE first; the photo goes on only after the server confirmed it. 拒绝 sends nothing.
    func answer(_ answer: SeparateConsentFeature.Answer) {
        guard let open = ticket, let gate else { return }
        let proceed = self.proceed, stillCurrent = self.stillCurrent, onDecline = self.onDecline
        ticket = nil; self.proceed = nil; self.onDecline = nil; working = true
        Task { [weak self] in
            let result = await gate.finish(open, answer: answer, pageStillCurrent: stillCurrent)
            guard let self else { return }
            self.working = false
            switch result {
            case .proceed: proceed?()
            case .declined: self.notice = .declined; onDecline?()
            case .reconfirm: self.notice = .changed
            case .failed: self.notice = .notCompleted
            }
        }
    }

    /// Page or stop state changed: an open question is dropped and records nothing.
    func reset() {
        if let open = ticket { gate?.abandon(open) }
        ticket = nil; proceed = nil; onDecline = nil; notice = nil
    }
}

/// The native system alert with the mini-program's words (`separate-consent.js` photo).
@MainActor struct PlayPhotoConsentAlert: ViewModifier {
    let prompt: PlayPhotoConsentPrompt
    func body(content: Content) -> some View {
        let shown = prompt.asking
        content.alert(Text("playkit.photoConsent.title"), isPresented: Binding(get: { shown }, set: { _ in })) {
            Button("playkit.photoConsent.decline", role: .cancel) { prompt.answer(.decline) }
                .accessibilityIdentifier("playkit.photoConsent.decline")
            Button("playkit.photoConsent.agree") { prompt.answer(.agree) }
                .accessibilityIdentifier("playkit.photoConsent.agree")
        } message: {
            Text("playkit.photoConsent.message")
        }
    }
}

/// After 拒绝, or at a checked stop where the market has no AI photo check: going on without a photo
/// (SUBMIT_PHOTO_RECORD with textConfirmed, QA-412 C). The photo, if any, stays on the phone.
@MainActor struct PlayPhotoWithoutRow: View {
    enum Reason: Equatable { case noModelCheck, declined, changed, notCompleted, signIn }
    let reason: Reason
    let enabled: Bool
    let continueWithout: () -> Void
    @State private var confirming = false

    private var line: LocalizedStringKey {
        switch reason {
        case .noModelCheck: return "playkit.photoConsent.noModelCheck"
        case .declined: return "playkit.photoConsent.declined"
        case .changed: return "playkit.photoConsent.changed"
        case .notCompleted: return "playkit.photoConsent.notCompleted"
        case .signIn: return "playkit.photoConsent.signIn"
        }
    }
    private var offersWithout: Bool { reason == .noModelCheck || reason == .declined }
    /// US: one title and one action (owner wording); after 拒绝 the mini-program's 不拍照，继续.
    private var actionTitle: LocalizedStringKey {
        reason == .noModelCheck ? "playkit.photoConsent.noModelCheck.continue" : "playkit.photo.continueWithout"
    }

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                Text(line)
                    .cyText(reason == .noModelCheck ? .cardTitle : .body)
                    .foregroundStyle(reason == .noModelCheck ? CYColor.textPrimary : CYColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("playkit.photoConsent.line")
                if offersWithout {
                    Button(actionTitle) { confirming = true }
                        .buttonStyle(.cy(.secondary))
                        .disabled(!enabled)
                        .accessibilityIdentifier("playkit.photoConsent.continueWithout")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(PlayKitConfirmSheet(isPresented: $confirming, title: "playkit.photo.skipConfirm.title",
                                          message: "playkit.photoConsent.without.message",
                                          confirmTitle: "playkit.photo.skipConfirm.continue",
                                          cancelTitle: "playkit.cancel",
                                          confirmIdentifier: "playkit.photoConsent.withoutConfirm") { continueWithout() })
        }
    }
}

extension PlayKitScreen {
    /// `PhotoCheckPolicy.allowsModelCheck` for this session's market; false without a gate.
    var photoModelCheckAllowed: Bool { photoModelConsent?.allowsModelCheck == true }

    /// Checked stops ask BEFORE the upload (mini-program `_ensurePhotoConsent(...).then(upload)`): the photo input
    /// calls this when 提交这张 is tapped, and uploads only in `go`. Nil at a record-only stop and for other kits.
    var photoUploadGate: PlayPhotoUploadGate? {
        guard kind == .photoCheck, !PhotoCheckPolicy.isRecordOnly(mode: raw["mode"].text) else { return nil }
        return { go in requestPhotoAgreement(then: go) }
    }

    /// The submit side of the same question (CameraKits and PlayKitPersonalForms both send through `prepare`). After
    /// the upload the gate already remembers the agreement, so this goes straight on; it still guards a resubmit.
    func preparePhotoCheck(_ action: String, _ payload: [String: PlayWireValue], _ completion: @escaping () -> Void) {
        requestPhotoAgreement(then: { makeReview(action, payload, completion) })
    }

    private func requestPhotoAgreement(then go: @escaping @MainActor () -> Void) {
        guard photoModelCheckAllowed else { issue = .unsupported; return }   // US / unknown market: never sent for checking
        let identity = runtimeIdentity
        let advanced = model
        photoConsent.request(gate: photoModelConsent, agreementRequired: PhotoCheckPolicy.agreementRequired(segment: raw), stillCurrent: {
            advanced.isCurrent && (advanced.state.map { "\($0.sessionID):\($0.version)" } ?? "") == identity
        }, proceed: go)
    }

    /// Row under a checked stop: the market has no AI check, or the last question did not end in 单独同意.
    @ViewBuilder func photoConsentRow(passed: Bool) -> some View {
        if !passed, let reason = photoConsentRowReason {
            PlayPhotoWithoutRow(reason: reason, enabled: enabled) {
                prepare(PlayKitInputContract.recordAction, PlayKitInputContract.recordBody(.textConfirmed))
            }
        }
    }
    private var photoConsentRowReason: PlayPhotoWithoutRow.Reason? {
        if !photoModelCheckAllowed { return .noModelCheck }
        switch photoConsent.notice {
        case .declined?: return .declined
        case .changed?: return .changed
        case .notCompleted?: return .notCompleted
        case .signIn?: return .signIn
        case nil: return nil
        }
    }

    /// The server still answered PHOTO_MODEL_CONSENT_REQUIRED: forget what was remembered, ask ONE new question, and
    /// only after a new 单独同意 send the same photo again, once per stop state.
    func handlePhotoConsentRefusal(_ refused: PlayPhotoModelConsentRefused?) {
        guard let refused, kind == .photoCheck, let gate = photoModelConsent, gate.allowsModelCheck else { return }
        gate.forget()
        guard gate.claimResubmit(refused) else { return }
        let advanced = model
        photoConsent.request(gate: gate, askAgain: true, stillCurrent: {
            advanced.isCurrent && advanced.photoModelConsentRefusal == refused
        }, proceed: {
            Task { await advanced.resubmitPhotoAfterConsent(refused) }
        }, declined: {
            // 拒绝 after the server's refusal: release the proven-unrun request and read the stop again, so
            // 不拍照继续 can be tapped without 刷新.
            Task { await advanced.releaseRefusedPhoto(refused) }
        })
    }
}

/// Alert plus the refusal watch, kept out of `PlayKitScreen.body`'s chain.
@MainActor struct PlayPhotoConsentHost: ViewModifier {
    let prompt: PlayPhotoConsentPrompt
    let refusal: PlayPhotoModelConsentRefused?
    let identity: String
    let onRefusal: (PlayPhotoModelConsentRefused?) -> Void
    func body(content: Content) -> some View {
        content
            .modifier(PlayPhotoConsentAlert(prompt: prompt))
            .onChange(of: refusal) { _, next in onRefusal(next) }
            .onChange(of: identity) { _, _ in if !prompt.working { prompt.reset() } }
    }
}
