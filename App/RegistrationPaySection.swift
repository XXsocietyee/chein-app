import SwiftUI
import CheinDesign

/// RM-02 payment bridge behind `ReviewedAreaSwitch.moneyPayments` and `ReleaseMoneyWriteSwitch` (owner 2026-11-25: on for
/// any installed host, production included; off with no host). Single-shot only; never auto-retries.
@MainActor enum RegistrationPayBridge {
    static func paymentsOpen(_ session: AppSession) -> Bool {
        ReviewedAreaSwitch.moneyPayments(apiHost: session.regionalConfiguration?.apiConfiguration?.baseURL.host)
    }

    static func pay(_ session: AppSession,
                    registrationID: Int,
                    channel: RegistrationPayChannel = RegistrationAppPayResolver.inAppChannel,
                    readiness: RegistrationPaymentReadiness,
                    quoteUsable: Bool,
                    quoteFresh: Bool,
                    consented: Bool) async -> RegistrationPayOutcome {
        guard paymentsOpen(session),
              let configuration = session.regionalConfiguration?.apiConfiguration else {
            return .blocked(.moneyPaymentsClosed)
        }
        guard let token = session.token, AuthRequestBuilder.isValidToken(token) else {
            return .blocked(.signedOut)
        }
        let stamp = session.sessionRevision
        let transport = RegistrationPayLease(underlying: session.composition.makeTransport(),
                                             expectedHost: configuration.baseURL.host)
        let outcome = await RegistrationPayService.submit(
            configuration: configuration,
            transport: transport,
            token: token,
            registrationID: registrationID,
            readiness: readiness,
            quoteUsable: quoteUsable,
            quoteFresh: quoteFresh,
            consented: consented,
            channel: channel
        )
        if case .unauthorized = outcome {
            session.expireIfMatching(error: APIError.unauthorized, stamp: stamp, credential: token)
        }
        return outcome
    }

    /// Strict app-side transport lease for `POST /api/registration/pay` and `/pay/app`.
    struct RegistrationPayLease: HTTPTransport {
        let underlying: any HTTPTransport
        let expectedHost: String?

        func send(_ request: URLRequest) async throws -> (Data, Int) {
            guard request.httpMethod == "POST",
                  request.url?.query == nil,
                  let url = request.url,
                  let channel = [RegistrationPayChannel.standard, .app].first(where: { url.path.hasSuffix("/" + $0.rawValue) }),
                  ReviewedAreaSwitch.moneyPayments(apiHost: url.host ?? expectedHost),
                  !ReleaseMoneyWriteSwitch.blocks(channel.routePath),
                  let token = request.value(forHTTPHeaderField: "Authorization"),
                  // fix/1128-cn-pay P0-2: `RegistrationPayService` sends the canonical multipart form (`id` only);
                  // the old URL-encoded parse never matched it, so every pay was refused here.
                  ReviewedProductionFormMutationRoute.singlePositiveFormField(request, url: url, key: "id", token: token) else {
                throw APIError.notConfigured
            }
            return try await underlying.send(request)
        }
    }
}

typealias RegistrationPayExecutor = @MainActor (Int, RegistrationPayChannel, RegistrationPaymentReadiness) async -> RegistrationPayOutcome

private struct RegistrationPayExecutorKey: EnvironmentKey {
    static let defaultValue: RegistrationPayExecutor? = nil
}

extension EnvironmentValues {
    var registrationPayExecutor: RegistrationPayExecutor? {
        get { self[RegistrationPayExecutorKey.self] }
        set { self[RegistrationPayExecutorKey.self] = newValue }
    }
}

@MainActor private final class RegistrationPayViewModel: ObservableObject {
    let model = RegistrationPayModel()
    @Published private(set) var revision: UInt64 = 0

    init() {
        model.onChange = { [weak self] in self?.revision &+= 1 }
    }
}

