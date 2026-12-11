import SwiftUI
import Observation
import CoreImage.CIFilterBuiltins
import UIKit

/// vf 12-11: MP rpx → pt (rpx × screen width / 750) for coupon-qr / cy-qr-voucher values no CYDS token covers.
fileprivate func couponCodeRpx(_ v: CGFloat) -> CGFloat { v * UIScreen.main.bounds.width / 750 }

private struct CouponCodeFactoryKey: EnvironmentKey {
    static let defaultValue: (@MainActor (Int) -> CouponCodeCoordinator)? = nil
}
extension EnvironmentValues {
    var couponCodeFactory: (@MainActor (Int) -> CouponCodeCoordinator)? {
        get { self[CouponCodeFactoryKey.self] }
        set { self[CouponCodeFactoryKey.self] = newValue }
    }
}

@MainActor struct CouponCodeView: View {
    @State var model: CouponCodeCoordinator
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.rootSignIn) private var rootSignIn
    @State private var viewPresentation = CouponCodeViewPresentation()
    /// G6-perf: the server QR is decoded once per payload, not on every countdown tick.
    @State private var qrBytesMemo = CYDecodedBytesMemo()
    private struct TaskKey: Hashable { let active: Bool; let presentationID: UUID? }
    var body: some View {
        let appearance = viewPresentation
        let presentation = appearance.permit
        return ScrollView {
            // vf 12-11: `.cq-card` margin-bottom `--cy-space-5`.
            VStack(spacing: CYDS.Space.x6) {
                if model.historyID <= 0 {
                    // MP coupon-qr missing-param (index.wxml:31-39): 链接已失效 · 返回, full page.
                    MemberMissingLinkState(identifier: "couponCode.missing")
                } else if fillsPage {
                    // pp9: MP coupon-qr order — the not-mine / not-started / sign-in shells fill the page; a result is
                    // the cy-card (name, description, 有效期至 on expired only) with the result words under it.
                    if model.ownerIsCurrent, isResult { resultCard }
                    content(presentation: presentation, appearance: appearance)
                } else {
                    // The voucher (cy-qr-voucher): loading, live code, or its error with 重试. vf 12-11: the MP panel
                    // sits straight on the dark page (no grouped card); title, code card and 刷新二维码 are 48 rpx apart.
                    VStack(spacing: CYDS.Space.x6) {
                        content(presentation: presentation, appearance: appearance)
                    }
                    .frame(maxWidth: .infinity)
                    // coupon-qr cy-inline-error under the voucher: 核销状态暂未更新 while a ready code is on screen.
                    // No action; polling keeps running. The coordinator only exposes that the poll slipped, not the server sub.
                    if model.phase == .ready, model.canDisplay, model.pollDelayed {
                        Label("couponCode.pollDelayed", systemImage: "wifi.exclamationmark")
                            .cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("couponCode.pollDelayed")
                    }
                }
            }
            // vf 12-11: `.cq-page` padding `--cy-space-5` `--cy-page-x`.
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x6)
        }
            .cyLiquidCanvas()
            .cyPageTitle("couponCode.title")
            .privacySensitive().accessibilityIdentifier("couponCode.view")
            // G-059: full screen brightness while the scannable code is on screen (Wallet pass behaviour); restored on
            // used / expired / leave / background. Same helper as the ticket pass; instant under Reduce Motion.
            .cyBrightnessBoost(model.historyID > 0 && model.phase == .ready && model.canDisplay)
            // MKT-9-4: MP coupon-qr vibrates once when the merchant scan lands (index.js:413-418).
            .cyHaptic(.success, trigger: model.phase == .used, where: CYHapticTransition.turnedOn)
            .onAppear {
                guard let permit = appearance.begin(model: model) else { return }
                if scenePhase == .active {
                    resume(presentation: permit, appearance: appearance)
                    issue(presentation: permit, appearance: appearance)
                } else { model.pause(presentation: permit) }
            }
            // MKT-9-2: MP coupon-qr `onShow` → `refreshToken()` with no confirm step (index.js:58-85).
            .onChange(of: model.phase) { _, phase in
                guard phase == .review, scenePhase == .active else { return }
                issue(presentation: presentation, appearance: appearance)
            }
            .task(id: TaskKey(active: scenePhase == .active, presentationID: presentation?.id)) {
                guard let presentation else { return }
                guard scenePhase == .active else { model.pause(presentation: presentation); return }
                while !Task.isCancelled {
                    do { try await Task.sleep(for: .seconds(1)) } catch { return }
                    await model.tick(presentation: presentation)
                }
            }
            .onChange(of: scenePhase) { _, phase in
                guard let presentation, model.presentation === presentation else { return }
                if phase == .active {
                    resume(presentation: presentation, appearance: appearance)
                    issue(presentation: presentation, appearance: appearance)
                }
                else { appearance.actionTask?.cancel(); appearance.foregroundTask?.cancel(); model.pause(presentation: presentation) }
            }
            .onDisappear {
                _ = appearance.end(model: model)
                if viewPresentation === appearance { viewPresentation = CouponCodeViewPresentation() }
            }
    }
    /// MP coupon-qr states that are whole-page shells or results rather than the voucher card.
    private var fillsPage: Bool {
        switch model.phase {
        case .notMine, .waiting, .login, .used, .expired, .invalid: return true
        default: return false
        }
    }
    private var isResult: Bool { model.phase == .used || model.phase == .expired || model.phase == .invalid }
    /// coupon-qr result `cy-card`: name (or 优惠券), description, and 有效期至 {day} on the expired result only.
    private var resultCard: some View {
        // vf 12-11: cy-card (`--cy-comp-card-pad` `--cy-space-4`); name card-title 600, description label text2
        // (+`--cy-space-2`), 有效期至 caption text3 (+`--cy-space-3`).
        CYGroupedCard {
            VStack(alignment: .leading, spacing: 0) {
                AccountCollectionTitle(value: model.couponName, fallback: "accountCollection.coupon.untitled")
                    .cyText(.cardTitle, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                if let description = model.couponDescription, !description.isEmpty {
                    Text(verbatim: description).cyText(.label, weight: .regular).foregroundStyle(CYDS.Tone.text2)
                        .padding(.top, CYDS.Space.x2)
                }
                if model.phase == .expired, let end = AccountCollectionCoupon.calendarDay(model.endTime) {
                    Text("couponWallet.validUntil \(end)")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                        .padding(.top, CYDS.Space.x3)
                }
            }
            .padding(.horizontal, CYDS.Space.x4)
            .padding(.vertical, CYDS.Space.x2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
        }
    }
    /// MKT-9-2: issue the code as soon as the page is shown, including from the focused link (MP has no confirm).
    private func issue(presentation: CouponCodePresentationPermit?, appearance: CouponCodeViewPresentation) {
        guard !appearance.isClosed, let presentation, model.presentation === presentation, model.phase == .review,
              let offer = model.offerConfirmation(presentation: presentation) else { return }
        appearance.actionTask?.cancel()
        appearance.actionTask = Task { await model.confirmPresentation(permit: offer) }
    }
    private func resume(presentation: CouponCodePresentationPermit?, appearance: CouponCodeViewPresentation) {
        guard let offer = model.offerResume(presentation: presentation) else { return }
        appearance.foregroundTask?.cancel()
        appearance.foregroundTask = Task { await model.resume(permit: offer) }
    }
    @ViewBuilder private func content(presentation: CouponCodePresentationPermit?, appearance: CouponCodeViewPresentation) -> some View {
        switch model.phase {
        case .review:
            // MKT-9-2: no 出示 step; the code is requested on appear (`issue`).
            CYSkeleton(variant: .ticket, label: "couponCode.loading") // k60 #84, P42
                .accessibilityIdentifier("couponCode.loading").listRowBackground(Color.clear)
        case .ready:
            if model.canDisplay {
                // coupon-qr cy-qr-voucher title is the coupon name, or 优惠券. This page does not pass desc.
                // vf 12-11: the scene-sheet title, `--cy-comp-sheet-title-size` (section title) weight 700.
                AccountCollectionTitle(value: model.couponName, fallback: "accountCollection.coupon.untitled")
                    .cyText(.sectionTitle, weight: .bold)
                    .foregroundStyle(CYDS.Tone.text)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("couponCode.voucherHead")
                if let token = model.displayToken {
                    CouponLocalQRImage(token: token) { countdownLine }.frame(maxWidth: .infinity)
                } else if let bytes = model.imageBytes, let image = qrBytesMemo.image(for: bytes) {
                    CouponVoucherCard(image: image) { countdownLine }
                        .frame(maxWidth: .infinity)
                } else { CouponQRErrorCard() }
                retryButton("couponCode.refresh", identifier: "couponCode.refresh", presentation: presentation, appearance: appearance)
            }
        case .loading:
            CYSkeleton(variant: .ticket, label: "couponCode.loading") // k60 #84, P42
                .accessibilityIdentifier("couponCode.loading").listRowBackground(Color.clear)
        case .waiting:
            // cy-state-shell not-started (full page): 还没到可用时间, then `{start} 起可用`, then the 重新获取 primary.
            CYEmptyState(systemImage: "clock", "couponCode.waiting",
                         detailVerbatim: AccountCollectionCoupon.calendarDay(model.receipt?.startTime)
                            .map { appLocalized("couponWallet.validFrom \($0)", locale: locale) },
                         messageIdentifier: "couponCode.waiting",
                         actionTitle: "couponCode.fetchAgain",
                         actionIdentifier: "couponCode.fetchAgain",
                         actionStyle: .primary) {
                retry(presentation: presentation, appearance: appearance)
            }
        case .paused: Label("couponCode.paused", systemImage: "pause.circle")
        case .notMine:
            // MP: 无权查看该券 — the coupon is not in this account's wallet; no retry.
            // coupon-qr/index.wxml:28 `cy-empty … cta="返回" bind:cta="onClose"`.
            CYEmptyState(systemImage: "tray", "couponCode.notMine",
                         messageIdentifier: "couponCode.notMine",
                         actionTitle: "couponCode.notMine.back",
                         actionIdentifier: "couponCode.notMine.back",
                         actionStyle: .primary,
                         action: { dismiss() })
        case .failed:
            // cy-qr-voucher error: no_data, 二维码暂时没能生成，请稍后重试, and 重试 (solid white pill, `--cy-space-2` under).
            VStack(spacing: CYDS.Space.x2) {
                CouponQRErrorCard(message: "u9cde.coupon.failed")
                    .accessibilityIdentifier("couponCode.failed")
                retryPrimaryButton("action.retry", identifier: "couponCode.retry", presentation: presentation, appearance: appearance)
            }
            .modifier(CouponQRErrorFrame())
        case .used:
            // Result: a 120rpx success disc with a check, 已核销, then the redemption minute.
            // vf 12-11: `.cq-result` margin-top `--cy-space-6`; words section title 600 (+`--cy-space-4`), the minute
            // label text3 (+`--cy-space-2`).
            VStack(spacing: 0) {
                CouponRedeemedMark()
                Text("u9cde.coupon.used").cyText(.sectionTitle, weight: .semibold).foregroundStyle(CYDS.Tone.text)
                    .padding(.top, CYDS.Space.x4)
                if let time = model.useTime {
                    Text(verbatim: couponRedemptionClock(time, locale: locale))
                        .cyText(.label, weight: .regular, monospacedDigit: true).foregroundStyle(CYDS.Tone.text3)
                        .padding(.top, CYDS.Space.x2)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, CYDS.Space.x8)
            .accessibilityElement(children: .combine)
        case .expired:
            Text("couponCode.expired").cyText(.sectionTitle, weight: .semibold).foregroundStyle(CYDS.Tone.text2)
                .frame(maxWidth: .infinity).padding(.top, CYDS.Space.x8)
        case .invalid:
            Text("couponCode.invalid").cyText(.sectionTitle, weight: .semibold).foregroundStyle(CYDS.Tone.text2)
                .frame(maxWidth: .infinity).padding(.top, CYDS.Space.x8)
        case .unavailable:
            AccountCollectionTitle(value: model.couponName, fallback: "accountCollection.coupon.untitled")
                .cyText(.sectionTitle, weight: .bold)
                .frame(maxWidth: .infinity)
            Label("couponCode.unavailable", systemImage: "nosign")
        case .disabled: Text("couponCode.disabled")
        case .serviceDisabled:
            // One sentence: 优惠券出示码暂不可用，请联系管理员, then 重试.
            VStack(spacing: CYDS.Space.x2) {
                CouponQRErrorCard(message: "couponCode.serviceDisabled.detail")
                    .accessibilityIdentifier("couponCode.serviceDisabled")
                retryPrimaryButton("action.retry", identifier: "couponCode.serviceDisabled.retry", presentation: presentation, appearance: appearance)
            }
            .modifier(CouponQRErrorFrame())
        case .login:
            // mp-states r3: MP scene-qr-coupon/index.js:108 登录已过期，请重新进入, plus the app's 登录 (no dead end).
            CYEmptyState(systemImage: "person.crop.circle", "couponCode.login",
                         messageIdentifier: "couponCode.login",
                         actionTitle: rootSignIn.signedOutAction(fallback: rootTabSwitch) == nil ? nil : "mp.common.signIn",
                         actionIdentifier: "couponCode.signIn",
                         actionStyle: .primary,
                         action: rootSignIn.signedOutAction(fallback: rootTabSwitch))
        case .stale: Text("couponCode.stale")
        }
    }
}
extension CouponCodeView {
    /// Manual re-issue (source retryNow). Captures the offer before creating its task.
    /// vf 12-11: MP `.qr__secondary` 刷新二维码 is a content-width capsule under the code card, not a full-width bar.
    @ViewBuilder func retryButton(_ title: LocalizedStringKey, identifier: String, presentation: CouponCodePresentationPermit?,
                                  appearance: CouponCodeViewPresentation) -> some View {
        Button(title) { retry(presentation: presentation, appearance: appearance) }
            .buttonStyle(.cy(.secondary, fullWidth: false))
            .accessibilityIdentifier(identifier)
    }
    /// vf 12-11: MP `.qr__err-retry` 重试 is the solid white pill (`--cy-btn-solid-*`), content width, in the error state.
    @ViewBuilder func retryPrimaryButton(_ title: LocalizedStringKey, identifier: String, presentation: CouponCodePresentationPermit?,
                                         appearance: CouponCodeViewPresentation) -> some View {
        Button(title) { retry(presentation: presentation, appearance: appearance) }
            .buttonStyle(.cy(.primary, fullWidth: false))
            .accessibilityIdentifier(identifier)
    }
    /// coupon-qr `countdown`: 二维码 Ns 后自动刷新 under the code, inside the light card (Caption, dark grey on white).
    /// Page model countdown: hidden or unknown is an em dash, a displayed 0 stays 0.
    @ViewBuilder var countdownLine: some View {
        Group {
            if model.remainingText == "—" {
                LabeledContent("couponCode.remaining") {
                    Text(verbatim: model.remainingText).accessibilityLabel(Text("topic.countUnknown"))
                }
            } else {
                // a11y-dt r3: a live countdown, so VoiceOver re-reads the current seconds.
                Text("u9cde.coupon.autoRefresh \(model.remainingText)").monospacedDigit()
                    .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
                    .animation(reduceMotion ? nil : CYMotion.smooth, value: model.remainingText)
                    .accessibilityAddTraits(.updatesFrequently)
            }
        }
        // `.qr__count` slate grey on the white card: a fixed dark grey, as the card itself never follows the theme.
        .cyText(.caption).foregroundStyle(Color.black.opacity(0.6))
        .accessibilityIdentifier("couponCode.remaining")
    }
    func retry(presentation: CouponCodePresentationPermit?, appearance: CouponCodeViewPresentation) {
        guard let offer = model.offerRetry(presentation: presentation) else { return }
        appearance.actionTask?.cancel()
        appearance.actionTask = Task { await model.retry(permit: offer) }
    }
}

/// Chinese redemption time matches `formatMinuteDots` (`2026.09.20 08:00`). Other locales keep `LocaleDisplay.civil`.
private func couponRedemptionClock(_ raw: String, locale: Locale) -> String {
    guard LocaleDisplay.isChinese(locale), let day = AccountCollectionCoupon.calendarDay(raw) else {
        return LocaleDisplay.civil(raw, locale: locale)
    }
    let text = raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "T", with: " ")
    guard text.count >= 16 else { return day }
    let clock = text.dropFirst(11).prefix(5)
    guard clock.count == 5, clock.dropFirst(2).first == ":" else { return day }
    return day + " " + clock
}
/// Tasks belong to this single appearance. Old disappearance callbacks can cancel only
/// their own tasks, and cannot borrow the coordinator's newly installed presentation.
@MainActor @Observable final class CouponCodeViewPresentation {
    private(set) var permit: CouponCodePresentationPermit?
    private(set) var isClosed = false
    var actionTask: Task<Void, Never>?
    var foregroundTask: Task<Void, Never>?
    func begin(model: CouponCodeCoordinator) -> CouponCodePresentationPermit? {
        guard !isClosed else { return nil }
        if let permit { return model.presentation === permit ? permit : nil }
        permit = model.beginPresentation(); return permit
    }
    @discardableResult func end(model: CouponCodeCoordinator) -> Bool {
        guard !isClosed else { return false }
        isClosed = true
        actionTask?.cancel(); actionTask = nil; foregroundTask?.cancel(); foregroundTask = nil
        return model.endPresentation(presentation: permit)
    }
}

/// Core Image encodes only the exact ephemeral token supplied by a validated issue receipt.
/// Never encode the qrcodeUrl as a new credential, invent an entitlement, or persist pixels.
@MainActor private struct CouponLocalQRImage<Footer: View>: View {
    let token: String
    @ViewBuilder var footer: Footer
    @State private var memo = CYQRCodeMemo()
    private var image: UIImage? {
        // "H": the MP voucher covers the centre with the brand mark, so keep the highest error correction.
        // G6-perf: shared context and cache; the countdown tick no longer rebuilds a CIContext.
        memo.image(key: token) {
            CYQRCodeRenderer.image { context in
                let filter = CIFilter.qrCodeGenerator(); filter.message = Data(token.utf8); filter.correctionLevel = "H"
                guard let output = filter.outputImage else { return nil }
                return context.createCGImage(output, from: output.extent)
            }
        }
    }
    var body: some View {
        if let image {
            CouponVoucherCard(image: image, qrIdentifier: "couponCode.qr") { footer }
        } else { CouponQRErrorCard() }
    }
}

/// MP `qr__card`: the always-light code card (`--cy-space-5` padding, `--cy-radius-lg`, max 600 rpx wide) holding the
/// 440 rpx code with its centre mark, then the countdown `--cy-space-3` below. The white is the scanner's quiet zone.
private struct CouponVoucherCard<Footer: View>: View {
    let image: UIImage
    var qrIdentifier: String? = nil
    @ViewBuilder var footer: Footer
    var body: some View {
        VStack(spacing: CYDS.Space.x3) {
            Image(uiImage: image).resizable().interpolation(.none).scaledToFit()
                .frame(width: couponCodeRpx(440), height: couponCodeRpx(440))
                .overlay { CouponQRLogoMark() }
                .accessibilityLabel("couponCode.image")
                .accessibilityIdentifier(qrIdentifier ?? "")
            footer
        }
        .frame(maxWidth: .infinity)
        .padding(CYDS.Space.x6)
        .cyQRQuietZone(cornerRadius: CYDS.Radius.card)
        .frame(maxWidth: couponCodeRpx(600))
    }
}

/// MP `qr__error` area: at least the code's 440 rpx tall, `--cy-space-5` padding, centred on the dark page.
private struct CouponQRErrorFrame: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(CYDS.Space.x6)
            .frame(maxWidth: .infinity, minHeight: couponCodeRpx(440))
    }
}

