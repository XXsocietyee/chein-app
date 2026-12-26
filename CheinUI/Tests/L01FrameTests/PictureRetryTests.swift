import Foundation
import Testing
@testable import CheinAssets

private let address = URL(string: "https://picture.invalid/a.jpg")!

/// Counts what `CheinImageRetry.load` asks for; `answers` are the loads' results in order.
@MainActor private final class RetryLog {
    var answers: [String?]
    var loads = 0
    var waits = 0
    var failures = 0

    init(_ answers: [String?]) { self.answers = answers }

    func run(_ url: URL = address, mayRetry: Bool = true, waitFails: Bool = false) async -> String? {
        await CheinImageRetry.load(url, mayRetry: mayRetry, wait: {
            self.waits += 1
            if waitFails { throw CancellationError() }
        }, onFailure: {
            self.failures += 1
        }, load: {
            self.loads += 1
            return self.answers.isEmpty ? nil : self.answers.removeFirst()
        })
    }
}

@MainActor @Test func aLoadedPictureIsAskedForOnce() async {
    let log = RetryLog(["picture"])
    #expect(await log.run() == "picture")
    #expect(log.loads == 1 && log.waits == 0 && log.failures == 0)
}

@MainActor @Test func aFailedPictureIsAskedForOnceMore() async {
    let log = RetryLog([nil, "picture"])
    #expect(await log.run() == "picture")
    #expect(log.loads == 2 && log.waits == 1 && log.failures == 1)
}

@MainActor @Test func neverMoreThanOneExtraRequest() async {
    let log = RetryLog([nil, nil, "picture"])
    #expect(await log.run() == nil)
    #expect(log.loads == 2 && log.waits == 1)
    // The view passes `mayRetry: false` once an address has had its retry.
    let used = RetryLog([nil, "picture"])
    #expect(await used.run(mayRetry: false) == nil)
    #expect(used.loads == 1 && used.waits == 0 && used.failures == 1)
}

@MainActor @Test func aRefusedAddressIsNotAskedForAgain() async {
    for text in ["http://picture.invalid/a.jpg", "file:///a.jpg", "https:///a.jpg", "a.jpg"] {
        guard let url = URL(string: text) else { continue }
        let log = RetryLog([nil, "picture"])
        #expect(await log.run(url) == nil)
        #expect(log.loads == 1 && log.waits == 0 && log.failures == 1)
    }
    #expect(CheinImageRetry.allows(address))
}

/// A view that leaves during the wait (its `.task` is cancelled, so the sleep throws) asks for nothing more.
@MainActor @Test func aViewThatLeftIsNotAskedForAgain() async {
    let log = RetryLog([nil, "picture"])
    #expect(await log.run(waitFails: true) == nil)
    #expect(log.loads == 1)
}

@MainActor @Test func aCancelledLoadIsNoFailure() async {
    let log = RetryLog([nil, "picture"])
    let task = Task { @MainActor in await log.run() }
    task.cancel()
    #expect(await task.value == nil)
    #expect(log.loads == 1 && log.waits == 0 && log.failures == 0)
}
