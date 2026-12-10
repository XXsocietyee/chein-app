import SwiftUI
import CoreImage.CIFilterBuiltins
import UIKit

/// The coupon the player opens from the wallet.
/// Live source: `subpackageMember/components/cy/scene-qr-coupon` (scene `qr-coupon`), hosted from
/// `scene-game-coupon-wallet` `openCode`. The sheet title is 出示核销码. The standalone
/// `coupon-qr` page is the deep link, not this open.
@MainActor struct AccountCollectionCouponDetailView: View {
    let selection: OwnedCouponDetailSelection
    private var id: Int { selection.historyID }
    let reader: any AccountCollectionReading
    @Environment(\.couponCodeFactory) private var makeCode
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @Environment(\.profileReadSignIn) private var profileSignIn
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @StateObject private var model = OwnedCouponReadScreenModel()
    @State private var viewPresentation = OwnedCouponReadViewPresentation()
    @State private var coordinator: CouponCodeCoordinator?
    @Environment(\.scenePhase) private var scenePhase
    private var key: AccountCollectionLoadKey { AccountCollectionLoadKey(reader: reader, id: id) }
    private var request: OwnedCouponReadRequest { .detail(selection) }
    /// Production injects a code service. Without one, the screen can only read the owned record.
    private var showsLiveCode: Bool {
        makeCode != nil && reader.isAuthenticated && reader.isConfigured && selection.ownerScope == reader.scope
    }
    private var signInAction: (() -> Void)? { profileSignIn ?? rootSignIn.signedOutAction(fallback: rootTabSwitch) }

