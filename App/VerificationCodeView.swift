import SwiftUI
import CoreImage.CIFilterBuiltins
import UIKit

private struct VerificationCodeFactoryKey: EnvironmentKey {
    static let defaultValue: (@MainActor (VerificationCodeTarget) -> VerificationCodeCoordinator)? = nil
}
extension EnvironmentValues {
    var verificationCodeFactory: (@MainActor (VerificationCodeTarget) -> VerificationCodeCoordinator)? {
        get { self[VerificationCodeFactoryKey.self] }
        set { self[VerificationCodeFactoryKey.self] = newValue }
    }
}

/// Native presentation uses the exact validated server payload and never a screenshot,
/// decorative QR, remote URL encoded as a token, or persistent credential/image cache.
@MainActor struct VerificationCodeView: View {
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.rootSignIn) private var rootSignIn
    @State var model: VerificationCodeCoordinator
    /// City voucher only: the node name shown as the title (mini-program `citynode-code`, default 据点).
    var title: String? = nil
    /// City voucher opened from a known node requests its code on appear. The approval gate is unchanged.
    var autoIssue = false
    /// Pass-sheet mode: no hero header, no own scroll or background, QR drawn at `qrSide` pt on white.
    var embeddedQRSide: CGFloat? = nil
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @State private var operation: Task<Void, Never>?
    /// Multi-seat ticket: the seat picked in the choice state (MP scene-qr-ticket `seatInput`).
    @State private var pickedSeat = 1
    /// City voucher: a live (or loading) code was cleared by the pause, so it comes back on return (MP pageLifetimes.show).
    @State private var reissueOnActive = false
    var body: some View {
        if embeddedQRSide != nil { lifecycle(stack) } else if model.target.kind == .cityVoucher, autoIssue {
            // RCODE-3: the node name is the system inline title (MP 据点核销码 nav title), not a heading in the content.
            lifecycle(ScrollView { stack.padding().frame(maxWidth: .infinity) }
                .cyLiquidCanvas()
                .cyPageTitle(verbatim: title ?? appLocalized("roamSub.w208.voucher.defaultName", locale: locale)))
        } else {
            // N-RCODE (r10): the page title is the system inline title (MP subpackageRoam/citynode-code nav title).
            lifecycle(ScrollView { stack.padding().frame(maxWidth: .infinity) }
                .cyLiquidCanvas()
                .cyPageTitle(String.LocalizationValue(stringLiteral: model.target.kind == .ticket ? "verificationCode.ticket.title" : "verificationCode.city.title")))
        }
    }
    /// vf 12-11: the city voucher page is MP citynode-code + cy-qr-voucher (embedded), drawn to its wxss metrics.
    private var isCityScene: Bool { model.target.kind == .cityVoucher && autoIssue }
    private var stack: some View {
            VStack(spacing: isCityScene ? CityVoucherMP.descGap : 20) {
                // RCODE-3 / N-RCODE (r10): every variant is titled by the navigation bar; no in-content hero header.
                content
                if model.target.kind == .ticket, model.readback != nil {
                    // N-RCODE (r10): system buttons (MP subpackageRoam/citynode-code uses plain wx buttons).
                    Button("verificationCode.checkOrder") { run { await model.checkOrder() } }
                        .buttonStyle(.cy(.secondary))
                        .disabled(model.checkingOrder || model.phase == .loading)
                        .accessibilityIdentifier("verificationCode.checkOrder")
                    if model.checkingOrder { ProgressView() }
                    if model.readbackFailed { Text("verificationCode.readbackFailed").cyText(.bodyCompact) }
                    if let detail = model.readback {
                        // G-09: a finished pass (no chapter left) is not "active" just because registrationStatus is 2.
                        let consumed = OrderPassAvailability(detail: detail) == .complete
                        let active = !consumed && detail.registrationStatus == 2
                        let orderKey: LocalizedStringKey = consumed ? "verificationCode.order.used" : (active ? "verificationCode.order.active" : "verificationCode.order.ended")
                        Label(orderKey, systemImage: active ? "checkmark.circle" : "clock")
                            .foregroundStyle(active ? CYColor.successText : Color.secondary)
                            .accessibilityIdentifier("verificationCode.orderState")
                    }
                }
                // MP scene-qr-citynode shows only the code, the countdown and 出示给商家扫码领券; no authority line there.
                if !(model.target.kind == .cityVoucher && autoIssue) {
                    Text(model.target.kind == .ticket ? "verificationCode.ticket.authority" : "verificationCode.city.authority")
                        .cyText(.bodyCompact).foregroundStyle(.secondary)
                }
            }
    }
    private func lifecycle<V: View>(_ view: V) -> some View {
        view.privacySensitive()
        .task(id: scenePhase) {
            guard scenePhase == .active else { cancel(); return }
            // MP scene-qr-citynode pageLifetimes.show: back on screen, a code that was showing returns by itself. The native
            // code was erased on hide, so it is issued again (same approval gate); an error or review state still waits.
            if autoIssue, model.target.kind == .cityVoucher, model.phase == .paused, reissueOnActive {
                reissueOnActive = false
                run { await model.present() }
            }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
                await model.tick()
            }
        }
        .onChange(of: scenePhase) { _, value in if value != .active { cancel() } }
        .task {
            // Mirrors citynode-code onLoad -> issue(). Only from review: a paused or failed code waits for the player.
            guard autoIssue, model.target.kind == .cityVoucher, model.phase == .review else { return }
            run { await model.present() }
        }
        .onDisappear { operation?.cancel(); operation = nil; model.invalidate() }
        .accessibilityIdentifier("verificationCode.view")
    }
    @ViewBuilder private var content: some View {
        if model.phase == .chooseSeat, model.target.kind == .ticket, model.seatCount > 1 {
            // MP pages/play/components/scene-qr-ticket/index.wxml:5-11: 选择本次出示的席位 · 本单共 N 席 · 确认席位并生成码.
            VStack(spacing: CYSpacing.md) {
                Text("verificationCode.phase.chooseSeat").cyText(.sectionTitle).accessibilityAddTraits(.isHeader).accessibilityIdentifier("verificationCode.phase")
                Text("ticketSeat.summary \(model.seatCount)")
                    .cyText(.bodyCompact).foregroundStyle(.secondary).multilineTextAlignment(.center)
                Picker("ticketSeat.picker", selection: $pickedSeat) {
                    ForEach(1...model.seatCount, id: \.self) { seat in Text("ticketSeat.number \(seat)").tag(seat) }
                }
                .pickerStyle(.menu)
                .sensoryFeedback(.selection, trigger: pickedSeat)
                .accessibilityIdentifier("ticketSeat.picker")
                primaryAction("ticketSeat.confirm", identifier: "ticketSeat.confirm") {
                    let seat = pickedSeat; run { await model.chooseSeat(seat) }
                }
            }
            .onAppear { pickedSeat = min(max(1, pickedSeat), model.seatCount) }
        } else if model.phase == .ready, let code = model.displayCode, isCityScene {
            // vf 12-11 (MP cy-qr-voucher .qr__card): one white card (48rpx padding, radius-lg) holding the 440rpx code and
            // the 「Ns 后自动刷新」 caption (slate grey on the card); 出示给商家扫码领券 sits under the card at 72% white.
            CityVoucherCard {
                VerificationLocalQRCode(code: code, side: CityVoucherMP.codeSide, renderFailedKey: "roamSub.w208.voucher.renderFailed", bare: true)
                Text("roamSub.w208.voucher.countdown \(model.remainingSeconds)").monospacedDigit()
                    .contentTransition(.numericText(value: Double(model.remainingSeconds)))
                    .cyText(.caption).foregroundStyle(CYDS.Tone.neutral)
                    .accessibilityAddTraits(.updatesFrequently)
                    .accessibilityIdentifier("roamSub.w208.voucher.countdown")
            }
            Text("roamSub.w208.voucher.desc").cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text.opacity(0.72)).multilineTextAlignment(.center)
        } else if model.phase == .ready, let code = model.displayCode {
            VerificationLocalQRCode(code: code, side: embeddedQRSide,
                                    renderFailedKey: model.target.kind == .cityVoucher && autoIssue ? "roamSub.w208.voucher.renderFailed" : "verificationCode.renderFailed")
            if model.target.kind == .ticket, let seat = model.selectedSeat {
                // MP index.wxml:21-25: 第 N 席, 此席已核销…, 重新选择席位.
                Text("ticketSeat.number \(seat)").cyText(.meta).foregroundStyle(.secondary)
                    .accessibilityIdentifier("ticketSeat.current")
                if model.seatVerified {
                    Text("ticketSeat.verified").cyText(.bodyCompact).foregroundStyle(CYColor.warningText)
                        .accessibilityIdentifier("ticketSeat.verified")
                }
                Button("ticketSeat.change") { model.changeSeat() }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("ticketSeat.change")
            }
            if model.target.kind == .cityVoucher, autoIssue {
                // Source citynode-code: 「Ns 后自动刷新」 right under the code, then 出示给商家扫码领券; the code refreshes itself.
                Text("roamSub.w208.voucher.countdown \(model.remainingSeconds)").monospacedDigit()
                    .contentTransition(.numericText(value: Double(model.remainingSeconds)))
                    .cyText(.meta).foregroundStyle(.secondary)
                    .accessibilityAddTraits(.updatesFrequently)
                    .accessibilityIdentifier("roamSub.w208.voucher.countdown")
                Text("roamSub.w208.voucher.desc").cyText(.bodyCompact).foregroundStyle(.secondary).multilineTextAlignment(.center)
            } else {
                Button("verificationCode.retry") { run { await model.present() } }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("verificationCode.refresh")
                // V-02: a ticket code renews itself. The countdown stays on the city voucher only.
                if model.target.kind != .ticket {
                    LabeledContent("verificationCode.remaining") { Text(model.remainingSeconds, format: .number).monospacedDigit() }
                        .accessibilityAddTraits(.updatesFrequently)
                }
            }
        } else if model.phase == .loading, isCityScene {
            // vf 12-11 (MP .qr__ph): the same white card with a light 440rpx placeholder (radius-sm) and a spinner, no words
            // on screen; VoiceOver hears 二维码加载中.
            CityVoucherCard {
                ZStack {
                    RoundedRectangle(cornerRadius: CityVoucherMP.placeholderRadius, style: .continuous)
                        .fill(CYDS.Tone.neutral.opacity(0.12))
                    ProgressView().tint(CYDS.Tone.neutral)
                }
                .frame(width: CityVoucherMP.codeSide, height: CityVoucherMP.codeSide)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("verificationCode.voucher.loadingQR"))
            }
        } else if model.phase == .loading {
            // City-voucher auto-issue uses the live qr-voucher placeholder. Ticket codes keep 正在获取实时码….
            ProgressView {
                if model.target.kind == .cityVoucher, autoIssue {
                    Text("verificationCode.voucher.loadingQR")
                } else {
                    Text(LocalizedStringKey(phaseKey))
                }
            }
        } else if [.failed, .invalid, .unavailable].contains(model.phase), model.target.kind == .cityVoucher, autoIssue {
            // vf 12-11 (MP cy-qr-voucher `qr__error`): no card — the no_data art (240rpx), the error line as a section
            // title on the dark page, then the white solid 重试 pill, all centred in the 440rpx code area.
            // pp11: MP scene-qr-citynode turns every non-OK issue answer into this error with 重试, so 暂不能出码 joins it.
            VStack(spacing: CityVoucherMP.errorGap) {
                MPAsset.EmptyState.noData
                    .resizable()
                    .scaledToFit()
                    .frame(width: CityVoucherMP.errorArt, height: CityVoucherMP.errorArt)
                    .opacity(0.9)
                    .accessibilityHidden(true)
                VStack(spacing: CityVoucherMP.descGap) {
                    Text(LocalizedStringKey(phaseKey))
                        .cyText(.sectionTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("verificationCode.phase")
                    primaryAction("roamSub.w208.voucher.retry", identifier: "verificationCode.show", fullWidth: false) {
                        run { await model.present() }
                    }
                }
            }
            .padding(CityVoucherMP.cardPadding)
            .frame(maxWidth: CityVoucherMP.panelMaxWidth, minHeight: CityVoucherMP.codeSide)
        } else if model.phase == .failed, model.target.kind == .ticket {
            // mp-states r3 (MP pages/play/components/scene-qr-ticket/index.wxml:3): cy-error 入场码没生成出来 · sub · 重试.
            ContentUnavailableView {
                Label("verificationCode.ticket.failedTitle", systemImage: "qrcode")
            } description: {
                // MP scene-qr-ticket:152 shows the server's own reason (`res.msg`) when it gives one.
                if let message = model.serverMessage {
                    Text(verbatim: message).accessibilityIdentifier("verificationCode.phase")
                } else {
                    Text(LocalizedStringKey(phaseKey)).accessibilityIdentifier("verificationCode.phase")
                }
            } actions: { CYStateActions {
                Button("action.retry") { run { await model.present() } }
                    .buttonStyle(.cy(.secondary, fullWidth: false))
                    .accessibilityIdentifier("verificationCode.show")
            } }
        } else {
            // G8-journey S: the citynode-code guest gate is MP cy-access-gate 「登录后查看」 + 登录 (access-gate wxml:12).
            Group {
                if model.phase == .login, model.target.kind == .cityVoucher, autoIssue { G8JS.text("g8js.voucher.login") }
                else { Text(LocalizedStringKey(phaseKey)) }
            }
                .multilineTextAlignment(.center).accessibilityIdentifier("verificationCode.phase")
            if [.review, .expired, .paused, .failed, .invalid].contains(model.phase) {
                primaryAction(LocalizedStringKey(model.phase == .review ? "verificationCode.show" : (model.target.kind == .cityVoucher && autoIssue ? "roamSub.w208.voucher.retry" : "verificationCode.retry")),
                              identifier: "verificationCode.show") { run { await model.present() } }
            } else if model.phase == .login, let signIn = rootSignIn.signedOutAction(fallback: rootTabSwitch) {
                // RCODE-1: MP access gate — 登录 opens the root sign-in sheet over this code (mp-states r3), 我的 tab as fallback.
                primaryAction("verificationCode.signIn", identifier: "verificationCode.signIn", action: signIn)
            }
        }
    }
    /// The code page's one white primary (v3 §5): 确认席位 / 出示 / 重试 / 登录 are exclusive phases of one slot.
    private func primaryAction(_ title: LocalizedStringKey, identifier: String, fullWidth: Bool = true, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(.cy(.primary, fullWidth: fullWidth))
            .accessibilityIdentifier(identifier)
    }
    private var phaseKey: String {
        if model.target.kind == .cityVoucher, autoIssue, let key = RoamCityVoucherCopy.phaseKey(model.phase, network: model.failedOnNetwork) { return key }
        return "verificationCode.phase." + model.phase.rawValue
    }
    private func run(_ work: @escaping @MainActor () async -> Void) {
        operation?.cancel(); operation = Task { await work() }
    }
    private func cancel() {
        if model.phase != .paused { reissueOnActive = model.phase == .ready || model.phase == .loading }
        operation?.cancel(); operation = nil; model.pause()
    }
}

