import SwiftUI
import CheinDesign

/// Owner check 11-28 05:35 (P0): after `pay/app` returns WeChat APP params, hand them to the session's
/// WeChat SDK provider (the one self-play checkout and order lifecycle use), then read the registration once.
struct RegistrationAppPayContext {
    let isAvailable: @MainActor () -> Bool
    /// `nil`: nothing left the app (WeChat missing or too old), so the order was not started. Any answer after WeChat
    /// took the order, `.unknown` included, is a provider return.
    let launch: @MainActor (Int, [String: String]) async -> TopicSelfPlayProviderReturn?
    let readPaymentStatus: @MainActor (Int) async -> Int?
}

private struct RegistrationAppPayContextKey: EnvironmentKey {
    static let defaultValue: RegistrationAppPayContext? = nil
}

/// True while a payment that left the app has no known result (WeChat `.unconfirmed`, pay step `.outcomeUnknown`).
/// The sheet shows 支付结果待确认 only then (ui-3), never under 报名成功.
struct RegistrationPayUnknownKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

extension EnvironmentValues {
    var registrationAppPay: RegistrationAppPayContext? {
        get { self[RegistrationAppPayContextKey.self] }
        set { self[RegistrationAppPayContextKey.self] = newValue }
    }
}

/// Rows under 订单支付 once the order has pay params: opening WeChat → paid / cancelled / checking.
/// fix/1128-cn-pay P1-2: with empty `parameters` (a pay response without provider params) nothing opens; the one
/// `api/registration/info` read alone decides paid / checking. No row ever says paid without that read.
@MainActor struct RegistrationAppPayRows: View {
    @Environment(\.locale) private var locale
    @Environment(\.analyticsEventClient) private var analytics
    let context: RegistrationAppPayContext?
    let registrationID: Int
    let parameters: [String: String]
    /// Called once the server read says paid, so the host refreshes its order / registration status.
    var onSettled: (() -> Void)? = nil

    @State private var stage: RegistrationAppPayStage = .launching
    @State private var started = false
    @State private var working = false
    @State private var showsWallet = false

    private func localized(_ key: String) -> String {
        String(localized: LocalizedStringResource(String.LocalizationValue(stringLiteral: key), locale: locale))
    }

    var body: some View {
        Group {
            switch stage {
            case .launching: launchingRow
            case .paid: paidRows
            case .cancelled: cancelledRows
            case .checking: checkingRows
            case .unconfirmed: unconfirmedRows
            case .weChatUnavailable: unavailableRow
            }
        }
        .preference(key: RegistrationPayUnknownKey.self, value: stage == .unconfirmed)
        .task(id: registrationID) { await startOnce() }
        // Native audit 1224 #20: through HapticsService, so 设置 › 触感反馈 off is obeyed.
        .cyHaptic(.success, trigger: stage, where: Self.becamePaid)
        .cyHaptic(.warning, trigger: stage, where: Self.becameCancelled)
        .onChange(of: stage) { old, new in
            if Self.becamePaid(old, new) {
                onSettled?()
                trackPaymentSuccess()
            }
        }
        .cySheet(isPresented: $showsWallet) { walletSheet.cySheet(detents: [.large]) }
    }

    private static func becamePaid(_ old: RegistrationAppPayStage, _ new: RegistrationAppPayStage) -> Bool {
        new == .paid && old != .paid
    }

    private static func becameCancelled(_ old: RegistrationAppPayStage, _ new: RegistrationAppPayStage) -> Bool {
        new == .cancelled && old != .cancelled
    }

    /// `payment_success` once the registration read says paid. Registration id only: no pay params, token, phone, or address.
    private func trackPaymentSuccess() {
        guard registrationID > 0 else { return }
        MiniProgramAnalytics.track(analytics, "payment_success", bizType: "activity",
            pagePath: "/pages/activity/baoming/baoming",
            properties: ["registrationId": .integer(Int64(registrationID))],
            idempotencyKey: "payment_success_registration_\(registrationID)")
    }

    private var walletSheet: some View {
        SessionTicketWalletHost(onClose: { showsWallet = false }, focusRegistrationID: registrationID)
    }

