import CheinRoute
import Foundation

/// O1-1224: the 开始漫游 route list, read once ahead of time so the page opens on the form instead of the skeleton.
/// The app warms it at launch (`L03RoamLive.prefetchStart()`); roam-start takes the warm result, or waits on the read
/// already in flight, and refreshes it when it is older than `ttl`. Live only: without a provider nothing is read.
@MainActor
enum L03StartPrefetch {
    static let ttl: TimeInterval = 300

    private static var cached: (at: Date, value: CheinLoad<[L03LiveRoute]>)?
    private static var inFlight: Task<CheinLoad<[L03LiveRoute]>, Never>?

    /// A fresh loaded result, if any (no request).
    static var warm: CheinLoad<[L03LiveRoute]>? {
        guard let cached, Date().timeIntervalSince(cached.at) < ttl else { return nil }
        if case .loaded = cached.value { return cached.value }
        return nil
    }

    /// Drops the cached list and any read in flight (account change: the list belongs to the signed-in account).
    static func reset() {
        inFlight?.cancel()
        inFlight = nil
        cached = nil
    }

    /// Starts the read when signed in and nothing fresh is cached or in flight.
    static func start() {
        guard let data = L03Wire.data, data.isSignedIn, warm == nil, inFlight == nil else { return }
        inFlight = Task { @MainActor in
            let result = await data.officialRoutes()
            // A reset (account change) cancelled this read: leave the newer state alone.
            guard !Task.isCancelled else { return result }
            if case .loaded = result { cached = (Date(), result) }
            inFlight = nil
            return result
        }
    }

    /// The warm result, else the read in flight, else a new read.
    static func routes() async -> CheinLoad<[L03LiveRoute]> {
        if let warm { return warm }
        start()
        if let inFlight { return await inFlight.value }
        guard let data = L03Wire.data else { return .failed(message: "") }
        return await data.officialRoutes()
    }
}

public extension L03RoamLive {
    /// Warm the 开始漫游 route list (no-op without a live provider or when signed out).
    @MainActor static func prefetchStart() { L03StartPrefetch.start() }

    /// Forget the warm list (call when the signed-in account changes), then warm it again for the new account.
    @MainActor static func resetStartPrefetch() {
        L03StartPrefetch.reset()
        L03StartPrefetch.start()
    }
}
