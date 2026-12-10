import SwiftUI
import Observation
import CoreImage.CIFilterBuiltins
import UIKit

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
            VStack(spacing: 24) {
                if model.historyID <= 0 {
                    // MP coupon-qr missing-param (index.wxml:31-39): 链接已失效 · 返回, full page.
                    MemberMissingLinkState(identifier: "couponCode.missing")
                } else if fillsPage {
                    // pp9: MP coupon-qr order — the not-mine / not-started / sign-in shells fill the page; a result is
                    // the cy-card (name, description, 有效期至 on expired only) with the result words under it.
                    if model.ownerIsCurrent, isResult { resultCard }
                    content(presentation: presentation, appearance: appearance)
                } else {
                    // The voucher (cy-qr-voucher): loading, live code, or its error with 重试.
                    CYGroupedCard {
                        VStack(spacing: 16) {
                            content(presentation: presentation, appearance: appearance)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    // coupon-qr cy-inline-error under the voucher: 核销状态暂未更新 while a ready code is on screen.
                    // No action; polling keeps running. The coordinator only exposes that the poll slipped, not the server sub.
                    if model.phase == .ready, model.canDisplay, model.pollDelayed {
                        Label("couponCode.pollDelayed", systemImage: "wifi.exclamationmark")
                            .font(.footnote).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("couponCode.pollDelayed")
                    }
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, 16)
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
        CYGroupedCard {
            VStack(alignment: .leading, spacing: 4) {
                AccountCollectionTitle(value: model.couponName, fallback: "accountCollection.coupon.untitled")
                    .font(.headline)
                if let description = model.couponDescription, !description.isEmpty {
                    Text(verbatim: description).font(.subheadline).foregroundStyle(.secondary)
                }
                if model.phase == .expired, let end = AccountCollectionCoupon.calendarDay(model.endTime) {
                    Text("couponWallet.validUntil \(end)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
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
                AccountCollectionTitle(value: model.couponName, fallback: "accountCollection.coupon.untitled")
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("couponCode.voucherHead")
                if let token = model.displayToken { CouponLocalQRImage(token: token).frame(maxWidth: .infinity) }
                else if let bytes = model.imageBytes, let image = qrBytesMemo.image(for: bytes) {
                    Image(uiImage: image).resizable().interpolation(.none).scaledToFit().frame(width: 240, height: 240)
                        .overlay { CouponQRLogoMark() }
                        .padding(24).cyQRQuietZone(cornerRadius: CYDS.Radius.inner).accessibilityLabel("couponCode.image")
                        .frame(maxWidth: .infinity)
                } else { CouponQRErrorCard() }
                // Source: 二维码 Ns 后自动刷新 under the code. Page model countdown: hidden or unknown is an em dash, a displayed 0 stays 0.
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
                .font(.footnote).foregroundStyle(.secondary)
                .accessibilityIdentifier("couponCode.remaining")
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
            // cy-qr-voucher error: no_data, 二维码暂时没能生成，请稍后重试, and 重试.
            CouponQRErrorCard(message: "u9cde.coupon.failed")
                .accessibilityIdentifier("couponCode.failed")
            retryButton("action.retry", identifier: "couponCode.retry", presentation: presentation, appearance: appearance)
        case .used:
            // Result: a 120rpx success disc with a check, 已核销, then the redemption minute.
            VStack(spacing: 8) {
                CouponRedeemedMark()
                Text("u9cde.coupon.used").font(.headline)
                if let time = model.useTime {
                    Text(verbatim: couponRedemptionClock(time, locale: locale))
                        .font(.footnote).monospacedDigit().foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical)
            .accessibilityElement(children: .combine)
        case .expired: Text("couponCode.expired").font(.headline).foregroundStyle(CYDS.Tone.text2).frame(maxWidth: .infinity)
        case .invalid: Text("couponCode.invalid").font(.headline).foregroundStyle(CYDS.Tone.text2).frame(maxWidth: .infinity)
        case .unavailable:
            AccountCollectionTitle(value: model.couponName, fallback: "accountCollection.coupon.untitled")
                .font(.headline)
                .frame(maxWidth: .infinity)
            Label("couponCode.unavailable", systemImage: "nosign")
        case .disabled: Text("couponCode.disabled")
        case .serviceDisabled:
            // One sentence: 优惠券出示码暂不可用，请联系管理员, then 重试.
            CouponQRErrorCard(message: "couponCode.serviceDisabled.detail")
                .accessibilityIdentifier("couponCode.serviceDisabled")
            retryButton("action.retry", identifier: "couponCode.serviceDisabled.retry", presentation: presentation, appearance: appearance)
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
    @ViewBuilder func retryButton(_ title: LocalizedStringKey, identifier: String, presentation: CouponCodePresentationPermit?,
                                  appearance: CouponCodeViewPresentation) -> some View {
        Button(title) { retry(presentation: presentation, appearance: appearance) }
            .buttonStyle(.cy(.secondary))
            .accessibilityIdentifier(identifier)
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
@MainActor private struct CouponLocalQRImage: View {
    let token: String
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
            Image(uiImage: image).resizable().interpolation(.none).scaledToFit().frame(width: 240, height: 240)
                .overlay { CouponQRLogoMark() }
                .padding(24).cyQRQuietZone(cornerRadius: CYDS.Radius.inner).accessibilityLabel("couponCode.image").accessibilityIdentifier("couponCode.qr")
        } else { CouponQRErrorCard() }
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
            .foregroundStyle(CYDS.Tone.onAccent)
            .accessibilityHidden(true)
            .frame(width: 28, height: 28)
            .frame(width: 48, height: 48)
            .background(Circle().fill(CYDS.Tone.accent))
    }
}

/// MP `qr__error`: `/images/no_data.svg` above the error sentence. Default copy is 二维码未加载.
private struct CouponQRErrorCard: View {
    var message: LocalizedStringKey = "couponCode.renderFailed"
    var body: some View {
        VStack(spacing: 8) {
            MPAsset.EmptyState.noData
                .resizable()
                .scaledToFit()
                .accessibilityHidden(true)
                .frame(width: 64, height: 64)
            Text(message).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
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
            .font(.title.weight(.semibold))
            .foregroundStyle(CYColor.textInverse)
            .frame(width: 60, height: 60)
            .background(Circle().fill(CYColor.successText))
            .scaleEffect(reduceMotion || shown ? 1 : 0.4)
            .opacity(reduceMotion || shown ? 1 : 0)
            .animation(reduceMotion ? nil : CYMotion.enter, value: shown)
            .onAppear { shown = true }
            .accessibilityHidden(true)
    }
}
