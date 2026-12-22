// Linux only. The part of Apple's `os` module that Core uses:
// - OSAllocatedUnfairLock: a real mutual-exclusion lock (NSLock underneath).
// - OSSignposter and friends: signposts only feed Instruments, which does not exist on Linux.
//   Apple's own `OSSignposter.disabled` behaves the same way: intervals are created and ended,
//   nothing is recorded, nothing is returned to the caller.
// Anything else from `os` is absent on purpose, so new uses stop the Linux build.
import Foundation

public final class OSAllocatedUnfairLock<State>: @unchecked Sendable {
    private let mutex = NSLock()
    private var state: State

    public init(initialState: State) { state = initialState }

    public func withLock<R>(_ body: (inout State) throws -> R) rethrows -> R {
        mutex.lock(); defer { mutex.unlock() }
        return try body(&state)
    }

    public func withLockUnchecked<R>(_ body: (inout State) throws -> R) rethrows -> R {
        try withLock(body)
    }
}

extension OSAllocatedUnfairLock where State == Void {
    public convenience init() { self.init(initialState: ()) }

    public func lock() { mutex.lock() }
    public func unlock() { mutex.unlock() }

    public func withLock<R>(_ body: () throws -> R) rethrows -> R {
        mutex.lock(); defer { mutex.unlock() }
        return try body()
    }
}

public final class OSLog: @unchecked Sendable {
    public struct Category: Sendable, Equatable {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public static let pointsOfInterest = Category(rawValue: "PointsOfInterest")
        public static let dynamicTracing = Category(rawValue: "DynamicTracing")
        public static let dynamicStackTracing = Category(rawValue: "DynamicStackTracing")
    }
    public let subsystem: String
    public let category: String
    public init(subsystem: String, category: String) { self.subsystem = subsystem; self.category = category }
    public convenience init(subsystem: String, category: Category) { self.init(subsystem: subsystem, category: category.rawValue) }
    public static let disabled = OSLog(subsystem: "", category: "")
}

public struct OSSignpostID: Sendable, Equatable, Hashable {
    public let rawValue: UInt64
    public init(_ value: UInt64) { rawValue = value }
    public init(log: OSLog) { rawValue = OSSignpostID.next() }
    public static let exclusive = OSSignpostID(0xEEEE_B0B5_B2B6_EEEE)
    public static let invalid = OSSignpostID(0)
    public static let null = OSSignpostID(0xFFFF_FFFF_FFFF_FFFF)

    private static let counter = OSAllocatedUnfairLock(initialState: UInt64(0))
    static func next() -> UInt64 { counter.withLock { value in value += 1; return value } }
}

public final class OSSignpostIntervalState: @unchecked Sendable {
    let id: OSSignpostID
    init(id: OSSignpostID) { self.id = id }
}

public struct OSSignposter: @unchecked Sendable {
    public let isEnabled: Bool
    public init(subsystem: String, category: String) { isEnabled = false }
    public init(subsystem: String, category: OSLog.Category) { isEnabled = false }
    public init(logHandle: OSLog) { isEnabled = false }
    public init() { isEnabled = false }
    public static let disabled = OSSignposter()

    public func makeSignpostID() -> OSSignpostID { OSSignpostID(OSSignpostID.next()) }

    public func beginInterval(_ name: StaticString, id: OSSignpostID = .exclusive) -> OSSignpostIntervalState {
        OSSignpostIntervalState(id: id)
    }

    public func endInterval(_ name: StaticString, _ state: OSSignpostIntervalState) {}

    public func emitEvent(_ name: StaticString, id: OSSignpostID = .exclusive) {}
}