@MainActor private struct VerificationLocalQRCode: View {
    let code: String
    var side: CGFloat? = nil
    var renderFailedKey: LocalizedStringKey = "verificationCode.renderFailed"
    /// vf 12-11: inside the city voucher card the code is drawn at `side` with no quiet zone of its own (the card is white).
    var bare = false
    @State private var memo = CYQRCodeMemo()
    private var image: UIImage? {
        // "H": the MP cy-qr-voucher centre logo covers the middle of the code; level H keeps it readable.
        // G6-perf: shared context; this view re-renders only when the code changes, not on the 1 s tick.
        memo.image(key: code) {
            CYQRCodeRenderer.image { context in
                let filter = CIFilter.qrCodeGenerator()
                filter.message = Data(code.utf8); filter.correctionLevel = "H"
                guard let output = filter.outputImage else { return nil }
                return context.createCGImage(output, from: output.extent)
            }
        }
    }
    var body: some View {
        if let image, bare {
            Image(uiImage: image).resizable().interpolation(.none).scaledToFit()
                .overlay { VerificationQRCentreLogo() }
                .frame(width: side, height: side)
                .accessibilityLabel("verificationCode.image").accessibilityIdentifier("verificationCode.qr")
        } else if let image {
            Image(uiImage: image).resizable().interpolation(.none).scaledToFit()
                .overlay { VerificationQRCentreLogo() }
                .frame(width: side, height: side).frame(maxWidth: side == nil ? 280 : nil).padding(side == nil ? 24 : CYSpacing.lg).cyQRQuietZone(cornerRadius: side == nil ? 0 : CYRadius.lg)
                .accessibilityLabel("verificationCode.image").accessibilityIdentifier("verificationCode.qr")
        } else { Text(renderFailedKey).foregroundStyle(bare ? CYDS.Tone.neutral : CYDS.Tone.text) }
    }
}

