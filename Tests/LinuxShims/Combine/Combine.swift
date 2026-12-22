// Linux only. Core uses Combine for exactly two things: `ObservableObject` conformance and
// `@Published` stored properties that SwiftUI observes in the app. Tests read and write those
// properties directly. This shim stores the values; it has no publishers on purpose:
// `objectWillChange`, `$property`, `sink` and the rest are absent, so any new use of them stops
// the Linux build instead of silently never firing.

public protocol ObservableObject: AnyObject {}

@propertyWrapper
public struct Published<Value> {
    public var wrappedValue: Value
    public init(wrappedValue: Value) { self.wrappedValue = wrappedValue }
    public init(initialValue: Value) { self.wrappedValue = initialValue }
}

extension Published: @unchecked Sendable where Value: Sendable {}
