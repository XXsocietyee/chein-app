import CheinRoute
import Foundation
import L09ClubOffice

/// Live `club-payout` (个人收款) for lane L09ClubOffice: the same `PayoutReceiverBridge` calls the old
/// `ClubPayoutReceiverView` made — `settlementClubs` (club fallback), `receiverStatus`, `bind`, `unbind`.
/// Bind and unbind ride the payout area (`PayoutReceiverBridge.payoutOpen`, enforced again by the bridge's lease);
/// bind sends nothing without the WeChat one-time code, exactly as the old page.
extension L09ClubOfficeLive: L09PayoutData {
    var l09PayoutWritesOpen: Bool {
        guard let session else { return false }
        return PayoutReceiverBridge.payoutOpen(session)
    }

    var l09PayoutBindOpen: Bool { l09PayoutWritesOpen && PayoutReceiverBridge.weChatCode != nil }

    func l09PayoutDefaultClub() async -> CheinLoad<Int> {
        guard let session else { return .failed(message: "") }
        do {
            let clubs: [PayoutSettlementClub] = try await PayoutReceiverBridge.call(session) { service, token in
                try await service.settlementClubs(token: token)
            }
            guard let first = clubs.first else { return .empty }
            return .loaded(first.id)
        } catch {
            return Self.l09PayoutFailure(error)
        }
    }

    func l09PayoutStatus(clubID: Int) async -> CheinLoad<L09PayoutStatus> {
        guard let session else { return .failed(message: "") }
        do {
            let status: ClubPayoutReceiverStatus = try await PayoutReceiverBridge.call(session) { service, token in
                try await service.receiverStatus(clubID: clubID, token: token)
            }
            let state: String
            switch status.pageState {
            case .unbound: state = "normal"
            case .bound: state = "bound"
            case .paused: state = "paused"
            }
            return .loaded(L09PayoutStatus(state: state, payoutPending: status.payoutPending, canUnbind: status.canUnbind))
        } catch {
            return Self.l09PayoutFailure(error)
        }
    }

    func l09PayoutBind(clubID: Int) async -> L09PayoutWrite {
        guard let session, PayoutReceiverBridge.payoutOpen(session) else { return .failed(message: "") }
        guard let provider = PayoutReceiverBridge.weChatCode, let code = await provider(), !code.isEmpty else {
            return Self.l09PayoutWriteFailure(PayoutReceiverIssue.rejected(code: "WECHAT_MINI_IDENTITY_REQUIRED", message: nil))
        }
        do {
            try await PayoutReceiverBridge.call(session) { service, token in
                try await service.bind(clubID: clubID, jsCode: code, token: token)
            }
            return .done
        } catch {
            return Self.l09PayoutWriteFailure(error)
        }
    }

    func l09PayoutUnbind(clubID: Int) async -> L09PayoutWrite {
        guard let session, PayoutReceiverBridge.payoutOpen(session) else { return .failed(message: "") }
        do {
            try await PayoutReceiverBridge.call(session) { service, token in
                try await service.unbind(clubID: clubID, token: token)
            }
            return .done
        } catch {
            return Self.l09PayoutWriteFailure(error)
        }
    }

    // MARK: mapping

    /// A missing club (`CLUB_REQUIRED`) is the page's missing-param state; everything else is its error state.
    private static func l09PayoutFailure<Value: Sendable>(_ error: Error) -> CheinLoad<Value> {
        if error is URLError { return .failed(message: L09LoadMessage.offline) }
        guard let issue = error as? PayoutReceiverIssue else { return .failed(message: "") }
        if issue == .network { return .failed(message: L09LoadMessage.offline) }
        if case .rejected(let code, _) = issue, code == "CLUB_REQUIRED" { return .failed(message: L09LoadMessage.missingParam) }
        if let key = issue.codeKey { return .failed(message: payoutText(key, Locale.current)) }
        return .failed(message: issue.serverSentence ?? "")
    }

    private static func l09PayoutWriteFailure(_ error: Error) -> L09PayoutWrite {
        guard let issue = error as? PayoutReceiverIssue else { return .failed(message: "") }
        if let key = issue.codeKey { return .failed(message: payoutText(key, Locale.current)) }
        return .failed(message: issue.serverSentence ?? "")
    }
}
