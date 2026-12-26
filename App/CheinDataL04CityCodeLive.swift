import Foundation
import CheinRoute
import L04Passport
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// Live code source for the native `citynode-code` (CheinUI `L04CityCodeData`, std-poi-detail-1223): the same
/// `VerificationCodeCoordinator` the old `RoamCityVoucherCodeView` used (`api/verify/citynode/issue`, kind
/// `.cityVoucher`, behind `VerificationCodeApproval`). No new endpoint; the code is the server's, never made up here.
@MainActor final class L04CityCodeLive: L04CityCodeData {
    private weak var session: AppSession?

    init(session: AppSession) {
        self.session = session
    }

    /// The issue grant of this deployment for the signed-in player (`AppCompositionRoot.verificationCodeApproval`,
    /// as `makeVerificationCodeCoordinator` reads it). Without it every entry to the page stays hidden.
    var isOpen: Bool {
        guard let session, session.account != nil, let context = session.currentRuntimeDependencyContext,
              let approval = session.composition.verificationCodeApproval(context) else { return false }
        return approval.allows(.cityVoucher, context: context)
    }

    func source(poiID: Int) -> L04CityCodeSource {
        L04CityCodeSourceLive { [weak session = self.session] in
            session?.makeVerificationCodeCoordinator(target: VerificationCodeTarget(kind: .cityVoucher, id: poiID))
        }
    }
}

@MainActor final class L04CityCodeSourceLive: L04CityCodeSource {
    private let make: @MainActor () -> VerificationCodeCoordinator?
    private var coordinator: VerificationCodeCoordinator?

    init(make: @escaping @MainActor () -> VerificationCodeCoordinator?) {
        self.make = make
        coordinator = make()
    }

    private static var offline: String {
        cheinLiveIsChinese ? "网络异常，请稍后重试" : "Network error. Please try again later."
    }

    var phase: L04CityCodePhase {
        guard let coordinator else { return .signedOut }
        switch coordinator.phase {
        case .ready:
            guard let code = coordinator.displayCode else { return .loading }
            return .ready(code: code, seconds: coordinator.remainingSeconds)
        case .review, .loading, .paused:
            // A city voucher reissues by itself at expiry (`.loading`); until the new receipt validates the card waits.
            return .loading
        case .expired:
            // A receipt that arrives dead, or a phone clock set back: the coordinator holds no code and no expiry, so
            // `tick()` never asks again. The card says so with 重试 instead of waiting for ever.
            return .failed(nil)
        case .login:
            return .signedOut
        case .disabled, .invalid, .unavailable, .chooseSeat:
            return .closed
        case .failed:
            // As the mini-program: a dead connection is named, it is not the server refusing the code.
            if coordinator.failedOnNetwork { return .failed(Self.offline) }
            return .failed(coordinator.serverMessage)
        case .stale:
            return .failed(nil)
        }
    }

    /// The code service keeps the player and the grant of the moment it was made. One made before 登录 stays disabled
    /// for good, so the page said 这个核销码打不开 to a player who had just signed in: each start makes its own.
    func start() async {
        coordinator?.pause()
        coordinator = make()
        await coordinator?.present()
    }

    func tick() async {
        await coordinator?.tick()
    }

    func stop() {
        coordinator?.pause()
    }
}
