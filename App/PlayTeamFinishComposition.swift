import Foundation

/// U08-02 and the TEAM backpack client. Built beside `AppSession.swift` so that file does not grow.
@MainActor extension AppSession {
    func playFinishRouteReader() -> ProductionPlayFinishRouteReader? {
        guard let api = regionalConfiguration?.apiConfiguration else { return nil }
        let service = PlayExperienceService(configuration: api, transport: runtimeHTTPTransport, enabled: [.reads])
        return ProductionPlayFinishRouteReader(service: service, token: { [weak self] in self?.token })
    }

    /// Server flag `finishNearbyRoute`. Missing, refused, or false stays off, so the card is not shown.
    func finishNearbyRouteEnabled() async -> Bool {
        guard let api = regionalConfiguration?.apiConfiguration,
              currentRuntimeDependencyContext?.market == .china,
              ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/config/features"),
              let captured = token, AuthRequestBuilder.isValidToken(captured) else { return false }
        let reader = LaunchFeatureFlagsReader(configuration: api, transport: runtimeHTTPTransport, approved: true,
                                              currentIdentity: { captured })
        guard case .loaded(let flags) = await reader.load(token: captured) else { return false }
        return flags.isOn("finishNearbyRoute")
    }

    /// r17-L12 server flag `finishNextRoute`: default on, so the finish-page 「下一条路线」 card (run report
    /// `nextRoute`) shows unless the server sends an exact `false`. A refused or failed flag read keeps it on,
    /// exactly as the mini-program, whose `app.globalData.features` is empty after a failed read.
    func finishNextRouteEnabled() async -> Bool {
        guard let api = regionalConfiguration?.apiConfiguration,
              ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/config/features") else { return true }
        let captured = token.flatMap { AuthRequestBuilder.isValidToken($0) ? $0 : nil }
        let reader = LaunchFeatureFlagsReader(configuration: api, transport: runtimeHTTPTransport, approved: true,
                                              currentIdentity: { captured })
        return PlayFinishNextRouteGate.allows(await reader.load(token: captured))
    }

    func playTeamBackpack(activityID: Int) -> PlayTeamBackpackCoordinator? {
        guard activityID > 0, let api = regionalConfiguration?.apiConfiguration else { return nil }
        let service = PlayExperienceService(configuration: api, transport: runtimeHTTPTransport, enabled: [.reads, .playerCommands])
        let token: @MainActor () -> String? = { [weak self] in self?.token }
        return PlayTeamBackpackCoordinator(activityID: activityID,
                                           reader: PlayTeamBackpackHTTP(service: service, token: token),
                                           client: PlayTeamItemCommandClient(service: service),
                                           token: token)
    }
}
