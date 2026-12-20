import Foundation

/// Live data for the native pages.
///
/// Each lane declares a protocol for the data its pages need, using the lane's own value types
/// (no `Core` types — the app compiles Core into its own target). The app registers a live
/// implementation at launch (`App/CheinData/<Lane>Live.swift`, mapping Core readers into the lane's
/// types). A lane resolves it with `CheinData.resolve(L13OrdersData.self)` and falls back to its
/// sample data when nothing is registered (previews, CheinHost, unit tests).
///
/// Release builds never fall back to samples: use `source(_:page:)` (or `showsSample(_:)` for content that has
/// no provider at all) and render the page's unavailable state for `.unavailable`.
/// Audit: docs/questify-2026/RELEASE_SAMPLE_AUDIT.md.
@MainActor
public enum CheinData {
    private static var providers: [ObjectIdentifier: Any] = [:]

    /// Readable off the main actor (routing helpers are nonisolated); written only on the main actor.
    nonisolated(unsafe) public private(set) static var liveFlag = false

    /// Pages that may still show prototype samples in a Release build. Must stay empty
    /// (Tests/ContractChecks/test_release_sample_pages.py).
    nonisolated public static let releaseSamplePages: Set<String> = []

    /// Samples are for previews, CheinHost and unit tests: Debug builds without a live session only.
    nonisolated public static var samplesAllowed: Bool {
        #if DEBUG
        return !liveFlag
        #else
        return false
        #endif
    }

    /// Whether `page` may render prototype content that no live provider backs.
    nonisolated public static func showsSample(_ page: String) -> Bool {
        samplesAllowed || releaseSamplePages.contains(page)
    }

    public static func register<T>(_ type: T.Type, _ provider: T) {
        liveFlag = true
        providers[ObjectIdentifier(type)] = provider
    }

    public static func resolve<T>(_ type: T.Type) -> T? {
        providers[ObjectIdentifier(type)] as? T
    }

    private static var unservedPages: Set<String> = []

    /// Marks a page whose backend route is not deployed for this session; entries to it stay hidden.
    public static func markUnserved(_ page: String) {
        unservedPages.insert(page)
    }

    /// False when the live session cannot serve `page`: hide the entry rather than open a page that fails.
    public static func offers(_ page: String) -> Bool { !unservedPages.contains(page) }

    /// The live provider, or whether `page` may fall back to its samples (`.sample`) or must show its
    /// unavailable state (`.unavailable`, always the case in Release).
    public static func source<T>(_ type: T.Type, page: String) -> CheinSource<T> {
        if let provider = resolve(type) { return .live(provider) }
        return showsSample(page) ? .sample : .unavailable
    }

    /// True once the app has registered at least one live provider (a signed-in or guest session).
    public static var isLive: Bool { !providers.isEmpty }

    /// Tests only.
    public static func reset() {
        providers.removeAll()
        unservedPages.removeAll()
        liveFlag = false
    }
}

public enum CheinSource<T> {
    case live(T)
    case sample
    case unavailable
}

/// Result of a live read, so pages can show their loading / empty / error states from real data.
public enum CheinLoad<Value: Sendable>: Sendable {
    case loading
    case loaded(Value)
    case empty
    case failed(message: String)
}
