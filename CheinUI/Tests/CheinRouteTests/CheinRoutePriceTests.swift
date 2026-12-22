import Foundation
import Testing
@testable import CheinRoute

/// The one rule for the price of a listed route. The market is passed in, so no test changes the installed one.
@Suite struct CheinRoutePriceTests {
    @Test func inTheUSOnlyAFreeRouteShowsItsPrice() {
        #expect(CheinRoutePrice.shows(0, market: "US"))
        #expect(CheinRoutePrice.shows(1, market: "US") == false)
        #expect(CheinRoutePrice.shows(39, market: "US") == false)
        #expect(CheinRoutePrice.shows(Decimal(0), market: "US"))
        #expect(CheinRoutePrice.shows(Decimal(string: "0.5")!, market: "US") == false)
    }

    @Test func chinaAndAnUnknownMarketShowEveryPrice() {
        for market in ["CN", nil] {
            #expect(CheinRoutePrice.shows(0, market: market))
            #expect(CheinRoutePrice.shows(39, market: market))
            #expect(CheinRoutePrice.shows(Decimal(39), market: market))
        }
    }

    @Test func anEventKeepsItsPriceEverywhere() {
        for market in ["US", "CN", nil] {
            #expect(CheinRoutePrice.shows(0, isEvent: true, market: market))
            #expect(CheinRoutePrice.shows(68, isEvent: true, market: market))
        }
    }

    /// Previews, CheinHost and tests install no market: every price shows.
    @Test func withoutAnInstalledMarketEveryPriceShows() {
        #expect(CheinRoutePrice.market() == nil)
        #expect(CheinRoutePrice.shows(39))
    }
}
