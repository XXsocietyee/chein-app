import CheinApp
import Foundation
#if canImport(QuestifyCore)
import QuestifyCore
#endif

extension AppSession {
    /// Owner 11-28 04:30: phone sign-in for both markets. CN keeps its +86 page; the US shows the +1 page only
    /// once the deployment verified `.internationalPhone` (P27: a gated channel renders nothing).
    var supportsPhoneSignIn: Bool { phoneSignInCountry != nil }

    /// The one country the sign-in page offers; nil shows no phone option. The shipped US storefront runs on the China
    /// deployment, so the storefront decides which form is offered and the deployment whether it can be used.
    var phoneSignInCountry: PhoneCountryCode? {
        PhoneSignInOffer.country(storefront: RegionalLaunchConfiguration.storefrontMarket, deployment: operationalMarket,
                                 internationalPhone: regionalConfiguration?.canUseInternationalPhone == true)
    }
}

extension PhoneCountryCode {
    /// The sign-in page's phone form for this country, with Core's own formatting.
    var loginRegion: CheinLoginPhoneRegion {
        switch self {
        case .china: .mainlandChina
        case .unitedStates: .unitedStates(typing: { PhoneCountryCode.unitedStates.fieldText($0) })
        }
    }
}