/// Paid-registration pay section: checks `payment-readiness`, validates quote & consent, and invokes
/// `POST /api/registration/pay` at most once (never auto-retries on 410 or transient failures).
@MainActor struct RegistrationPaySection: View {
    @Environment(\.locale) private var locale
    @Environment(\.registrationPaymentReadiness) private var readinessReader
    @Environment(\.registrationPayExecutor) private var payExecutor
    /// US launch r1 / fix 11-28 P1-3: non-nil while payments are open; used only for a USD quote / order. Nil keeps the China flow.
    @Environment(\.stripePayContext) private var stripePay
    /// Owner check 11-28 05:35: the WeChat SDK hand-off for APP pay params. Nil keeps the status chip only.
    @Environment(\.registrationAppPay) private var appPay
    /// fix-1128-alipay (P0-4 / P32): the sheet's "Pay with" choice and the Alipay hand-off. Nil keeps WeChat Pay.
    @Environment(\.registrationPayMethodChoice) private var payMethodChoice
    @Environment(\.registrationAlipayPay) private var alipayPay

    let registrationID: Int
    let payableAmount: Decimal?
    let quote: RegistrationQuote?
    let quoteReceivedAt: Date?
    let consented: Bool
    let requiresFreshQuote: Bool
    let channel: RegistrationPayChannel
    let onExpiredRebuild: (() -> Void)?
    /// US r2: the order's own `currency` / `paymentChannels` (order detail has no quote). A quote wins when present.
    let orderCurrency: String?
    let orderPaymentChannels: [String]?
    /// P32: the sheet's 支付方式 choice; the pay button then reads 微信支付 ¥12.50. Nil (order detail) is WeChat Pay,
    /// the only China in-app method until Alipay is ready (fix/1128-cn-pay).
    let payMethod: RegistrationPayMethod?
    /// fix/1128-cn-pay P0-2: APP pay params the create already returned (MP baoming: create → requestPayment).
    /// Non-empty params open WeChat at once; no second `pay/app` call is made for them.
    let initialPayParams: [String: String]?
    /// fix/1128-cn-pay P1-2: the server read said paid; the host refreshes its order / registration status.
    let onSettled: (() -> Void)?
    /// fix/1128-us-pay: called once the server confirms a US order paid, so the host can read the order again.
    let onPaid: (() -> Void)?

    @StateObject private var viewModel = RegistrationPayViewModel()
    @State private var readiness: RegistrationPaymentReadiness?
    @State private var payStepMethod: RegistrationPayMethod?

    init(registrationID: Int,
         payableAmount: Decimal?,
         quote: RegistrationQuote? = nil,
         quoteReceivedAt: Date? = nil,
         consented: Bool,
         requiresFreshQuote: Bool = true,
         channel: RegistrationPayChannel = RegistrationAppPayResolver.inAppChannel,
         onExpiredRebuild: (() -> Void)? = nil,
         orderCurrency: String? = nil,
         orderPaymentChannels: [String]? = nil,
         payMethod: RegistrationPayMethod? = nil,
         initialPayParams: [String: String]? = nil,
         onSettled: (() -> Void)? = nil,
         onPaid: (() -> Void)? = nil) {
        self.registrationID = registrationID
        self.payableAmount = payableAmount
        self.quote = quote
        self.quoteReceivedAt = quoteReceivedAt
        self.consented = consented
        self.requiresFreshQuote = requiresFreshQuote
        self.channel = channel
        self.onExpiredRebuild = onExpiredRebuild
        self.orderCurrency = orderCurrency
        self.orderPaymentChannels = orderPaymentChannels
        self.payMethod = payMethod
        self.initialPayParams = initialPayParams
        self.onSettled = onSettled
        self.onPaid = onPaid
    }

    /// Quote first (registration sheet), else the order detail's own fields; nil on a China order.
    private var payCurrency: String? { quote?.currency ?? orderCurrency }
    private var payChannels: [String]? { quote?.paymentChannels ?? orderPaymentChannels }

    private var c: CoreLoopCopy { CoreLoopCopy(locale: locale) }

    /// Player copy from `Localizable` (`registration.pay.r3.*`), worded as the MP baoming page says it.
    private func s(_ key: String) -> String {
        appLocalized(String.LocalizationValue(stringLiteral: key), locale: locale)
    }

