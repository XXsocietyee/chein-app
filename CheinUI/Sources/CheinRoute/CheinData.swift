import Foundation

/// Live data for the native pages.
///
/// Each lane declares a protocol for the data its pages need, using the lane's own value types
/// (no `Core` types — the app compiles Core into its own target). The app registers a live
/// implementation at launch (`App/CheinData/<Lane>Live.swift`, mapping Core readers into the lane's
/// types). A lane resolves it with `CheinData.resolve(L13OrdersData.self)` and falls back to its
/// sample data when nothing is registered (previews, CheinHost, unit tests).
@MainActor
public enum CheinData {
    private static var providers: [ObjectIdentifier: Any] = [:]

    /// Readable off the main actor (routing helpers are nonisolated); written only on the main actor.
    nonisolated(unsafe) public private(set) static var liveFlag = false

    public static func register<T>(_ type: T.Type, _ provider: T) {
        liveFlag = true
        providers[ObjectIdentifier(type)] = provider
    }

    public static func resolve<T>(_ type: T.Type) -> T? {
        providers[ObjectIdentifier(type)] as? T
    }

    /// True once the app has registered at least one live provider (a signed-in or guest session).
    public static var isLive: Bool { !providers.isEmpty }

    /// Tests only.
    public static func reset() {
        providers.removeAll()
        liveFlag = false
    }
}

/// Result of a live read, so pages can show their loading / empty / error states from real data.
public enum CheinLoad<Value: Sendable>: Sendable {
    case loading
    case loaded(Value)
    case empty
    case failed(message: String)
}
