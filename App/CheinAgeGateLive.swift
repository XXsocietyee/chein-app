import CheinRoute
import Foundation

/// Resolves Core `AgePolicy` for the storefront market and installs it for the CheinUI pages (`CheinAgeGate.current`).
///
/// Teen access stays off (phase 1): `AgePolicy(market:)` has no user-settable input. Turning it on is a reviewed
/// deployment configuration or server flag change (`AgePolicy(market:teenAccessEnabled:source:)`), not this file.
@MainActor enum CheinAgeGateLive {
    /// Called at launch and whenever the live session is registered (the storefront market can follow the account).
    static func install(market: RegionalMarket? = RegionalLaunchConfiguration.storefrontMarket) {
        CheinAgeGate.current = market.map { gate(AgePolicy(market: $0)) } ?? .adultsOnly
    }

    static func gate(_ policy: AgePolicy) -> CheinAgeGate {
        var allowed: [CheinAgeBand: Set<CheinAgeFeature>] = [:]
        for band in AgeBand.allCases {
            guard let uiBand = CheinAgeBand(rawValue: band.rawValue) else { continue }
            allowed[uiBand] = Set(AgeGatedFeature.allCases.compactMap { feature in
                policy.featureAllowed(feature, for: band) ? CheinAgeFeature(rawValue: feature.rawValue) : nil
            })
        }
        return CheinAgeGate(
            market: policy.market.rawValue,
            minimumAge: policy.minimumAge,
            teenAccessEnabled: policy.teenAccessEnabled,
            guardianFlowOpen: policy.guardianFlowOpen,
            declaredAgeGates: policy.declaredAgeGates,
            allowed: allowed,
            // With teen access off the sign-in gate admits adults only. With it on, the band comes from the account
            // (`age_band`); until that read exists the player is unknown, which is treated as a minor.
            viewerBand: policy.teenAccessEnabled ? .unknown : .adult
        )
    }
}
