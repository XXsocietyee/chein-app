import Foundation
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// city-play: the two extra lanes the reviewed China transport admits, kept out of `AppCompositionRoot` (glue-file
/// line ceiling). Studio requests are DEBUG + TEST scope only and Release compiles `false`; the team-channel lookup is
/// TEST host only (`TestHostOnlyRouteAdmission.testHostActive`, false in Release).
enum CityPlayTransportAdmission {
    static func teamChannelRead(_ request: URLRequest, deployment: ReviewedAppDeployment, api: APIConfiguration) -> Bool {
        deployment.regional.market == .china && TestHostOnlyRouteAdmission.admitsTeamChannelRead(request, baseURL: api.baseURL)
    }

    static func studio(_ request: URLRequest, deployment: ReviewedAppDeployment, api: APIConfiguration) -> Bool {
        #if DEBUG
        return StudioRemoteAPI.isTestScope(deployment.regional, deployment.storageScope)
            && (StudioRemoteRoute.accepts(request, baseURL: api.baseURL)
                || StudioPersonalRegistration.accepts(request, configuration: api))
        #else
        return false
        #endif
    }

    /// Only the exact studio request approved here may also cross the inner reviewed transport (`studioRequest`).
    static func send(_ request: URLRequest, studio: Bool, via underlying: any HTTPTransport) async throws -> (Data, Int) {
        #if DEBUG
        if studio {
            return try await TestHostOnlyRouteAdmission.$studioRequest.withValue(request) {
                try await underlying.send(request)
            }
        }
        #endif
        return try await underlying.send(request)
    }
}