/// MP `cy-qr-voucher` centre mark (`qr__logo`, 96 rpx white disc, 56 rpx `/images/cy_logo_mark.png` with
/// `filter: brightness(0)`): the same catalog image as a black template, so it keeps its alpha outline.
private struct CouponQRLogoMark: View {
    var body: some View {
        MPAsset.BrandLogo.cyLogoMark
            .resizable()
            .renderingMode(.template)
            .scaledToFit()
            .foregroundStyle(Color.black)
            .accessibilityHidden(true)
            .frame(width: couponCodeRpx(56), height: couponCodeRpx(56))
            .frame(width: couponCodeRpx(96), height: couponCodeRpx(96))
            // `box-shadow: 0 0 0 6rpx #FFF`: a white ring around the white disc (the card never follows the theme).
            .padding(couponCodeRpx(6))
            .background(Circle().fill(Color.white))
    }
}

/// MP `qr__error`: `/images/no_data.svg` above the error sentence. Default copy is 二维码未加载.
/// vf 12-11: 240 rpx art at 0.9, `--cy-space-4` gap, the sentence as the section title (600) in primary text.
private struct CouponQRErrorCard: View {
    var message: LocalizedStringKey = "couponCode.renderFailed"
    var body: some View {
        VStack(spacing: CYDS.Space.x4) {
            MPAsset.EmptyState.noData
                .resizable()
                .scaledToFit()
                .accessibilityHidden(true)
                .frame(width: couponCodeRpx(240), height: couponCodeRpx(240))
                .opacity(0.9)
            Text(message).cyText(.sectionTitle, weight: .semibold).foregroundStyle(CYDS.Tone.text)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CYDS.Space.x3)
        }
        .accessibilityElement(children: .combine)
    }
}

/// coupon-qr used result: 120rpx success disc, check, then the words. Reduced motion shows it in place.
private struct CouponRedeemedMark: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    var body: some View {
        Image(systemName: "checkmark")
            .cyText(.pageTitle, weight: .semibold)
            .foregroundStyle(CYColor.textInverse)
            .frame(width: couponCodeRpx(120), height: couponCodeRpx(120))
            .background(Circle().fill(CYColor.successText))
            .scaleEffect(reduceMotion || shown ? 1 : 0.4)
            .opacity(reduceMotion || shown ? 1 : 0)
            .animation(reduceMotion ? nil : CYMotion.enter, value: shown)
            .onAppear { shown = true }
            .accessibilityHidden(true)
    }
}
