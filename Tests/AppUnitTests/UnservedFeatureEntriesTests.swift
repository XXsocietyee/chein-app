import CheinRoute
import Foundation
import Testing
@testable import Questify

// 1.0: entries to features the server does not serve (CheinUnservedFeature). The switch is passed in as a value, so
// each decision is checked both hidden (every Release build) and shown (Debug with --show-unserved-features).

@Test func gatedValueIsKeptOnlyWhenShown() {
    #expect(UnservedFeatureEntries.gated(Optional(7), shown: true) == 7)
    #expect(UnservedFeatureEntries.gated(Optional(7), shown: false) == nil)
    #expect(UnservedFeatureEntries.gated(Optional<Int>.none, shown: true) == nil)
}

@Test func gatedDestinationIsDroppedWhenHidden() {
    let destination: (() -> String)? = { "territory" }
    let kept = UnservedFeatureEntries.gated(destination, shown: true).map { open in open() }
    #expect(kept == "territory")
    let hidden = UnservedFeatureEntries.gated(destination, shown: false)
    #expect(hidden.map { _ in true } == nil)
}

@Test func notificationPlaceOpensTheBoardOnlyWhenShown() {
    #expect(UnservedFeatureEntries.territoryID("t-41", shown: true) == "t-41")
    #expect(UnservedFeatureEntries.territoryID("t-41", shown: false).isEmpty)
    #expect(UnservedFeatureEntries.territoryID("", shown: true).isEmpty)
}

@Test func hiddenTerritoryNoticeStillLandsOnTheRoamTab() {
    let request = NotificationTapPage.request(userInfo: [CityNotifications.territoryKey: "t-41", "page": "pages/roam/index"], action: nil)
    #expect(request.page == NotificationTapPage.roam)
}

@Test func bundleRowsMasterServesStayEitherWay() {
    let served: [BundleCommerceEntry] = [.orderStatus, .refundQuote, .cancel, .exitSwap, .review]
    for entry in served {
        #expect(UnservedFeatureEntries.showsBundleEntry(entry, shown: false))
        #expect(UnservedFeatureEntries.showsBundleEntry(entry, shown: true))
    }
}

@Test func bundleMoneyExtrasFollowTheSwitch() {
    let extras: [BundleCommerceEntry] = [.shelf, .voucher, .transfer, .renewal, .appeal]
    for entry in extras {
        #expect(UnservedFeatureEntries.showsBundleEntry(entry, shown: false) == false)
        #expect(UnservedFeatureEntries.showsBundleEntry(entry, shown: true))
    }
    #expect(Set(extras).union([.orderStatus, .refundQuote, .cancel, .exitSwap, .review]) == Set(BundleCommerceEntry.allCases))
}

@MainActor @Test func bundleHubOnAFixtureHostKeepsOnlyServedRowsWhenHidden() throws {
    let fixture = try #require(URL(string: "https://example.test"))
    let hidden = BundleCommerceCatalog.visible(baseURL: fixture, capabilityAvailable: true, moneyExtrasShown: false)
    #expect(hidden == [.orderStatus, .refundQuote, .cancel, .exitSwap, .review])
    let shown = BundleCommerceCatalog.visible(baseURL: fixture, capabilityAvailable: true, moneyExtrasShown: true)
    #expect(shown == BundleCommerceEntry.allCases.filter { $0 != .renewal })
}