    var body: some View {
        Group {
            if !reader.isAuthenticated { signedOut }
            else if !reader.isConfigured { AccountCollectionIssueView(issue: .notConfigured) }
            else if selection.ownerScope != reader.scope {
                Text("couponCode.stale")
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text2)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .padding(CYDS.Space.pageX)
            } else if showsLiveCode {
                liveCode
            } else {
                metadata
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .cyLiquidCanvas()
        .appNavigationTitle(showsLiveCode ? "couponCode.show" : "accountCollection.coupon.detail")
        .navigationBarTitleDisplayMode(.inline)
        .cyDomainScreen(.player)
    }

    /// `requireOwner`: 登录状态待确认，请登录后重试. The button stays 登录.
    private var signedOut: some View {
        let title = ChannelCopy.text("登录状态待确认，请登录后重试", "Sign-in needs confirming. Sign in and try again.", locale: locale)
        return CYEmptyState(systemImage: "person.crop.circle", LocalizedStringKey(title),
                     messageIdentifier: "couponCode.login",
                     actionTitle: signInAction == nil ? nil : "auth.signIn",
                     actionIdentifier: "couponCode.signIn",
                     actionStyle: .primary,
                     action: signInAction)
    }

    /// Scene `state === 'missing'`: 这个核销码无法打开 · 返回.
    private var missingCode: some View {
        let title = ChannelCopy.text("这个核销码无法打开", "This redemption code can't be opened", locale: locale)
        return CYEmptyState(systemImage: "qrcode", LocalizedStringKey(title),
                     messageIdentifier: "couponCode.missing",
                     actionTitle: "couponCode.notMine.back",
                     actionIdentifier: "couponCode.notMine.back",
                     actionStyle: .primary,
                     action: { dismiss() })
    }

    private var liveCode: some View {
        Group {
            if id <= 0 { missingCode }
            else if let coordinator {
                OwnedCouponLiveCodeScreen(model: coordinator).id(coordinator.historyID)
            } else {
                CYSkeleton(variant: .ticket, label: "couponCode.loading")
                    .accessibilityIdentifier("couponCode.loading")
            }
        }
        .onAppear { installCode() }
        .onChange(of: id) { _, _ in installCode(force: true) }
        .onDisappear { coordinator = nil }
    }

    private func installCode(force: Bool = false) {
        guard showsLiveCode, id > 0, let makeCode else { coordinator = nil; return }
        if !force, coordinator?.historyID == id { return }
        coordinator = makeCode(id)
    }

    /// Owned record only. Shown when this build has no code service to present.
    private var metadata: some View {
        let appearance = viewPresentation
        let presentation = appearance.permit
        let offeredRequest = request
        return ScrollView {
            VStack(alignment: .leading, spacing: 24) {
            if model.isLoading || model.loadedRequest != offeredRequest {
                CYSkeleton(variant: .detail, label: "accountCollection.loading")
                    .accessibilityIdentifier("accountCollection.coupon.detail.loading")
            }
            else if let issue = model.issue(for: offeredRequest) {
                AccountCollectionIssueView(issue: issue, retry: { model.schedule(request: offeredRequest, reader: reader, presentation: presentation) })
            } else if let coupon = model.detail(for: offeredRequest), coupon.id == id {
                CYGroupedCard {
                    AccountCollectionCouponRow(coupon: coupon)
                        .accessibilityIdentifier("accountCollection.coupon.detail.header")
                }
                if coupon.status == .unused, let makeCode {
                    CYGroupedCard {
                        let destination = OwnedCouponCodeDestination(selection: selection)
                        let startsLater = coupon.futureStartDay(relativeTo: Date()) != nil
                        NavigationLink {
                            OwnedCouponCodeDestinationView(destination: destination, reader: reader, factory: makeCode).id(destination.id)
                        } label: {
                            CYCardRow(systemImage: startsLater ? "calendar" : "qrcode",
                                      title: startsLater ? "accountCollection.coupon.viewAvailability" : "couponCode.show",
                                      trailing: {
                                Image(systemName: "chevron.right")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(CYDS.Tone.text3)
                                    .accessibilityHidden(true)
                            })
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("couponCode.open")
                    }
                }
                metadataSection("accountCollection.coupon.validity") {
                    AccountCollectionCouponDate(label: "accountCollection.coupon.validFrom", value: coupon.startTime)
                    AccountCollectionCouponDate(label: "accountCollection.coupon.validUntil", value: coupon.endTime)
                    if AccountCollectionCoupon.calendarDay(coupon.startTime) == nil,
                       AccountCollectionCoupon.calendarDay(coupon.endTime) == nil {
                        Text("accountCollection.coupon.validityUnknown")
                    }
                }
                if let destination = shopDestination(coupon) {
                    CYGroupedCard {
                        CYCardRow(systemImage: "arrow.triangle.turn.up.right.diamond",
                                  title: "accountCollection.coupon.navigate",
                                  action: { Task { _ = await NativePlatformMapOpener().open(destination) } })
                            .accessibilityHint(Text("accountCollection.coupon.openInMaps"))
                            .accessibilityIdentifier("accountCollection.coupon.navigate")
                    }
                }
                if AccountCollectionCoupon.calendarDay(coupon.receivedTime) != nil || AccountCollectionCoupon.calendarDay(coupon.usedTime) != nil {
                    metadataSection("accountCollection.coupon.history") {
                        AccountCollectionCouponDate(label: "accountCollection.coupon.received", value: coupon.receivedTime)
                        AccountCollectionCouponDate(label: "accountCollection.coupon.used", value: coupon.usedTime)
                    }
                }
                CYGroupedCard {
                    Label {
                        if coupon.status == .unused, makeCode != nil {
                            Text("couponCode.authority")
                                .accessibilityIdentifier("accountCollection.coupon.codeAuthority")
                        } else {
                            Text("accountCollection.coupon.readOnly")
                                .accessibilityIdentifier("accountCollection.coupon.readOnly")
                        }
                    } icon: { Image(systemName:"info.circle").accessibilityHidden(true) }
                    .cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x4)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { model.schedule(request: offeredRequest, reader: reader, presentation: presentation) } label: { Label("accountCollection.refresh", systemImage: "arrow.clockwise") }
                    .disabled(model.isLoading || !reader.isAuthenticated || !reader.isConfigured)
                    .accessibilityIdentifier("accountCollection.coupon.detail.refresh")
            }
        }
        .onAppear {
            guard let permit = appearance.begin(model: model, request: offeredRequest, foreground: scenePhase == .active) else { return }
            model.schedule(request: offeredRequest, reader: reader, presentation: permit)
        }
        .onChange(of: key) { _, _ in
            guard let permit = appearance.replace(model: model, request: offeredRequest, foreground: scenePhase == .active) else { return }
            model.schedule(request: offeredRequest, reader: reader, presentation: permit)
        }
        .refreshable { await model.refresh(request: offeredRequest, reader: reader, presentation: presentation) }
        .onChange(of: scenePhase) { _, phase in
            model.setForeground(phase == .active, request: offeredRequest, reader: reader, presentation: presentation)
        }
        .onDisappear {
            appearance.end(model: model)
            if viewPresentation === appearance { viewPresentation = OwnedCouponReadViewPresentation() }
        }
    }

    /// Liquid Dark grouped section: a small header over one card, rows separated by spacing (no dividers).
    private func metadataSection<Rows: View>(_ title: LocalizedStringKey, @ViewBuilder rows: () -> Rows) -> some View {
        let content = rows()
        return VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text(title)
                .cyText(.label)
                .foregroundStyle(CYDS.Tone.text2)
                .padding(.horizontal, CYDS.Space.x4)
                .accessibilityAddTraits(.isHeader)
            CYGroupedCard {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) { content }
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func shopDestination(_ coupon: AccountCollectionCoupon) -> PlatformMapDestination? {
        guard coupon.hasShopNavigation else { return nil }
        let destination = PlatformMapDestination(name: coupon.shopName ?? coupon.shopAddress ?? "",
                                                 address: coupon.shopAddress,
                                                 latitude: coupon.shopLatitude, longitude: coupon.shopLongitude)
        return destination.hasCoordinates ? destination : nil
    }
}

/// `cy-scene-qr-coupon` body: missing / not-mine / not-started / live code / result / error voucher.
@MainActor private struct OwnedCouponLiveCodeScreen: View {
    let model: CouponCodeCoordinator
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.profileReadSignIn) private var profileSignIn
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @State private var viewPresentation = CouponCodeViewPresentation()
    @State private var qrBytesMemo = CYDecodedBytesMemo()
    private struct TaskKey: Hashable { let active: Bool; let presentationID: UUID? }
    private var signInAction: (() -> Void)? { profileSignIn ?? rootSignIn.signedOutAction(fallback: rootTabSwitch) }

    var body: some View {
        let appearance = viewPresentation
        let presentation = appearance.permit
        ScrollView {
            VStack(spacing: CYDS.Space.x4) {
                scene(presentation: presentation, appearance: appearance)
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x4)
            .frame(maxWidth: .infinity)
        }
        .privacySensitive()
        .accessibilityIdentifier("couponCode.view")
        .cyHaptic(.success, trigger: model.phase == .used, where: CYHapticTransition.turnedOn)
        .onAppear {
            guard let permit = appearance.begin(model: model) else { return }
            if scenePhase == .active {
                resume(presentation: permit, appearance: appearance)
                issue(presentation: permit, appearance: appearance)
            } else { model.pause(presentation: permit) }
        }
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
            } else {
                appearance.actionTask?.cancel(); appearance.foregroundTask?.cancel(); model.pause(presentation: presentation)
            }
        }
        .onDisappear {
            _ = appearance.end(model: model)
            if viewPresentation === appearance { viewPresentation = CouponCodeViewPresentation() }
        }
    }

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

    private func retry(presentation: CouponCodePresentationPermit?, appearance: CouponCodeViewPresentation) {
        guard let offer = model.offerRetry(presentation: presentation) else { return }
        appearance.actionTask?.cancel()
        appearance.actionTask = Task { await model.retry(permit: offer) }
    }

    @ViewBuilder private func scene(presentation: CouponCodePresentationPermit?, appearance: CouponCodeViewPresentation) -> some View {
        switch model.phase {
        case .review, .loading:
            loadingVoucher
        case .ready:
            if model.canDisplay, model.displayToken != nil || model.imageBytes?.isEmpty == false {
                readyVoucher(presentation: presentation, appearance: appearance)
            } else {
                loadingVoucher
            }
        case .waiting:
            waitingEmpty(presentation: presentation, appearance: appearance)
        case .notMine:
            CYEmptyState(systemImage: "tray", "couponCode.notMine",
                         messageIdentifier: "couponCode.notMine",
                         actionTitle: "couponCode.notMine.back",
                         actionIdentifier: "couponCode.notMine.back",
                         actionStyle: .primary,
                         action: { dismiss() })
        case .used, .expired, .invalid:
            resultCard
        case .failed:
            if model.issue == .invalid {
                unknownStatus(presentation: presentation, appearance: appearance)
            } else {
                CYErrorState(kind: .server, message: failureMessage, retryTitle: "action.retry") {
                    retry(presentation: presentation, appearance: appearance)
                }
                .accessibilityIdentifier("couponCode.failed")
            }
        case .serviceDisabled:
            CYErrorState(kind: .server, message: "couponCode.serviceDisabled.detail", retryTitle: "action.retry") {
                retry(presentation: presentation, appearance: appearance)
            }
            .accessibilityIdentifier("couponCode.serviceDisabled")
        case .unavailable:
            CYEmptyState(systemImage: "nosign", "couponCode.unavailable", messageIdentifier: "couponCode.unavailable")
        case .login:
            CYEmptyState(systemImage: "person.crop.circle", "couponCode.login",
                         messageIdentifier: "couponCode.login",
                         actionTitle: signInAction == nil ? nil : "auth.signIn",
                         actionIdentifier: "couponCode.signIn",
                         actionStyle: .primary,
                         action: signInAction)
        case .disabled:
            Text("couponCode.disabled").cyText(.body).foregroundStyle(CYDS.Tone.text2).frame(maxWidth: .infinity, alignment: .leading)
        case .paused:
            Text("couponCode.paused").cyText(.body).foregroundStyle(CYDS.Tone.text2).frame(maxWidth: .infinity, alignment: .leading)
        case .stale:
            Text("couponCode.stale").cyText(.body).foregroundStyle(CYDS.Tone.text2).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// Voucher while `qrState` is loading: spinner, then 出示给商家扫码核销. Refresh stays off until the code is ready.
    private var loadingVoucher: some View {
        VStack(spacing: CYDS.Space.x4) {
            CYSkeleton(variant: .ticket, label: "couponCode.loading")
                .accessibilityIdentifier("couponCode.loading")
            Text("couponCode.presentToMerchant")
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text2)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("couponCode.voucherHead")
        }
    }

    /// Ready voucher: code, 二维码 Ns 后自动刷新, 出示给商家扫码核销, 刷新二维码.
    /// Poll line is 核销状态暂未同步 and has no action.
    @ViewBuilder private func readyVoucher(presentation: CouponCodePresentationPermit?, appearance: CouponCodeViewPresentation) -> some View {
        codeImage
        countdown
        Text("couponCode.presentToMerchant")
            .cyText(.body)
            .foregroundStyle(CYDS.Tone.text2)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("couponCode.voucherHead")
        Button("couponCode.refresh") { retry(presentation: presentation, appearance: appearance) }
            .buttonStyle(.cy(.secondary))
            .accessibilityIdentifier("couponCode.refresh")
        if model.pollDelayed {
            Text(verbatim: ChannelCopy.text("核销状态暂未同步", "Redemption status hasn't synced yet", locale: locale))
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("couponCode.pollDelayed")
        }
    }

    @ViewBuilder private var codeImage: some View {
        if let token = model.displayToken {
            OwnedCouponLocalQRImage(token: token)
        } else if let bytes = model.imageBytes, let image = qrBytesMemo.image(for: bytes) {
            Image(uiImage: image).resizable().interpolation(.none).scaledToFit().frame(width: 240, height: 240)
                .overlay { OwnedCouponQRLogoMark() }
                .padding(CYDS.Space.x4)
                .cyQRQuietZone(cornerRadius: CYDS.Radius.inner)
                .accessibilityLabel("couponCode.image")
                .accessibilityIdentifier("couponCode.qr")
                .frame(maxWidth: .infinity)
        } else {
            OwnedCouponQRRenderFailed()
        }
    }

    @ViewBuilder private var countdown: some View {
        if model.remainingText == "—" {
            Text(verbatim: model.remainingText)
                .cyText(.meta, monospacedDigit: true)
                .foregroundStyle(CYDS.Tone.text2)
                .accessibilityLabel(Text("topic.countUnknown"))
                .accessibilityIdentifier("couponCode.remaining")
        } else {
            Text(verbatim: ChannelCopy.text("二维码 \(model.remainingText)s 后自动刷新", "Code refreshes in \(model.remainingText)s", locale: locale))
                .cyText(.meta, monospacedDigit: true)
                .foregroundStyle(CYDS.Tone.text2)
                .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
                .animation(reduceMotion ? nil : CYMotion.smooth, value: model.remainingText)
                .accessibilityAddTraits(.updatesFrequently)
                .accessibilityIdentifier("couponCode.remaining")
        }
    }

    /// `useStatus === 0 && notStarted`: 还没到可用时间 · {start} 起可用 · 重新获取.
    private func waitingEmpty(presentation: CouponCodePresentationPermit?, appearance: CouponCodeViewPresentation) -> some View {
        let day = AccountCollectionCoupon.calendarDay(model.receipt?.startTime)
        let sub = day.map { appLocalized("couponWallet.validFrom \($0)", locale: locale) }
        return CYEmptyState(systemImage: "clock", "couponCode.waiting",
                            detailVerbatim: sub,
                            messageIdentifier: "couponCode.waiting",
                            actionTitle: "couponCode.fetchAgain",
                            actionIdentifier: "couponCode.fetchAgain",
                            actionStyle: .primary) {
            retry(presentation: presentation, appearance: appearance)
        }
    }

    /// Result card. 有效期至 only when the coupon is expired and the end day was read. A missing time stays off the screen.
    private var resultCard: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                couponTitle.cyText(.cardTitle).foregroundStyle(CYDS.Tone.text)
                if let description = model.couponDescription, !description.isEmpty {
                    Text(verbatim: description).cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                }
                if model.phase == .expired, let day = AccountCollectionCoupon.calendarDay(model.endTime) {
                    Text(verbatim: appLocalized("couponWallet.validUntil \(day)", locale: locale))
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CYDS.Space.x4)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            Text(resultKey).cyText(.sectionTitle).foregroundStyle(CYDS.Tone.text).frame(maxWidth: .infinity)
            if let time = redeemedLine(model.useTime) {
                Text(verbatim: time).cyText(.meta, monospacedDigit: true).foregroundStyle(CYDS.Tone.text2).frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var couponTitle: some View {
        if let name = model.couponName, !name.isEmpty { Text(verbatim: name) }
        else { Text("accountCollection.coupon.untitled") }
    }

    private var resultKey: LocalizedStringKey {
        switch model.phase {
        case .used: return "u9cde.coupon.used"
        case .expired: return "couponCode.expired"
        default: return "couponCode.invalid"
        }
    }

    /// Else branch (`useStatus` outside 0/1/2/3): desc 正在确认券状态, error 券状态暂时无法确认，请稍后重试, then 重试.
    private func unknownStatus(presentation: CouponCodePresentationPermit?, appearance: CouponCodeViewPresentation) -> some View {
        CYEmptyState(systemImage: "exclamationmark.triangle",
                     LocalizedStringKey(ChannelCopy.text("正在确认券状态", "Checking this coupon's status", locale: locale)),
                     detail: failureMessage,
                     messageIdentifier: "couponCode.failed",
                     actionTitle: "action.retry",
                     actionIdentifier: "action.retry",
                     kind: .failure) {
            retry(presentation: presentation, appearance: appearance)
        }
    }

    /// `friendly` / parse / timeout sentences the scene writes into the voucher error.
    private var failureMessage: LocalizedStringKey {
        switch model.issue {
        case .expired:
            return LocalizedStringKey(ChannelCopy.text("二维码生成超时，请重新获取", "The QR code timed out. Get a new one.", locale: locale))
        case .invalid:
            return LocalizedStringKey(ChannelCopy.text("券状态暂时无法确认，请稍后重试", "This coupon's status can't be confirmed right now. Try again later.", locale: locale))
        case .mediaUnavailable:
            return "couponCode.renderFailed"
        default:
            return "u9cde.coupon.failed"
        }
    }

    /// `formatMinuteDots`: `YYYY.MM.DD HH:mm` when the clock parses. An unparsed clock is `''`, so the line stays off.
    private func redeemedLine(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, let minutes = chinaMinuteDots(text) else { return nil }
        if locale.language.languageCode?.identifier == "zh" { return minutes }
        let shown = LocaleDisplay.civil(text, locale: locale)
        return shown.isEmpty ? nil : shown
    }

    private func chinaMinuteDots(_ text: String) -> String? {
        guard let day = AccountCollectionCoupon.calendarDay(text) else { return nil }
        let bytes = Array(text.utf8)
        guard bytes.count >= 16, (bytes[10] == 32 || bytes[10] == 84), bytes[13] == 58,
              [11, 12, 14, 15].allSatisfy({ (48...57).contains(bytes[$0]) }) else { return nil }
        let hour = (Int(bytes[11]) - 48) * 10 + (Int(bytes[12]) - 48)
        let minute = (Int(bytes[14]) - 48) * 10 + (Int(bytes[15]) - 48)
        guard hour < 24, minute < 60 else { return nil }
        return String(format: "%@ %02d:%02d", day, hour, minute)
    }
}

@MainActor private struct OwnedCouponLocalQRImage: View {
    let token: String
    @State private var memo = CYQRCodeMemo()
    private var image: UIImage? {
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
                .overlay { OwnedCouponQRLogoMark() }
                .padding(CYDS.Space.x4)
                .cyQRQuietZone(cornerRadius: CYDS.Radius.inner)
                .accessibilityLabel("couponCode.image")
                .accessibilityIdentifier("couponCode.qr")
                .frame(maxWidth: .infinity)
        } else { OwnedCouponQRRenderFailed() }
    }
}

/// Voucher centre mark: white disc, existing logo pressed to black so it matches the code modules.
private struct OwnedCouponQRLogoMark: View {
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

/// Voucher error art plus 二维码未加载.
private struct OwnedCouponQRRenderFailed: View {
    var body: some View {
        VStack(spacing: CYDS.Space.x2) {
            MPAsset.EmptyState.noData
                .resizable()
                .scaledToFit()
                .accessibilityHidden(true)
                .frame(width: 64, height: 64)
            Text("couponCode.renderFailed").cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
        }
        .accessibilityElement(children: .combine)
        .frame(maxWidth: .infinity)
    }
}
