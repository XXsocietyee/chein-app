import Foundation
import XCTest

/// Waits for a condition instead of for a fixed number of `Task.yield()` turns: how many turns some
/// async work needs depends on how busy the machine is.
///
/// Checks `condition`, sleeps 1 ms and checks again, for up to `timeout` seconds. Then it fails the
/// test at the caller's line with `what` and returns false; the caller's own assertions still run.
///
/// The condition runs on the caller's actor (the compiler fills in `isolation`), so a `@MainActor`
/// test can read main-actor state and any other test its own; it may also `await`.
@discardableResult
func waitUntil(_ what: String, timeout: TimeInterval = 10,
               file: StaticString = #filePath, line: UInt = #line,
               isolation: isolated (any Actor)? = #isolation,
               _ condition: () async -> Bool) async -> Bool {
    let end = ContinuousClock.now + .seconds(timeout)
    while true {
        if await condition() { return true }
        guard ContinuousClock.now < end else { break }
        do { try await Task.sleep(nanoseconds: 1_000_000) }
        catch { await Task.yield() } // A cancelled caller cannot sleep; let the other tasks run.
    }
    XCTFail("Waited \(timeout) seconds for: \(what)", file: file, line: line)
    return false
}
