import Foundation

/// What the registration pay step shows after `POST /api/registration/pay/app` returned WeChat APP params
/// (MP baoming → `wx.requestPayment`; in the app the WeChat SDK). A provider return never means paid on its own:
/// only an `api/registration/info` read after it (`paymentStatus == 2`) does, polled like the MP payment verifier.
public enum RegistrationAppPayStage: Equatable, Sendable {
    /// WeChat is opening (or the player has not come back yet).
    case launching
    /// `paymentStatus == 2` on the readback: the ticket is in the wallet.
    case paid
    /// The player cancelled in WeChat, or WeChat refused the order. "Pay again" re-opens WeChat with the same params.
    case cancelled
    /// MP wave2 8b8012f4: WeChat opened and then failed without a user cancel. The player may have been charged,
    /// so no "Pay again": 「支付结果未确认，请到订单查看，勿重复支付」 with Refresh.
    case unconfirmed
    /// The provider answered but the readback is not paid yet (or failed): "Checking payment…" with Refresh.
    case checking
    /// No WeChat SDK provider (not installed, not configured, or money writes closed).
    case weChatUnavailable
}

public enum RegistrationAppPayResolver {
    /// Matches the sheet's `snapshot.paymentStatus != 2` pay gate.
    public static let paidStatus = 2

    /// The registration was paid, whatever the provider said.
    public static func isPaid(_ paymentStatus: Int?) -> Bool { paymentStatus == paidStatus }

    /// The readback (polled by `pollAfterProvider`) after the provider returns decides the stage.
    public static func stage(providerReturn: TopicSelfPlayProviderReturn, paymentStatus: Int?) -> RegistrationAppPayStage {
        if isPaid(paymentStatus) { return .paid }
        switch providerReturn {
        case .cancelled: return .cancelled
        case .failed: return .unconfirmed
        case .returned, .unknown: return .checking
        }
    }

    /// MP `utils/checkout/payment-verifier.js` after `wx.requestPayment` success: the paid flag only lands when
    /// WeChat's server callback reaches the backend, so re-read every `interval` until paid or the `window` closes.
    /// Only a provider `.returned`/`.unknown` polls; a cancel/failure keeps the single read. Returns the last status.
    @MainActor public static func pollAfterProvider(
        providerReturn: TopicSelfPlayProviderReturn,
        interval: TimeInterval = 1.5, window: TimeInterval = 20,
        now: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
        sleep: @escaping (TimeInterval) async throws -> Void = { try await Task.sleep(nanoseconds: UInt64($0 * 1_000_000_000)) },
        read: () async -> Int?
    ) async -> Int? {
        let started = now()
        var status = await read()
        switch providerReturn { case .cancelled, .failed: return status; case .returned, .unknown: break }
        while !isPaid(status), !Task.isCancelled {
            let left = window - (now() - started)
            guard left > 0 else { break }
            do { try await sleep(min(interval, left)) } catch { break }
            guard !Task.isCancelled, now() - started < window else { break }
            status = await read()
        }
        return status
    }

    /// A manual Refresh read: paid wins, otherwise the player keeps the "Checking payment…" row.
    public static func refreshed(paymentStatus: Int?) -> RegistrationAppPayStage {
        isPaid(paymentStatus) ? .paid : .checking
    }

    /// A Refresh from the unconfirmed line keeps the warning (and still no "Pay again") until the server says paid.
    public static func refreshed(from current: RegistrationAppPayStage, paymentStatus: Int?) -> RegistrationAppPayStage {
        if isPaid(paymentStatus) { return .paid }
        return current == .unconfirmed ? .unconfirmed : .checking
    }

    /// Every in-app pay goes through the APP route (WeChat open-platform prepay), never the MP JSAPI one.
    public static let inAppChannel: RegistrationPayChannel = .app
}