    var body: some View {
        let _ = viewModel.revision
        if showsPaySection {
            Section {
                if payExecutor == nil {
                    Label {
                        Text("paymentReadiness.closed", tableName: "PayoutReceiver")
                    } icon: {
                        Image(systemName: "lock")
                    }
                    .foregroundStyle(CYColor.textSecondary)
                    .accessibilityIdentifier("registration.pay.closed")
                    .accessibilityLabel(Text("paymentReadiness.closed", tableName: "PayoutReceiver"))
                    .accessibilityHint(Text(verbatim: s("registration.pay.r3.closed")))
                } else {
                    LabeledContent(s("registration.pay.r3.amountDue")) {
                        Text(verbatim: amountText)
                            .monospacedDigit()
                            .foregroundStyle(CYColor.textPrimary)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(Text(verbatim: s("registration.pay.r3.amountDue")))
                    .accessibilityValue(amountSpoken)
                    .accessibilityHint(Text(verbatim: payOnceHint))
                    // One "Pay with" row: the picker when Alipay is offered (below), otherwise this read-only row.
                    if !usesStripePay, !alipayOffered {
                        payWithRow
                    }
                    statusView
                    if let stripePay, usesStripe(stripePay) {
                        RegistrationStripePayRows(context: stripePay, registrationID: registrationID,
                                                  paymentChannels: payChannels,
                                                  amountText: payableAmount == nil ? nil : amountText,
                                                  consented: consented,
                                                  preferredMethod: payMethod, onPaid: onPaid)
                    } else if isUSDOrder {
                        // A USD order never goes to the China route (backend 409 STRIPE_CHANNEL_REQUIRED).
                        Text("registration.stripe.unavailable")
                            .cyText(.body)
                            .foregroundStyle(CheinPaper.ink2)
                            .accessibilityIdentifier("registration.pay.stripe.unavailable")
                    } else if canTapPay, chosenPayMethod == .alipay, let alipayPay {
                        RegistrationPayStepMethodRow(selection: payStepMethodBinding, enabled: !alipayPay.isWaiting())
                        RegistrationAlipayPayRows(context: alipayPay, registrationID: registrationID,
                                                  amountText: amountText, onExpiredRebuild: onExpiredRebuild)
                    } else if let params = pendingInitialParams {
                        RegistrationAppPayRows(context: appPay, registrationID: registrationID,
                                               parameters: params, onSettled: onSettled)
                    } else if canTapPay {
                        if alipayOffered {
                            RegistrationPayStepMethodRow(selection: payStepMethodBinding, enabled: true)
                        }
                        if weChatCanOpen {
                            CYPillButton(verbatim: weChatPayTitle, style: .primary) {
                                startPay()
                            }
                            .accessibilityIdentifier("registration.pay.submit")
                            .accessibilityLabel(Text(verbatim: weChatPayTitle))
                            .accessibilityHint(Text(verbatim: payOnceHint))
                        } else {
                            // P32: the reason is a footnote, never a disabled button used as a message.
                            Text("registration.pay.weChatNotReady")
                                .font(.footnote)
                                .foregroundStyle(CYColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("registration.pay.weChatNotReady")
                        }
                    }
                }
            } header: {
                // pq-social: the readiness read hangs on the one stable header view (runs once per order in a Form
                // section and in the registration sheet's Liquid grouped card alike).
                Text(verbatim: s("registration.pay.r3.header"))
                    .task(id: registrationID) {
                        if readiness == nil, !isUSDOrder, let readinessReader {
                            readiness = await readinessReader()
                        }
                    }
            } footer: {
                Text(verbatim: s("registration.pay.r3.footer"))
            }
        }
    }

    /// fix-1128-alipay: Alipay is a choice for this CNY order (backend `APP_ALIPAY` + the app can open Alipay).
    private var alipayOffered: Bool {
        RegistrationAlipayBridge.offered(alipayPay, paymentChannels: payChannels)
    }

    private var chosenPayMethod: RegistrationPayMethod {
        RegistrationPayMethod.effective(selection: payStepMethod ?? payMethodChoice, market: .china,
                                        applePayAvailable: false, alipayOffered: alipayOffered,
                                        paymentChannels: payChannels)
    }

    private var payStepMethodBinding: Binding<RegistrationPayMethod> {
        Binding(get: { chosenPayMethod }, set: { payStepMethod = $0 })
    }

    /// P32: the button names the method ("Pay ¥12.50 with WeChat Pay").
    private var weChatPayTitle: String {
        RegistrationAlipayBridge.payButtonTitle(.wechatPay, amountText: amountText, locale: locale)
    }

    /// Fix 11-28 P1-3: a USD quote / order listing `APPLE_PAY` / `APP_STRIPE`, whatever the storefront market.
    /// China (CNY) quotes never match and keep WeChat Pay / Alipay.
    private func usesStripe(_ context: StripePayContext) -> Bool {
        StripePayEligibility.applies(currency: payCurrency, paymentChannels: payChannels)
    }

    /// The quote / order is USD: Stripe only, readiness from its channels (the WeChat probe does not apply).
    private var isUSDOrder: Bool {
        StripePayEligibility.isUSDOrder(currency: payCurrency, paymentChannels: payChannels)
    }

    /// The readiness shown above the button: the order's Stripe channels for USD, else the WeChat probe.
    private var shownReadiness: RegistrationPaymentReadiness? {
        StripePayEligibility.readiness(currency: payCurrency, paymentChannels: payChannels) ?? readiness
    }

    private var usesStripePay: Bool {
        guard let stripePay else { return false }
        return usesStripe(stripePay)
    }

    /// The China in-app method shown on the row and the button: the sheet's choice, else WeChat Pay.
    private var shownPayMethod: RegistrationPayMethod { payMethod ?? .wechatPay }

    /// P32: ONE "Pay with" row showing the chosen method, plain text as in `RegistrationPayMethodSection`.
    private var payWithRow: some View {
        LabeledContent {
            Text(verbatim: c.t(shownPayMethod.names.zh, shownPayMethod.names.en))
                .foregroundStyle(CYColor.textPrimary)
        } label: {
            Text("registration.pay.payWith")
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("registration.pay.payWith")
    }

    /// Create-returned params open WeChat once, until this section has made its own `pay/app` attempt.
    private var pendingInitialParams: [String: String]? {
        guard let initialPayParams, !initialPayParams.isEmpty,
              !viewModel.model.isLocked(registrationID: registrationID) else { return nil }
        return initialPayParams
    }

    /// A host without the WeChat hand-off (design fixtures) keeps the button; a session says whether WeChat opens.
    private var weChatCanOpen: Bool {
        guard let appPay else { return true }
        return appPay.isAvailable()
    }

    private func startPay() {
        Task { @MainActor in
            await viewModel.model.pay(
                registrationID: registrationID,
                paymentsOpen: true,
                readiness: readiness,
                readinessReader: { await readAndStoreReadiness() },
                quote: quote,
                quoteReceivedAt: quoteReceivedAt,
                consented: consented,
                requiresFreshQuote: requiresFreshQuote,
                channel: channel,
                executor: payExecutor
            )
        }
    }

    private func readAndStoreReadiness() async -> RegistrationPaymentReadiness? {
        let value = await readinessReader?()
        readiness = value
        return value
    }

    /// A missing amount stays on screen as an em dash. A decoded zero stays off this section.
    private var showsPaySection: Bool {
        // Owner 2026-12-01 (v1 without IAP): no pay step is built while payment is closed, not even a locked one.
        guard ReleaseMoneyWriteSwitch.paymentEnabled else { return false }
        guard registrationID > 0 else { return false }
        guard let payableAmount else { return true }
        return payableAmount > .zero
    }

    private var amountText: String {
        // US r2: the order currency picks the symbol; a backend without `currency` is the China one (MP shows ¥).
        RegistrationUIMoney.display(payableAmount, locale: locale,
                                    currencyCode: payCurrency ?? RegistrationUIMoney.yuanCurrencyCode) ?? "—"
    }

    /// A missing amount is drawn as "—"; VoiceOver says "Unknown" / "未知", not "dash".
    private var amountSpoken: Text {
        payableAmount == nil ? Text("growth.unknownValue") : Text(verbatim: amountText)
    }

    /// P32: the button is the payment method plus the total; without a known amount it stays 立即支付.
    private var payButtonTitle: String {
        let method = shownPayMethod
        guard let total = RegistrationUIMoney.display(payableAmount, locale: locale,
                                                      currencyCode: payCurrency ?? RegistrationUIMoney.yuanCurrencyCode) else {
            return s("registration.pay.r3.payNow")
        }
        let title = method.payTitle(amount: total)
        return c.t(title.zh, title.en)
    }

    private var payOnceHint: String {
        s("registration.pay.r3.hint")
    }

    private var canTapPay: Bool {
        guard !viewModel.model.isLocked(registrationID: registrationID) else { return false }
        switch viewModel.model.outcome {
        case .checkingReadiness, .paying, .paidOrParametersReceived, .expiredNeedsRebuild:
            return false
        case .idle, .blocked, .rejected, .unauthorized, .outcomeUnknown:
            return true
        }
    }

    @ViewBuilder private var statusView: some View {
        switch viewModel.model.outcome {
        case .idle:
            if let readiness = shownReadiness, !readiness.ready, !isUSDOrder {
                // ui-3: no server sentence on screen; one fixed line.
                Text(verbatim: s("registration.pay.r3.unavailable"))
                    .cyText(.body)
                    .foregroundStyle(CheinPaper.ink2)
                    .accessibilityIdentifier("registration.pay.notReady")
            }
        case .checkingReadiness:
            HStack(spacing: CYSpacing.sm) {
                ProgressView()
                Text("paymentReadiness.checking", tableName: "PayoutReceiver")
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("registration.pay.checking")
        case .paying:
            HStack(spacing: CYSpacing.sm) {
                ProgressView()
                Text(verbatim: s("registration.pay.r3.starting"))
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("registration.pay.submitting")
        case .blocked(let reason, let message):
            // A refusal says why (ui-3 review 12-24): the server's sentence, else the fixed copy.
            Text(verbatim: Self.sentence(message) ?? blockedCopy(reason))
                .cyText(.body)
                .foregroundStyle(CheinPaper.ink2)
                .accessibilityIdentifier("registration.pay.blocked")
        case .paidOrParametersReceived(let response):
            // P1-2: with or without provider params, the stage comes from one `api/registration/info` read.
            RegistrationAppPayRows(context: appPay, registrationID: response.registrationID,
                                   parameters: response.payParams ?? [:], onSettled: onSettled)
        case .expiredNeedsRebuild:
            VStack(alignment: .leading, spacing: CYSpacing.sm) {
                Text(verbatim: s("registration.pay.r3.quoteStale"))
                    .cyText(.body)
                    .foregroundStyle(CheinPaper.ink2)
                    .accessibilityIdentifier("registration.pay.expired")
                if let onExpiredRebuild {
                    CYPillButton(verbatim: s("registration.pay.r3.newOrder"), style: .secondary) {
                        onExpiredRebuild()
                    }
                    .accessibilityIdentifier("registration.pay.rebuild")
                }
            }
        case .rejected(_, let message):
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                Text(verbatim: Self.sentence(message) ?? s("registration.pay.r3.unavailable"))
                    .cyText(.body)
                    .foregroundStyle(CheinPaper.ink2)
                    .accessibilityIdentifier("registration.pay.rejected")
                if let row = RequestReferenceRow(pathFragment: "/api/registration/pay") { row }
            }
        case .unauthorized:
            Text(verbatim: s("registration.pay.r3.sessionExpired"))
                .cyText(.body)
                .foregroundStyle(CheinPaper.ink2)
        case .outcomeUnknown:
            // Unknown: one line that never invites a second payment; 刷新 / 查看订单 stay on the sheet.
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                Text(verbatim: s("registration.pay.r3.unknown"))
                    .cyText(.body)
                    .foregroundStyle(CheinPaper.ink2)
                    .accessibilityIdentifier("registration.pay.unknown")
                if let row = RequestReferenceRow(pathFragment: "/api/registration/pay") { row }
            }
            .preference(key: RegistrationPayUnknownKey.self, value: true)
        }
    }

    /// A non-empty server sentence of a refusal; nil falls back to the fixed copy.
    static func sentence(_ message: String?) -> String? {
        guard let text = message?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }

    private func blockedCopy(_ reason: RegistrationPayBlockReason) -> String {
        switch reason {
        case .moneyPaymentsClosed: return s("registration.pay.r3.closed")
        case .signedOut: return s("registration.pay.r3.signedOut")
        case .notReady: return s("registration.pay.r3.unavailable")
        case .quoteUnavailable: return s("registration.pay.r3.quoteUnavailable")
        case .quoteStale: return s("registration.pay.r3.quoteStale")
        case .missingConsent: return s("registration.pay.r3.consent")
        case .invalidRegistrationID: return s("registration.pay.r3.invalidRegistration")
        case .alreadyAttempted: return s("registration.pay.r3.pending")
        }
    }
}
