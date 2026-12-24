import CheinRoute
import Foundation

// MARK: - Live data seam for `club-payout` (个人收款, wave 2)
//
// The app's `L09ClubOfficeLive` conforms in App/CheinDataL09ClubOfficePayoutLive.swift, through the same
// `PayoutReceiverBridge` calls the old `ClubPayoutReceiverView` made (`/api/club/personal-receiver/status`, bind,
// unbind). When nothing is registered the page keeps the prototype sample states.

/// The server's binding status. The page never infers a money result from it.
public struct L09PayoutStatus: Sendable, Equatable {
    /// `normal` (not linked), `bound` or `paused` — the page's own state names.
    public let state: String
    /// 平台开通后开始: the platform has not enabled payouts yet.
    public let payoutPending: Bool
    public let canUnbind: Bool

    public init(state: String, payoutPending: Bool, canUnbind: Bool) {
        self.state = state
        self.payoutPending = payoutPending
        self.canUnbind = canUnbind
    }
}

/// A bind / unbind result. `failed` carries the text to show (a known code's copy or the server's sentence; empty
/// for the page's own 绑定失败 / 解除失败).
public enum L09PayoutWrite: Sendable, Equatable {
    case done
    case failed(message: String)
}

@MainActor public protocol L09PayoutData: AnyObject {
    /// Bind and unbind need the payout area open (the old page hid both buttons otherwise).
    var l09PayoutWritesOpen: Bool { get }
    /// Bind can succeed only with the one-time WeChat code; without it 同意并绑定 / 重新绑定 are not shown.
    var l09PayoutBindOpen: Bool { get }
    /// The club whose receiver the page reads when the link names none: the first of `/api/club/settlement/mine`
    /// (the old `mine` route). `.empty` is the page's `no-club` state.
    func l09PayoutDefaultClub() async -> CheinLoad<Int>
    func l09PayoutStatus(clubID: Int) async -> CheinLoad<L09PayoutStatus>
    /// Bind needs a one-time WeChat code the native app does not have yet; without it this fails with the server
    /// code's own copy and sends nothing (as the old page).
    func l09PayoutBind(clubID: Int) async -> L09PayoutWrite
    func l09PayoutUnbind(clubID: Int) async -> L09PayoutWrite
}

enum L09PayoutLive {
    @MainActor static var data: L09PayoutData? { CheinData.resolve(L09PayoutData.self) }
}
