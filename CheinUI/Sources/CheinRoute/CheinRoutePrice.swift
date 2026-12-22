/// Whether a row or card that lists a route shows its price. The one rule for every list of routes, in CheinUI and in
/// the app: in the US a route shows "Free" or no price at all; everywhere else, and for real events, nothing changes.
public enum CheinRoutePrice {
    /// The player's market ("CN" / "US"), nil while it is unknown. The app installs its own answer at launch
    /// (`RegionalLaunchConfiguration.storefrontMarket`), read again on every call because it can follow the account.
    nonisolated(unsafe) public static var market: @Sendable () -> String? = { nil }

    /// `isEvent`: a sign-up for an event at a place and time, not a route.
    public static func shows<Price: Comparable & ExpressibleByIntegerLiteral>(_ price: Price, isEvent: Bool = false,
                                                                              market: String?) -> Bool {
        isEvent || market != "US" || price <= 0
    }

    public static func shows<Price: Comparable & ExpressibleByIntegerLiteral>(_ price: Price, isEvent: Bool = false) -> Bool {
        shows(price, isEvent: isEvent, market: market())
    }
}
