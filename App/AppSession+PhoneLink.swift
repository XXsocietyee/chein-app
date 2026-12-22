import CheinRoute
import Foundation

/// Phone linking for the signed-in member (chengyin `docs/api/account-link.md`, storyboard 1222).
/// Kept out of AppSession.swift, which is line-ratcheted.
extension AppSession {
    /// Without a reviewed China deployment there is no service, and the flow offers nothing.
    func makePhoneLinkFlow(auth: AuthChannelService?) -> AccountPhoneLinkFlow {
        var service: AccountPhoneLinkService?
        if let auth, regionalConfiguration?.market == .china, let api = regionalConfiguration?.apiConfiguration {
            service = AccountPhoneLinkService(configuration: api, transport: runtimeHTTPTransport, auth: auth)
        }
        return AccountPhoneLinkFlow(
            service: service,
            session: { [weak self] in self?.authChannelSnapshot ?? AuthChannelSessionSnapshot(epoch: 0, accountID: nil, isBusy: true) },
            token: { [weak self] in self?.token },
            commit: { [weak self] result, expected in
                guard let self, let old = expected.accountID else { return false }
                let saved = try self.commitNewSession(result, expected: expected)
                // The block list on this device belongs to the member who made it (same rule as signing out).
                if saved, old != result.account.id {
                    CheinBlocked.shared.replace([])
                    // Story drafts, re-test plans and place checks that were never sent stay reachable.
                    JoinedAccountLocalWork.move(from: old, to: result.account.id)
                }
                return saved
            },
            onSignInExpired: { [weak self] in self?.expireIfCurrentCredential($0) }
        )
    }

    /// Off unless `POST /api/config/features` sends `accountLink: true` for this member. `ACCOUNT_LINK_DISABLED` counts as off too.
    func phoneLinkOffered() async -> Bool {
        guard account != nil, phoneLinkFlow.isAvailable else { return false }
        return await platformTelemetryFlags().isOn(AccountPhoneLinkContract.featureFlagKey) && phoneLinkFlow.isAvailable
    }
}
