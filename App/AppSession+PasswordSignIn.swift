import Foundation

/// Phone number and password (chengyin `docs/api/password-sign-in.md`). The sign-in itself runs in `authChannels`, on the
/// code sign-in's path. Kept out of AppSession.swift, which is line-ratcheted.
extension AppSession {
    /// An answer that may replace the token is on its way, so a 401 to an unrelated request must not sign the member out.
    var replacesCredential: Bool { phoneLinkFlow.holdsCredential || loginPasswordFlow.holdsCredential }

    /// Before sign-in: may the phone page offer the password? Off unless `POST /api/config/features`, read without a
    /// session, sends an exact `passwordSignIn: true`. Any failure is off.
    func passwordSignInOffered() async -> Bool {
        guard account == nil, let regionalConfiguration, regionalConfiguration.market == .china, regionalConfiguration.canUseDomesticChinaPhone,
              let api = regionalConfiguration.apiConfiguration else { return false }
        let routes = [api.baseURL.appendingPathComponent(LaunchFeatureFlagsReader.path), api.url(for: .phonePassword)]
        let approved = routes.allSatisfy {
            !ChinaReviewedRouteCapability.targetsChinaProduction($0) || ChinaReviewedRouteCapability.admitsChinaProductionCall($0)
        }
        let reader = LaunchFeatureFlagsReader(configuration: api, transport: composition.makeTransport(), approved: approved,
                                              currentIdentity: { nil })
        guard case .loaded(let flags) = await reader.load(token: nil), account == nil else { return false }
        return flags.isOn(PasswordSignInContract.featureFlagKey)
    }

    /// Without a reviewed China deployment there is no service, and Settings shows no row.
    func makeLoginPasswordFlow() -> LoginPasswordFlow {
        var service: LoginPasswordService?
        if let regionalConfiguration, regionalConfiguration.market == .china, regionalConfiguration.canUseDomesticChinaPhone,
           let api = regionalConfiguration.apiConfiguration {
            service = LoginPasswordService(configuration: api, transport: runtimeHTTPTransport)
        }
        return LoginPasswordFlow(
            service: service,
            session: { [weak self] in self?.authChannelSnapshot ?? AuthChannelSessionSnapshot(epoch: 0, accountID: nil, isBusy: true) },
            token: { [weak self] in self?.token },
            account: { [weak self] in self?.account },
            commit: { [weak self] result, expected in
                guard let self else { return false }
                return try self.commitNewSession(result, expected: expected)
            },
            onSignInExpired: { [weak self] in self?.expireIfCurrentCredential($0) }
        )
    }

    /// The Settings row. nil hides it: the flag is off, the server says no, or it cannot be read.
    func loginPasswordStatus() async -> LoginPasswordStatus? {
        guard account != nil, loginPasswordFlow.isAvailable,
              await platformTelemetryFlags().isOn(PasswordSignInContract.featureFlagKey),
              let status = await loginPasswordFlow.status(), status.isOffered else { return nil }
        return status
    }
}