    private var launchingRow: some View {
        HStack(spacing: 10) {
            ProgressView().controlSize(.small).tint(CheinPaper.ink2)
            Text(verbatim: localized("registration.appPay.launching"))
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("registration.pay.launching")
    }

    @ViewBuilder private var paidRows: some View {
        RegistrationPaidTicketMoment(message: Text(localized("registration.appPay.paid")))
            .accessibilityIdentifier("registration.pay.paid")
        Button {
            showsWallet = true
        } label: {
            Label(localized("registration.appPay.viewTicket"), systemImage: "ticket")
        }
        .accessibilityIdentifier("registration.pay.openTicket")
    }

    @ViewBuilder private var cancelledRows: some View {
        RegistrationPayCancelledLine(message: Text(localized("registration.appPay.cancelled")))
            .accessibilityIdentifier("registration.pay.cancelled")
        Button(localized("registration.appPay.payAgain")) {
            Task { await launch() }
        }
        .font(.chein(.body, weight: .semibold))
        .foregroundStyle(CheinPaper.ink)
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
        .buttonStyle(CheinPaperRowPress())
        .opacity(working ? 0.38 : 1)
        .disabled(working)
        .accessibilityIdentifier("registration.pay.again")
    }

    @ViewBuilder private var checkingRows: some View {
        HStack(spacing: 10) {
            ProgressView().controlSize(.small).tint(CheinPaper.ink2)
            Text(verbatim: localized("registration.appPay.checking"))
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("registration.pay.checkingResult")
        if context != nil {
            Button(localized("registration.appPay.refresh")) {
                Task { await refresh() }
            }
            .font(.chein(.body, weight: .semibold))
            .foregroundStyle(CheinPaper.ink)
            .frame(minHeight: CheinHit.minimum)
            .buttonStyle(CheinPaperRowPress())
            .disabled(working)
            .accessibilityIdentifier("registration.pay.refresh")
        }
    }

    /// MP wave2 baoming onPayFail (`paymentLaunched`): warning plus Refresh, never "Pay again".
    @ViewBuilder private var unconfirmedRows: some View {
        Label {
            Text(verbatim: localized("registration.appPay.unconfirmed"))
        } icon: {
            Image(systemName: "exclamationmark.triangle")
        }
        .font(.chein(.subhead))
        .foregroundStyle(CheinPaper.ink2)
        .accessibilityIdentifier("registration.pay.unconfirmed")
        if context != nil {
            Button(localized("registration.appPay.refresh")) {
                Task { await refresh() }
            }
            .font(.chein(.body, weight: .semibold))
            .foregroundStyle(CheinPaper.ink)
            .frame(minHeight: CheinHit.minimum)
            .buttonStyle(CheinPaperRowPress())
            .disabled(working)
            .accessibilityIdentifier("registration.pay.refresh")
        }
    }

    private var unavailableRow: some View {
        Label {
            // Same few words as the Pay with row (ui-3).
            Text(verbatim: CoreLoopCopy(locale: locale).t("未安装微信", "WeChat not installed"))
        } icon: {
            Image(systemName: "exclamationmark.triangle")
        }
        .font(.chein(.subhead))
        .foregroundStyle(CheinPaper.ink2)
        .accessibilityIdentifier("registration.pay.weChatUnavailable")
    }

    private func startOnce() async {
        guard !started else { return }
        started = true
        await launch()
    }

    private func launch() async {
        guard !working else { return }
        if parameters.isEmpty {
            // P1-2: no provider step. Read once; paid only when the server says `paymentStatus == 2`.
            stage = .checking
            await refresh()
            return
        }
        guard let context, context.isAvailable() else {
            stage = .weChatUnavailable
            return
        }
        working = true
        stage = .launching
        guard let providerReturn = await context.launch(registrationID, parameters) else {
            // Never left the app: not started, never 正在确认支付结果.
            stage = .weChatUnavailable
            working = false
            return
        }
        let id = registrationID
        let status = await RegistrationAppPayResolver.pollAfterProvider(providerReturn: providerReturn) {
            await context.readPaymentStatus(id)
        }
        stage = RegistrationAppPayResolver.stage(providerReturn: providerReturn, paymentStatus: status)
        working = false
    }

    private func refresh() async {
        guard !working, let context else { return }
        working = true
        let status = await context.readPaymentStatus(registrationID)
        stage = RegistrationAppPayResolver.refreshed(from: stage, paymentStatus: status)
        working = false
    }
}

/// Builds the WeChat hand-off from the session. WeChat opens only while the session's provider is configured
/// (payment switch on, SDK linked, build-setting identity present); otherwise `isAvailable` is false.
@MainActor enum RegistrationAppPayBridge {
    /// fix/1128-cn-pay P1-2: always built for a session, so the one status read works even when WeChat is not
    /// configured; `isAvailable` alone says whether WeChat can open.
    static func context(_ session: AppSession) -> RegistrationAppPayContext? {
        RegistrationAppPayContext(
            isAvailable: { canOpen(session.registrationPaymentProvider) },
            launch: { registrationID, parameters in
                await launch(session.registrationPaymentProvider, registrationID: registrationID, parameters: parameters)
            },
            readPaymentStatus: { registrationID in
                await session.readRegistrationPaymentStatus(registrationID: registrationID)
            }
        )
    }

    /// The WeChat row can be used only when the provider is configured and, for the WeChat SDK, WeChat is installed
    /// and new enough. Before this, `isConfigured` alone let a missing WeChat reach the pay step.
    static func canOpen(_ provider: (any TopicSelfPlayPaymentProviding)?) -> Bool {
        guard let provider, provider.isConfigured else { return false }
        if let weChat = provider as? WeChatSDKPaymentAdapter { return weChat.canOpenWeChat }
        return true
    }

    /// `nil` when nothing left the app; every answer after the hand-off stays as the provider gave it.
    static func launch(_ provider: (any TopicSelfPlayPaymentProviding)?, registrationID: Int,
                       parameters: [String: String]) async -> TopicSelfPlayProviderReturn? {
        guard let provider, provider.isConfigured else { return nil }
        if let weChat = provider as? WeChatSDKPaymentAdapter {
            return await weChat.payIfWeChatOpens(registrationID: registrationID, parameters: parameters)
        }
        return await provider.pay(registrationID: registrationID, parameters: parameters)
    }
}

/// Planning audit G-01a: a free registration lands in the wallet at once (MP baoming.js:1922-1925
/// 报名成功 · 票已放入票夹), so the result offers the same 查看门票 link as a paid one, opening the wallet
/// focused on this registration.
@MainActor struct RegistrationFreeTicketLink: View {
    @Environment(\.locale) private var locale
    let registrationID: Int
    @State private var showsWallet = false

    private func localized(_ key: String) -> String {
        String(localized: LocalizedStringResource(String.LocalizationValue(stringLiteral: key), locale: locale))
    }

    var body: some View {
        Button {
            showsWallet = true
        } label: {
            Label(localized("registration.appPay.viewTicket"), systemImage: "ticket")
        }
        .accessibilityIdentifier("registration.result.openTicket")
        .cySheet(isPresented: $showsWallet) { walletSheet.cySheet(detents: [.large]) }
    }

    private var walletSheet: some View {
        SessionTicketWalletHost(onClose: { showsWallet = false }, focusRegistrationID: registrationID)
    }
}
