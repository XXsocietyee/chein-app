// Linux only (core-linux CI job, see Tests/LinuxShims/README.md); empty on Apple systems.
#if os(Linux)
import XCTest

/// SwiftPM's generated Linux test list wraps async tests in XCTest's `asyncTest`, whose result is
/// not main-actor isolated, while the sync tests of a `@MainActor` class are. A class with both
/// then has a list that does not type-check. This overload keeps the main actor for such classes;
/// it runs the test exactly like XCTest's own `asyncTest` does.
func asyncTest<T: XCTestCase>(
    _ testClosureGenerator: @escaping (T) -> @MainActor () async throws -> Void
) -> (T) -> @MainActor () throws -> Void {
    let wrapped: (T) -> () async throws -> Void = { test in { try await testClosureGenerator(test)() } }
    let xctestAsyncTest: (@escaping (T) -> () async throws -> Void) -> (T) -> () throws -> Void = asyncTest
    let run = xctestAsyncTest(wrapped)
    return { test in { try run(test)() } }
}
#endif