/// MP `cy-qr-voucher` `.qr__logo`: white round cut-out (96/440 of the code) holding the 城瘾 mark drawn black
/// (`filter: brightness(0)`, 56/440). Decoration: VoiceOver reads the code image label only.
@MainActor private struct VerificationQRCentreLogo: View {
    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                Circle().fill(Color.white)
                    .frame(width: side * 96 / 440, height: side * 96 / 440)
                MPAsset.BrandLogo.cyLogoMark
                    .resizable()
                    .renderingMode(.template)
                    .scaledToFit()
                    .foregroundStyle(Color.black)
                    .frame(width: side * 56 / 440, height: side * 56 / 440)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// vf 12-11: MP cy-qr-voucher (components/cy/qr-voucher/index.wxss) metrics, rpx → pt at the 390 pt reference width
/// (rpx × 390 / 750 = rpx × 0.52).
private enum CityVoucherMP {
    /// `.qr__panel` max-width 600rpx.
    static let panelMaxWidth: CGFloat = 312
    /// `.qr__card` padding var(--cy-space-5) 48rpx.
    static let cardPadding: CGFloat = 25
    /// `.qr__card` border-radius var(--cy-radius-lg) 32rpx.
    static let cardRadius: CGFloat = 16.5
    /// `.qr__code` 440rpx square.
    static let codeSide: CGFloat = 229
    /// `.qr__count` margin-top var(--cy-space-3) 24rpx.
    static let countGap: CGFloat = 12.5
    /// `.qr__desc` margin-top / `.qr__err-content` gap var(--cy-space-2) 16rpx.
    static let descGap: CGFloat = 8
    /// `.qr__ph` border-radius var(--cy-radius-sm) 16rpx.
    static let placeholderRadius: CGFloat = 8
    /// `.qr__error-ic` 240rpx.
    static let errorArt: CGFloat = 125
    /// `.qr__error` gap var(--cy-space-4) 32rpx.
    static let errorGap: CGFloat = 16.5
}

/// MP `.qr__card`: the always-light code card (white, radius-lg, 48rpx padding) in the 600rpx panel.
private struct CityVoucherCard<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        VStack(spacing: CityVoucherMP.countGap) { content }
            .padding(CityVoucherMP.cardPadding)
            .frame(maxWidth: CityVoucherMP.panelMaxWidth)
            .cyQRQuietZone(cornerRadius: CityVoucherMP.cardRadius)
    }
}
