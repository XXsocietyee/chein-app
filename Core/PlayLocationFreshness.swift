import Foundation

/// r17 L23 / c7-P2-3: a continuous location session can go quiet (location turned off, permission revoked,
/// indoors with no fixes). A fix older than `staleAfter` must not keep driving "next stop · X m" or the 50 m
/// highlight. Same 60 s rule as the mini program's `play-location-health.js`.
public enum PlayLocationFreshness {
    public static let staleAfter: TimeInterval = 60

    public static func isStale(measuredAt: Date?, now: Date) -> Bool {
        guard let measuredAt else { return false }
        return now.timeIntervalSince(measuredAt) > staleAfter
    }
}
